<#
.SYNOPSIS
    Intune Win32 custom detection script for Printer_VPUA_Install.ps1.

.DESCRIPTION
    Intune detection scripts cannot take parameters, so make one copy of this
    file per printer app and edit the four values below to match the install
    command line of that app.

    Intune treats the app as INSTALLED only when the script exits 0 AND writes
    something to STDOUT. Any other result means NOT INSTALLED.
#>

# ---- Edit per app ---------------------------------------------------------
$PrinterName = 'VPUA-VIOLET'
$PortName    = 'MFP14037261.missouristate.edu'
$DriverName  = 'TOSHIBA Universal Printer 2'
$Location    = 'ADVC 0231'   # must match Location in Printer_VPUA_Install.ps1
# --------------------------------------------------------------------------

$printer = Get-Printer -Name $PrinterName -ErrorAction SilentlyContinue
if (-not $printer) { exit 1 }

if ($printer.PortName -ne $PortName)     { exit 1 }
if ($printer.DriverName -ne $DriverName) { exit 1 }
if ($printer.Location -ne $Location)     { exit 1 }

# Confirm the port exists and still points at the expected host
$port = Get-PrinterPort -Name $PortName -ErrorAction SilentlyContinue
if (-not $port -or $port.PrinterHostAddress -ne $PortName) { exit 1 }

Write-Output "Printer '$PrinterName' detected on port '$PortName' with driver '$DriverName' at '$Location'."
exit 0
