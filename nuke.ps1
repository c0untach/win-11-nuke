# Save the script as ANSI 
# Run powershell with sysadmin privileges
# powershell.exe -ExecutionPolicy Bypass -File .\nuke.ps1
# God bless vibe coding

$ErrorActionPreference = "Stop"

# Optical USB drive InstanceId (your value)
$AllowedOpticalDeviceId = "USB\VID_13FE&PID_6300\1234567890ABCDEF"

Write-Host "[*] Creating working folder C:\Hardening" -ForegroundColor Cyan
New-Item -Path "C:\Hardening" -ItemType Directory -Force | Out-Null

# 1. Defender & SmartScreen hardening
Write-Host "[*] Hardening Microsoft Defender" -ForegroundColor Cyan

try { Set-MpPreference -DisableRealtimeMonitoring $false } catch {}
try { Set-MpPreference -MAPSReporting Advanced } catch {}
try { Set-MpPreference -SubmitSamplesConsent SendSafeSamples } catch {}
try { Set-MpPreference -PUAProtection Enabled } catch {}
try { Set-MpPreference -CloudBlockLevel @("High") } catch {}
try { Set-MpPreference -EnableControlledFolderAccess Enabled } catch {}
try { Set-MpPreference -DisableLocalAdminMerge $true } catch {}

New-Item -Path "HKLM:\SOFTWARE\Policies\Microsoft\Windows\System" -Force | Out-Null
Set-ItemProperty -Path "HKLM:\SOFTWARE\Policies\Microsoft\Windows\System" -Name "EnableSmartScreen" -Type DWord -Value 1
Set-ItemProperty -Path "HKLM:\SOFTWARE\Policies\Microsoft\Windows\System" -Name "ShellSmartScreenLevel" -Type String -Value "Block"

# 2. Firewall
Write-Host "[*] Enabling firewall" -ForegroundColor Cyan
netsh advfirewall set allprofiles state on | Out-Null
netsh advfirewall set allprofiles firewallpolicy blockinbound,allowoutbound | Out-Null

# 3. Network hardening + disable adapters
Write-Host "[*] Hardening and disabling networking" -ForegroundColor Cyan

New-Item -Path "HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\DNSClient" -Force | Out-Null
Set-ItemProperty -Path "HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\DNSClient" -Name "EnableMulticast" -Type DWord -Value 0

try {
    Set-SmbServerConfiguration -EnableSMB1Protocol $false -Force
    Set-SmbServerConfiguration -RejectUnencryptedAccess $true -Force
    Set-SmbServerConfiguration -EncryptData 1 -Force
} catch {}

Get-WmiObject -Class Win32_NetworkAdapterConfiguration -Filter "IPEnabled = TRUE" |
ForEach-Object { $_.SetTcpipNetbios(2) | Out-Null }

Get-NetAdapter | ForEach-Object {
    try {
        Disable-NetAdapter -Name $_.Name -Confirm:$false -ErrorAction SilentlyContinue
        Set-NetAdapter -Name $_.Name -AdminStatus Disabled -ErrorAction SilentlyContinue
    } catch {}
}

# 4. PowerShell & WSH hardening
Write-Host "[*] Hardening PowerShell and disabling WSH" -ForegroundColor Cyan

$psPath = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\PowerShell"
New-Item -Path $psPath -Force | Out-Null

New-Item -Path "$psPath\ScriptBlockLogging" -Force | Out-Null
Set-ItemProperty -Path "$psPath\ScriptBlockLogging" -Name "EnableScriptBlockLogging" -Type DWord -Value 1

New-Item -Path "$psPath\ModuleLogging" -Force | Out-Null
Set-ItemProperty -Path "$psPath\ModuleLogging" -Name "EnableModuleLogging" -Type DWord -Value 1

Set-ItemProperty -Path "$psPath\ModuleLogging" -Name "ModuleNames" -Type MultiString -Value @("*")

New-Item -Path "HKLM:\SOFTWARE\Microsoft\Windows Script Host\Settings" -Force | Out-Null
Set-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows Script Host\Settings" -Name "Enabled" -Type DWord -Value 0

# 5. Telemetry / consumer / cloud disable
Write-Host "[*] Disabling consumer, cloud, and telemetry-ish features" -ForegroundColor Cyan

$cloudPath = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent"
New-Item -Path $cloudPath -Force | Out-Null
Set-ItemProperty -Path $cloudPath -Name "DisableConsumerFeatures" -Type DWord -Value 1
Set-ItemProperty -Path $cloudPath -Name "DisableWindowsSpotlightFeatures" -Type DWord -Value 1
Set-ItemProperty -Path $cloudPath -Name "DisableWindowsSpotlightOnActionCenter" -Type DWord -Value 1
Set-ItemProperty -Path $cloudPath -Name "DisableWindowsSpotlightOnSettings" -Type DWord -Value 1
Set-ItemProperty -Path $cloudPath -Name "DisableWindowsSpotlightWindowsWelcomeExperience" -Type DWord -Value 1

New-Item -Path "HKLM:\SOFTWARE\Policies\Microsoft\Windows\OneDrive" -Force | Out-Null
Set-ItemProperty -Path "HKLM:\SOFTWARE\Policies\Microsoft\Windows\OneDrive" -Name "DisableFileSyncNGSC" -Type DWord -Value 1

New-Item -Path "HKLM:\SOFTWARE\Policies\Microsoft\WindowsStore" -Force | Out-Null
Set-ItemProperty -Path "HKLM:\SOFTWARE\Policies\Microsoft\WindowsStore" -Name "RemoveWindowsStore" -Type DWord -Value 1

New-Item -Path "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System" -Force | Out-Null
Set-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System" -Name "NoConnectedUser" -Type DWord -Value 3

# 6. Removable storage restrictions
Write-Host "[*] Blocking removable disks, allowing optical drives" -ForegroundColor Cyan

$storPath = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\RemovableStorageDevices"
New-Item -Path $storPath -Force | Out-Null

$diskGuid = "{53f56307-b6bf-11d0-94f2-00a0c91efb8b}"
New-Item -Path "$storPath\$diskGuid" -Force | Out-Null
Set-ItemProperty -Path "$storPath\$diskGuid" -Name "Deny_Read" -Type DWord -Value 1
Set-ItemProperty -Path "$storPath\$diskGuid" -Name "Deny_Write" -Type DWord -Value 1
Set-ItemProperty -Path "$storPath\$diskGuid" -Name "Deny_Execute" -Type DWord -Value 1

# 7. Device installation restrictions
Write-Host "[*] Restricting device installation to only the specified optical drive" -ForegroundColor Cyan

$devRestrictPath = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\DeviceInstall\Restrictions"
New-Item -Path $devRestrictPath -Force | Out-Null

Set-ItemProperty -Path $devRestrictPath -Name "DenyUnspecified" -Type DWord -Value 1

$cdromClassGuid = "{4d36e965-e325-11ce-bfc1-08002be10318}"
New-Item -Path "$devRestrictPath\DenyDeviceClasses" -Force | Out-Null
Set-ItemProperty -Path "$devRestrictPath\DenyDeviceClasses" -Name "1" -Type String -Value $cdromClassGuid

New-Item -Path "$devRestrictPath\AllowDeviceIDs" -Force | Out-Null
Set-ItemProperty -Path "$devRestrictPath\AllowDeviceIDs" -Name "1" -Type String -Value $AllowedOpticalDeviceId

# 8. Service hardening
Write-Host "[*] Disabling non-essential services (Office-only profile)" -ForegroundColor Cyan

$servicesToDisable = @(
    "Dhcp","Dnscache","NlaSvc","Netman","WlanSvc","WwanSvc","lmhosts",
    "LanmanWorkstation","LanmanServer","Browser","IKEEXT","iphlpsvc",
    "WinHttpAutoProxySvc","RemoteAccess","SharedAccess","SSDPSRV","upnphost",
    "RemoteRegistry","TermService","UmRdpService","SessionEnv","WinRM",
    "DiagTrack","dmwappushservice","WerSvc","Wecsvc","WEPHOSTSVC","wisvc","PcaSvc",
    "OneSyncSvc","WpnService","WpnUserService","ClipSVC","MessagingService",
    "SEMgrSvc","WalletService","CloudStore","BcastDVRUserService","CaptureService",
    "RetailDemo","XboxGipSvc","XblAuthManager","XblGameSave","XboxNetApiSvc",
    "Spooler","Fax","ScanSvc",
    "bthserv","BTAGService","DeviceAssociationService","DevicePickerUserSvc",
    "DevicesFlowUserSvc","SensorService","SensrSvc","lfsvc",
    "WMPNetworkSvc","MapsBroker",
    "WSearch",
    "AppXSvc","StateRepository","PushToInstall",
    "PhoneSvc","TabletInputService","TouchKeyboardAndHandwritingPanelService",
    "PrintWorkflowUserSvc","GraphicsPerfSvc","NetTcpPortSharing","WbioSrvc",
    "WdiServiceHost","WdiSystemHost"
)

foreach ($svc in $servicesToDisable) {
    try {
        $service = Get-Service -Name $svc -ErrorAction Stop
        Write-Host "    Disabling service: $svc (status: $($service.Status))"
        Set-Service -Name $svc -StartupType Disabled
        if ($service.Status -eq 'Running') {
            Stop-Service -Name $svc -Force
        }
    } catch {
        Write-Host "    Service not found or cannot be modified: $svc"
    }
}

# 9. Apply secedit (locks registry ACLs)
Write-Host "[*] Applying core security policy (secedit) — FINAL SYSTEM LOCKDOWN" -ForegroundColor Cyan

$infPath = "C:\Hardening\Core-Security.inf"
$databasePath = "C:\Hardening\Core-Security.sdb"

$coreInf = @'
[Unicode]
Unicode=yes

[Version]
signature="$CHICAGO$"
Revision=1

[System Access]
MinimumPasswordAge = 1
MaximumPasswordAge = 60
MinimumPasswordLength = 14
PasswordComplexity = 1
PasswordHistorySize = 24
LockoutBadCount = 5
ResetLockoutCount = 15
LockoutDuration = 15
RequireLogonToChangePassword = 0
ForceLogoffWhenHourExpire = 1

[Kerberos Policy]
MaxTicketAge = 10
MaxRenewAge = 7
MaxServiceAge = 600
MaxClockSkew = 5
TicketValidateClient = 1

[Registry Values]
"MACHINE\Software\Microsoft\Windows\CurrentVersion\Policies\System\DontDisplayLastUserName"=4,1
"MACHINE\Software\Microsoft\Windows\CurrentVersion\Policies\System\DisableCAD"=4,0
"MACHINE\Software\Microsoft\Windows\CurrentVersion\Policies\System\InactivityTimeoutSecs"=4,900

"MACHINE\System\CurrentControlSet\Control\Lsa\LmCompatibilityLevel"=4,5
"MACHINE\System\CurrentControlSet\Control\Lsa\NoLMHash"=4,1
"MACHINE\System\CurrentControlSet\Control\Lsa\RestrictAnonymous"=4,1
"MACHINE\System\CurrentControlSet\Control\Lsa\RestrictAnonymousSAM"=4,1

"MACHINE\Software\Microsoft\Windows\CurrentVersion\Policies\System\EnableLUA"=4,1
"MACHINE\Software\Microsoft\Windows\CurrentVersion\Policies\System\ConsentPromptBehaviorAdmin"=4,1
"MACHINE\Software\Microsoft\Windows\CurrentVersion\Policies\System\ConsentPromptBehaviorUser"=4,1
"MACHINE\Software\Microsoft\Windows\CurrentVersion\Policies\System\PromptOnSecureDesktop"=4,1
"MACHINE\Software\Microsoft\Windows\CurrentVersion\Policies\System\FilterAdministratorToken"=4,1

"MACHINE\Software\Microsoft\Windows NT\CurrentVersion\Winlogon\ScRemoveOption"=1,"1"
"MACHINE\System\CurrentControlSet\Control\Lsa\TurnOffAnonymousBlock"=4,0
'@

$coreInf | Out-File -FilePath $infPath -Encoding ASCII -Force

secedit /configure /db $databasePath /cfg $infPath /overwrite /areas SECURITYPOLICY,REGKEYS | Out-Null

# 10. AppLocker
Write-Host "[*] Applying AppLocker lockdown (Windows + Office only)" -ForegroundColor Cyan

Set-Service -Name AppIDSvc -StartupType Automatic
Start-Service AppIDSvc

$appLockerXmlPath = "C:\Hardening\AppLocker-WindowsOfficeOnly.xml"

$appLockerXml = @'
<AppLockerPolicy Version="1">

  <RuleCollection Type="Exe" EnforcementMode="Enabled">
    <FilePathRule Id="WIN-SYSTEM" Name="Allow Windows System" UserOrGroupSid="S-1-1-0" Action="Allow">
      <Conditions><FilePathCondition Path="%WINDIR%\*" /></Conditions>
    </FilePathRule>

    <FilePublisherRule Id="WIN-PROGRAMFILES" Name="Allow Microsoft Signed" UserOrGroupSid="S-1-1-0" Action="Allow">
      <Conditions>
        <FilePublisherCondition PublisherName="O=MICROSOFT CORPORATION, L=REDMOND, S=WASHINGTON, C=US"
                                ProductName="*"
                                BinaryName="*" />
      </Conditions>
    </FilePublisherRule>

    <FilePathRule Id="OFFICE" Name="Allow Office" UserOrGroupSid="S-1-1-0" Action="Allow">
      <Conditions><FilePathCondition Path="%PROGRAMFILES%\Microsoft Office\*" /></Conditions>
    </FilePathRule>

    <FilePathRule Id="OFFICE-X86" Name="Allow Office x86" UserOrGroupSid="S-1-1-0" Action="Allow">
      <Conditions><FilePathCondition Path="%PROGRAMFILES(x86)%\Microsoft Office\*" /></Conditions>
    </FilePathRule>

    <FilePathRule Id="OFFICE-SHARED" Name="Allow Shared" UserOrGroupSid="S-1-1-0" Action="Allow">
      <Conditions><FilePathCondition Path="%PROGRAMFILES%\Common Files\Microsoft Shared\*" /></Conditions>
    </FilePathRule>

    <FilePathRule Id="OFFICE-SHARED-X86" Name="Allow Shared x86" UserOrGroupSid="S-1-1-0" Action="Allow">
      <Conditions><FilePathCondition Path="%PROGRAMFILES(x86)%\Common Files\Microsoft Shared\*" /></Conditions>
    </FilePathRule>

    <FilePathRule Id="DENY-ALL" Name="Deny All Executables" UserOrGroupSid="S-1-1-0" Action="Deny">
      <Conditions><FilePathCondition Path="*" /></Conditions>
    </FilePathRule>
  </RuleCollection>

  <RuleCollection Type="Script" EnforcementMode="Enabled">
    <FilePathRule Id="SCRIPT-DENY" Name="Deny All Scripts" UserOrGroupSid="S-1-1-0" Action="Deny">
      <Conditions><FilePathCondition Path="*" /></Conditions>
    </FilePathRule>
  </RuleCollection>

  <RuleCollection Type="Msi" EnforcementMode="Enabled">
    <FilePathRule Id="MSI-DENY" Name="Deny All MSI" UserOrGroupSid="S-1-1-0" Action="Deny">
      <Conditions><FilePathCondition Path="*" /></Conditions>
    </FilePathRule>
  </RuleCollection>

  <RuleCollection Type="Appx" EnforcementMode="Enabled">
    <FilePathRule Id="APPX-DENY" Name="Deny All AppX" UserOrGroupSid="S-1-1-0" Action="Deny">
      <Conditions><FilePathCondition Path="*" /></Conditions>
    </FilePathRule>
  </RuleCollection>

  <RuleCollection Type="Dll" EnforcementMode="Enabled">
    <FilePathRule Id="DLL-WIN" Name="Allow Windows DLLs" UserOrGroupSid="S-1-1-0" Action="Allow">
      <Conditions><FilePathCondition Path="%WINDIR%\*" /></Conditions>
    </FilePathRule>

    <FilePathRule Id="DLL-OFFICE" Name="Allow Office DLLs" UserOrGroupSid="S-1-1-0" Action="Allow">
      <Conditions><FilePathCondition Path="%PROGRAMFILES%\Microsoft Office\*" /></Conditions>
    </FilePathRule>

    <FilePathRule Id="DLL-OFFICE-X86" Name="Allow Office DLLs x86" UserOrGroupSid="S-1-1-0" Action="Allow">
      <Conditions><FilePathCondition Path="%PROGRAMFILES(x86)%\Microsoft Office\*" /></Conditions>
    </FilePathRule>

    <FilePathRule Id="DLL-SHARED" Name="Allow Shared DLLs" UserOrGroupSid="S-1-1-0" Action="Allow">
      <Conditions><FilePathCondition Path="%PROGRAMFILES%\Common Files\Microsoft Shared\*" /></Conditions>
    </FilePathRule>

    <FilePathRule Id="DLL-SHARED-X86" Name="Allow Shared DLLs x86" UserOrGroupSid="S-1-1-0" Action="Allow">
      <Conditions><FilePathCondition Path="%PROGRAMFILES(x86)%\Common Files\Microsoft Shared\*" /></Conditions>
    </FilePathRule>

    <FilePathRule Id="DLL-DENY" Name="Deny All DLLs" UserOrGroupSid="S-1-1-0" Action="Deny">
      <Conditions><FilePathCondition Path="*" /></Conditions>
    </FilePathRule>
  </RuleCollection>

</AppLockerPolicy>
'@

$appLockerXml | Out-File -FilePath $appLockerXmlPath -Encoding UTF8 -Force

Set-AppLockerPolicy -XMLFile $appLockerXmlPath -Merge

Write-Host "[*] AppLocker lockdown applied." -ForegroundColor Green
