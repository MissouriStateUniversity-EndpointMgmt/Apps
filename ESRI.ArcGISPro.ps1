# Relaunch in native 64-bit PowerShell if Intune runs this in 32-bit (SysWOW64) context
if ($Env:PROCESSOR_ARCHITEW6432) {
    $SysNativePS = "$Env:WINDIR\Sysnative\WindowsPowerShell\v1.0\powershell.exe"
    if (Test-Path $SysNativePS) {
        & $SysNativePS -ExecutionPolicy Bypass -NoProfile -File $MyInvocation.MyCommand.Path -Action $Action
        exit $LASTEXITCODE
    }
}

Write-Output 'File Version 1.06'

# Version Targets
$BaseVersion = [version]"3.8.0"
$AppVersion  = [version]"3.8.1"

# Go to https://missouristate.maps.arcgis.com/home/user.html#settings to find the download filenames and update the URLs below.
$ReleasesURL = "https://downloads.arcgis.com/dms/rest/download/secured/ArcGISPro_38_202506.exe?f=json&folder=software/arcgispro/EXEs/3.8"
$UpdatesURL  = "https://downloads.arcgis.com/dms/rest/download/secured/ArcGIS_Pro_381_203007.msp?f=json&folder=software/arcgispro/EXEs/3.8"

function RemoveApp {
    $UninstallName = "ArcGIS Pro"
    Install-PackageProvider -Name NuGet -Force | Out-Null
	Get-Package -Name $UninstallName -ErrorAction SilentlyContinue | Uninstall-Package
}

$TempDir = "C:\Windows\Temp\ArcGISPro_Intune"

try {
    if ($Action -ieq 'Install') {
        $ErrorActionPreference = 'Stop'
        $ProgressPreference    = 'SilentlyContinue'
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

        # 1. Detect currently installed version
        $ProgramFilePath  = "C:\Program Files\ArcGIS\Pro\bin\ArcGISPro.exe"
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
            Write-Output "ArcGIS Pro $InstalledVersion is already up to date (Target: $AppVersion)."
            exit 0
        }

        # Close running ArcGIS Pro instances to prevent locked files / 3010 reboot codes
        Get-Process -Name "ArcGISPro" -ErrorAction SilentlyContinue | Stop-Process -Force

        $ExtractDir  = "$TempDir\Extracted"
        $ExeFile     = "$TempDir\ArcGISPro.exe"
        $UpdateFile  = $null
        New-Item -Path $TempDir -ItemType Directory -Force | Out-Null

        # 2. Download MSP patch if an UpdatesURL is provided
        if (-not [string]::IsNullOrWhiteSpace($UpdatesURL)) {
            $UpdateURI = (Invoke-RestMethod -UseBasicParsing -Method GET -Uri $UpdatesURL).url
            Write-Output "Downloading MSP from: $UpdateURI"
            $UpdateFile = "$TempDir\ArcGISPro.msp"
            Invoke-WebRequest -Uri $UpdateURI -OutFile $UpdateFile -UseBasicParsing
        }

        # Common MSI properties (Sets active portal & licensing URL)
        $CommonArgs = "ALLUSERS=1 ACCEPTEULA=YES SOFTWARE_CLASS=Professional AUTHORIZATION_TYPE=NAMED_USER LOCK_AUTH_SETTINGS=FALSE LICENSE_URL=""https://missouristate.maps.arcgis.com"" PORTAL_LIST=""https://missouristate.maps.arcgis.com;https://www.arcgis.com"""

        # 3. Determine install path (MSP-only patch vs. Full MSI + MSP slipstream vs. Base MSI)
        if ($UpdateFile -and $InstalledVersion -and ($InstalledVersion -ge $BaseVersion) -and ($InstalledVersion -lt $AppVersion)) {
            # Base 3.8.x is already installed -> Skip EXE download and apply MSP patch only
            Write-Output "Base version $InstalledVersion detected. Applying MSP patch only."
            $InstallArgs = "/p ""$UpdateFile"" REINSTALLMODE=omus REINSTALL=ALL /qn"
        }
        else {
            # Fresh install or version older than 3.8.0 -> Download and extract full EXE
            $DownloadURI = (Invoke-RestMethod -UseBasicParsing -Method GET -Uri $ReleasesURL).url
            Write-Output "Downloading EXE from: $DownloadURI"
            Invoke-WebRequest -Uri $DownloadURI -OutFile $ExeFile -UseBasicParsing

            # Install 7Zip module & extract
            Install-PackageProvider -Name NuGet -MinimumVersion 2.8.5.201 -Force | Out-Null
            Set-PSRepository -Name 'PSGallery' -SourceLocation "https://www.powershellgallery.com/api/v2" -InstallationPolicy Trusted
            Install-Module -Name 7Zip4PowerShell -Force
            Expand-7Zip -ArchiveFileName $ExeFile -TargetPath $ExtractDir

            $InstallFile = (Resolve-Path "$ExtractDir\*\ArcGISPro.msi","$ExtractDir\ArcGISPro.msi" -ErrorAction SilentlyContinue | Select-Object -First 1).Path

            if ($UpdateFile) {
                $InstallArgs = "/i ""$InstallFile"" PATCH=""$UpdateFile"" /qn $CommonArgs"
            }
            else {
                $InstallArgs = "/i ""$InstallFile"" /qn $CommonArgs"
            }
        }

        # 4. Run msiexec and capture exit code
        Write-Output "Running msiexec with args: $InstallArgs"
        $Process = Start-Process msiexec.exe -Wait -PassThru -ArgumentList $InstallArgs
        Write-Output "msiexec exited with code: $($Process.ExitCode)"

        # 5. Cleanup temp files
        Remove-Item -Path $TempDir -Recurse -Force -ErrorAction SilentlyContinue

        exit $Process.ExitCode
    }
    elseif ($Action -ieq 'Remove') {
        RemoveApp
    }
}
catch {
    Write-Error "Installation failed: $_"
    if (Test-Path "C:\Windows\Temp\ArcGISPro_Intune") {
        Remove-Item -Path "C:\Windows\Temp\ArcGISPro_Intune" -Recurse -Force -ErrorAction SilentlyContinue
    }
    exit 1
}
