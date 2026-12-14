# Elevated wrapper: logs everything into apply-log.txt, then runs server-nla-off.ps1
$ErrorActionPreference = 'Continue'
$here = if ($PSScriptRoot) { $PSScriptRoot } else { Split-Path -Parent $MyInvocation.MyCommand.Path }
$log = Join-Path $here 'apply-log.txt'

$id = [Security.Principal.WindowsIdentity]::GetCurrent()
$pr = New-Object Security.Principal.WindowsPrincipal($id)
if (-not $pr.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    'NOT_ELEVATED' | Out-File -FilePath $log -Encoding UTF8
    exit 1
}

try {
    & (Join-Path $here 'server-nla-off.ps1') *>&1 | Out-File -FilePath $log -Encoding UTF8
} catch {
    ('EXCEPTION: ' + $_.Exception.Message) | Out-File -FilePath $log -Encoding UTF8 -Append
}
exit 0
