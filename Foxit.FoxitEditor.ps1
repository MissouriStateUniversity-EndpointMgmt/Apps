# Relaunch in native 64-bit PowerShell if Intune runs this in 32-bit (SysWOW64) context
if ($Env:PROCESSOR_ARCHITEW6432) {
    $SysNativePS = "$Env:WINDIR\Sysnative\WindowsPowerShell\v1.0\powershell.exe"
    if (Test-Path $SysNativePS) {
        & $SysNativePS -ExecutionPolicy Bypass -NoProfile -File $MyInvocation.MyCommand.Path -Action $Action
        exit $LASTEXITCODE
    }
}

Write-Output 'File Version 1.10'

# Version Targets (Verified against MSP metadata: 2026.2.2.39862)
$BaseVersion = [version]"2026.2.0.39747"
$AppVersion  = [version]"2026.2.2.39862"

# Get direct links from following:
# https://www.foxit.com/downloads/latest.html?product=Foxit-PDF-Editor-Suite-Pro-Teams&version=&platform=Windows&country=US&language=ML&package_type=msp
# https://www.foxit.com/downloads/latest.html?product=Foxit-PDF-Editor-Suite-Pro-Teams&version=&platform=Windows&country=US&language=ML&package_type=zip
$ReleasesURL = "https://cdn01.foxitsoftware.com/product/Editor/desktop/win/2026.2.2/FoxitPDFEditor202622_L10N_Setup_Website_x64.zip"
$UpdatesURL  = "https://cdn01.foxitsoftware.com/product/Editor/desktop/win/2026.2.2/FoxitPDFEditor202622_L10N_Setup_x64.msp"

function RemoveApp {
    $UninstallPaths = @(
        "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*",
        "HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*"
    )

    $Apps = Get-ItemProperty -Path $UninstallPaths -ErrorAction SilentlyContinue |
            Where-Object { $_.DisplayName -like "Foxit PDF Editor*" }

    foreach ($App in $Apps) {
        if ($App.PSChildName -match '^\{[0-9A-Fa-f-]{36}\}$') {
            Write-Output "Uninstalling MSI: $($App.DisplayName) ($($App.PSChildName))"
            Start-Process msiexec.exe -Wait -ArgumentList "/x $($App.PSChildName) /qn /norestart"
        }
        elseif ($App.UninstallString) {
            Write-Output "Uninstalling EXE: $($App.DisplayName)"
            $ExePath = $App.UninstallString.Trim('"')
            Start-Process -FilePath $ExePath -Wait -ArgumentList "/S"
        }
    }
}

$TempDir = "C:\Windows\Temp\FoxitPDFEditor_Intune"

try {
    if ($Action -ieq 'Install') {
        $ErrorActionPreference = 'Stop'
        $ProgressPreference    = 'SilentlyContinue'
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

        # 1. Detect currently installed version
        $ProgramFilePath  = "C:\Program Files\Foxit Software\Foxit PDF Editor\FoxitPDFEditor.exe"
        $InstalledVersion = $null

        if (Test-Path -Path $ProgramFilePath) {
            $RawVersion = (Get-Item -Path $ProgramFilePath -ErrorAction SilentlyContinue).VersionInfo.FileVersion
            if ($RawVersion) {
                $CleanVersion     = ($RawVersion -replace ',', '.' -replace '\s+', '').Trim()
                $InstalledVersion = [version]$CleanVersion
            }
        }
        Write-Output "Detected Installed Version: $InstalledVersion"

        # Exit early if already up to date
        if ($InstalledVersion -and ($InstalledVersion -ge $AppVersion)) {
            Write-Output "Foxit PDF Editor $InstalledVersion is already up to date (Target: $AppVersion)."
            exit 0
        }

        # Close running Foxit instances to prevent locked files / 3010 reboot codes
        Get-Process -Name "FoxitPDFEditor" -ErrorAction SilentlyContinue | Stop-Process -Force

        $ExtractDir = "$TempDir\Extracted"
        $ZipFile    = "$TempDir\FoxitPDFEditor.zip"
        New-Item -Path $TempDir -ItemType Directory -Force | Out-Null

        # 2. Determine install path (MSP patch vs. Full MSI)
        if ($InstalledVersion -and ($InstalledVersion -ge $BaseVersion) -and ($InstalledVersion -lt $AppVersion)) {
            Write-Output "Base version $InstalledVersion detected. Downloading MSP patch..."
            $UpdateFile = "$TempDir\FoxitPDFEditor.msp"
            Invoke-WebRequest -Uri $UpdatesURL -OutFile $UpdateFile -UseBasicParsing

            $InstallArgs = "/update `"$UpdateFile`" REINSTALLMODE=aomu /qn /norestart"
        }
        else {
            Write-Output "Downloading full ZIP package..."
            Invoke-WebRequest -Uri $ReleasesURL -OutFile $ZipFile -UseBasicParsing

            Write-Output "Extracting ZIP archive..."
            Expand-Archive -Path $ZipFile -DestinationPath $ExtractDir -Force

            $InstallFile = (Get-ChildItem -Path $ExtractDir -Filter "FoxitPDFEditor*.msi" -Recurse | Select-Object -First 1).FullName
            if (-not $InstallFile) {
                throw "Could not locate FoxitPDFEditor MSI inside extracted archive."
            }
            $InstallArgs = "/i `"$InstallFile`" /qn /norestart"
        }

        # 3. Run msiexec and capture exit code
        Write-Output "Running msiexec with args: $InstallArgs"
        $Process = Start-Process msiexec.exe -Wait -PassThru -ArgumentList $InstallArgs
        Write-Output "msiexec exited with code: $($Process.ExitCode)"

        exit $Process.ExitCode
    }
    elseif ($Action -ieq 'Remove') {
        RemoveApp
    }
}
catch {
    Write-Error "Installation failed: $_"
    exit 1
}
finally {
    if (Test-Path $TempDir) {
        Remove-Item -Path $TempDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}
