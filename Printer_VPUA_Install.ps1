<#
.SYNOPSIS
    Installs a VPUA TCP/IP printer (driver, port and queue). Built for Intune Win32 deployment.

.EXAMPLE
    powershell.exe -ExecutionPolicy Bypass -NoProfile -File .\Printer_VPUA_Install.ps1 `
        -PrinterName "VPUA-YELLOW" -DriverName "TOSHIBA Universal Printer 2" -INFPath ".\Driver\eSf6u.inf"

.NOTES
    Contributions:
    https://github.com/byteben/Windows-10/blob/master/Install-Printer.ps1
    https://call4cloud.nl/deploy-printer-drivers-intune-win32app/
#>
[CmdletBinding()]
param (
    [Parameter(Mandatory)][string]$PrinterName,
    [Parameter(Mandatory)][string]$DriverName,
    [Parameter(Mandatory)][string]$INFPath,
    # Remove and recreate the queue even if it already matches the config
    [switch]$Force
)

# ---------------------------------------------------------------------------
# Printer configuration. Keys are case-insensitive.
# Port doubles as the DNS host name (Toshiba default: MFP + serial number).
# ---------------------------------------------------------------------------
$Printers = @{
    # TOSHIBA
    'VPUA-YELLOW'     = @{ Port = 'MFP12192574.missouristate.edu'; Comment = 'TOSHIBA e-STUDIO4508A'; Location = 'ADVC 0103' }
    'VPUA-VIOLET'     = @{ Port = 'MFP14037261.missouristate.edu'; Comment = 'TOSHIBA e-STUDIO4508A'; Location = 'ADVC 0231' }
    # HP
}

# Resolve a relative INF path against the script folder (Intune package root)
if (-not [System.IO.Path]::IsPathRooted($INFPath)) {
    $INFPath = Join-Path -Path $PSScriptRoot -ChildPath $INFPath
}

# Intune's management extension can launch 32-bit PowerShell. Relaunch the whole
# script as 64-bit so pnputil and the print cmdlets all run natively.
if ([Environment]::Is64BitOperatingSystem -and -not [Environment]::Is64BitProcess) {
    $ps64 = Join-Path $env:windir 'SysNative\WindowsPowerShell\v1.0\powershell.exe'
    $argList = @(
        '-NoProfile', '-ExecutionPolicy', 'Bypass',
        '-File', "`"$PSCommandPath`"",
        '-PrinterName', "`"$PrinterName`"",
        '-DriverName', "`"$DriverName`"",
        '-INFPath', "`"$INFPath`""
    )
    if ($Force) { $argList += '-Force' }
    $proc = Start-Process -FilePath $ps64 -ArgumentList $argList -Wait -PassThru -NoNewWindow
    exit $proc.ExitCode
}

$ErrorActionPreference = 'Stop'
$exitCode = 0

$logDir = Join-Path $env:ProgramData 'Microsoft\IntuneManagementExtension\Logs'
if (-not (Test-Path $logDir)) { $logDir = $env:TEMP }
Start-Transcript -Path (Join-Path $logDir "Printer_VPUA_Install_$PrinterName.log") -Append | Out-Null

try {
    $cfg = $Printers[$PrinterName]
    if (-not $cfg) { throw "No configuration found for printer '$PrinterName'." }
    if (-not (Test-Path -LiteralPath $INFPath)) { throw "INF file not found: '$INFPath'." }

    # Make sure the Print Spooler is running
    $spooler = Get-Service -Name Spooler
    if ($spooler.Status -ne 'Running') {
        Write-Output 'Starting Print Spooler...'
        Start-Service -Name Spooler
        $spooler.WaitForStatus('Running', [TimeSpan]::FromSeconds(30))
    }

    # Stage the driver package in the Windows DriverStore
    Write-Output "Adding driver to DriverStore using INF '$INFPath'"
    $pnputil = Join-Path $env:windir 'System32\pnputil.exe'
    $pnp = Start-Process -FilePath $pnputil -ArgumentList '/add-driver', "`"$INFPath`"", '/install' `
        -Wait -PassThru -NoNewWindow
    # 0 = success, 259 = already staged / nothing newer, 3010 = success, reboot required
    if ($pnp.ExitCode -notin 0, 259, 3010) {
        throw "pnputil failed with exit code $($pnp.ExitCode)."
    }

    # Install the printer driver from the DriverStore
    if (-not (Get-PrinterDriver -Name $DriverName -ErrorAction SilentlyContinue)) {
        Write-Output "Adding printer driver '$DriverName'"
        Add-PrinterDriver -Name $DriverName
    }
    else {
        Write-Output "Printer driver '$DriverName' already installed."
    }

    # Warn (don't fail) if the printer's host name doesn't resolve. The device may be
    # off campus or not yet on VPN, so the queue is still created.
    if (-not (Resolve-DnsName -Name $cfg.Port -ErrorAction SilentlyContinue)) {
        Write-Warning "Host '$($cfg.Port)' does not resolve in DNS. The queue will be created but may not print."
    }

    # Create the TCP/IP port
    if (-not (Get-PrinterPort -Name $cfg.Port -ErrorAction SilentlyContinue)) {
        Write-Output "Adding port '$($cfg.Port)'"
        Add-PrinterPort -Name $cfg.Port -PrinterHostAddress $cfg.Port
    }
    else {
        Write-Output "Port '$($cfg.Port)' already exists."
    }

    # Create or repair the printer queue
    $existing = Get-Printer -Name $PrinterName -ErrorAction SilentlyContinue
    if ($existing -and ($Force -or $existing.DriverName -ne $DriverName -or $existing.PortName -ne $cfg.Port)) {
        Write-Output "Printer '$PrinterName' exists with different settings (or -Force used). Removing..."
        Remove-Printer -Name $PrinterName
        $existing = $null
    }

    if ($existing) {
        Write-Output "Printer '$PrinterName' already correct. Refreshing comment and location."
        Set-Printer -Name $PrinterName -Comment $cfg.Comment -Location $cfg.Location
    }
    else {
        Write-Output "Adding printer '$PrinterName'"
        Add-Printer -Name $PrinterName -DriverName $DriverName -PortName $cfg.Port `
            -Comment $cfg.Comment -Location $cfg.Location
    }

    Write-Output "Printer '$PrinterName' installed successfully."
}
catch {
    Write-Warning "Error during installation: $($_.Exception.Message)"
    $exitCode = 1
}
finally {
    Stop-Transcript | Out-Null
}

exit $exitCode
