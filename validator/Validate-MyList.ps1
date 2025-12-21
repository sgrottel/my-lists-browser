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

if ($InputFormat -eq "JSON")
{
    try
    {
        Write-Verbose "Loading JSON"

        $reader = New-Object Newtonsoft.Json.JsonTextReader (New-Object System.IO.StreamReader $Path)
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
}
elseif ($InputFormat -eq "YAML")
{
    try
    {
        Write-Verbose "Loading YAML"
        $yamlText = Get-Content -LiteralPath $Path -Raw
        $yamlTextReader = New-Object System.IO.StringReader $yamlText
        $yaml = New-Object YamlDotNet.RepresentationModel.YamlStream
        $yaml.Load($yamlTextReader)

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
}
else
{
    Write-Error "Invalid input format specified"
    exit
}

$data | ConvertTo-Yaml
