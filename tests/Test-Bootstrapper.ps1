#requires -Version 5.1
# Offline AST and function fixtures. Never executes the bootstrapper's main body.
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$root=Split-Path -Parent $PSScriptRoot
if (-not $env:SystemRoot) { $env:SystemRoot=[IO.Path]::GetTempPath() }
if (-not $env:TEMP) { $env:TEMP=[IO.Path]::GetTempPath() }
$script:CurrentBuildStep='Fixture'
if (-not $env:LOCALAPPDATA) { $env:LOCALAPPDATA=[IO.Path]::GetTempPath() }
$path=Join-Path $root 'src/Windows/avidemux-build-bootstrapper.ps1'
$tokens=$null; $errors=$null
$ast=[System.Management.Automation.Language.Parser]::ParseFile($path,[ref]$tokens,[ref]$errors)
if ($errors.Count) { $errors | ForEach-Object { Write-Host $_ }; throw 'PowerShell parse errors.' }
foreach ($fn in $ast.EndBlock.Statements) {
    if ($fn -is [System.Management.Automation.Language.FunctionDefinitionAst]) { . ([scriptblock]::Create($fn.Extent.Text)) }
}
$script:Utf8=New-Object Text.UTF8Encoding($false)
$script:GuestRoot='/home/builder/avidemux-workspace'
$count=0
function Check([bool]$Condition,[string]$Name) { if (-not $Condition) { throw "FAIL: $Name" }; $script:count++; Write-Host "PASS: $Name" }
function Reject([scriptblock]$Action,[string]$Name) {
    $failed=$false; try { & $Action | Out-Null } catch { $failed=$true }; Check $failed $Name
}
Check ((Quote-NativeArgument 'simple') -ceq 'simple') 'Simple native argument'
Check ((Quote-NativeArgument '') -ceq '""') 'Empty native argument'
Check ((Quote-NativeArgument 'C:\With Space\') -ceq '"C:\With Space\\"') 'Trailing backslash in quoted Windows path'
Check ((Quote-NativeArgument 'a"b') -ceq '"a\"b"') 'Literal double quote'
Check ((Join-NativeArguments @('--import','Avidemux-Build-Debian','D:\Space Here\wsl','D:\rootfs.tar','--version','2')) -ceq '--import Avidemux-Build-Debian "D:\Space Here\wsl" D:\rootfs.tar --version 2') 'Import argument boundaries'
# Exercise the real .NET native process wrapper, not a mocked result. Both
# CopyToAsync completions must be absent from the PowerShell success stream.
$childExe=Join-Path $PSHOME 'powershell.exe'
if ($PSVersionTable.PSEdition -eq 'Core') { $childExe = (Get-Process -Id $PID).Path }
function New-NativeFixtureArgs([string]$Source) {
    @('-NoProfile','-NonInteractive','-EncodedCommand',[Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($Source)))
}
$childArgs=New-NativeFixtureArgs '[Console]::Out.Write("stdout-fixture"); [Console]::Error.Write("stderr-fixture"); exit 0'
$nativeResults=@(Invoke-Native -File $childExe -Arguments $childArgs -Capture)
Check ($nativeResults.Count -eq 1 -and $nativeResults[0] -is [pscustomobject] -and $nativeResults[0].Code -eq 0 -and $nativeResults[0].Text -ceq 'stdout-fixture' -and $nativeResults[0].Error -ceq 'stderr-fixture') 'Real native capture emits exactly one result including both streams'
$childArgs=New-NativeFixtureArgs '[Console]::Out.Write("failed-output"); [Console]::Error.Write("failed-error"); exit 7'
$nativeResults=@(Invoke-Native -File $childExe -Arguments $childArgs -Capture -AllowFailure)
Check ($nativeResults.Count -eq 1 -and $nativeResults[0].Code -eq 7 -and $nativeResults[0].Text -ceq 'failed-output' -and $nativeResults[0].Error -ceq 'failed-error') 'Real native capture preserves nonzero exit and both streams'
Reject { Invoke-Native -File $childExe -Arguments $childArgs -Capture } 'Real native failure throws without AllowFailure'
$childArgs=New-NativeFixtureArgs '[Console]::Out.Write([Console]::In.ReadToEnd()); exit 0'
$nativeResults=@(Invoke-Native -File $childExe -Arguments $childArgs -InputText 'stdin-fixture' -Capture)
Check ($nativeResults.Count -eq 1 -and $nativeResults[0].Code -eq 0 -and $nativeResults[0].Text -ceq 'stdin-fixture' -and $nativeResults[0].Error -ceq '') 'Real native stdin and empty stderr preserve the result contract'
$childArgs=New-NativeFixtureArgs 'exit 0'
Check (@(Invoke-Native -File $childExe -Arguments $childArgs).Count -eq 0) 'Uncaptured native success emits no pipeline objects'
$nativeResults=@(Invoke-Native -File $childExe -Arguments $childArgs -AllowFailure)
Check ($nativeResults.Count -eq 1 -and $nativeResults[0].Code -eq 0) 'Uncaptured AllowFailure emits exactly one result'
# Simulate contaminated native output at the VMware boundary without VMware.
& {
    $script:VmTools=[pscustomobject]@{Run='fixture.exe'}
    function Invoke-Native { param($File,$Arguments,[switch]$Capture,[switch]$AllowFailure,$TimeoutSeconds); 'unexpected-output'; [pscustomobject]@{Code=0;Text='Total running VMs: 0';Error=''} }
    Reject { Invoke-Vmrun -Arguments @('list') } 'VMware wrapper rejects contaminated native pipeline output'
}
# Reproduce the original VMX omission and exercise the real repair on a local
# fixture (no VMware, no real guest disk or host configuration changes).
& {
    $config=New-VmwareConfig 16 28672
    Check ($config -match '(?im)^pciBridge0\.present = "TRUE"\r?$') 'New VMX includes conventional PCI bridge'
    foreach ($n in 4..7) {
        Check ($config -match "(?im)^pciBridge$n\.present = `"TRUE`"\r?$" -and $config -match "(?im)^pciBridge$n\.virtualDev = `"pcieRootPort`"\r?$" -and $config -match "(?im)^pciBridge$n\.functions = `"8`"\r?$") "New VMX includes PCIe root port $n with eight functions"
    }
    $legacy=[regex]::Replace($config,'(?im)^pciBridge[0-7]\.[^\r\n]*(?:\r?\n|$)','').TrimEnd([char[]]"`r`n")+"`r`nethernet0.pciSlotNumber = `"22`"`r`n"
    $proposal=Get-VmwarePciTopologyProposal $legacy
    Check ($proposal.Changed -and $proposal.Text -notmatch '(?im)^ethernet0\.pciSlotNumber\s*=' -and $proposal.Text -match 'ethernet0.virtualDev = "e1000e"' -and $proposal.Text -match 'scsi0:0.fileName = "debian.vmdk"' -and $proposal.Text -match 'scsi0:1.fileName = "seed.vmdk"' -and $proposal.Text -match 'numvcpus = "16"' -and $proposal.Text -match 'memsize = "28672"') 'Legacy repair preserves NIC, both disks and resources while releasing stale NIC slot'
    $again=Get-VmwarePciTopologyProposal $proposal.Text
    Check (-not $again.Changed -and $again.Text -ceq $proposal.Text) 'PCIe topology migration is idempotent'
    $assigned=$proposal.Text+"`nethernet0.pciSlotNumber = `"1184`"`n"
    Check ((Get-VmwarePciTopologyProposal $assigned).Text -ceq $assigned) 'Complete topology preserves Workstation-assigned NIC slot'
    $badSlot=$proposal.Text+"`nethernet0.pciSlotNumber = `"22`"`n"
    $slotRepair=Get-VmwarePciTopologyProposal $badSlot
    Check ($slotRepair.Changed -and $slotRepair.Text -notmatch '(?im)^ethernet0\.pciSlotNumber\s*=') 'Complete bridges with legacy NIC slot still require repair'
    Reject { Get-VmwarePciTopologyProposal ($config+"`npciBridge4.present = `"FALSE`"`n") } 'Reject duplicate bridge settings instead of overwriting'
    $partial=[regex]::Replace($proposal.Text,'(?im)^pciBridge4\.functions = "8"','pciBridge4.functions = "1"')
    Check ((Get-VmwarePciTopologyProposal $partial).Text -match 'pciBridge4.functions = "8"') 'Repair incomplete root port functions'
    $fixture=Join-Path ([IO.Path]::GetTempPath()) ('avidemux-vmx-fixture-'+[Guid]::NewGuid().ToString('N'))
    [void][IO.Directory]::CreateDirectory($fixture)
    try {
        $vmx=Join-Path $fixture 'avidemux.vmx'
        [IO.File]::WriteAllText($vmx,$legacy,$script:Utf8)
        $owner=[pscustomobject]@{Phase='BootPending'}
        $script:fixtureRunning=$false
        function Get-VmRunning { param($Vmx); return $script:fixtureRunning }
        Reject { Repair-PendingVmwarePciTopology $vmx $owner $false } 'No provisioning mode prohibits PCIe mutation'
        $script:fixtureRunning=$true
        Reject { Repair-PendingVmwarePciTopology $vmx $owner $true } 'Running VM prohibits PCIe mutation'
        Check ([IO.File]::ReadAllText($vmx) -ceq $legacy) 'Refused repairs leave original VMX untouched'
        $script:fixtureRunning=$false
        [void][IO.Directory]::CreateDirectory($vmx+'.lck')
        Reject { Repair-PendingVmwarePciTopology $vmx $owner $true } 'Locked VMX prohibits repair'
        [IO.Directory]::Delete($vmx+'.lck')
        $owner.Phase='Ready'
        Repair-PendingVmwarePciTopology $vmx $owner $true
        Check ([IO.File]::ReadAllText($vmx) -ceq $legacy) 'Ready VM is not automatically migrated'
        $owner.Phase='BootPending'
        Repair-PendingVmwarePciTopology $vmx $owner $true
        $backups=@(Get-ChildItem -LiteralPath $fixture -Filter '*.bak')
        Check ($backups.Count -eq 1 -and [IO.File]::ReadAllText($backups[0].FullName) -ceq $legacy -and [IO.File]::ReadAllText($vmx) -ceq $proposal.Text) 'Pending stopped VMX is replaced atomically with original backup'
        Repair-PendingVmwarePciTopology $vmx $owner $true
        Check (@(Get-ChildItem -LiteralPath $fixture -Filter '*.bak').Count -eq 1) 'Rerun creates no extra backup for repaired VMX'
    } finally { Remove-Item -LiteralPath $fixture -Recurse -Force }
}

# VMware startup fallback: stub only the hypervisor boundary, not the recovery logic.
& {
    $script:startupCalls=@(); $script:startupReports=@(); $script:startupChecks=0
    $script:headlessCode=-1; $script:visibleCode=0; $script:alreadyRunning=$false; $script:stateUnknown=$false
    function Invoke-Vmrun {
        param($Arguments,[switch]$AllowFailure)
        if (-not $AllowFailure -or $Arguments[0] -ne 'start' -or $Arguments[1] -ne 'C:\owned\avidemux.vmx') { throw 'Unexpected startup operation' }
        $script:startupCalls+= $Arguments[2]
        $code=if ($Arguments[2] -eq 'nogui') {$script:headlessCode} else {$script:visibleCode}
        [pscustomobject]@{Code=$code;Text='fixture startup result';Error=''}
    }
    function Save-VmwareStartupDiagnostics { param($Vmx,$Mode,$Result); $script:startupReports+=$Mode; return "fixture-$Mode.log" }
    function Get-VmRunning { param($Vmx); $script:startupChecks++; if ($script:stateUnknown) { throw 'State query failed' }; return $script:alreadyRunning }
    Start-DedicatedVmwareGuest 'C:\owned\avidemux.vmx'
    Check (($script:startupCalls -join ',') -ceq 'nogui,gui' -and ($script:startupReports -join ',') -ceq 'nogui' -and $script:startupChecks -eq 1) 'Headless failure records diagnostics and tries one visible start'
    $script:startupCalls=@(); $script:startupReports=@(); $script:startupChecks=0; $script:alreadyRunning=$true
    Start-DedicatedVmwareGuest 'C:\owned\avidemux.vmx'
    Check (($script:startupCalls -join ',') -ceq 'nogui' -and $script:startupChecks -eq 1) 'Failed start followed by running state never starts twice'
    $script:startupCalls=@(); $script:startupReports=@(); $script:startupChecks=0; $script:alreadyRunning=$false; $script:visibleCode=-1
    Reject { Start-DedicatedVmwareGuest 'C:\owned\avidemux.vmx' } 'Two failed starts stop without recreating the guest'
    Check (($script:startupCalls -join ',') -ceq 'nogui,gui' -and ($script:startupReports -join ',') -ceq 'nogui,gui' -and $script:startupChecks -eq 2) 'Failed visible start retains both diagnostics'
    $script:startupCalls=@(); $script:startupReports=@(); $script:startupChecks=0; $script:stateUnknown=$true
    Reject { Start-DedicatedVmwareGuest 'C:\owned\avidemux.vmx' } 'Unknown post-failure guest state prevents retry'
    Check (($script:startupCalls -join ',') -ceq 'nogui') 'No second start when state cannot be queried'
    $script:startupCalls=@(); $script:startupReports=@(); $script:startupChecks=0; $script:stateUnknown=$false; $script:headlessCode=0
    Start-DedicatedVmwareGuest 'C:\owned\avidemux.vmx'
    Check (($script:startupCalls -join ',') -ceq 'nogui' -and $script:startupReports.Count -eq 0 -and $script:startupChecks -eq 0) 'Successful headless start preserves normal workflow'
}
$proposal=Get-WslConfigProposal -Text "[wsl2]`r`nprocessors=2`r`nmemory=16GB`r`n[experimental]`r`nautoMemoryReclaim=gradual`r`n" -CpuCount 24 -Memory $null -Swap $null
Check ($proposal.Changes.Count -eq 1 -and $proposal.Text -match '(?m)^# .*processors=2\r?$' -and $proposal.Text.Contains('memory=16GB') -and $proposal.Text.Contains('autoMemoryReclaim=gradual')) 'Remove only restrictive CPU cap'
$proposal=Get-WslConfigProposal -Text "[wsl2]`nprocessors=24`n" -CpuCount 24 -Memory $null -Swap $null
Check ($proposal.Changes.Count -eq 0) 'No change when all cores already available'
$proposal=Get-WslConfigProposal -Text "[experimental]`nautoMemoryReclaim=gradual`n" -CpuCount 24 -Memory 24 -Swap 16
Check ($proposal.Changes.Count -eq 2 -and $proposal.Text.Contains('[wsl2]') -and $proposal.Text.Contains('memory=24GB') -and $proposal.Text.Contains('swap=16GB')) 'Add explicitly requested memory and swap'
Reject { Get-WslConfigProposal -Text "[wsl2]`nprocessors=2`nprocessors=4" -CpuCount 24 -Memory $null -Swap $null } 'Reject duplicate CPU limits'
Reject { Get-WslConfigProposal -Text "[wsl2]`nprocessors=invalid" -CpuCount 24 -Memory $null -Swap $null } 'Reject malformed CPU limit'
$hash='a'*64
$files=Get-ChecksumEntries "$hash  avidemux_r261212-010203_win64Qt5.zip`n$hash  avidemux_r261212-010204_win64Qt6.zip`n" Both
Check ($files.Count -eq 2) 'Accept both exact result families'
Reject { Get-ChecksumEntries "$hash  ../evil.zip" Qt5 } 'Reject unsafe result paths'
Reject { Get-ChecksumEntries "$hash  avidemux_r261212-010203_win64Qt5.zip" Both } 'Reject missing Qt6'
Reject { Get-ChecksumEntries "$hash  avidemux_r261212-010203_win64Qt5.zip`n$hash  avidemux_r261212-010204_win64Qt5.zip" Both } 'Reject duplicated Qt family'
Reject { Assert-LinuxPath '/mnt/c/../bad' } 'Reject noncanonical Linux path'
# Mock CPU query and WSL restart, not actual WSL or global configuration changes.
$script:mockCpus=24; $script:shutdowns=0
function Get-GuestCpuCount { $script:mockCpus }
function Confirm-WslShutdown { param($Plan,$Reason); throw 'Unexpected restart' }
function Invoke-Guest { param($User,$Arguments,[switch]$Capture,[switch]$AllowFailure); [pscustomobject]@{Code=0;Text='fixture'} }
$plan=[pscustomobject]@{Jobs=$null}
Check ((Get-EffectiveJobCount $plan 24 $false) -eq 24) 'Default uses all 24 logical CPUs'
$plan.Jobs=6; Check ((Get-EffectiveJobCount $plan 24 $false) -eq 6) 'Explicit job override'
$script:mockCpus=8; Reject { Get-EffectiveJobCount $plan 24 $true } 'Reject a silently restricted WSL CPU count'
$script:mockCpus=24; $plan.Jobs=25; Reject { Get-EffectiveJobCount $plan 24 $true } 'Reject oversubscribed explicit jobs'
# The elevated payload is a here-string; parsing the outer script alone does not parse it.
$installer=$ast.EndBlock.Statements | Where-Object { $_ -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $_.Name -eq 'Install-WslPlatform' }
$payloadAst=$installer.Find({param($node) $node -is [System.Management.Automation.Language.StringConstantExpressionAst] -and $node.StringConstantType -eq 'SingleQuotedHereString'},$true)
Check ($null -ne $payloadAst) 'Elevated setup payload exists'
$childTokens=$null; $childErrors=$null
[void][System.Management.Automation.Language.Parser]::ParseInput($payloadAst.Value,[ref]$childTokens,[ref]$childErrors)
Check ($childErrors.Count -eq 0) 'Elevated setup payload parses independently'
Check ($payloadAst.Value.Contains('/L*v') -and $payloadAst.Value.Contains('wsl-msi.log')) 'MSI verbose log retained'
Check ($payloadAst.Value.Contains('setup.log') -and $installer.Extent.Text.Contains('Get-Content -LiteralPath $log')) 'Elevated diagnostics replayed in caller'
Check ($payloadAst.Value.Contains('Get-AuthenticodeSignature') -and $payloadAst.Value.Contains('Microsoft Corporation')) 'Microsoft MSI signature verification retained'
Check (-not $payloadAst.Value.Contains('--install --no-distribution')) 'No legacy WSL installation switches'
# Verify the actual embedded byte payloads against source files; no payload execution.
$text=[IO.File]::ReadAllText($path)
foreach ($entry in @(@('Engine','src/Linux/avidemux-build-bootstrapper.sh'),@('Guest','tools/wsl-guest.sh'))) {
    $kind=$entry[0]; $filename=$entry[1]
    $b64=[regex]::Match($text,('(?m)^\$script:'+$kind+"B64 = '([^']+)'\r?$")).Groups[1].Value
    $digest=[regex]::Match($text,('(?m)^\$script:'+$kind+"Digest = '([a-f0-9]{64})'\r?$")).Groups[1].Value
    $bytes=[Convert]::FromBase64String($b64)
    Check ((Get-BytesSha256 $bytes) -ceq $digest -and (Get-Sha256 (Join-Path $root $filename)) -ceq $digest) "$kind embedded payload matches source"
}
# Run the real parameter block and script-scope initializers in a temporary script.
# Function-only fixtures cannot catch a top-level assignment overwriting a public parameter.
# Replace only the executable entry point; no host servicing, VM or network is invoked.
$entryMarker='(?m)^\$script:EffectiveNoPause=\[bool\]\$NoPause;'
$entry=[regex]::Match($text,$entryMarker)
Check $entry.Success 'Find actual script entry point for parameter-binding fixture'
$bindingFixture=Join-Path ([IO.Path]::GetTempPath()) ('avidemux-binding-'+[Guid]::NewGuid().ToString('N')+'.ps1')
$bindingBody=@'
$script:PlatformProbes=0
function Get-WslPlatformAvailability { $script:PlatformProbes++; 'Unavailable' }
$plan=New-Plan
$requested=$plan.Backend
$resolved=Resolve-BuildBackend $plan
[pscustomobject]@{Requested=$requested;Resolved=$resolved;Target=$plan.Target;Probes=$script:PlatformProbes}
'@
try {
    [IO.File]::WriteAllText($bindingFixture,($text.Substring(0,$entry.Index)+"`n"+$bindingBody+"`n"),(New-Object Text.UTF8Encoding($true)))
    $bindingArgs=@{Target='Qt6';BaseDir=(Join-Path $root 'fixture-base');DistDir=(Join-Path $root 'fixture-output');NoPause=$true;AssumeYes=$true}
    $result=& $bindingFixture @bindingArgs
    Check ($result.Requested -eq 'Auto' -and $result.Resolved -eq 'VMware' -and $result.Target -eq 'Qt6' -and $result.Probes -eq 1) 'Omitted -Backend survives actual script initialization and selects VMware on NTLite'
    $result=& $bindingFixture @bindingArgs -Backend Auto
    Check ($result.Requested -eq 'Auto' -and $result.Resolved -eq 'VMware' -and $result.Probes -eq 1) 'Explicit Auto survives actual script initialization'
    $result=& $bindingFixture @bindingArgs -Backend VMware
    Check ($result.Requested -eq 'VMware' -and $result.Resolved -eq 'VMware' -and $result.Probes -eq 0) 'Explicit VMware survives actual script initialization without probing WSL'
    Reject { & $bindingFixture @bindingArgs -Backend WSL } 'Explicit WSL still rejects removed feature after actual script initialization'
} finally { Remove-Item -LiteralPath $bindingFixture -Force -ErrorAction SilentlyContinue }

# Backend selection and VMware seed are tested without any hypervisor or network.
$fixtureBase=Join-Path ([IO.Path]::GetTempPath()) ('avidemux-backend-fixture-'+[Guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($fixtureBase)
try {
    $script:mockPlatform='Unavailable'; $script:platformProbes=0
    function Get-WslPlatformAvailability { $script:platformProbes++; $script:mockPlatform }
    $vmPlan=[pscustomobject]@{Backend='Auto';BaseDir=$fixtureBase;ExportRun=''}
    Check ((Resolve-BuildBackend $vmPlan) -eq 'VMware') 'Auto selects VMware if Windows feature is missing'
    $vmPlan.Backend='WSL'; Reject { Resolve-BuildBackend $vmPlan } 'Explicit WSL rejects absent feature'
    $vmPlan.Backend='VMware'; $before=$script:platformProbes
    Check ((Resolve-BuildBackend $vmPlan) -eq 'VMware' -and $script:platformProbes -eq $before) 'Explicit VMware does not probe WSL'
    $vmPlan.Backend='Auto'; $script:mockPlatform='Available'
    Check ((Resolve-BuildBackend $vmPlan) -eq 'WSL') 'Auto prefers available WSL'
    [void][IO.Directory]::CreateDirectory((Join-Path $fixtureBase 'vmware'))
    [IO.File]::WriteAllText((Join-Path $fixtureBase 'vmware\instance.json'),'{}')
    Check ((Resolve-BuildBackend $vmPlan) -eq 'VMware') 'Auto reuses owned VMware location'
    [IO.File]::WriteAllText((Join-Path $fixtureBase 'instance.json'),'{}'); $vmPlan.ExportRun='a'*32
    Reject { Resolve-BuildBackend $vmPlan } 'Explicit export backend when both caches exist'
    Check ((Get-VmwareMemoryMB 48 $null 16) -eq 9216) 'Use currently available RAM and round down'
    Check ((Get-VmwareMemoryMB 47.9 $null 36.9) -eq 22528) '60 percent of available RAM'
    Check ((Get-VmwareMemoryMB 47.9 $null 20.9) -eq 12288) 'Current memory pressure'
    Check ((Format-Swap 0) -eq 'None' -and (Format-Swap 2) -eq '2 GiB') 'Swap display'
    Check ((Get-VmwareMemoryMB 8 $null 8) -eq 4096) 'Automatic RAM preserves total host headroom'
    Check ((Get-VmwareMemoryMB 48 40 20) -eq 40960) 'Explicit RAM overrides free-memory heuristic'
    Reject { Get-VmwareMemoryMB 48 $null 3 } 'Insufficient current free memory'
    Check ((Get-VmwareSwapGB $null) -eq 0 -and (Get-VmwareSwapGB 0) -eq 0 -and (Get-VmwareSwapGB 8) -eq 8) 'Default zero swap and explicit override'
    Check ((Test-VmwareFilesystemCapacity 46GB 50) -and -not (Test-VmwareFilesystemCapacity 4GB 50)) '50 GB disk permits filesystem overhead but rejects unexpanded image'
    $diskParam=$ast.ParamBlock.Parameters | Where-Object {$_.Name.VariablePath.UserPath -eq 'VmDiskGB'}
    Check ((Test-VmwareFilesystemCapacity 92GB 100) -and -not (Test-VmwareFilesystemCapacity 46GB 100)) '100 GB disk permits filesystem overhead but rejects incomplete expansion'
    Check ($diskParam.DefaultValue.Value -eq 100) 'Default VMware disk capacity is 100 GB' 
    Check ((Get-VmwareMemoryMB 48 36) -eq 36864) 'Explicit VMware RAM'
    Reject { Get-VmwareMemoryMB 16 15 } 'Leave sufficient host RAM'
    $cfg=New-VmwareConfig 16 36864
    Check ($cfg -match 'numvcpus = "16"' -and $cfg -match 'memsize = "36864"' -and $cfg -match 'firmware = "efi"' -and $cfg -match 'ethernet0.connectionType = "nat"') 'VMX CPU, RAM, EFI and NAT'
    $seed=Join-Path $fixtureBase 'seed.raw'; $userData="#!/bin/bash`necho fixture`n"; $metaData="instance-id: fixture`n"
    New-CloudSeed $seed $userData $metaData
    $b=[IO.File]::ReadAllBytes($seed); $root=257*512; $data=289*512
    Check ($b.Length -eq 16MB -and $b[510] -eq 0x55 -and $b[511] -eq 0xAA -and [Text.Encoding]::ASCII.GetString($b,43,11) -ceq 'CIDATA     ') 'FAT16 seed label and boot signature'
    $lfnOffsets=@(1,3,5,7,9,14,16,18,20,22,24,28,30)
    $names=@(); $contents=@()
    foreach ($entry in @(($root+32),($root+96))) {
        $name=''; foreach ($pos in $lfnOffsets) { $v=[BitConverter]::ToUInt16($b,$entry+$pos); if ($v -eq 0) {break}; $name+=[char]$v }
        $names+=$name; $short=$entry+32; $cluster=[BitConverter]::ToUInt16($b,$short+26); $length=[BitConverter]::ToUInt32($b,$short+28)
        $contents+=[Text.Encoding]::UTF8.GetString($b,$data+($cluster-2)*512,$length)
    }
    Check ($names[0] -ceq 'user-data' -and $names[1] -ceq 'meta-data' -and $contents[0] -ceq $userData -and $contents[1] -ceq $metaData) 'VFAT exact cloud-init filenames and bytes'
    $descriptor=Join-Path $fixtureBase 'seed.vmdk'; New-FlatDescriptor $descriptor 'seed.raw' 16MB
    Check (([IO.File]::ReadAllText($descriptor)) -match 'RW 32768 FLAT "seed.raw" 0') 'Flat descriptor sector count'
} finally { Remove-Item -LiteralPath $fixtureBase -Recurse -Force }

# Downloader arguments and exact expanded elevated payload, without network or UAC.
$downloadArgs=@(Get-CurlDownloadArguments 'https://example.invalid/file' 'C:\With Space\image.raw.part' $true)
Check ($downloadArgs[0] -ceq '--disable' -and $downloadArgs -contains '--globoff' -and $downloadArgs -contains '--fail' -and $downloadArgs -contains '--location' -and $downloadArgs -contains '--proto-redir' -and $downloadArgs -contains '=https') 'curl disables user config and restricts redirects to HTTPS'
Check ($downloadArgs -contains 'C:\With Space\image.raw.part' -and $downloadArgs -contains '@-' -and $downloadArgs -notcontains '--silent' -and $downloadArgs -notcontains '--insecure' -and $downloadArgs -notcontains '--location-trusted') 'curl retains native meter and safe argument boundaries; headers use stdin'
# Reproduce the actual long cache filename shape from the VMware failure.
$cacheFixture='C:\Users\Administrador\AppData\Local\Avidemux-Build-Bootstrapper\environment\vmware-downloads'
if ([IO.Path]::DirectorySeparatorChar -ne '\') { $cacheFixture = '/' + ('a' * ($cacheFixture.Length - 1)) }
$finalFixture=[IO.Path]::Combine($cacheFixture,(('a'*128)+'.raw'))
$legacyFixture=$finalFixture+'.'+('b'*32)+'.part'
$shortFixture=New-DownloadStagingPath $finalFixture
Check ($legacyFixture.Length -ge 260 -and $finalFixture.Length -lt 260 -and $shortFixture.Length -lt 260) 'SHA-512 cache staging avoids the legacy Windows path limit'
Check ([IO.Path]::GetDirectoryName($shortFixture) -ceq $cacheFixture -and [IO.Path]::GetFileName($shortFixture) -match '^\.dl-[0-9a-f]{12}\.part$' -and $shortFixture -ne (New-DownloadStagingPath $finalFixture)) 'Unique short staging name in the unchanged cache directory'
Reject { New-DownloadStagingPath ([IO.Path]::Combine($cacheFixture,('a'*200))) } 'Reject an overlong final cache path before transfer'
$curlFixture=New-CurlDownloadStartInfo 'curl.exe' 'https://example.invalid/file' $shortFixture $false
Check ($curlFixture.WorkingDirectory -ceq $cacheFixture -and $curlFixture.Arguments.Contains('--globoff') -and $curlFixture.Arguments.Contains('--output '+[IO.Path]::GetFileName($shortFixture)+' --url https://example.invalid/file') -and -not $curlFixture.RedirectStandardInput -and -not $curlFixture.UseShellExecute) 'Actual curl launch uses the cache directory and only a literal output leaf'
$spaceFolder = if ([IO.Path]::DirectorySeparatorChar -eq '\') { 'C:\With Space' } else { '/With Space' }
$curlFixture=New-CurlDownloadStartInfo 'curl.exe' 'https://example.invalid/file' ([IO.Path]::Combine($spaceFolder,'a [b] file.part')) $true
Check ($curlFixture.WorkingDirectory -ceq $spaceFolder -and $curlFixture.Arguments.Contains('--output "a [b] file.part" --header @- --url https://example.invalid/file') -and $curlFixture.RedirectStandardInput) 'Curl launch preserves literal spaced/bracketed filenames and authenticated stdin'
Check ($text.Contains('$part=New-DownloadStagingPath $path') -and $text.Contains('$tmp = New-DownloadStagingPath $Path') -and $text.Contains('$tmp = New-DownloadStagingPath $tar')) 'RAW, OCI and decompressed rootfs use short cache staging'
$expandedSetup=$payloadAst.Value.Replace('__DOWNLOAD_HELPERS__',(Get-DownloadHelperSource)).Replace('__LOGDIR__','fixture').Replace('__SID__','S-1-5-21-1234')
$childTokens=$null; $childErrors=$null
[void][System.Management.Automation.Language.Parser]::ParseInput($expandedSetup,[ref]$childTokens,[ref]$childErrors)
Check ($childErrors.Count -eq 0 -and $expandedSetup.Contains('function Receive-DownloadFile') -and $expandedSetup.Contains('function New-CurlDownloadStartInfo') -and $expandedSetup.Contains('Receive-DownloadFile -Uri $asset.browser_download_url -Path $msi -SystemOnly')) 'Expanded elevated installer parses with shared downloader and system-only curl'
$encodedSetup=New-EncodedSetupCommand $expandedSetup
$decodedLauncher=[Text.Encoding]::Unicode.GetString([Convert]::FromBase64String($encodedSetup))
$childTokens=$null; $childErrors=$null
[void][System.Management.Automation.Language.Parser]::ParseInput($decodedLauncher,[ref]$childTokens,[ref]$childErrors)
Check ($childErrors.Count -eq 0 -and $encodedSetup.Length -lt 30000) 'Compressed elevated launcher parses and fits command-line limit'
$compressed=[regex]::Match($decodedLauncher,"FromBase64String\('([A-Za-z0-9+/=]+)'\)").Groups[1].Value
$compressedStream=[IO.MemoryStream]::new([Convert]::FromBase64String($compressed))
try {
    $gzip=[IO.Compression.GZipStream]::new($compressedStream,[IO.Compression.CompressionMode]::Decompress)
    try { $reader=[IO.StreamReader]::new($gzip,[Text.Encoding]::UTF8); try { $roundtrip=$reader.ReadToEnd() } finally { $reader.Dispose() } } finally { $gzip.Dispose() }
} finally { $compressedStream.Dispose() }
Check ($roundtrip -ceq $expandedSetup) 'Compressed setup preserves exact expanded source bytes'
Check ($text.Contains('Receive-DownloadFile -Uri $Uri -Path $tmp -Headers $Headers') -and $text.Contains('Receive-DownloadFile -Uri "$base/$name" -Path $part')) 'Both Debian backend file paths use shared downloader'

# Transport dispatch: replace only external calls with local fixtures.
$downloadFixture=Join-Path ([IO.Path]::GetTempPath()) ('avidemux-download-fixture-'+[Guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($downloadFixture)
$script:downloadCalls=@(); $script:mockCurl='fixture-curl.exe'; $script:curlFails=$false; $script:bitsFails=$false
function Get-DownloadCurl([switch]$SystemOnly) { $script:mockCurl }
function Invoke-CurlDownload([string]$Curl,[string]$Uri,[string]$Path,[hashtable]$Headers) {
    $script:downloadCalls+= 'curl'
    if ($script:curlFails) { throw 'Fixture curl failure' }
    [IO.File]::WriteAllText($Path,'curl fixture')
}
function Start-BitsTransfer { throw 'BITS must be mocked at transport boundary.' }
function Invoke-BitsDownload([string]$Uri,[string]$Path) {
    $script:downloadCalls+= 'bits'
    if ($script:bitsFails) { [IO.File]::WriteAllText($Path,'partial'); throw 'Fixture BITS failure' }
    [IO.File]::WriteAllText($Path,'BITS fixture')
}
function Invoke-WebRequest([switch]$UseBasicParsing,[string]$Uri,[hashtable]$Headers,[string]$OutFile) {
    $script:downloadCalls+= ('web:'+ [string]$ProgressPreference)
    if ($Headers.ContainsKey('Authorization')) { $script:downloadCalls+='registry-header' }
    if ([IO.File]::Exists($OutFile)) { throw 'Fallback did not clean its own partial file.' }
    [IO.File]::WriteAllText($OutFile,'web fixture')
}
try {
    $url='https://example.invalid/file'
    Receive-DownloadFile $url (Join-Path $downloadFixture 'curl.part')
    Check (($script:downloadCalls -join ',') -ceq 'curl') 'Prefer curl for public file'
    $script:downloadCalls=@(); $script:curlFails=$true
    Reject { Receive-DownloadFile $url (Join-Path $downloadFixture 'curl-failure.part') } 'Available curl failure is not hidden'
    Check (($script:downloadCalls -join ',') -ceq 'curl') 'No redownload through another transport after curl failure'
    $script:mockCurl=$null; $script:downloadCalls=@()
    Receive-DownloadFile $url (Join-Path $downloadFixture 'bits.part')
    Check (($script:downloadCalls -join ',') -ceq 'bits') 'BITS fallback when curl is absent'
    $script:downloadCalls=@(); $script:bitsFails=$true; $previousPreference=$ProgressPreference
    Receive-DownloadFile $url (Join-Path $downloadFixture 'web.part')
    Check (($script:downloadCalls -join ',') -ceq 'bits,web:SilentlyContinue' -and $ProgressPreference -eq $previousPreference) 'BITS failure cleans partial and web fallback suppresses progress locally'
    $script:downloadCalls=@()
    Receive-DownloadFile $url (Join-Path $downloadFixture 'registry.part') @{Authorization='Bearer fixture'}
    Check (($script:downloadCalls -join ',') -ceq 'web:SilentlyContinue,registry-header') 'Authenticated fallback retains headers and bypasses BITS'
    $script:downloadCalls=@()
    Reject { Receive-DownloadFile 'http://example.invalid/file' (Join-Path $downloadFixture 'http.part') } 'Reject non-HTTPS initial URL'
    Reject { Receive-DownloadFile $url (Join-Path $downloadFixture 'curl.part') } 'Reject pre-existing destination'
    Check ($script:downloadCalls.Count -eq 0) 'Unsafe requests never invoke a transport'
} finally { Remove-Item -LiteralPath $downloadFixture -Recurse -Force }


& {
    $script:Cancelled=$false
    $script:fixtureVmx=Join-Path ([IO.Path]::GetTempPath()) ('vm (test)-'+[guid]::NewGuid()+'.vmx')
    $script:other='other.vmx'
    function Invoke-Vmrun {
        param($Arguments)
        if ($Arguments[0] -eq 'list') {
            if ($script:badList) { return [pscustomobject]@{Text=''} }
            if ($script:running) { return [pscustomobject]@{Text="Total running VMs: 2`n$script:other`n$script:fixtureVmx"} }
            return [pscustomobject]@{Text="Total running VMs: 1`n$script:other"}
        }
        if (($Arguments -join '|') -cne "stop|$script:fixtureVmx|soft") { throw 'Unexpected VM operation' }
        $script:stops++
        if ($script:failStop) { throw 'Shutdown failed' }
        $script:running=$false
    }
    function Invoke-VmwareSession($Plan,$Cpu,$Ram) {
        if ($Plan.Started) { $script:StartedVmx=$script:fixtureVmx }
        if ($Plan.Fail) { throw 'Build failed' }
        return 0
    }
    $script:badList=$false
    $script:failStop=$false
    foreach ($case in @('build','export','failed','already running','already stopped')) {
        $script:stops=0
        $script:running=$case -ne 'already stopped'
        $plan=@{Started=$case -ne 'already running'; Fail=$case -eq 'failed'; ExportRun=$case -eq 'export'}
        if ($plan.Fail) { Reject { Invoke-VmwareBuild $plan 8 48 } 'Propagate build failure after cleanup' }
        else { Check ((Invoke-VmwareBuild $plan 8 48) -eq 0) "Successful session ($case)" }
        Check ($script:stops -eq [int]($case -in @('build','export','failed'))) "Only stop a guest started by this run ($case)"
    }
    $script:running=$true
    $script:failStop=$true
    Reject { Invoke-VmwareBuild $plan 8 48 } 'Report unconfirmed shutdown after success'
    $plan.Fail=$true
    try { Invoke-VmwareBuild $plan 8 48; throw 'Missing failure' }
    catch { Check ($_.Exception.Message -eq 'Build failed') 'Shutdown error preserves the original error' }
    $script:badList=$true
    Reject { Get-VmRunning $script:fixtureVmx } 'Empty vmrun response is not a stopped guest'
}

& {
    $script:InitialParameters=@{}
    function Get-CimInstance { [pscustomobject]@{FreePhysicalMemory=16*1MB} }
    function Test-Path { param($LiteralPath); return ($script:mode -ne 'new' -and $LiteralPath.EndsWith('instance.json')) }
    function Read-Json {
        $o=[pscustomobject]@{DiskGB=100;SwapGB=0;MemoryMB=28672}
        if ($script:mode -ne 'legacy') { $o | Add-Member -NotePropertyName AutoMemory -NotePropertyValue ($script:mode -ne 'fixed') }
        return $o
    }
    foreach ($script:mode in 'new','legacy','fixed','auto','override','noinstall','export') {
        $plan=[pscustomobject]@{BaseDir=[IO.Path]::GetTempPath();MemoryGB=$null;SwapGB=$null;VmDiskGB=100;NoInstall=$script:mode -eq 'noinstall';ExportRun=$script:mode -eq 'export'}
        if ($script:mode -eq 'override') { $plan.MemoryGB=10 }
        $summary=(Show-VmwareConfiguration $plan 48 16 @{AvailableFreeSpace=120GB} 6>&1 | Out-String)
        $expected=if ($script:mode -in 'new','auto') {9} elseif ($script:mode -eq 'override') {10} else {28}
        Check ($summary -match 'VMware vCPUs +: [^\r\n]+\r?\nRAM installed +: [^\r\n]+\r?\nRAM available +: [^\r\n]+\r?\nVMware RAM +: ' -and $summary -notmatch 'Windows free') "CPU and RAM grouping ($script:mode)"
        Check ($summary.Contains(('{0:N1} GiB' -f $expected)) -and $summary -match 'VMware swap\s+: None' -and $summary -notmatch 'MiB') "Guest summary and allocation ($script:mode)"
        Check ($script:AutoMemory -eq ($script:mode -in 'new','auto')) "Memory policy ($script:mode)"
    }
}
Write-Host "`n$count offline PowerShell fixture tests passed."
