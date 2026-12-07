$AppName     = "7-Zip*"
$ReleasesURL = "https://api.github.com/repos/ip7z/7zip/releases/latest"

try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $Headers = @{
        'User-Agent' = 'Intune-Detection'
        'Accept'     = 'application/vnd.github+json'
    }

    # Explicitly parse JSON so Windows PowerShell 5.1 never leaves .tag_name null
    $Response  = Invoke-WebRequest -Uri $ReleasesURL -Headers $Headers -UseBasicParsing
    $LatestTag = (($Response.Content | ConvertFrom-Json).tag_name) -replace '^v', ''

    # Handles both MSI installs (DisplayVersion) and EXE installs (version in DisplayName)
    $InstalledVersions = @(
        Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*",
                         "HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*" -ErrorAction SilentlyContinue |
            Where-Object { $_.DisplayName -like $AppName } |
            ForEach-Object {
                if ($_.DisplayVersion) { $_.DisplayVersion }
                elseif ($_.DisplayName -match '(\d+\.\d+(\.\d+)*)') { $Matches[1] }
            }
    ) | Where-Object { $_ -match '^\d+\.\d+' } | Select-Object -Unique

    if ($LatestTag -and ($InstalledVersions | Where-Object { [version]$_ -ge [version]$LatestTag })) {
        Write-Output "Installed"
        exit 0
    }
}
catch {
    Write-Error $_
}

exit 1
