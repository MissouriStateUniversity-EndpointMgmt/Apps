# Target Version Number
$AppVersion      = [version]"3.8.0"
$ProgramFilePath = "$Env:ProgramFiles\ArcGIS\Pro\bin\ArcGISPro.exe"

$RawVersion = (Get-Item -Path $ProgramFilePath -ErrorAction SilentlyContinue).VersionInfo.FileVersion

if ($RawVersion -and ([version]$RawVersion.Replace(',', '.').Trim() -ge $AppVersion)) {
    Write-Output "Installed"
    exit 0
}
else {
    exit 1
}
