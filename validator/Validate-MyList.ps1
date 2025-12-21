#
# Validate-MyList.ps1
#
# Copyright 2025-2026 SGrottel
# 
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
# http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.
#
param(
    [Parameter(Mandatory)]
    [string]$Path,

    [ValidateSet("Auto", "JSON", "YAML")]
    [string]$InputFormat = "Auto"
)
Write-Host "Validating $($Path)"


# Auto-detect input format heuristic
############################################################
if ($InputFormat -eq "Auto")
{
    switch ([IO.Path]::GetExtension($Path).ToLower())
    {
        ".json" { $InputFormat = "JSON" }
        ".yml"  { $InputFormat = "YAML" }
        ".yaml" { $InputFormat = "YAML" }
        default
        {
            # Fallback: detect by first non-empty character
            $first = (Get-Content $Path | Where-Object { $_.Trim() } | Select-Object -First 1).Trim()
            if ($first -eq "{" -or $first -eq "[")
            {
                $InputFormat = "JSON"
            }
            else
            {
                $InputFormat = "YAML"
            }
        }
    }
}


# Parse file and load unified meta data structure
############################################################
if ($InputFormat -eq "JSON")
{
    try
    {
        Write-Verbose "Loading JSON"

        $stream = New-Object System.IO.StreamReader $Path
        $reader = New-Object Newtonsoft.Json.JsonTextReader $stream
        $reader.SupportMultipleContent = $false
        $reader.Read() | Out-Null

        # Recursive descent parser
        function Convert-JsonToMetaTree
        {
            param(
                [Newtonsoft.Json.JsonTextReader]$Reader,
                [string]$Key = $null
            )

            switch ($Reader.TokenType)
            {
                'StartObject' {
                    $node = [PSCustomObject]@{
                        Type     = "Map"
                        Key      = $Key
                        Line     = $Reader.LineNumber
                        Children = @()
                    }

                    while ($Reader.Read())
                    {
                        if ($Reader.TokenType -eq 'EndObject') { break }

                        if ($Reader.TokenType -eq 'PropertyName')
                        {
                            $childKey = $Reader.Value
                            $Reader.Read() | Out-Null
                            $childNode = Convert-JsonToMetaTree -Reader $Reader -Key $childKey
                            $node.Children += $childNode
                        }
                    }

                    return $node
                }

                'StartArray' {
                    $node = [PSCustomObject]@{
                        Type     = "Array"
                        Key      = $Key
                        Line     = $Reader.LineNumber
                        Children = @()
                    }

                    while ($Reader.Read())
                    {
                        if ($Reader.TokenType -eq 'EndArray') { break }
                        $childNode = Convert-JsonToMetaTree -Reader $Reader
                        $node.Children += $childNode
                    }

                    return $node
                }

                default {
                    return [PSCustomObject]@{
                        Type     = "Scalar"
                        Key      = $Key
                        Line     = $Reader.LineNumber
                        Children = @()
                    }
                }
            }
        }

        $data = Convert-JsonToMetaTree -Reader $reader
    }
    catch
    {
        throw "JSON parsing failed: $($_.Exception.Message)"
    }
    finally
    {
        if ($reader) { $reader.Close() }
        if ($stream) { $stream.Close() }
    }
}
elseif ($InputFormat -eq "YAML")
{
    try
    {
        Write-Verbose "Loading YAML"
        $yamlText = Get-Content -LiteralPath $Path -Raw
        $reader = New-Object System.IO.StringReader $yamlText
        $yaml = New-Object YamlDotNet.RepresentationModel.YamlStream
        $yaml.Load($reader)

        $root = $yaml.Documents[0].RootNode

        # Recursive descent parser
        function Convert-YamlToMetaTree {
            param(
                [YamlDotNet.RepresentationModel.YamlNode]$Node,
                [string]$Key = $null
            )

            if ($Node -is [YamlDotNet.RepresentationModel.YamlMappingNode])
            {
                $children = @()
                foreach ($entry in $Node.Children.GetEnumerator())
                {
                    $childKey  = $entry.Key.Value
                    $childNode = $entry.Value
                    $children += Convert-YamlToMetaTree -Node $childNode -Key $childKey
                }
                return [PSCustomObject]@{
                    Type     = "Map"
                    Key      = $Key
                    Line     = $Node.Start.Line
                    Children = $children
                }
            }
            elseif ($Node -is [YamlDotNet.RepresentationModel.YamlSequenceNode])
            {
                $children = @()
                foreach ($item in $Node.Children)
                {
                    $children += Convert-YamlToMetaTree -Node $item
                }
                return [PSCustomObject]@{
                    Type     = "Array"
                    Key      = $Key
                    Line     = $Node.Start.Line
                    Children = $children
                }
            }
            else
            {
                return [PSCustomObject]@{
                    Type     = "Scalar"
                    Key      = $Key
                    Line     = $Node.Start.Line
                    Children = @()
                }
            }
        }

        $data = Convert-YamlToMetaTree -Node $root

    }
    catch
    {
        throw "YAML parsing failed: $($_.Exception.Message)"
    }
    finally
    {
        if ($reader) { $reader.Dispose() }
    }
}
else
{
    throw "Invalid input format specified"
}


# Validation
############################################################

# root object is array
if ($data -isnot [PSCustomObject])
{
    throw "Data root object of unexpected type"
}
if (-not $data)
{
    throw "Data root object not set"
}
if ($data.Type -ne "Array")
{
    throw "Data root object must be an array (Line: $($data.Line))"
}

function Test-ValidateMeta
{
    param(
        [PSCustomObject]$obj
    )
    Write-Verbose "Validating Meta (Line: $($obj.Line))"

    $hasTitle = $false
    $hasDescription = $false
    $hasPrimary = $false
    foreach ($c in $obj.Children)
    {
        if ($c.Key -eq "title")
        {
            if ($hasTitle)
            {
                throw "Second '_meta.title' encountered (Line: $($c.Line))"
            }
            else
            {
                if ($c.Type -ne "Scalar")
                {
                    throw "'_meta.title' must be a scalar value"
                }
                $hasTitle = $true
            }
        }
        if ($c.Key -eq "description")
        {
            if ($hasDescription)
            {
                throw "Second '_meta.description' encountered (Line: $($c.Line))"
            }
            else
            {
                if ($c.Type -ne "Scalar")
                {
                    throw "'_meta.description' must be a scalar value"
                }
                $hasDescription = $true
            }
        }
        if ($c.Key -eq "primary")
        {
            if ($hasPrimary)
            {
                throw "Second '_meta.primary' encountered (Line: $($c.Line))"
            }
            else
            {
                if ($c.Type -ne "Scalar")
                {
                    throw "'_meta.primary' must be a scalar value"
                }
                $hasPrimary = $true
            }
        }
    }
}

function Test-ValidateItem
{
    param(
        [PSCustomObject]$obj
    )
    Write-Verbose "Validating Item (Line: $($obj.Line))"

    if ($obj.Type -ne "Map")
    {
        throw "Object 'item' expected (Line: $($obj.Line))"
    }

    foreach ($c in $obj.Children)
    {
        if ($c.Key -eq "box")
        {
            if ($c.Type -ne "Array")
            {
                throw "Field 'box' of 'item' must be of type 'Array'. Got: $($c.Type) (Line: $($c.Line))"
            }
            foreach ($cc in $c.Children)
            {
                Test-ValidateItem $cc
            }
        }
        else
        {
            if ($c.Type -eq "Array")
            {
                foreach ($cc in $c.Children)
                {
                    if ($cc.Type -ne "Scalar")
                    {
                        throw "Field of 'item' must be of type 'Scalar' or 'Array of Scalar'. Got: 'Array of $($cc.Type)' (Line: $($c.Line))"
                    }
                }
            }
            elseif ($c.Type -ne "Scalar")
            {
                throw "Field of 'item' must be of type 'Scalar' or 'Array of Scalar'. Got: $($c.Type) (Line: $($c.Line))"
            }
        }
    }
}

$hasMeta = $false
foreach ($c in $data.Children)
{
    if ($c.Type -ne "Map")
    {
        throw "Object expected (Line: $($c.Line))"
    }

    if ($c.Children.Length -eq 1 -and $c.Children[0].Type -eq "Map" -and $c.Children[0].Key -eq "_meta")
    {
        if ($hasMeta)
        {
            throw "Second '_meta' object encountered (Line: $($c.Line))"
        }
        else
        {
            Test-ValidateMeta $c.Children[0]
            $hasMeta = $true
        }
    }
    else
    {
        Test-ValidateItem $c
    }
}


# Done.
############################################################
Write-Host "Valid" -ForegroundColor Green -BackgroundColor Black
