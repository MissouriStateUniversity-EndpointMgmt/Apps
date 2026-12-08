# Target Version Number
$AppVersion = [version]"2026.2.2"
$AppName    = "Foxit PDF Editor*"

$InstalledVersions = Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*",
                                      "HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*" -ErrorAction SilentlyContinue |
    Where-Object { $_.DisplayName -like $AppName -and $_.DisplayVersion -match '^\d+\.\d+' } |
    Select-Object -ExpandProperty DisplayVersion

if ($InstalledVersions | Where-Object { [version]$_ -ge $AppVersion }) {
    Write-Output "Installed"
    exit 0
}

exit 1
