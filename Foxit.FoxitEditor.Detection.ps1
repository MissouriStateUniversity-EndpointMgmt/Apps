$AppVersion = [version]"2026.2.2.39862"
$AppName    = "Foxit PDF Editor*"
$SubKeyPath = "SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall"

$Views = @(
    [Microsoft.Win32.RegistryView]::Registry64,
    [Microsoft.Win32.RegistryView]::Registry32
)

foreach ($View in $Views) {
    $BaseKey = [Microsoft.Win32.RegistryKey]::OpenBaseKey([Microsoft.Win32.RegistryHive]::LocalMachine, $View)
    $UninstallKey = $BaseKey.OpenSubKey($SubKeyPath)
    if (-not $UninstallKey) { continue }

    foreach ($SubKeyName in $UninstallKey.GetSubKeyNames()) {
        $AppKey = $UninstallKey.OpenSubKey($SubKeyName)
        $DisplayName    = $AppKey.GetValue("DisplayName")
        $DisplayVersion = $AppKey.GetValue("DisplayVersion")

        if ($DisplayName -like $AppName -and $DisplayVersion -match '^\d+(\.\d+){1,3}$') {
            if ([version]$DisplayVersion -ge $AppVersion) {
                $AppKey.Close()
                $UninstallKey.Close()
                $BaseKey.Close()
                Write-Output "Detected $DisplayName ($DisplayVersion)"
                exit 0
            }
        }
        $AppKey.Close()
    }
    $UninstallKey.Close()
    $BaseKey.Close()
}

exit 1
