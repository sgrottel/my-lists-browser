# MyLists Validator  <img src="../images/mylist-icon-x48.png" alt="MyList Icon" align="left" style="height:1.25em;margin-right:0.25em">

This is a powershell script to parse YAML and JSON files to check if they are valid [MyList](../my-list.md) data structures.

Syntax:
```powershell
.\Validate-MyList.ps1 [-Path] <string> [[-InputFormat] <string>] [<CommonParameters>]
```

`-Path` is the file system path to the file to load and validate.

`-InputFormat` is optional, and can have the values `Auto` (default), `JSON`, or `YAML`.

If no value is specified or `Auto` is specified, the file name extension of `-Path` is checked for `.json`, `.yaml`, or `.yml` (case insensitive).
As a further fallback, the first non-whitespace character of the file is checked.
If it is a `[` or `{` the file is assumed to be a `JSON` file.
If this detection heuristic fails, you need to explicitly select the input format.

## Dependency Dlls

If you get an type error, e.g. like:
```text
Exception: C:\Dev\my-lists-browser\validator\Validate-MyList.ps1:146
Line |
 146 |          throw "YAML parsing failed: $($_.Exception.Message)"
     |          ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
     | YAML parsing failed: Cannot find type [YamlDotNet.Core.StringReader]: verify that the assembly containing this
     | type is loaded.
```
then, the respective type is not nativly available on your system.

You can then load the type dlls placed in this directory:
```powershell
Add-Type -Path ".\Newtonsoft.Json.dll"
```
```powershell
Add-Type -Path ".\YamlDotNet.dll"
```

🚧 TODO
