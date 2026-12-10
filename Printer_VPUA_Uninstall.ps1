<#
.SYNOPSIS
    Removes a VPUA printer queue and its TCP/IP port. Uninstall command for the
    Intune Win32 app that deploys Printer_VPUA_Install.ps1.

.DESCRIPTION
    The port is removed only if no other printer still uses it. The driver is
    left in place on purpose, because several queues share the same driver.

.EXAMPLE
    powershell.exe -ExecutionPolicy Bypass -NoProfile -File .\Printer_VPUA_Uninstall.ps1 -PrinterName "VPUA-YELLOW"
#>
[CmdletBinding()]
param (
    [Parameter(Mandatory)][string]$PrinterName,
    # Used if the printer is already gone but its port was left behind
    [string]$PortName
)

$ErrorActionPreference = 'Stop'
$exitCode = 0

$logDir = Join-Path $env:ProgramData 'Microsoft\IntuneManagementExtension\Logs'
if (-not (Test-Path $logDir)) { $logDir = $env:TEMP }
Start-Transcript -Path (Join-Path $logDir "Printer_VPUA_Uninstall_$PrinterName.log") -Append | Out-Null

try {
    # Spooler must be running for the print cmdlets
    $spooler = Get-Service -Name Spooler
    if ($spooler.Status -ne 'Running') {
        Start-Service -Name Spooler
        $spooler.WaitForStatus('Running', [TimeSpan]::FromSeconds(30))
    }

    # Remove the printer queue, remembering which port it used
    $printer = Get-Printer -Name $PrinterName -ErrorAction SilentlyContinue
    if ($printer) {
        if (-not $PortName) { $PortName = $printer.PortName }
        Write-Output "Removing printer '$PrinterName' (port '$($printer.PortName)')"
        Remove-Printer -Name $PrinterName
    }
    else {
        Write-Output "Printer '$PrinterName' not found. Nothing to remove."
    }

    # Remove the port if nothing else uses it
    if ($PortName -and (Get-PrinterPort -Name $PortName -ErrorAction SilentlyContinue)) {
        $stillUsed = Get-Printer | Where-Object { $_.PortName -eq $PortName }
        if ($stillUsed) {
            Write-Output "Port '$PortName' is still used by: $($stillUsed.Name -join ', '). Keeping it."
        }
        else {
            # The spooler can hold the port briefly after the queue is deleted, so retry
            $removed = $false
            for ($i = 1; $i -le 5 -and -not $removed; $i++) {
                try {
                    Remove-PrinterPort -Name $PortName
                    $removed = $true
                    Write-Output "Removed port '$PortName'."
                }
                catch {
                    Write-Output "Port '$PortName' busy (attempt $i of 5). Retrying..."
                    Start-Sleep -Seconds 3
                }
            }
            if (-not $removed) {
                # Not fatal: the printer itself is gone, which is what Intune detects
                Write-Warning "Could not remove port '$PortName'. It will be reused on reinstall."
            }
        }
    }

    Write-Output "Uninstall of '$PrinterName' complete."
}
catch {
    Write-Warning "Error during uninstall: $($_.Exception.Message)"
    $exitCode = 1
}
finally {
    Stop-Transcript | Out-Null
}

exit $exitCode
