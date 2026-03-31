# Windows 11 nuke script

## **Overview**
This script performs a full‑system hardening of **Windows 11 Pro** for a **standalone, air‑gapped, Office‑only workstation**.  
It is designed for environments where:

- No internet access is permitted  
- Only Microsoft Office applications are allowed to run  
- The system must be locked down to the maximum practical degree  
- Attack surface must be minimized  
- Device access must be strictly controlled  

The script configures Windows Defender, disables networking, restricts removable media, applies strict UAC and registry policies, disables non‑essential services, and deploys an AppLocker policy that allows only Windows and Office binaries.

This script must be run **as Administrator**.

---

## **Key Features**

### **1. Microsoft Defender Hardening**
- Enables real‑time monitoring  
- Enables MAPS reporting (local mode)  
- Enables PUA protection  
- Enables Controlled Folder Access  
- Forces SmartScreen to “Block” mode  
- Disables local admin merge to prevent policy bypass  

This ensures the system retains strong local malware protection even while air‑gapped.

---

### **2. Firewall Enforcement**
- Enables firewall for all profiles  
- Blocks all inbound traffic  
- Allows outbound traffic (though networking is later disabled)  

---

### **3. Network Hardening**
- Disables multicast DNS  
- Disables SMBv1  
- Forces encrypted SMB  
- Disables NetBIOS over TCP/IP  
- Disables all network adapters  

This effectively removes all network communication capability.

---

### **4. PowerShell & Script Host Hardening**
- Enables Script Block Logging  
- Enables Module Logging  
- Logs all modules (`*`)  
- Disables Windows Script Host (WSH)  

This provides strong auditing while preventing legacy script execution.

---

### **5. Telemetry, Cloud, and Consumer Feature Removal**
Disables:

- Windows Spotlight  
- Consumer features  
- OneDrive  
- Windows Store  
- Connected user experiences  

This reduces telemetry and removes cloud‑dependent components.

---

### **6. Removable Storage Restrictions**
- Blocks all removable disks  
- Allows only optical drives  
- Enforces Deny_Read, Deny_Write, Deny_Execute on USB storage  

This prevents data exfiltration and malware introduction via USB.

---

### **7. Device Installation Restrictions**
- Blocks installation of all devices except a single whitelisted optical USB device  
- Uses the device’s Instance ID  
- Blocks CD/DVD class GUID except for the allowed device  

This ensures only one known‑good device can ever be attached.

---

### **8. Service Hardening**
Disables a large set of non‑essential services, including:

- Networking services  
- Xbox services  
- Telemetry services  
- Bluetooth  
- Printing  
- AppX deployment  
- Search indexing  
- Cloud sync  
- RDP and remote management  

This dramatically reduces attack surface and system complexity.

---

### **9. Security Policy Lockdown (secedit)**
Applies a custom INF file that configures:

- Password policy  
- Account lockout policy  
- Kerberos policy  
- UAC hardening  
- LSA hardening  
- Winlogon restrictions  

This step also locks registry ACLs, making the system resistant to tampering.

---

### **10. AppLocker Enforcement**
Deploys an AppLocker policy that:

- **Allows only Windows system binaries**
- **Allows only Microsoft‑signed binaries**
- **Allows only Microsoft Office executables and DLLs**
- **Denies all other EXE, DLL, MSI, Script, and AppX files**

This ensures the machine can only run:

- Windows  
- Office  
- Nothing else  

**Note:** Windows 11 Pro requires RSAT AppLocker tools to be installed for XML‑based policy import.

---

## **Execution Requirements**

### **Run as Administrator**
The script must be executed from an elevated PowerShell session:

```
powershell.exe -ExecutionPolicy Bypass -File .\harden.ps1
```

### **Run Before Final Lockdown**
AppLocker policy must be applied **before** secedit locks registry and service ACLs.

### **Windows 11 Pro Note**
To use `Set-AppLockerPolicy -XMLFile`, install:

```
Add-WindowsCapability -Online -Name Rsat.AppLocker.Tools~~~~0.0.1.0
```

---

## **Expected Behavior**

### **After running the script:**
- Networking is disabled  
- USB storage is blocked  
- Only one optical USB device is allowed  
- Most Windows services are disabled  
- UAC is fully hardened  
- Registry ACLs are locked  
- AppLocker enforces Windows‑only + Office‑only execution  
- The system becomes extremely minimal and deterministic  

### **Second Run Behavior**
Some operations will fail (by design) because:

- Registry ACLs are locked  
- Service ACLs are locked  
- AppIDSvc cannot be modified  

These failures indicate the system is hardened.

---

## **Verification**

### **Check AppLocker**
```
Get-AppLockerPolicy -Effective | Select-Object -ExpandProperty RuleCollections
```

### **Check Device Restrictions**
```
Get-ItemProperty "HKLM:\SOFTWARE\Policies\Microsoft\Windows\DeviceInstall\Restrictions"
```

### **Check Disabled Services**
```
Get-Service | Where-Object {$_.StartType -eq 'Disabled'}
```

---

## **Warnings**

- This script is **not reversible** without a rollback plan.  
- This configuration is **not suitable for general-purpose systems**.  
- AppLocker enforcement requires RSAT tools on Windows 11 Pro.  
- After secedit, registry and service ACLs cannot be modified without manual intervention.  

---
