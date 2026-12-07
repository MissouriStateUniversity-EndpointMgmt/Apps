# Specify $AppName and $ChannelVersion before calling this scriptblock

# Get latest release version number
$ReleasesURL = "https://builds.dotnet.microsoft.com/dotnet/release-metadata/releases-index.json"

try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $LatestRelease     = ((Invoke-RestMethod -Uri $ReleasesURL).'releases-index' | Where-Object 'channel-version' -eq $ChannelVersion).'latest-release'
    $InstalledVersions = Get-Package -Name $AppName -ProviderName "Programs" -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Version

    if ($LatestRelease -and ($InstalledVersions | Where-Object { [version]$_ -ge [version]$LatestRelease })) {
        Write-Output "Installed"
        exit 0
    }
}
catch {
    Write-Error $_
}

exit 1
