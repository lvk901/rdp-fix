$ErrorActionPreference = 'SilentlyContinue'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

Write-Output '===== netstat: 3389 peers ====='
netstat -ano | Select-String ':3389' | ForEach-Object { $_.Line }

Write-Output ''
Write-Output '===== Get-NetTCPConnection LocalPort 3389 (any state) ====='
Get-NetTCPConnection -LocalPort 3389 | Select-Object State, LocalAddress, RemoteAddress, RemotePort, CreationTime | Sort-Object CreationTime -Descending | Format-Table -AutoSize

Write-Output '===== Schannel / Sspi events since 16:00 ====='
Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Schannel'; StartTime = (Get-Date).Date.AddHours(16) } |
    Select-Object -First 10 TimeCreated, Id, @{n = 'Msg'; e = { ($_.Message -split "`r?`n")[0] } } | Format-Table -AutoSize

Write-Output '===== Security 4625 any (7d) ====='
Get-WinEvent -FilterHashtable @{ LogName = 'Security'; Id = 4625; StartTime = (Get-Date).AddDays(-7) } |
    Select-Object -First 5 TimeCreated, @{n = 'Msg'; e = { ($_.Message -split "`r?`n")[0..8] -join ' | ' } } | Format-List

Write-Output '===== Kerberos / NTLM restriction policy ====='
foreach ($k in 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa') {
    Get-ItemProperty $k | Select-Object LmCompatibilityLevel, RestrictAnonymous, NoLMHash, DisableDomainCreds | Format-List
}
Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa\MSV1_0' | Select-Object * -Exclude PS* | Format-List

Write-Output '===== AllowEncryptionOracle recheck ====='
Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System\CredSSP\Parameters' | Select-Object AllowEncryptionOracle | Format-List
