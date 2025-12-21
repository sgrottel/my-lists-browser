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
        $raw = Get-Content -Raw -Path $Path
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
        $raw = Get-Content -Raw -Path $Path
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
