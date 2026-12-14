# RDP server-side fix: allow legacy clients (bypass CredSSP/NLA)
# Must run as Administrator.
$ErrorActionPreference = 'Stop'

$id = [Security.Principal.WindowsIdentity]::GetCurrent()
$pr = New-Object Security.Principal.WindowsPrincipal($id)
if (-not $pr.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host 'ERROR: run this script as Administrator.' -ForegroundColor Red
    exit 1
}

$dir = if ($PSScriptRoot) { $PSScriptRoot } else { Split-Path -Parent $MyInvocation.MyCommand.Path }
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'

$key = 'HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server\WinStations\RDP-Tcp'
$cp = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System\CredSSP\Parameters'

# 1) backup current RDP-Tcp configuration
$bak = Join-Path $dir ("RDP-Tcp-backup-" + $stamp + ".reg")
reg export "HKLM\SYSTEM\CurrentControlSet\Control\Terminal Server\WinStations\RDP-Tcp" $bak /y | Out-Null
Write-Host ("backup: " + $bak)

$before = Get-ItemProperty $key | Select-Object UserAuthentication, SecurityLayer, MinEncryptionLevel
Write-Host ("BEFORE: NLA=" + $before.UserAuthentication + " SecurityLayer=" + $before.SecurityLayer + " MinEncryptionLevel=" + $before.MinEncryptionLevel)

# 2) stop requiring Network Level Authentication (no more CredSSP handshake)
Set-ItemProperty -Path $key -Name UserAuthentication -Value 0 -Type DWord
# 3) keep TLS encryption for the session (SecurityLayer=2)
Set-ItemProperty -Path $key -Name SecurityLayer -Value 2 -Type DWord

# 4) confirm server-side CredSSP allows legacy clients (Vulnerable = 2)
if (-not (Test-Path $cp)) { New-Item -Path $cp -Force | Out-Null }
Set-ItemProperty -Path $cp -Name AllowEncryptionOracle -Value 2 -Type DWord

# 5) restart the remote desktop service
Restart-Service TermService -Force
Start-Sleep -Seconds 3

$after = Get-ItemProperty $key | Select-Object UserAuthentication, SecurityLayer, MinEncryptionLevel
Write-Host ("AFTER:  NLA=" + $after.UserAuthentication + " SecurityLayer=" + $after.SecurityLayer + " MinEncryptionLevel=" + $after.MinEncryptionLevel)
Write-Host ("AllowEncryptionOracle=" + (Get-ItemProperty $cp).AllowEncryptionOracle)
Write-Host ("TermService=" + (Get-Service TermService).Status)
Write-Host 'DONE. Ask the other PC to reconnect. Restore with server-restore-nla.ps1' -ForegroundColor Green
