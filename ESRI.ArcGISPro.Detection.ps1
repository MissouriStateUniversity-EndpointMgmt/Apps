# Update Version Number
$AppVersion = "3.8.0"

# ArcGIS Pro
$ProgramFilePath = "ArcGIS\Pro\bin\ArcGISPro.exe"

if (Test-Path "$Env:ProgramFiles\$ProgramFilePath")
{
	# Get installed version number from file
	$InstalledVersion = [String](Get-Item -Path "$Env:ProgramFiles\$ProgramFilePath" -ErrorAction SilentlyContinue).VersionInfo.FileVersion.Replace(',','.')
    if ($InstalledVersion)
    {
        $InstalledVersion | ForEach-Object {
            # Compare versions
            $AppVer = [System.Version]$AppVersion
            $InsVer = [System.Version]$InstalledVersion
            if ($InsVer -ge $AppVer)
            {
                Write-Host "Installed"
                exit 0
            }
            else
            {
                exit 1
            }
        }
    }
    else
    {
        exit 1
    }
}
else
{
    exit 1
}
