# Restore Windows default: require NLA again. Run as Administrator.
$ErrorActionPreference = 'Stop'

$id = [Security.Principal.WindowsIdentity]::GetCurrent()
$pr = New-Object Security.Principal.WindowsPrincipal($id)
if (-not $pr.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host 'ERROR: run this script as Administrator.' -ForegroundColor Red
    exit 1
}

$key = 'HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server\WinStations\RDP-Tcp'
Set-ItemProperty -Path $key -Name UserAuthentication -Value 1 -Type DWord
Set-ItemProperty -Path $key -Name MinEncryptionLevel -Value 2 -Type DWord
Restart-Service TermService -Force
Start-Sleep -Seconds 3
$k = Get-ItemProperty $key | Select-Object UserAuthentication, SecurityLayer, MinEncryptionLevel
Write-Host ("RESTORED: NLA=" + $k.UserAuthentication + " SecurityLayer=" + $k.SecurityLayer + " MinEncryptionLevel=" + $k.MinEncryptionLevel)
