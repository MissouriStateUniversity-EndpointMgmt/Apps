# Get latest release version number
$ReleasesURL = "https://builds.dotnet.microsoft.com/dotnet/release-metadata/10.0/releases.json"
$AppVersion = (Invoke-RestMethod -Method GET -Uri $ReleasesURL) | Select-Object -ExpandProperty latest-runtime

$InstalledVersion = Get-Package -Name $AppName -ProviderName "Programs" -ErrorAction SilentlyContinue | Select -ExpandProperty Version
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
