$AppName = "7-Zip*"
# Specify GitHub repository
$repo = "ip7z/7zip"

# Get latest release version number from GitHub
$ReleasesURL = "https://api.github.com/repos/$repo/releases/latest"
$AppVersion = (Invoke-RestMethod -Method GET -Uri $ReleasesURL).tag_name.TrimStart("v")

$InstalledVersion = Get-Package -Name $AppName -ErrorAction SilentlyContinue | Select -ExpandProperty Version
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
