#Requires -Version 5.1
# Load definitions only. No bootstrapper entry point, network, BITS service or installation.
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$path = Join-Path (Split-Path -Parent $PSScriptRoot) 'src/Windows/avidemux-build-bootstrapper.ps1'
$errors = $null
$ast = [System.Management.Automation.Language.Parser]::ParseFile($path,[ref]$null,[ref]$errors)
if ($errors.Count) { throw ($errors | Out-String) }
foreach ($fn in $ast.EndBlock.Statements) {
    if ($fn -is [System.Management.Automation.Language.FunctionDefinitionAst]) { . ([scriptblock]::Create($fn.Extent.Text)) }
}
function Assert-Rejected([scriptblock]$Action,[string]$Pattern) {
    try { & $Action } catch { if ($_.Exception.Message -match $Pattern) { return }; throw }
    throw "Expected an error matching $Pattern"
}
$NoInstall = $false
$script:trace = ''
$script:status = 28
function Get-DownloadCurl { 'curl' }
function Invoke-CurlDownload($Curl,$Uri,$Path) {
    $script:trace += 'C'
    [IO.File]::WriteAllText($Path,'partial')
    throw "curl.exe download failed (exit $script:status)."
}
function Start-BitsTransfer { throw 'Unexpected real transfer' }
function Invoke-BitsDownload($Uri,$Path) {
    $script:trace += 'B'
    if (Test-Path -LiteralPath $Path) { $script:trace += '!' }
    throw 'Service unavailable'
}
function Invoke-WebRequest($OutFile) {
    $script:trace += 'W'
    [IO.File]::WriteAllText($OutFile,'done')
}
$targetPath = Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString('N'))
try {
    Receive-DownloadFile 'https://example.invalid/file' $targetPath
    if ($script:trace -ne 'CBW') { throw "Transport order: $script:trace" }
    foreach ($status in @(60,42,23)) {
        [IO.File]::Delete($targetPath)
        $script:trace = ''
        Assert-Rejected { Receive-DownloadFile 'https://example.invalid/file' $targetPath } 'curl.exe download failed'
        if ($script:trace -ne 'C') { throw 'Retried cancellation, TLS or local write error.' }
    }
} finally { [IO.File]::Delete($targetPath) }
$script:trace = ''
function Install-WinGetClient { throw "Unexpected repair" }
function Refresh-FallbackPath {}
function Step {}
function Find-WorkingWinGet {
    if ($script:trace -eq 'R') { return 'registered' }
}
function Register-ExistingAppInstaller { $script:trace += 'R' }
$NoInstall = $true
Assert-Rejected { Ensure-WinGet } 'NoInstall'
if ($script:trace) { throw 'WinGet registration disabled.' }
$NoInstall = $false
if ((Ensure-WinGet) -ne 'registered' -or $script:trace -ne 'R') { throw 'Registration was not retried.' }
function Register-ExistingAppInstaller { $script:trace += '!' }
if ((Ensure-WinGet) -ne 'registered' -or $script:trace -ne 'R') { throw 'Working client ignored.' }
Write-Host 'PASS: transfer order, fatal errors, WinGet reuse and registration'

$script:trace = ''
function Find-WorkingWinGet {
    $script:trace += 'P'
    if ($script:trace -eq 'PRPIP') { return 'repaired' }
}
function Register-ExistingAppInstaller { $script:trace += 'R' }
function Install-WinGetClient { $script:trace += 'I' }
if ((Ensure-WinGet) -ne 'repaired' -or $script:trace -ne 'PRPIP') { throw 'WinGet setup order or verification failed.' }
function Find-WorkingWinGet { return $null }
Assert-Rejected { Ensure-WinGet } 'still unavailable'
Write-Host 'PASS: missing WinGet repair and mandatory verification'

$script:trace = ''
$script:installed = $false
$script:approved = $false
$script:Cancelled = $false
function Get-VmwareTools { if ($script:installed) { return 'existing' } }
function Confirm-Action { $script:trace += 'Q'; return $script:approved }
function Ensure-WinGet { $script:trace += 'W'; return 'fixture' }
function Invoke-Native { $script:trace += 'V'; $script:installed = $true }
$plan = [pscustomobject]@{NoInstall=$true;ExportRun='';AssumeYes=$true}
Assert-Rejected { Ensure-Vmware $plan } 'required'
if ($script:trace) { throw 'NoInstall should not prompt or install.' }
$plan.NoInstall = $false
if ((Invoke-VmwareBuild $plan 4 16) -ne 0 -or -not $script:Cancelled -or $script:trace -ne 'Q') { throw 'Declined setup performed work.' }
$script:Cancelled = $false
$script:approved = $true
if ((Ensure-Vmware $plan) -ne 'existing' -or $script:trace -ne 'QQWV') { throw 'Approval must precede WinGet.' }
if ((Ensure-Vmware $plan) -ne 'existing' -or $script:trace -ne 'QQWV') { throw 'Existing VMware should not prompt.' }
Write-Host 'PASS: VMware approval, decline, reuse and NoInstall'
