# Specify $AppName and $ChannelVersion before calling this scriptblock

# Get latest release version number
$ReleasesURL = "https://builds.dotnet.microsoft.com/dotnet/release-metadata/releases-index.json"
$AppVersion  = ((Invoke-RestMethod -Method GET -Uri $ReleasesURL).'releases-index' | Where-Object channel-version -eq $ChannelVersion).'latest-release'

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
