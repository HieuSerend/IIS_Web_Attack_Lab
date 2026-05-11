# 02 — Cài DC01 (Domain Controller `lab.local`)

Mục tiêu: dựng VM DC01 chạy Windows Server 2022, cài AD DS + DNS cho `lab.local`, tạo các user (`helpdesk`, `webadmin`, `ladmin`).

## 1. Tạo VM trong VirtualBox

1. Bấm **New**:
   - Name: `DC01`
   - Type: **Microsoft Windows**, Version: **Windows 2022 (64-bit)**
   - Memory: **4096 MB** (tối thiểu 2048 MB)
   - CPU: **2 vCPU**
   - VDI mới, dung lượng động, **40 GB**
2. Sau khi tạo, vào **Settings**:
   - **Network** → Adapter 1: Host-Only (đã làm ở phase 01) — Adapter 2: NAT (chỉ trong pha cài đặt).
   - **Storage** → Empty IDE → Choose disk file → chọn ISO Windows Server 2022.
   - **System → Processor** → bật **Enable PAE/NX**.
3. **Start** VM → cài Windows Server 2022 Standard **(Desktop Experience)**.
4. Đặt mật khẩu `Administrator` = `LabRoot@2026!`.
5. Cài VirtualBox Guest Additions sau khi vào Windows (menu Devices → Insert Guest Additions CD).

## 2. Cấu hình mạng và đổi tên máy

Mở **PowerShell as Administrator** trên DC01:

```powershell
# Xác định tên adapter
Get-NetAdapter

# Set static IP (giả sử adapter tên 'Ethernet')
New-NetIPAddress -InterfaceAlias 'Ethernet' -IPAddress 10.10.10.10 `
                 -PrefixLength 24 -DefaultGateway 10.10.10.1

# DC tự trỏ DNS về chính nó
Set-DnsClientServerAddress -InterfaceAlias 'Ethernet' -ServerAddresses 127.0.0.1

# Đổi tên máy và reboot
Rename-Computer -NewName DC01 -Restart  
```

> Nếu adapter không tên `Ethernet` (ví dụ `Ethernet 2`), thay đúng tên trong các lệnh trên.

## 3. Cài AD DS và promote thành Domain Controller

Sau khi DC01 reboot, đăng nhập lại và mở PowerShell as Administrator:

```powershell
# Cài role AD DS
Install-WindowsFeature AD-Domain-Services -IncludeManagementTools

# Promote thành rừng mới lab.local
Install-ADDSForest `
  -DomainName lab.local `
  -DomainNetbiosName LAB `
  -ForestMode WinThreshold `
  -DomainMode WinThreshold `
  -InstallDns `
  -SafeModeAdministratorPassword (ConvertTo-SecureString 'Dsrm@2026!' -AsPlainText -Force) `
  -Force
```

VM tự động reboot. Sau khi vào lại, đăng nhập với `LAB\Administrator` (mật khẩu cũ `LabRoot@2026!`).

## 4. Tạo user và nhóm domain

```powershell
Import-Module ActiveDirectory

# Helper
function New-LabUser { param($name, $pwd, $isDA=$false)
  $sec = ConvertTo-SecureString $pwd -AsPlainText -Force
  New-ADUser -Name $name -SamAccountName $name `
             -UserPrincipalName "$name@lab.local" `
             -AccountPassword $sec -Enabled $true `
             -PasswordNeverExpires $true `
             -ChangePasswordAtLogon $false
  if ($isDA) { Add-ADGroupMember 'Domain Admins' $name }
}

New-LabUser helpdesk 'Hdsk#2026!'
New-LabUser webadmin 'WebAdm!n2026'
New-LabUser ladmin   'RootOps#2026' -isDA:$true
```

## 5. Mở firewall cho lateral movement

```powershell
Enable-PSRemoting -Force
Get-Service WinRM | Format-List Name, Status, StartType
```

→ Chuyển sang [03 — Cài WEB01](03-setup-web01.md)
