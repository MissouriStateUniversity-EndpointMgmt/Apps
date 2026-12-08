$AppVersion = [version]"2026.2.2.39862"

# Use ProgramW6432 so it always checks C:\Program Files even if run in a 32-bit host
$BaseProgramFiles = if ($Env:ProgramW6432) { $Env:ProgramW6432 } else { $Env:ProgramFiles }
$ExePath = "$BaseProgramFiles\Foxit Software\Foxit PDF Editor\FoxitPDFEditor.exe"

if (Test-Path -Path $ExePath) {
    $RawVersion = (Get-Item -Path $ExePath -ErrorAction SilentlyContinue).VersionInfo.FileVersion
    if ($RawVersion) {
        $CleanVersion = ($RawVersion -replace ',', '.' -replace '\s+', '').Trim()
        if ([version]$CleanVersion -ge $AppVersion) {
            Write-Output "Installed"
            exit 0
        }
    }
}

exit 1
