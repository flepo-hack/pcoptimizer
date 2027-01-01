#requires -Version 5.1
<#
    Test-Optimize-Victus.ps1 - "hyper-testit" Optimize-Victus.ps1-skriptille.

    Ei muokkaa konetta: rekisteri, powercfg, CIM ja Set-Reg on korvattu muisteilla.
    Testit kattavat:
      1. Lähdekoodin rakenne: syntaksi, CRLF+BOM, ei duplikaatteja funktioita.
      2. Power-asetusten luku/kirjoitus (rekisteripohjainen, idempotentti, virheet).
      3. Best performance -overlayn AC-arvot (Set-PowerOverlayAcValue + alias-fallback).
      4. DirectX/GpuPreference-asetusten yhdistely (Merge-KeyValueString, Set-DxPreferencePair).
      5. Modern Standby -tunnistus (EN/FI, S0 vain saatavilla-kappaleessa, CsEnabled).
      6. CPU-boostitestin raja-arvot (116 % OK, 104 % osittain, 95 % ei, ei mittaria) ja
         AC-boostin / core parking -sopimukset (boost aina AC:lla, min 5 %, parking pois AC:lla).
      7. Bloat-sovellusten tunnistus (HP/OMEN-säännöt, uudet sovellukset, säilytettävät).
      8. Verkkokorttiasetukset (Get-NicAdvancedTarget).
      9. RESTORE.ps1:n generointi ja syntaksi.
     10. Staattiset sopimustarkistukset: ei ylikellotusta, ei 150 %:a, AC-min 5 %, EPP 25 %,
         core parking pois AC:lla (100 %), SystemResponsiveness 10, suojatut palvelut,
         SvcHost-raja, 8.3-nimet, RTX-asetukset, valikoiva taustasovellusesto ja debloat.

    Ajo (testattu PowerShell 7.7.1:llä; suunniteltu toimimaan myös Windows PowerShell 5.1:ssä):
        powershell -NoProfile -ExecutionPolicy Bypass -File .\Test-Optimize-Victus.ps1
    Poistuva koodi: 0 = kaikki läpi, 1 = vähintään yksi epäonnistui.
#>
$ErrorActionPreference = 'Stop'
$script:Pass = 0; $script:Fail = 0
$script:FailedTests = New-Object System.Collections.Generic.List[string]
function Check([string]$Name, [bool]$Cond) {
    if ($Cond) { $script:Pass++; Write-Host "PASS $Name" }
    else { $script:Fail++; $script:FailedTests.Add($Name) | Out-Null; Write-Host "FAIL $Name" -ForegroundColor Red }
}

$path = Join-Path $PSScriptRoot 'Optimize-Victus.ps1'
if (-not (Test-Path -LiteralPath $path)) { Write-Host "Optimize-Victus.ps1 ei löydy: $path" -ForegroundColor Red; exit 2 }
$rawBytes = [System.IO.File]::ReadAllBytes($path)
$src = [System.Text.Encoding]::UTF8.GetString($rawBytes)
if ($src.Length -gt 0 -and $src[0] -eq [char]0xFEFF) { $src = $src.Substring(1) }

# ---- 0. Tiedoston kunto ----
Check 'file: UTF-8 BOM' ($rawBytes.Length -ge 3 -and $rawBytes[0] -eq 0xEF -and $rawBytes[1] -eq 0xBB -and $rawBytes[2] -eq 0xBF)
Check 'file: CRLF line endings' (($src -replace "`r`n", '') -notmatch "`n")
Check 'file: non-empty' ($src.Length -gt 50000)

$tokens = $null; $errors = $null
$ast = [System.Management.Automation.Language.Parser]::ParseInput($src, [ref]$tokens, [ref]$errors)
Check 'source parses without syntax errors' ($errors.Count -eq 0)
if ($errors.Count -gt 0) {
    foreach ($er in ($errors | Select-Object -First 10)) { Write-Host ("  parse: line {0}: {1}" -f $er.Extent.StartLineNumber, $er.Message) -ForegroundColor Red }
}

$fnNames = @(
    'Write-Log','Get-RegRaw','Test-SecretPath','Format-SafeValue','Get-NicAdvancedTarget','Test-BloatAppx',
    'Build-RestoreScript','Get-ProcessSummary','Get-PowerCfgValue','Set-PowerCfgValue','Test-ModernStandby',
    'Invoke-CpuBoostCheck','Merge-KeyValueString','Set-DxPreferencePair','Set-PowerOverlayAcValue','Test-OnAc','Add-ValueRestore','Add-NvidiaTelemetryTasks','Select-HpTelemetryServices','Set-ServiceStart','Set-UserServiceTemplate','Initialize-DisplayModeApi','Get-DisplayMaxRateTarget','Set-DisplayMaxRefreshRate','Select-BackgroundAppEntries','Set-BackgroundAppState','Test-HpBloatApp','Get-BackgroundAppDenyList','Test-BackgroundAppDenied','Get-FileSha256Hex','Select-OhmanAsset','Test-BraveInstalled','Test-BraveInstallerSignature','Get-ProcessLimitStatus','Get-ThirdPartyProcessSummary'
)
$allFns = @($ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $true))
$dupFns = @($allFns | Group-Object Name | Where-Object { $_.Count -gt 1 } | ForEach-Object { $_.Name })
Check 'source: no duplicate function definitions' ($dupFns.Count -eq 0)
foreach ($fn in $allFns) { if ($fnNames -contains $fn.Name) { Invoke-Expression $fn.Extent.Text } }

# ---- Testiympäristö ja mokit ----
$script:Log = New-Object System.Collections.Generic.List[string]
$script:LogFile = $null
$script:Changed = 0; $script:Failed = 0; $script:Unsupported = 0
$script:AuditOnly = $false
$script:PowerSchemesReg = 'HKLM:\SYSTEM\CurrentControlSet\Control\Power\User\PowerSchemes'
$script:PowerDefReg = 'HKLM:\SYSTEM\CurrentControlSet\Control\Power\PowerSettings'
$script:RegStore = @{}
function Set-MockReg([string]$Path, [string]$Name, $Value, $Kind = [Microsoft.Win32.RegistryValueKind]::DWord) {
    $script:RegStore["$Path|$Name"] = [pscustomobject]@{ Exists = $true; Kind = $Kind; Value = $Value }
}
function Get-RegRaw {
    param([string]$Path, [string]$Name)
    $k = "$Path|$Name"
    if ($script:RegStore.ContainsKey($k)) { return $script:RegStore[$k] }
    return $null
}
$script:SetRegCalls = New-Object System.Collections.Generic.List[object]
function Set-Reg {
    param(
        [string]$Path, [string]$Name, [AllowNull()]$Value = $null,
        [ValidateSet('DWord','QWord','String','ExpandString','MultiString')][string]$Type = 'DWord',
        [string]$Why = '', [switch]$Remove
    )
    $script:SetRegCalls.Add([pscustomobject]@{ Path = $Path; Name = $Name; Value = $Value; Type = $Type; Remove = [bool]$Remove }) | Out-Null
    if ($Remove) { $script:RegStore.Remove("$Path|$Name") | Out-Null; return }
    $kind = if ($Type -eq 'String') { [Microsoft.Win32.RegistryValueKind]::String }
            elseif ($Type -eq 'QWord') { [Microsoft.Win32.RegistryValueKind]::QWord }
            else { [Microsoft.Win32.RegistryValueKind]::DWord }
    Set-MockReg -Path $Path -Name $Name -Value $Value -Kind $kind
}

$script:PowerCfgCalls = New-Object System.Collections.Generic.List[string]
$script:PowerCfgSetShouldFail = $false
$script:PowerCfgSetMismatch = $false
$script:PowerCfgFailOverlayGuid = ''
$script:PowerCfgFailOverlayAlias = $false
$script:OverlayAliasGuid = ''
$script:PwrAvailText = ''
function powercfg {
    $a = @($args)
    $script:PowerCfgCalls.Add(($a -join ' ')) | Out-Null
    $cmd = if ($a.Count -gt 0) { [string]$a[0] } else { '' }
    if ($cmd -eq '/setacvalueindex' -or $cmd -eq '/setdcvalueindex') {
        if ($script:PowerCfgSetShouldFail) { $global:LASTEXITCODE = 1; return }
        $scheme = [string]$a[1]
        if ($scheme -eq 'OVERLAY_SCHEME_MAX') {
            if ($script:PowerCfgFailOverlayAlias) { $global:LASTEXITCODE = 1; return }
            if ($script:OverlayAliasGuid) { $scheme = $script:OverlayAliasGuid } else { $global:LASTEXITCODE = 1; return }
        }
        if ($script:PowerCfgFailOverlayGuid -and $scheme -eq $script:PowerCfgFailOverlayGuid) { $global:LASTEXITCODE = 1; return }
        $sub = [string]$a[2]; $setting = [string]$a[3]; $val = [int]$a[4]
        if ($script:PowerCfgSetMismatch) { $val = 77 }
        $vn = if ($cmd -eq '/setacvalueindex') { 'ACSettingIndex' } else { 'DCSettingIndex' }
        Set-MockReg "$($script:PowerSchemesReg)\$scheme\$sub\$setting" $vn $val
        $global:LASTEXITCODE = 0
        return
    }
    if ($cmd -eq '/a') { $global:LASTEXITCODE = 0; return $script:PwrAvailText }
    $global:LASTEXITCODE = 0
}

# ---- 1. Get-PowerCfgValue ----
$S = 'aaaaaaaa-1111-2222-3333-444444444444'; $SUB = 'sub1'; $SET = 'set1'
Set-MockReg "$($script:PowerSchemesReg)\$S\$SUB\$SET" 'ACSettingIndex' 7
Set-MockReg "$($script:PowerSchemesReg)\$S\$SUB\$SET" 'DCSettingIndex' 9
$v = Get-PowerCfgValue -Scheme $S -Sub $SUB -Setting $SET
Check 'powercfg value user key AC' ($v.AC -eq 7)
Check 'powercfg value user key DC' ($v.DC -eq 9)
$S2 = 'bbbbbbbb-1111-2222-3333-444444444444'
Set-MockReg "$($script:PowerDefReg)\$SUB\$SET\DefaultPowerSchemeValues\$S2" 'ACSettingIndex' 100
Set-MockReg "$($script:PowerDefReg)\$SUB\$SET\DefaultPowerSchemeValues\$S2" 'DCSettingIndex' 50
$v2 = Get-PowerCfgValue -Scheme $S2 -Sub $SUB -Setting $SET
Check 'powercfg value default fallback AC' ($v2.AC -eq 100)
Check 'powercfg value default fallback DC' ($v2.DC -eq 50)
$v3 = Get-PowerCfgValue -Scheme 'cccccccc-1111-2222-3333-444444444444' -Sub $SUB -Setting $SET
Check 'powercfg value missing -> null' ($null -eq $v3.AC -and $null -eq $v3.DC)

# ---- 2. Set-PowerCfgValue: idempotent / set / unsupported / mismatch / audit ----
$script:Log.Clear(); $script:PowerCfgCalls.Clear()
$script:Changed = 0; $script:Failed = 0; $script:Unsupported = 0
Set-MockReg "$($script:PowerSchemesReg)\$S\$SUB\$SET" 'ACSettingIndex' 2
Set-MockReg "$($script:PowerSchemesReg)\$S\$SUB\$SET" 'DCSettingIndex' 4
Set-PowerCfgValue -Scheme $S -Sub $SUB -Setting $SET -AC 2 -DC 4 -Label 'Testi'
Check 'Set-PowerCfgValue idempotent: no powercfg call' ($script:PowerCfgCalls.Count -eq 0)
Check 'Set-PowerCfgValue idempotent: no change' ($script:Changed -eq 0 -and $script:Failed -eq 0 -and $script:Unsupported -eq 0)
Check 'Set-PowerCfgValue idempotent: log OK' (($script:Log -join "`n") -match '\[OK - VALMIS\] Testi')

$script:Log.Clear(); $script:PowerCfgCalls.Clear()
Set-PowerCfgValue -Scheme $S -Sub $SUB -Setting $SET -AC 100 -DC 60 -Label 'Testi2'
$vAfter = Get-PowerCfgValue -Scheme $S -Sub $SUB -Setting $SET
Check 'Set-PowerCfgValue writes AC' ($vAfter.AC -eq 100)
Check 'Set-PowerCfgValue writes DC' ($vAfter.DC -eq 60)
Check 'Set-PowerCfgValue counts change' ($script:Changed -eq 1 -and $script:Failed -eq 0 -and $script:Unsupported -eq 0)
Check 'Set-PowerCfgValue uses setac/setdc' (($script:PowerCfgCalls -join '|') -match '/setacvalueindex' -and ($script:PowerCfgCalls -join '|') -match '/setdcvalueindex')
Check 'Set-PowerCfgValue log updated' (($script:Log -join "`n") -match '\[PÄIVITETTY\] Testi2: AC 2->100, DC 4->60')

$script:Log.Clear(); $script:Changed = 0; $script:Failed = 0; $script:Unsupported = 0
$script:PowerCfgSetShouldFail = $true
Set-PowerCfgValue -Scheme 'dddddddd-1111-2222-3333-444444444444' -Sub $SUB -Setting 'nosuch' -AC 2 -DC 4 -Label 'Puuttuva'
$script:PowerCfgSetShouldFail = $false
Check 'Set-PowerCfgValue unsupported -> Unsupported' ($script:Unsupported -eq 1 -and $script:Failed -eq 0 -and $script:Changed -eq 0)
Check 'Set-PowerCfgValue unsupported log' (($script:Log -join "`n") -match '\[EI TUETA \] Puuttuva')

$script:Log.Clear(); $script:Changed = 0; $script:Failed = 0; $script:Unsupported = 0
$script:PowerCfgSetMismatch = $true
Set-PowerCfgValue -Scheme $S -Sub $SUB -Setting $SET -AC 1 -DC 1 -Label 'Ristiriita'
$script:PowerCfgSetMismatch = $false
Check 'Set-PowerCfgValue mismatch -> Failed' ($script:Failed -eq 1 -and $script:Changed -eq 0 -and $script:Unsupported -eq 0)
Check 'Set-PowerCfgValue mismatch log' (($script:Log -join "`n") -match '\[EI ONNISTU\] Ristiriita: pyydetty AC=1/DC=1, luettu AC=77/DC=77')

$script:Log.Clear(); $script:AuditOnly = $true; $script:PowerCfgCalls.Clear()
Set-PowerCfgValue -Scheme 'TULEVA' -Sub $SUB -Setting $SET -AC 0 -DC 0 -Label 'Audit' -Why 'syy'
$script:AuditOnly = $false
Check 'Set-PowerCfgValue audit does not call powercfg' ($script:PowerCfgCalls.Count -eq 0)
Check 'Set-PowerCfgValue audit log' (($script:Log -join "`n") -match '\[TULISI   \] Audit: AC=0, DC=0')

# ---- 3. Best performance -overlay: Set-PowerOverlayAcValue ----
$OV = 'ded574b5-45a0-4f42-8737-46345c09c238'
$OSUB = '54533251-82be-4824-96c1-47b60b740d00'
$OSET_EPP = '36687f9e-e3a5-4dbf-b1dc-15eb381c6863'
$OSET_MIN = '893dee8e-2bef-41e0-89c6-b55d0929964c'

$script:RegStore = @{}; $script:PowerCfgCalls.Clear()
$script:OverlayAliasGuid = $OV
Set-MockReg "$($script:PowerSchemesReg)\$OV\$OSUB\$OSET_EPP" 'ACSettingIndex' 33
Set-MockReg "$($script:PowerSchemesReg)\$OV\$OSUB\$OSET_EPP" 'DCSettingIndex' 50
$r = Set-PowerOverlayAcValue -Overlay $OV -Sub $OSUB -Setting $OSET_EPP -Value 0
$ovAfter = Get-PowerCfgValue -Scheme $OV -Sub $OSUB -Setting $OSET_EPP
Check 'overlay: 33 -> 0 returns 2 (changed)' ($r -eq 2 -and $script:PowerCfgCalls.Count -eq 1)
Check 'overlay: AC written 0' ($ovAfter.AC -eq 0)
Check 'overlay: DC untouched (50)' ($ovAfter.DC -eq 50)
Check 'overlay: only AC command used' (($script:PowerCfgCalls -join '|') -match '/setacvalueindex' -and -not (($script:PowerCfgCalls -join '|') -match '/setdcvalueindex'))
Check 'overlay: alias OVERLAY_SCHEME_MAX used first' (($script:PowerCfgCalls[0] -join ' ') -match '^/setacvalueindex OVERLAY_SCHEME_MAX ' )

$script:PowerCfgCalls.Clear()
$r = Set-PowerOverlayAcValue -Overlay $OV -Sub $OSUB -Setting $OSET_EPP -Value 0
Check 'overlay: already 0 returns 1, no powercfg call' ($r -eq 1 -and $script:PowerCfgCalls.Count -eq 0)

# Alias OVERLAY_SCHEME_MAX epäonnistuu -> suora GUID-varakirjoitus toimii.
$script:RegStore = @{}; $script:PowerCfgCalls.Clear()
Set-MockReg "$($script:PowerSchemesReg)\$OV\$OSUB\$OSET_MIN" 'ACSettingIndex' 5
Set-MockReg "$($script:PowerSchemesReg)\$OV\$OSUB\$OSET_MIN" 'DCSettingIndex' 5
$script:PowerCfgFailOverlayAlias = $true
$script:OverlayAliasGuid = $OV
$r = Set-PowerOverlayAcValue -Overlay $OV -Sub $OSUB -Setting $OSET_MIN -Value 80
$script:PowerCfgFailOverlayAlias = $false
$script:OverlayAliasGuid = ''
$ovMin = Get-PowerCfgValue -Scheme $OV -Sub $OSUB -Setting $OSET_MIN
Check 'overlay: alias fails -> direct GUID fallback returns 2' ($r -eq 2 -and $script:PowerCfgCalls.Count -eq 2)
Check 'overlay: alias first then direct GUID used' (($script:PowerCfgCalls[0] -join ' ') -match '^/setacvalueindex OVERLAY_SCHEME_MAX ' -and ($script:PowerCfgCalls[1] -join ' ') -match ('^/setacvalueindex ' + [regex]::Escape($OV) + ' '))
Check 'overlay: direct fallback wrote min 80 %, DC stays 5' ($ovMin.AC -eq 80 -and $ovMin.DC -eq 5)

# Molemmat kirjoitukset epäonnistuvat -> 0, arvo ei muutu.
$script:Log.Clear(); $script:PowerCfgCalls.Clear()
$script:PowerCfgSetShouldFail = $true
$r = Set-PowerOverlayAcValue -Overlay $OV -Sub $OSUB -Setting $OSET_MIN -Value 2
$script:PowerCfgSetShouldFail = $false
$ovMin2 = Get-PowerCfgValue -Scheme $OV -Sub $OSUB -Setting $OSET_MIN
Check 'overlay: write fails -> returns 0, value unchanged' ($r -eq 0 -and $ovMin2.AC -eq 80)
Check 'overlay: failure tried alias + direct' ($script:PowerCfgCalls.Count -eq 2 -and ($script:PowerCfgCalls[0] -join ' ') -match '^/setacvalueindex OVERLAY_SCHEME_MAX ' -and ($script:PowerCfgCalls[1] -join ' ') -match ('^/setacvalueindex ' + [regex]::Escape($OV) + ' '))

# ---- 4. Merge-KeyValueString + Set-DxPreferencePair ----
Check 'merge: empty -> Key=Value;' ((Merge-KeyValueString -Current '' -Key 'SwapEffectUpgradeEnable' -Value '1') -eq 'SwapEffectUpgradeEnable=1;')
Check 'merge: add keeps existing' ((Merge-KeyValueString -Current 'AutoHDR=1;' -Key 'SwapEffectUpgradeEnable' -Value '1') -eq 'AutoHDR=1;SwapEffectUpgradeEnable=1;')
Check 'merge: replace middle pair' ((Merge-KeyValueString -Current 'A=1;K=old;B=2' -Key 'K' -Value 'new') -eq 'A=1;K=new;B=2;')
Check 'merge: spaces / empty parts cleaned' ((Merge-KeyValueString -Current ' A=1 ;; K=old ' -Key 'K' -Value 'x') -eq 'A=1;K=x;')
Check 'merge: replace last without trailing ;' ((Merge-KeyValueString -Current 'K=v' -Key 'K' -Value 'v2') -eq 'K=v2;')
Check 'merge: key match is case-insensitive' ((Merge-KeyValueString -Current 'swapeffectupgradeenable=0;AutoHDR=1' -Key 'SwapEffectUpgradeEnable' -Value '1') -eq 'SwapEffectUpgradeEnable=1;AutoHDR=1;')
Check 'merge: no duplicate key added' (([regex]::Matches((Merge-KeyValueString -Current 'AutoHDR=1;SwapEffectUpgradeEnable=0;VRR=1;' -Key 'SwapEffectUpgradeEnable' -Value '1'), 'SwapEffectUpgradeEnable=')).Count -eq 1)
Check 'merge: null current works' ((Merge-KeyValueString -Current $null -Key 'GpuPreference' -Value '2') -eq 'GpuPreference=2;')

$DX = 'HKCU:\Software\Microsoft\DirectX\UserGpuPreferences'
$script:RegStore = @{}; $script:SetRegCalls.Clear()
Set-DxPreferencePair -Name 'DirectXUserGlobalSettings' -Key 'SwapEffectUpgradeEnable' -Value '1' -Why 'test'
Check 'dx: new value -> SwapEffectUpgradeEnable=1; as String' ($script:SetRegCalls.Count -eq 1 -and $script:SetRegCalls[0].Value -eq 'SwapEffectUpgradeEnable=1;' -and $script:SetRegCalls[0].Type -eq 'String' -and $script:SetRegCalls[0].Path -eq $DX)

$script:Log.Clear(); $script:SetRegCalls.Clear()
Set-DxPreferencePair -Name 'DirectXUserGlobalSettings' -Key 'SwapEffectUpgradeEnable' -Value '1' -Why 'test'
Check 'dx: second run idempotent (no write)' ($script:SetRegCalls.Count -eq 0)
Check 'dx: idempotent log line' (($script:Log -join "`n") -match '\[OK - VALMIS\] DirectXUserGlobalSettings: SwapEffectUpgradeEnable=1')

$script:RegStore = @{}; $script:SetRegCalls.Clear()
Set-MockReg $DX 'DirectXUserGlobalSettings' 'AutoHDR=1;SwapEffectUpgradeEnable=0;VRR=1;' -Kind ([Microsoft.Win32.RegistryValueKind]::String)
Set-DxPreferencePair -Name 'DirectXUserGlobalSettings' -Key 'SwapEffectUpgradeEnable' -Value '1'
Check 'dx: other pairs preserved, target replaced' ($script:SetRegCalls.Count -eq 1 -and $script:SetRegCalls[0].Value -eq 'AutoHDR=1;SwapEffectUpgradeEnable=1;VRR=1;')

$script:RegStore = @{}; $script:SetRegCalls.Clear()
Set-MockReg $DX 'C:\Games\pelit\cs2.exe' 'AutoHDR=0;' -Kind ([Microsoft.Win32.RegistryValueKind]::String)
Set-DxPreferencePair -Name 'C:\Games\pelit\cs2.exe' -Key 'GpuPreference' -Value '2'
Check 'dx: full exe path gets GpuPreference=2, AutoHDR kept' ($script:SetRegCalls.Count -eq 1 -and $script:SetRegCalls[0].Name -eq 'C:\Games\pelit\cs2.exe' -and $script:SetRegCalls[0].Value -eq 'AutoHDR=0;GpuPreference=2;')

$script:RegStore = @{}; $script:SetRegCalls.Clear()
Set-MockReg $DX 'DirectXUserGlobalSettings' 'GpuPreference=1;' -Kind ([Microsoft.Win32.RegistryValueKind]::String)
Set-DxPreferencePair -Name 'DirectXUserGlobalSettings' -Key 'GpuPreference' -Value '2'
Check 'dx: existing GpuPreference=1 replaced by 2' ($script:SetRegCalls.Count -eq 1 -and $script:SetRegCalls[0].Value -eq 'GpuPreference=2;')

# ---- 5. Test-ModernStandby ----
$script:RegStore = @{}
$script:PwrAvailText = "The following sleep states are available on this system:`n    Standby (S0 Low Power Idle) Network Connected"
Check 'ModernStandby from powercfg /a' ((Test-ModernStandby) -eq $true)
$script:PwrAvailText = "The following sleep states are available on this system:`n    Standby (S3)"
Check 'ModernStandby false when S3 only' ((Test-ModernStandby) -eq $false)
$script:PwrAvailText = "The following sleep states are available on this system:`n    Standby (S3)`n    Hibernate`n`nThe following sleep states are not available on this system:`n    Standby (S0 Low Power Idle)`n        The system firmware does not support this standby state.`n    Standby (S1)"
Check 'ModernStandby false when S0 listed as NOT available (EN, S3)' ((Test-ModernStandby) -eq $false)
$script:PwrAvailText = "Seuraavat lepotilat ovat saatavilla tässä järjestelmässä:`n    Valmiustila (S3)`n    Horrostila`n`nSeuraavat lepotilat eivät ole käytettävissä tässä järjestelmässä:`n    Valmiustila (S0 Low Power Idle)`n        Järjestelmän laiteohjelmisto ei tue tätä valmiustilaa.`n    Valmiustila (S1)"
Check 'ModernStandby false when S0 listed as NOT available (FI, S3)' ((Test-ModernStandby) -eq $false)
$script:PwrAvailText = "The following sleep states are available on this system:`n    Standby (S0 Low Power Idle)  Network Connected`n    Hibernate`n`nThe following sleep states are not available on this system:`n    Standby (S3)`n        The system firmware does not support this standby state."
Check 'ModernStandby true when S0 in available block' ((Test-ModernStandby) -eq $true)
$script:PwrAvailText = "Seuraavat lepotilat ovat saatavilla tässä järjestelmässä:`n    Valmiustila (S0 Low Power Idle) Verkkoon yhdistetty`n`nSeuraavat lepotilat eivät ole käytettävissä tässä järjestelmässä:`n    Valmiustila (S3)"
Check 'ModernStandby true when S0 available (FI)' ((Test-ModernStandby) -eq $true)
$script:PwrAvailText = ''
Set-MockReg 'HKLM:\SYSTEM\CurrentControlSet\Control\Power' 'CsEnabled' 1
Check 'ModernStandby from CsEnabled=1 fallback (no powercfg output)' ((Test-ModernStandby) -eq $true)
$script:RegStore = @{}
$script:PwrAvailText = ''
Check 'ModernStandby false when nothing' ((Test-ModernStandby) -eq $false)

# ---- 6. Test-BloatAppx ----
Check 'bloat: OMEN Gaming Hub kept' ((Test-BloatAppx 'AD2F1837.OMENGamingHub') -eq $false)
Check 'bloat: OMEN Command Center kept' ((Test-BloatAppx 'AD2F1837.OmenCommandCenter') -eq $false)
Check 'bloat: HP Support Assistant removed' ((Test-BloatAppx 'AD2F1837.HPSupportAssistant') -eq $true)
Check 'bloat: HP Connection Optimizer removed' ((Test-BloatAppx 'AD2F1837.HPConnectionOptimizer') -eq $true)
Check 'bloat: OMEN Camera removed' ((Test-BloatAppx 'AD2F1837.OMENCamera') -eq $true)
Check 'bloat: HP Connected Music removed' ((Test-BloatAppx 'AD2F1837.HPConnectedMusic') -eq $true)
Check 'bloat: HP WorkWell removed' ((Test-BloatAppx 'AD2F1837.HPWorkWell') -eq $true)
Check 'bloat: HP Hotkey Support kept' ((Test-BloatAppx 'AD2F1837.HPHotkeySupport') -eq $false)
Check 'bloat: HP Display Control removed (HP bloat regex)' ((Test-BloatAppx 'AD2F1837.HPDisplayControl') -eq $true)
Check 'bloat: HP AI Experience Center removed' ((Test-BloatAppx 'AD2F1837.HPAIExperienceCenter') -eq $true)
Check 'bloat: HP Desktop Support Utilities removed' ((Test-BloatAppx 'AD2F1837.HPDesktopSupportUtilities') -eq $true)
Check 'bloat: HP Easy Clean removed' ((Test-BloatAppx 'AD2F1837.HPEasyClean') -eq $true)
Check 'bloat: HP File Viewer removed' ((Test-BloatAppx 'AD2F1837.HPFileViewer') -eq $true)
Check 'bloat: HP Registration removed' ((Test-BloatAppx 'AD2F1837.HPRegistration') -eq $true)
Check 'bloat: HP Connected Photo removed' ((Test-BloatAppx 'AD2F1837.HPConnectedPhotopoweredbySnapfish') -eq $true)
Check 'bloat: HP PC Hardware Diagnostics kept' ((Test-BloatAppx 'AD2F1837.HPPCHardwareDiagnosticsWindows') -eq $false)
Check 'bloat: HP System Event Utility kept' ((Test-BloatAppx 'AD2F1837.HPSystemEventUtility') -eq $false)
Check 'bloat: Microsoft.ZuneMusic removed' ((Test-BloatAppx 'Microsoft.ZuneMusic') -eq $true)
Check 'bloat: Outlook for Windows removed' ((Test-BloatAppx 'Microsoft.OutlookForWindows') -eq $true)
Check 'bloat: YourPhone removed' ((Test-BloatAppx 'Microsoft.YourPhone') -eq $true)
Check 'bloat: DevHome removed' ((Test-BloatAppx 'Microsoft.Windows.DevHome') -eq $true)
Check 'bloat: Microsoft Journal removed' ((Test-BloatAppx 'Microsoft.MicrosoftJournal') -eq $true)
Check 'bloat: Windows Alarms removed' ((Test-BloatAppx 'Microsoft.WindowsAlarms') -eq $true)
Check 'bloat: Microsoft Family removed' ((Test-BloatAppx 'MicrosoftCorporationII.MicrosoftFamily') -eq $true)
Check 'bloat: CrossDevice removed' ((Test-BloatAppx 'MicrosoftWindows.CrossDevice') -eq $true)
Check 'bloat: Copilot Provider removed' ((Test-BloatAppx 'Microsoft.Windows.Ai.Copilot.Provider') -eq $true)
Check 'bloat: WindowsCopilot removed' ((Test-BloatAppx 'Microsoft.WindowsCopilot') -eq $true)
Check 'bloat: AI Hub removed' ((Test-BloatAppx 'Microsoft.Windows.AIHub') -eq $true)
Check 'bloat: M365 Companions removed' ((Test-BloatAppx 'Microsoft.M365Companions') -eq $true)
Check 'bloat: PC Manager removed' ((Test-BloatAppx 'Microsoft.PCManager') -eq $true -and (Test-BloatAppx 'Microsoft.MicrosoftPCManager') -eq $true)
Check 'bloat: Widgets packages removed' ((Test-BloatAppx 'MicrosoftWindows.Client.WebExperience') -eq $true -and (Test-BloatAppx 'Microsoft.StartExperiencesApp') -eq $true -and (Test-BloatAppx 'Microsoft.WidgetsPlatformRuntime') -eq $true)
Check 'bloat: Whiteboard removed' ((Test-BloatAppx 'Microsoft.Whiteboard') -eq $true)
Check 'bloat: Network Speed Test removed' ((Test-BloatAppx 'Microsoft.NetworkSpeedTest') -eq $true)
Check 'bloat: Bing Translator and Travel removed' ((Test-BloatAppx 'Microsoft.BingTranslator') -eq $true -and (Test-BloatAppx 'Microsoft.BingTravel') -eq $true)
Check 'bloat: legacy 3D Builder removed' ((Test-BloatAppx 'Microsoft.3DBuilder') -eq $true)
Check 'bloat: QuickAssist kept' ((Test-BloatAppx 'MicrosoftCorporationII.QuickAssist') -eq $false)
Check 'bloat: Xbox Identity Provider kept' ((Test-BloatAppx 'Microsoft.XboxIdentityProvider') -eq $false)
Check 'bloat: Windows Store kept' ((Test-BloatAppx 'Microsoft.WindowsStore') -eq $false)
Check 'bloat: GamingApp (Xbox) kept' ((Test-BloatAppx 'Microsoft.GamingApp') -eq $false)
Check 'bloat: XboxGamingOverlay kept' ((Test-BloatAppx 'Microsoft.XboxGamingOverlay') -eq $false)
Check 'bloat: Photos kept' ((Test-BloatAppx 'Microsoft.Windows.Photos') -eq $false)
Check 'bloat: Windows Terminal kept' ((Test-BloatAppx 'Microsoft.WindowsTerminal') -eq $false)
Check 'bloat: work Teams (MSTeams) kept' ((Test-BloatAppx 'MSTeams') -eq $false -and (Test-BloatAppx 'MSTeams_8wekyb3d8bbwe') -eq $false)
Check 'bloat: old consumer Teams removed' ((Test-BloatAppx 'MicrosoftTeams') -eq $true)

# ---- 6b. Add-NvidiaTelemetryTasks ----
$taskList = [ordered]@{}
$addedNv = Add-NvidiaTelemetryTasks -TaskTrim $taskList -Tasks @(
    [pscustomobject]@{ TaskName = 'NvTmRep_{B2FE1952-0186-46C3-BAEC-A80AA35AC5B8}' },
    [pscustomobject]@{ TaskName = 'NvTmMon_{B2FE1952-0186-46C3-BAEC-A80AA35AC5B8}' },
    [pscustomobject]@{ TaskName = 'NvTmRepOnLogon_{B2FE1952-0186-46C3-BAEC-A80AA35AC5B8}' },
    [pscustomobject]@{ TaskName = 'NvProfileUpdaterDaily_{B2FE1952-0186-46C3-BAEC-A80AA35AC5B8}' },
    [pscustomobject]@{ TaskName = 'NVIDIA GeForce Experience SelfUpdate_{B2FE1952-0186-46C3-BAEC-A80AA35AC5B8}' },
    [pscustomobject]@{ TaskName = 'NvTmCR_1234' },
    [pscustomobject]@{ TaskName = '' }
)
Check 'nv: only NvTmRep/NvTmMon/NvTmCR added (4)' ($addedNv -eq 4 -and $taskList.Count -eq 4)
Check 'nv: keys have root path prefix' ($taskList.Contains('\NvTmRep_{B2FE1952-0186-46C3-BAEC-A80AA35AC5B8}') -and $taskList.Contains('\NvTmMon_{B2FE1952-0186-46C3-BAEC-A80AA35AC5B8}') -and $taskList.Contains('\NvTmCR_1234'))
Check 'nv: NvTmRepOnLogon included (telemetry)' ($taskList.Contains('\NvTmRepOnLogon_{B2FE1952-0186-46C3-BAEC-A80AA35AC5B8}'))
Check 'nv: NvProfileUpdater and SelfUpdate untouched' (-not $taskList.Contains('\NvProfileUpdaterDaily_{B2FE1952-0186-46C3-BAEC-A80AA35AC5B8}') -and -not $taskList.Contains('\NVIDIA GeForce Experience SelfUpdate_{B2FE1952-0186-46C3-BAEC-A80AA35AC5B8}'))
$addedNv2 = Add-NvidiaTelemetryTasks -TaskTrim $taskList -Tasks @([pscustomobject]@{ TaskName = 'NvTmCR_1234' })
Check 'nv: duplicate not added twice' ($addedNv2 -eq 0 -and $taskList.Count -eq 4)
$taskList['\NvTmMon_keep'] = 'old'
$addedNv3 = Add-NvidiaTelemetryTasks -TaskTrim $taskList -Tasks @([pscustomobject]@{ TaskName = 'NvTmMon_keep' })
Check 'nv: existing entry not overwritten' ($addedNv3 -eq 0 -and $taskList['\NvTmMon_keep'] -eq 'old' -and $taskList.Count -eq 5)
Check 'nv: null/empty task list safe' ((Add-NvidiaTelemetryTasks -TaskTrim ([ordered]@{}) -Tasks @()) -eq 0 -and (Add-NvidiaTelemetryTasks -TaskTrim ([ordered]@{}) -Tasks $null) -eq 0)

# ---- 6c. Select-HpTelemetryServices ----
$hpSvcSamples = @(
    [pscustomobject]@{ Name = 'HpTouchpointAnalyticsService'; DisplayName = 'HP Touchpoint Analytics Service' },
    [pscustomobject]@{ Name = 'hpLHAgent'; DisplayName = 'HP Insights' },
    [pscustomobject]@{ Name = 'WXPInsightsAnalytics'; DisplayName = 'HP Insights Analytics' },
    [pscustomobject]@{ Name = 'CustomAnalytics'; DisplayName = 'HP Insights Analytics' },
    [pscustomobject]@{ Name = 'HPInsightsAgent'; DisplayName = 'HP Insights Agent' },
    [pscustomobject]@{ Name = 'HPInsightsAnalytics'; DisplayName = 'HP analytiikka' },
    [pscustomobject]@{ Name = 'LegacyInsights'; DisplayName = 'HP Insights' },
    [pscustomobject]@{ Name = 'HPAppHelperCap'; DisplayName = 'HP App Helper HSA Service' },
    [pscustomobject]@{ Name = 'HPOmenHSA'; DisplayName = 'HP Omen HSA Service' },
    [pscustomobject]@{ Name = 'HP System Info HSA Service'; DisplayName = 'HP System Info HSA Service' },
    [pscustomobject]@{ Name = 'DiagTrack'; DisplayName = 'Connected User Experiences and Telemetry' },
    [pscustomobject]@{ Name = 'Spooler'; DisplayName = 'Print Spooler' },
    [pscustomobject]@{ Name = ''; DisplayName = 'HP Touchpoint Analytics' },
    $null
)
$hpSel = @(Select-HpTelemetryServices -Services $hpSvcSamples)
Check 'hp svc: selects telemetry services (7)' ($hpSel.Count -eq 7)
Check 'hp svc: touchpoint, legacy insights and analytics picked' ($hpSel -contains 'HpTouchpointAnalyticsService' -and $hpSel -contains 'hpLHAgent' -and $hpSel -contains 'WXPInsightsAnalytics' -and $hpSel -contains 'CustomAnalytics' -and $hpSel -contains 'HPInsightsAgent' -and $hpSel -contains 'HPInsightsAnalytics' -and $hpSel -contains 'LegacyInsights')
Check 'hp svc: HSA / OMEN / Windows services untouched' (-not (@($hpSel | Where-Object { $_ -match 'HPAppHelperCap|HPOmen|System Info|DiagTrack|Spooler' }).Count -gt 0))
Check 'hp svc: empty / null safe' ((@(Select-HpTelemetryServices -Services @()).Count -eq 0) -and (@(Select-HpTelemetryServices -Services $null).Count -eq 0))
Check 'hp svc: duplicate name added once (case-insensitive)' ((@(Select-HpTelemetryServices -Services @([pscustomobject]@{ Name = 'hpLHAgent'; DisplayName = 'x' }, [pscustomobject]@{ Name = 'HPLHAGENT'; DisplayName = 'y' }, [pscustomobject]@{ Name = 'hpLHAgent'; DisplayName = 'z' }))).Count -eq 1)

# ---- 6d. HP-telemetriasilmukka Set-ServiceStartin läpi (mokit) ----
$script:MockSvc = @(
    [pscustomobject]@{ Name = 'HpTouchpointAnalyticsService'; DisplayName = 'HP Touchpoint Analytics Service'; Status = 'Running' },
    [pscustomobject]@{ Name = 'HPInsightsAgent'; DisplayName = 'HP Insights Agent'; Status = 'Running' },
    [pscustomobject]@{ Name = 'HPAppHelperCap'; DisplayName = 'HP App Helper HSA Service'; Status = 'Running' },
    [pscustomobject]@{ Name = 'Spooler'; DisplayName = 'Print Spooler'; Status = 'Running' }
)
function Get-Service {
    [CmdletBinding()]
    param([Parameter(Position = 0)][string]$Name)
    if ($Name) { return @($script:MockSvc | Where-Object { $_.Name -eq $Name }) }
    return @($script:MockSvc)
}
function Stop-Service {
    [CmdletBinding()]
    param([Parameter(Position = 0)][string]$Name, [switch]$Force)
    foreach ($ms in @($script:MockSvc)) { if ($ms.Name -eq $Name) { $ms.Status = 'Stopped' } }
}
$script:AuditOnly = $false
$script:ServicesDisabled = @{}
$script:Log.Clear(); $script:SetRegCalls.Clear(); $script:Changed = 0
$hpLoopNames = @(Select-HpTelemetryServices -Services @(Get-Service -ErrorAction SilentlyContinue))
Check 'hp svc loop: Get-Service scan finds the 2 telemetry services' ($hpLoopNames.Count -eq 2 -and $hpLoopNames -contains 'HpTouchpointAnalyticsService' -and $hpLoopNames -contains 'HPInsightsAgent')
foreach ($hn in $hpLoopNames) { Set-ServiceStart -Name $hn -Start 4 -Why 'HP:n telemetria (testi)' -Stop }
$hpStart1 = Get-RegRaw -Path 'HKLM:\SYSTEM\CurrentControlSet\Services\HpTouchpointAnalyticsService' -Name 'Start'
$hpStart2 = Get-RegRaw -Path 'HKLM:\SYSTEM\CurrentControlSet\Services\HPInsightsAgent' -Name 'Start'
Check 'hp svc loop: both written Start=4 and recorded for RESTORE' ($hpStart1.Value -eq 4 -and $hpStart2.Value -eq 4 -and $script:ServicesDisabled.ContainsKey('HpTouchpointAnalyticsService') -and $script:ServicesDisabled.ContainsKey('HPInsightsAgent') -and $script:ServicesDisabled['HpTouchpointAnalyticsService'].WasRunning -eq $true)
Check 'hp svc loop: services stopped' (@($script:MockSvc | Where-Object { $_.Name -in @('HpTouchpointAnalyticsService','HPInsightsAgent') -and $_.Status -eq 'Stopped' }).Count -eq 2)
Check 'hp svc loop: HSA and Spooler untouched' (-not $script:ServicesDisabled.ContainsKey('HPAppHelperCap') -and -not $script:ServicesDisabled.ContainsKey('Spooler') -and @($script:MockSvc | Where-Object { $_.Name -in @('HPAppHelperCap','Spooler') -and $_.Status -eq 'Running' }).Count -eq 2)

# ---- 6e. Taustasovellukset: valinta, estolista ja estotunnistus ----
$bgaSel = @(Select-BackgroundAppEntries -Keys @(
    [pscustomobject]@{ PSChildName = 'Microsoft.Windows.Photos_8wekyb3d8bbwe' },
    [pscustomobject]@{ PSChildName = 'Microsoft.ZuneMusic_8wekyb3d8bbwe' },
    [pscustomobject]@{ PSChildName = 'Microsoft.Windows.Photos_8wekyb3d8bbwe' },
    [pscustomobject]@{ PSChildName = '' },
    'Microsoft.BingWeather_8wekyb3d8bbwe',
    $null
))
Check 'bg entries: objects and strings selected (3)' ($bgaSel.Count -eq 3 -and $bgaSel -contains 'Microsoft.Windows.Photos_8wekyb3d8bbwe' -and $bgaSel -contains 'Microsoft.ZuneMusic_8wekyb3d8bbwe' -and $bgaSel -contains 'Microsoft.BingWeather_8wekyb3d8bbwe')
Check 'bg entries: duplicate/empty/null skipped' ($bgaSel.Count -eq 3)
Check 'bg entries: empty / null input safe' ((@(Select-BackgroundAppEntries -Keys @()).Count -eq 0) -and (@(Select-BackgroundAppEntries -Keys $null).Count -eq 0))

$bgaDeny = @(Get-BackgroundAppDenyList)
Check 'bg deny: list has 80+ unique package family names' ($bgaDeny.Count -ge 80 -and @($bgaDeny | Select-Object -Unique).Count -eq $bgaDeny.Count -and @($bgaDeny | Where-Object { $_ -notmatch '_[a-z0-9]{13}$' }).Count -eq 0)
Check 'bg deny: contains known bloat apps' (($bgaDeny -contains 'Microsoft.BingNews_8wekyb3d8bbwe') -and ($bgaDeny -contains 'Microsoft.WindowsFeedbackHub_8wekyb3d8bbwe') -and ($bgaDeny -contains 'Microsoft.YourPhone_8wekyb3d8bbwe') -and ($bgaDeny -contains 'Microsoft.Copilot_8wekyb3d8bbwe') -and ($bgaDeny -contains 'MicrosoftWindows.Client.WebExperience_cw5n1h2txyewy') -and ($bgaDeny -contains 'Microsoft.XboxApp_8wekyb3d8bbwe') -and ($bgaDeny -contains 'Clipchamp.Clipchamp_yxz26nhyzhsrt'))
$bgaKeep = @('Microsoft.WindowsStore_8wekyb3d8bbwe', 'Microsoft.DesktopAppInstaller_8wekyb3d8bbwe', 'Microsoft.ScreenSketch_8wekyb3d8bbwe', 'Microsoft.Paint_8wekyb3d8bbwe', 'Microsoft.WindowsTerminal_8wekyb3d8bbwe')
$bgaKeepBad = @($bgaKeep | Where-Object { $bgaDeny -contains $_ })
Check 'bg deny: Store, App Installer, Snipping Tool, Paint, Terminal not on deny list' ($bgaKeepBad.Count -eq 0)
if ($bgaKeepBad.Count -gt 0) { Write-Host ('  denied essentials: ' + ($bgaKeepBad -join ', ')) -ForegroundColor Red }
$bgaMustDeny = @(
    'Microsoft.GamingApp_8wekyb3d8bbwe', 'Microsoft.GamingServices_8wekyb3d8bbwe', 'Microsoft.XboxIdentityProvider_8wekyb3d8bbwe',
    'Microsoft.XboxGamingOverlay_8wekyb3d8bbwe', 'Microsoft.XboxGameOverlay_8wekyb3d8bbwe', 'Microsoft.Xbox.TCUI_8wekyb3d8bbwe', 'Microsoft.XboxSpeechToTextOverlay_8wekyb3d8bbwe',
    'Microsoft.Windows.Photos_8wekyb3d8bbwe', 'Microsoft.WindowsCamera_8wekyb3d8bbwe', 'Microsoft.WindowsNotepad_8wekyb3d8bbwe', 'Microsoft.WindowsCalculator_8wekyb3d8bbwe',
    'Microsoft.SecHealthUI_8wekyb3d8bbwe', 'MicrosoftCorporationII.QuickAssist_8wekyb3d8bbwe', 'MSTeams_8wekyb3d8bbwe',
    'Microsoft.Windows.ShellExperienceHost_cw5n1h2txyewy', 'Microsoft.Windows.StartMenuExperienceHost_cw5n1h2txyewy', 'Microsoft.Windows.Search_cw5n1h2txyewy', 'MicrosoftWindows.Client.CBS_cw5n1h2txyewy',
    'Microsoft.VCLibs.140.00_8wekyb3d8bbwe', 'Microsoft.VCLibs.140.00.UWPDesktop_8wekyb3d8bbwe', 'Microsoft.NET.Native.Framework.2.2_8wekyb3d8bbwe', 'Microsoft.NET.Native.Runtime.2.2_8wekyb3d8bbwe', 'Microsoft.UI.Xaml.2.7_8wekyb3d8bbwe', 'Microsoft.UI.Xaml.2.8_8wekyb3d8bbwe',
    'Microsoft.AV1VideoExtension_8wekyb3d8bbwe', 'Microsoft.HEVCVideoExtension_8wekyb3d8bbwe', 'Microsoft.HEIFImageExtension_8wekyb3d8bbwe', 'Microsoft.VP9VideoExtensions_8wekyb3d8bbwe', 'Microsoft.WebMediaExtensions_8wekyb3d8bbwe', 'Microsoft.WebpImageExtension_8wekyb3d8bbwe', 'Microsoft.RawImageExtension_8wekyb3d8bbwe', 'Microsoft.MPEG2VideoExtension_8wekyb3d8bbwe',
    'AD2F1837.OMENCommandCenter_v10z8vjag6ke6', 'AD2F1837.HPHotkey_v10z8vjag6ke6', 'AD2F1837.HPSystemEventUtility_v10z8vjag6ke6', 'AD2F1837.HPPCHardwareDiagnosticsWindows_v10z8vjag6ke6'
)
$bgaMustBad = @($bgaMustDeny | Where-Object { -not (Test-BackgroundAppDenied -Name $_ -DenyList $bgaDeny) })
Check 'bg denied: Xbox/Game Pass, built-in apps, shell/start/search, frameworks, codecs, MSTeams, Quick Assist and HP apps (36)' ($bgaMustDeny.Count -eq 36 -and $bgaMustBad.Count -eq 0)
if ($bgaMustBad.Count -gt 0) { Write-Host ('  not denied: ' + ($bgaMustBad -join ', ')) -ForegroundColor Red }
Check 'bg denied: exact deny entry' (Test-BackgroundAppDenied -Name 'Microsoft.BingNews_8wekyb3d8bbwe' -DenyList $bgaDeny)
Check 'bg denied: !App suffix and case ignored' ((Test-BackgroundAppDenied -Name 'microsoft.bingnews_8wekyb3d8bbwe!App' -DenyList $bgaDeny) -and (Test-BackgroundAppDenied -Name 'MICROSOFT.WINDOWSFEEDBACKHUB_8WEKYB3D8BBWE' -DenyList $bgaDeny))
Check 'bg denied: HP bloat app denied via Test-HpBloatApp' ((Test-BackgroundAppDenied -Name 'AD2F1837.HPSupportAssistant_v10z8vjag6ke6!App' -DenyList $bgaDeny) -and (Test-BackgroundAppDenied -Name 'AD2F1837.myHP_v10z8vjag6ke6' -DenyList $bgaDeny))
Check 'bg denied: HP OMEN Gaming Hub / Hotkey / System Event Utility / Diagnostics denied even with !App' ((Test-BackgroundAppDenied -Name 'AD2F1837.OMENCommandCenter_v10z8vjag6ke6!App' -DenyList $bgaDeny) -and (Test-BackgroundAppDenied -Name 'AD2F1837.HPHotkey_v10z8vjag6ke6' -DenyList $bgaDeny) -and (Test-BackgroundAppDenied -Name 'AD2F1837.HPSystemEventUtility_v10z8vjag6ke6' -DenyList $bgaDeny) -and (Test-BackgroundAppDenied -Name 'AD2F1837.HPPCHardwareDiagnosticsWindows_v10z8vjag6ke6' -DenyList $bgaDeny))
Check 'bg denied: requested apps denied with !App suffix' ((Test-BackgroundAppDenied -Name 'Microsoft.GamingApp_8wekyb3d8bbwe!App' -DenyList $bgaDeny) -and (Test-BackgroundAppDenied -Name 'MSTeams_8wekyb3d8bbwe!MSTeams' -DenyList $bgaDeny) -and (Test-BackgroundAppDenied -Name 'Microsoft.Windows.Photos_8wekyb3d8bbwe!App' -DenyList $bgaDeny) -and (Test-BackgroundAppDenied -Name 'Microsoft.Windows.StartMenuExperienceHost_cw5n1h2txyewy!App' -DenyList $bgaDeny))
Check 'bg denied: Store and App Installer not denied even with !App' (-not (Test-BackgroundAppDenied -Name 'Microsoft.WindowsStore_8wekyb3d8bbwe!App' -DenyList $bgaDeny) -and -not (Test-BackgroundAppDenied -Name 'Microsoft.DesktopAppInstaller_8wekyb3d8bbwe!App' -DenyList $bgaDeny))
Check 'bg denied: empty/unknown/empty-list safe' (-not (Test-BackgroundAppDenied -Name '' -DenyList $bgaDeny) -and -not (Test-BackgroundAppDenied -Name $null -DenyList $bgaDeny) -and -not (Test-BackgroundAppDenied -Name 'Some.UnknownApp_abc' -DenyList $bgaDeny) -and -not (Test-BackgroundAppDenied -Name 'Microsoft.BingNews_8wekyb3d8bbwe' -DenyList @()))

# ---- 6e2. Set-BackgroundAppState (mokit): estä vain estolista, käyttäjän valinnat säilyvät ----
$script:Log.Clear(); $script:SetRegCalls.Clear(); $script:Changed = 0; $script:AuditOnly = $false
$bgaWarns = New-Object System.Collections.Generic.List[string]
$bgaWarnCb = { param([string]$m) $bgaWarns.Add($m) | Out-Null }
$bgaDenyT = @('Microsoft.BingNews_8wekyb3d8bbwe', 'Microsoft.WindowsFeedbackHub_8wekyb3d8bbwe')
$bgaRootA = 'HKCU:\Software\VictusTest\BgaA'
Set-MockReg -Path "$bgaRootA\Microsoft.BingNews_8wekyb3d8bbwe" -Name 'Disabled' -Value 1
Set-MockReg -Path "$bgaRootA\Microsoft.BingNews_8wekyb3d8bbwe" -Name 'DisabledByUser' -Value 1
Set-MockReg -Path "$bgaRootA\Microsoft.ZuneMusic_8wekyb3d8bbwe" -Name 'Disabled' -Value 1
Set-MockReg -Path "$bgaRootA\Microsoft.ZuneMusic_8wekyb3d8bbwe" -Name 'DisabledByUser' -Value 1
Set-MockReg -Path "$bgaRootA\Microsoft.WindowsStore_8wekyb3d8bbwe" -Name 'Disabled' -Value 0
Set-MockReg -Path "$bgaRootA\Microsoft.WindowsStore_8wekyb3d8bbwe" -Name 'DisabledByUser' -Value 0
$bgaKeysA = @(
    [pscustomobject]@{ PSChildName = 'Microsoft.BingNews_8wekyb3d8bbwe' },
    [pscustomobject]@{ PSChildName = 'Microsoft.ZuneMusic_8wekyb3d8bbwe' },
    [pscustomobject]@{ PSChildName = 'Microsoft.WindowsStore_8wekyb3d8bbwe' },
    [pscustomobject]@{ PSChildName = 'Microsoft.WindowsFeedbackHub_8wekyb3d8bbwe!App' },
    [pscustomobject]@{ PSChildName = 'Microsoft.BingNews_8wekyb3d8bbwe' },
    [pscustomobject]@{ PSChildName = '' },
    $null
)
# 1. ajo ILMAN -ResetNonDenied: estolista estetään, mutta käyttäjän oma estämä ZuneMusic saa jäädä
$bgaStats = Set-BackgroundAppState -Root $bgaRootA -DenyList $bgaDenyT -EnsureDenyKeys -Keys $bgaKeysA -OnWarning $bgaWarnCb
$bgaCalls = @($script:SetRegCalls | Where-Object { $_.Path -like "$bgaRootA\*" })
$bgaBingD = Get-RegRaw -Path "$bgaRootA\Microsoft.BingNews_8wekyb3d8bbwe" -Name 'Disabled'
$bgaFbU = Get-RegRaw -Path "$bgaRootA\Microsoft.WindowsFeedbackHub_8wekyb3d8bbwe!App" -Name 'DisabledByUser'
$bgaZuneD = Get-RegRaw -Path "$bgaRootA\Microsoft.ZuneMusic_8wekyb3d8bbwe" -Name 'Disabled'
$bgaZuneU = Get-RegRaw -Path "$bgaRootA\Microsoft.ZuneMusic_8wekyb3d8bbwe" -Name 'DisabledByUser'
$bgaStoreCalls = @($script:SetRegCalls | Where-Object { $_.Path -eq "$bgaRootA\Microsoft.WindowsStore_8wekyb3d8bbwe" })
$bgaZuneCalls = @($script:SetRegCalls | Where-Object { $_.Path -eq "$bgaRootA\Microsoft.ZuneMusic_8wekyb3d8bbwe" })
Check 'bg state: stats blocked=2, allowed=0, created=0 (base-name dedupe for !App)' ($bgaStats.Blocked -eq 2 -and $bgaStats.Allowed -eq 0 -and $bgaStats.Created -eq 0 -and $bgaStats.Errors -eq 0 -and -not $bgaStats.ReadFailed)
Check 'bg state: denied apps x 2 values = 4 calls, all DWord' ($bgaCalls.Count -eq 4 -and @($bgaCalls | Where-Object { $_.Type -ne 'DWord' }).Count -eq 0)
Check 'bg state: denied apps get Disabled=1 + DisabledByUser=1 (also !App key)' ($bgaBingD.Value -eq 1 -and $bgaFbU.Value -eq 1)
Check 'bg state: user-blocked non-denied app untouched without -ResetNonDenied' ($bgaZuneCalls.Count -eq 0 -and $bgaZuneD.Value -eq 1 -and $bgaZuneU.Value -eq 1)
Check 'bg state: already allowed app untouched (no writes)' ($bgaStoreCalls.Count -eq 0)
Check 'bg state: no warnings' ($bgaWarns.Count -eq 0)
# 2. ajo -ResetNonDenied-lipulla (vanhan kaikki estävän tilan kertaluonteinen siivous): ZuneMusic palautuu
$script:SetRegCalls.Clear()
$bgaStatsR = Set-BackgroundAppState -Root $bgaRootA -DenyList $bgaDenyT -EnsureDenyKeys -ResetNonDenied -Keys $bgaKeysA -OnWarning $bgaWarnCb
$bgaZuneD2 = Get-RegRaw -Path "$bgaRootA\Microsoft.ZuneMusic_8wekyb3d8bbwe" -Name 'Disabled'
$bgaZuneU2 = Get-RegRaw -Path "$bgaRootA\Microsoft.ZuneMusic_8wekyb3d8bbwe" -Name 'DisabledByUser'
Check 'bg state: -ResetNonDenied resets non-denied app to 0/0 (allowed=1)' ($bgaStatsR.Allowed -eq 1 -and $bgaStatsR.Blocked -eq 2 -and $bgaZuneD2.Value -eq 0 -and $bgaZuneU2.Value -eq 0)
# 3. käyttäjä estää ZuneMusicin itse uudelleen; seuraava ajo ilman -ResetNonDenied ei koske siihen
Set-MockReg -Path "$bgaRootA\Microsoft.ZuneMusic_8wekyb3d8bbwe" -Name 'Disabled' -Value 1
Set-MockReg -Path "$bgaRootA\Microsoft.ZuneMusic_8wekyb3d8bbwe" -Name 'DisabledByUser' -Value 1
$script:SetRegCalls.Clear()
$bgaStatsKeep = Set-BackgroundAppState -Root $bgaRootA -DenyList $bgaDenyT -EnsureDenyKeys -Keys $bgaKeysA -OnWarning $bgaWarnCb
$bgaZuneD3 = Get-RegRaw -Path "$bgaRootA\Microsoft.ZuneMusic_8wekyb3d8bbwe" -Name 'Disabled'
$bgaZuneU3 = Get-RegRaw -Path "$bgaRootA\Microsoft.ZuneMusic_8wekyb3d8bbwe" -Name 'DisabledByUser'
Check 'bg state: second run preserves user-disabled app (no reset)' ($bgaStatsKeep.Allowed -eq 0 -and $bgaZuneD3.Value -eq 1 -and $bgaZuneU3.Value -eq 1 -and @($script:SetRegCalls | Where-Object { $_.Path -eq "$bgaRootA\Microsoft.ZuneMusic_8wekyb3d8bbwe" }).Count -eq 0)
# 4. puuttuvat estolistan avaimet luodaan -EnsureDenyKeys-lipulla
$script:SetRegCalls.Clear()
$bgaRootB = 'HKCU:\Software\VictusTest\BgaB'
$bgaStats2 = Set-BackgroundAppState -Root $bgaRootB -DenyList $bgaDenyT -EnsureDenyKeys -Keys @([pscustomobject]@{ PSChildName = 'Microsoft.WindowsStore_8wekyb3d8bbwe' }) -OnWarning $bgaWarnCb
$bgaNewBing = Get-RegRaw -Path "$bgaRootB\Microsoft.BingNews_8wekyb3d8bbwe" -Name 'Disabled'
$bgaNewFb = Get-RegRaw -Path "$bgaRootB\Microsoft.WindowsFeedbackHub_8wekyb3d8bbwe" -Name 'DisabledByUser'
Check 'bg state: missing deny keys created when EnsureDenyKeys (2)' ($bgaStats2.Created -eq 2 -and $bgaStats2.Blocked -eq 0 -and $bgaStats2.Allowed -eq 0 -and $bgaNewBing.Value -eq 1 -and $bgaNewFb.Value -eq 1 -and $script:SetRegCalls.Count -eq 4)
# 5. tyhjä lista ja puuttuva juuri
$script:SetRegCalls.Clear()
$bgaRootC = 'HKCU:\Software\VictusTest\BgaC'
$bgaStats3 = Set-BackgroundAppState -Root $bgaRootC -DenyList $bgaDenyT -Keys @() -OnWarning $bgaWarnCb
Check 'bg state: empty list without EnsureDenyKeys -> 0 calls' ($bgaStats3.Blocked -eq 0 -and $bgaStats3.Allowed -eq 0 -and $bgaStats3.Created -eq 0 -and $script:SetRegCalls.Count -eq 0)
$bgaStats4 = Set-BackgroundAppState -Root $bgaRootC -DenyList $bgaDenyT -EnsureDenyKeys -Keys @() -OnWarning $bgaWarnCb
Check 'bg state: empty list + EnsureDenyKeys -> creates both deny keys' ($bgaStats4.Created -eq 2 -and $bgaStats4.Errors -eq 0)
$bgaMissing = Join-Path ([System.IO.Path]::GetTempPath()) ('victus-missing-bga-' + [Guid]::NewGuid().ToString('N'))
$bgaStats5 = Set-BackgroundAppState -Root $bgaMissing -DenyList $bgaDenyT -ResetNonDenied -OnWarning $bgaWarnCb
Check 'bg state: missing root -> empty stats, no warnings' ($bgaStats5.Blocked -eq 0 -and $bgaStats5.Allowed -eq 0 -and $bgaStats5.Created -eq 0 -and -not $bgaStats5.ReadFailed -and $bgaWarns.Count -eq 0)

# ---- 6f. Ohman: julkaisuasetan valinta ja SHA-256 ----
$relOk = [pscustomobject]@{ tag_name = 'v1.5.2'; assets = @(
    [pscustomobject]@{ name = 'Ohman.exe'; browser_download_url = 'https://github.com/P4R1H/ohman/releases/download/v1.5.2/Ohman.exe'; digest = 'sha256:2CE3A77BB3D37264B126EB93C317253104031A816A7A1988679E17E78CD986D0' },
    [pscustomobject]@{ name = 'ohman-linux.tar.gz'; browser_download_url = 'https://github.com/P4R1H/ohman/releases/download/v1.5.2/ohman-linux.tar.gz'; digest = 'sha256:aaaa' }
) }
$ohSel = Select-OhmanAsset -Release $relOk
Check 'ohman: selects Ohman.exe, normalizes sha256, keeps tag' ($ohSel -and $ohSel.Url -eq 'https://github.com/P4R1H/ohman/releases/download/v1.5.2/Ohman.exe' -and $ohSel.Sha256 -eq '2ce3a77bb3d37264b126eb93c317253104031a816a7a1988679e17e78cd986d0' -and $ohSel.Tag -eq 'v1.5.2')
$relBadUrl = [pscustomobject]@{ tag_name = 'v1'; assets = @([pscustomobject]@{ name = 'Ohman.exe'; browser_download_url = 'https://evil.example/P4R1H/ohman/Ohman.exe'; digest = ('sha256:' + ('a' * 64)) }) }
Check 'ohman: untrusted URL rejected' ($null -eq (Select-OhmanAsset -Release $relBadUrl))
$relNoHash = [pscustomobject]@{ tag_name = 'v1'; assets = @([pscustomobject]@{ name = 'Ohman.exe'; browser_download_url = 'https://github.com/P4R1H/ohman/releases/download/v1/Ohman.exe'; digest = '' }) }
Check 'ohman: missing digest rejected' ($null -eq (Select-OhmanAsset -Release $relNoHash))
$relNoAsset = [pscustomobject]@{ tag_name = 'v1'; assets = @([pscustomobject]@{ name = 'Other.exe'; browser_download_url = 'https://github.com/P4R1H/ohman/releases/download/v1/Other.exe'; digest = ('sha256:' + ('b' * 64)) }) }
Check 'ohman: wrong asset name rejected' ($null -eq (Select-OhmanAsset -Release $relNoAsset))
Check 'ohman: null / empty release safe' ($null -eq (Select-OhmanAsset -Release $null) -and $null -eq (Select-OhmanAsset -Release ([pscustomobject]@{ tag_name = 'x'; assets = @() })))
$shaTmp = Join-Path ([System.IO.Path]::GetTempPath()) ('victus-sha-' + [Guid]::NewGuid().ToString('N') + '.txt')
$shaVal = ''
try {
    [System.IO.File]::WriteAllText($shaTmp, 'abc')
    $shaVal = Get-FileSha256Hex -Path $shaTmp
} finally { Remove-Item -LiteralPath $shaTmp -Force -ErrorAction SilentlyContinue }
Check 'ohman: Get-FileSha256Hex known vector (abc)' ($shaVal -eq 'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad')

# ---- 6g. Brave: asennuksen tunnistus, allekirjoituksen varmistus, prosessitavoite ja -vihjeet ----
# Hermeettinen Test-Path-mock: tulokset eivät riipu siitä, onko Brave oikeasti asennettu.
$script:BraveMockPath = $null
function Test-Path {
    param([string]$LiteralPath, [string]$Path)
    $target = if ($LiteralPath) { $LiteralPath } else { $Path }
    return [bool]($script:BraveMockPath -and $target -eq $script:BraveMockPath)
}
$script:UninstallEntries = @(
    [pscustomobject]@{ DisplayName = 'Notepad++'; DisplayVersion = '8.8' },
    [pscustomobject]@{ DisplayName = 'Brave Nightly'; DisplayVersion = '1.0' }
)
Check 'brave: nightly-only / unrelated entries are not stable Brave' (-not (Test-BraveInstalled))
$script:UninstallEntries = @([pscustomobject]@{ DisplayName = 'Brave'; DisplayVersion = '1.101.68' })
Check 'brave: uninstall entry "Brave" detected' (Test-BraveInstalled)
$script:UninstallEntries = @([pscustomobject]@{ DisplayName = 'Brave Browser'; DisplayVersion = '1.101.68' })
Check 'brave: uninstall entry "Brave Browser" detected' (Test-BraveInstalled)
$script:UninstallEntries = @([pscustomobject]@{ DisplayName = 'Braveheart Tool' }, [pscustomobject]@{ DisplayName = '' }, $null)
Check 'brave: unrelated / empty / null entries ignored' (-not (Test-BraveInstalled))
$script:UninstallEntries = @([pscustomobject]@{ DisplayName = 'Notepad++'; DisplayVersion = '8.8' })
foreach ($bp in @(
    "$env:ProgramFiles\BraveSoftware\Brave-Browser\Application\brave.exe",
    "${env:ProgramFiles(x86)}\BraveSoftware\Brave-Browser\Application\brave.exe",
    "$env:LOCALAPPDATA\BraveSoftware\Brave-Browser\Application\brave.exe"
)) {
    $script:BraveMockPath = $bp
    Check ("brave: installed exe path detected ({0})" -f $bp) (Test-BraveInstalled)
}
$script:BraveMockPath = $null
$script:UninstallEntries = @()
Remove-Item Function:\Test-Path -ErrorAction SilentlyContinue

$script:AuthSigStatus = 'Valid'; $script:AuthSigSubject = 'CN=Brave Software, Inc., O=Brave Software, Inc., L=San Francisco'
$script:AuthSigThrow = $false
function Get-AuthenticodeSignature {
    param([string]$FilePath)
    if ($script:AuthSigThrow) { throw 'mock signature failure' }
    return [pscustomobject]@{ Status = $script:AuthSigStatus; SignerCertificate = [pscustomobject]@{ Subject = $script:AuthSigSubject } }
}
Check 'brave: valid Brave Software signature accepted' (Test-BraveInstallerSignature -Path 'C:\x\BraveBrowserStandaloneSetup.exe')
$script:AuthSigSubject = 'CN=Evil Corp, O=Evil Corp'
Check 'brave: wrong signer rejected' (-not (Test-BraveInstallerSignature -Path 'C:\x\BraveBrowserStandaloneSetup.exe'))
$script:AuthSigSubject = 'CN=Brave Software, Inc.'
$script:AuthSigStatus = 'NotSigned'
Check 'brave: invalid signature status rejected' (-not (Test-BraveInstallerSignature -Path 'C:\x\BraveBrowserStandaloneSetup.exe'))
$script:AuthSigStatus = 'Valid'; $script:AuthSigThrow = $true
Check 'brave: signature check error is safe (false)' (-not (Test-BraveInstallerSignature -Path 'C:\x\BraveBrowserStandaloneSetup.exe'))
$script:AuthSigThrow = $false

$pl52 = Get-ProcessLimitStatus -Summary ([pscustomobject]@{ Count = 52 }) -Limit 80
Check 'process limit: 52/80 OK' ($pl52.Ok -and $pl52.Over -eq 0 -and $pl52.Count -eq 52 -and $pl52.Limit -eq 80)
Check 'process limit: exactly 80 OK' ((Get-ProcessLimitStatus -Summary ([pscustomobject]@{ Count = 80 }) -Limit 80).Ok)
$pl81 = Get-ProcessLimitStatus -Summary ([pscustomobject]@{ Count = 81 }) -Limit 80
Check 'process limit: 81/80 over by 1 and not OK' (-not $pl81.Ok -and $pl81.Over -eq 1 -and $pl81.Count -eq 81 -and $pl81.Limit -eq 80)
$pl91 = Get-ProcessLimitStatus -Summary ([pscustomobject]@{ Count = 91 }) -Limit 85
Check 'process limit: custom limit 85 -> 91 over by 6' (-not $pl91.Ok -and $pl91.Over -eq 6 -and $pl91.Limit -eq 85)
$plNull = Get-ProcessLimitStatus -Summary $null -Limit 80
Check 'process limit: null summary safe (0, OK)' ($plNull.Count -eq 0 -and $plNull.Ok -eq $true -and $plNull.Over -eq 0)
Check 'process limit: invalid limit falls back to 80' ((Get-ProcessLimitStatus -Summary ([pscustomobject]@{ Count = 80 }) -Limit 0).Limit -eq 80)

$script:MockProcs = @(
    [pscustomobject]@{ ProcessName = 'chrome'; Company = 'Google LLC'; WorkingSet64 = [int64](300MB) }
    [pscustomobject]@{ ProcessName = 'chrome'; Company = 'Google LLC'; WorkingSet64 = [int64](300MB) }
    [pscustomobject]@{ ProcessName = 'Discord'; Company = 'Discord Inc.'; WorkingSet64 = [int64](200MB) }
    [pscustomobject]@{ ProcessName = 'svchost'; Company = 'Microsoft Corporation'; WorkingSet64 = [int64](900MB) }
    [pscustomobject]@{ ProcessName = 'System'; Company = $null; WorkingSet64 = [int64](1MB) }
)
function Get-Process { return $script:MockProcs }
$tpMixed = Get-ThirdPartyProcessSummary
Check 'third-party processes: Microsoft and unknown-company skipped, grouped and sorted' ($tpMixed -eq 'chrome x2 (600 MB), Discord x1 (200 MB)')
$script:MockProcs = @(
    [pscustomobject]@{ ProcessName = 'svchost'; Company = 'Microsoft Corporation'; WorkingSet64 = [int64](900MB) },
    [pscustomobject]@{ ProcessName = 'System'; Company = $null; WorkingSet64 = [int64](1MB) }
)
Check 'third-party processes: none -> placeholder text' ((Get-ThirdPartyProcessSummary) -match 'ei tunnistettuja kolmannen osapuolen')
Remove-Item Function:\Get-Process -ErrorAction SilentlyContinue
$tpReal = Get-ThirdPartyProcessSummary
Check 'third-party processes: real process list returns a non-empty string' ($tpReal -is [string] -and $tpReal.Length -gt 0)

# ---- 7. Get-NicAdvancedTarget ----
Check 'nic: EEE off' ((Get-NicAdvancedTarget -Keyword '*EEE' -DisplayName 'Energy Efficient Ethernet' -ValidRegistryValues @('0','1') -CurrentValue '1') -eq 0)
Check 'nic: RSS on' ((Get-NicAdvancedTarget -Keyword '*RSS' -DisplayName 'Receive Side Scaling' -ValidRegistryValues @('0','1') -CurrentValue '0') -eq 1)
Check 'nic: multi-value untouched' ($null -eq (Get-NicAdvancedTarget -Keyword '*SpeedDuplex' -DisplayName 'Speed & Duplex' -ValidRegistryValues @('0','1','2','3') -CurrentValue '0'))
Check 'nic: unrelated untouched' ($null -eq (Get-NicAdvancedTarget -Keyword '*FlowControl' -DisplayName 'Flow Control' -ValidRegistryValues @('0','1') -CurrentValue '0'))
Check 'nic: Wi-Fi selective suspend off' ((Get-NicAdvancedTarget -Keyword '*SelectiveSuspend' -DisplayName 'Selective Suspend' -ValidRegistryValues @('0','1') -CurrentValue '1') -eq 0)
Check 'nic: Wi-Fi U-APSD off' ((Get-NicAdvancedTarget -Keyword '*uAPSD' -DisplayName 'U-APSD support' -ValidRegistryValues @('0','1') -CurrentValue '1') -eq 0)
Check 'nic: Wi-Fi device sleep on disconnect off' ((Get-NicAdvancedTarget -Keyword '*DeviceSleepOnDisconnect' -DisplayName 'Sleep on WoD' -ValidRegistryValues @('0','1') -CurrentValue '1') -eq 0)
Check 'nic: Wi-Fi power-save by display name (EN/FI)' (((Get-NicAdvancedTarget -Keyword 'Foo' -DisplayName 'WMM Power Save' -ValidRegistryValues @('0','1') -CurrentValue '1') -eq 0) -and ((Get-NicAdvancedTarget -Keyword 'Foo' -DisplayName 'Valikoiva keskeytys' -ValidRegistryValues @('0','1') -CurrentValue '1') -eq 0))
Check 'nic: MIMO power save (multi-value) untouched' ($null -eq (Get-NicAdvancedTarget -Keyword '*EnableMIMOPowerSaveMode' -DisplayName 'MIMO Power Save Mode' -ValidRegistryValues @('0','1','2','3') -CurrentValue '0'))

# ---- 7b. Näytön suurin tuettu virkistystaajuus ----
Check 'display: target 60 -> 144' ((Get-DisplayMaxRateTarget -CurrentHz 60 -Rates @(60, 144)) -eq 144)
Check 'display: target already max stays' ((Get-DisplayMaxRateTarget -CurrentHz 144 -Rates @(60, 100, 144)) -eq 144)
Check 'display: empty rates keeps current' ((Get-DisplayMaxRateTarget -CurrentHz 75 -Rates @()) -eq 75)
Check 'display: lower rates never lower current' ((Get-DisplayMaxRateTarget -CurrentHz 120 -Rates @(60, 100)) -eq 120)
Check 'display: picks max from unsorted list' ((Get-DisplayMaxRateTarget -CurrentHz 60 -Rates @(120, 60, 144, 90)) -eq 144)
Check 'display: API compiles (VictusOpt.DisplayMode)' ((Initialize-DisplayModeApi) -and ('VictusOpt.DisplayMode' -as [type]))
$dispDry = Set-DisplayMaxRefreshRate -WhatIfOnly
Check 'display: WhatIfOnly returns result object' ($null -ne $dispDry -and $dispDry.PSObject.Properties.Name -contains 'Supported' -and $dispDry.PSObject.Properties.Name -contains 'Changed' -and $dispDry.PSObject.Properties.Name -contains 'Displays' -and $dispDry.PSObject.Properties.Name -contains 'Errors')
$dcm = [regex]::Match($src, "(?s)\`$dispCs = @'\r?\n(.*?)\r?\n'@")
Check 'display: RESTORE C# snippet found' $dcm.Success
$dcmOk = $false
if ($dcm.Success) { try { Add-Type -TypeDefinition $dcm.Groups[1].Value -ErrorAction Stop; $dcmOk = $true } catch { $dcmOk = $false } }
Check 'display: RESTORE C# compiles (VictusOptRestore.Display)' $dcmOk

# ---- 7c. Per-user-palvelumallit (Set-UserServiceTemplate) ----
$script:ServicesDisabled = @{}
$script:RegStore = @{}; $script:SetRegCalls.Clear(); $script:Log.Clear()
$UST = 'HKLM:\SYSTEM\CurrentControlSet\Services\CDPUserSvc'
Set-MockReg $UST 'Start' 3
$script:AuditOnly = $false
Set-UserServiceTemplate -Name 'CDPUserSvc' -Start 4 -Why 'testi'
$ustRaw = Get-RegRaw -Path $UST -Name 'Start'
Check 'user svc template: Start 3 -> 4 written' ($ustRaw.Value -eq 4 -and $script:SetRegCalls.Count -eq 1 -and $script:SetRegCalls[0].Name -eq 'Start')
Check 'user svc template: recorded for RESTORE as not running' ($script:ServicesDisabled.ContainsKey('CDPUserSvc') -and $script:ServicesDisabled['CDPUserSvc'].WasRunning -eq $false -and $script:ServicesDisabled['CDPUserSvc'].OldStart -eq 3)
$script:SetRegCalls.Clear(); $script:Log.Clear()
Set-UserServiceTemplate -Name 'CDPUserSvc' -Start 4 -Why 'testi'
Check 'user svc template: already 4 -> no write, no duplicate record' ($script:SetRegCalls.Count -eq 0 -and $script:ServicesDisabled.Count -eq 1)
$script:SetRegCalls.Clear(); $script:Log.Clear()
Set-UserServiceTemplate -Name 'OneSyncSvc' -Start 4 -Why 'testi'
Check 'user svc template: missing template skipped with log' ($script:SetRegCalls.Count -eq 0 -and (($script:Log -join "`n") -match '\[OHITETTU \] käyttäjäpalvelumalli OneSyncSvc'))
$script:RegStore = @{}; $script:SetRegCalls.Clear(); $script:Log.Clear()
$USK = 'HKLM:\SYSTEM\CurrentControlSet\Services\MessagingService'
Set-MockReg $USK 'Start' 3
$script:AuditOnly = $true
Set-UserServiceTemplate -Name 'MessagingService' -Start 4 -Why 'testi'
$script:AuditOnly = $false
Check 'user svc template: audit only logs plan, no write' ($script:SetRegCalls.Count -eq 0 -and (($script:Log -join "`n") -match '\[PÄIVITETTÄISIIN\] käyttäjäpalvelu MessagingService'))

# ---- 8. Build-RestoreScript ----
$script:Backup = Join-Path ([System.IO.Path]::GetTempPath()) 'VictusBackupTest'
$script:NewValues = New-Object System.Collections.Generic.List[object]
# Varmuuskopiotiedostot tarkoituksella "väärässä" järjestyksessä: aliavain (HVCI) ennen
# yläavainta (DeviceGuard). RESTORE.ps1:n on importoitava yläavain ensin.
$script:BackupFiles = New-Object System.Collections.Generic.List[object]
$script:BackupFiles.Add([pscustomobject]@{ File = '001_HVCI.reg'; Path = 'HKLM\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity' }) | Out-Null
$script:BackupFiles.Add([pscustomobject]@{ File = '002_FileSystem.reg'; Path = 'HKLM\SYSTEM\CurrentControlSet\Control\FileSystem' }) | Out-Null
$script:BackupFiles.Add([pscustomobject]@{ File = '003_DeviceGuard.reg'; Path = 'HKLM\SYSTEM\CurrentControlSet\Control\DeviceGuard' }) | Out-Null
$script:ValueRestore = New-Object System.Collections.Generic.List[object]
$script:ValueRestore.Add([pscustomobject]@{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Control'; Name = 'SvcHostSplitThresholdInKB'; Existed = $true; Value = 3670016; Type = 'DWord' }) | Out-Null
$script:ValueRestore.Add([pscustomobject]@{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Control'; Name = 'TestNewValue'; Existed = $false; Value = $null; Type = 'DWord' }) | Out-Null
$script:OverlayValueRestore = New-Object System.Collections.Generic.List[object]
$OVKEY1 = 'HKLM:\SYSTEM\CurrentControlSet\Control\Power\User\PowerSchemes\ded574b5-45a0-4f42-8737-46345c09c238\54533251-82be-4824-96c1-47b60b740d00\36687f9e-e3a5-4dbf-b1dc-15eb381c6863'
$OVKEY2 = 'HKLM:\SYSTEM\CurrentControlSet\Control\Power\User\PowerSchemes\ded574b5-45a0-4f42-8737-46345c09c238\54533251-82be-4824-96c1-47b60b740d00\893dee8e-2bef-41e0-89c6-b55d0929964c'
$script:OverlayValueRestore.Add([pscustomobject]@{ Key = $OVKEY1; Existed = $true; OldValue = 33 }) | Out-Null
$script:OverlayValueRestore.Add([pscustomobject]@{ Key = $OVKEY2; Existed = $false; OldValue = $null }) | Out-Null
$script:ServicesDisabled = @{}
$script:ServicesDisabled['CDPUserSvc'] = [pscustomobject]@{ OldStart = 3; WasRunning = $false }
$script:DisplayModeChanges = New-Object System.Collections.Generic.List[object]
$script:DisplayModeChanges.Add([pscustomobject]@{ Device = '\\.\DISPLAY1'; Width = 1920; Height = 1080; OldHz = 60; NewHz = 144; MaxHz = 144 }) | Out-Null
$script:TasksDisabled = New-Object System.Collections.Generic.List[object]
$script:PwrBeforeGuid = '381b4222-f694-41f0-9685-ff5bb260df2e'
$script:PlanCreated = $true
$script:PlanGuid = '11111111-2222-3333-4444-555555555555'
$script:HibernateDisabled = $false
$script:DefenderExclusionAdded = ''
$script:MemCompChanged = $false
$script:NetAdapterChanges = New-Object System.Collections.Generic.List[object]
$script:NetAdapterChanges.Add([pscustomobject]@{ Adapter = 'Wi-Fi'; Keyword = '*EEE'; OldValue = 1 }) | Out-Null
$script:NetPowerChanges = New-Object System.Collections.Generic.List[object]
$script:NetPowerChanges.Add([pscustomobject]@{ Adapter = 'Wi-Fi'; InstanceName = "PCI\VEN_14C3&DEV_7961&SUBSYS_1D5C103C&REV_00\4&2B7B1A1&0&0008" }) | Out-Null
$script:TcpHeuristicsChanged = $true
$script:OverlayChanged = $true
$script:OverlayOldEffective = '381b4222-f694-41f0-9685-ff5bb260df2e'
$script:PagefileChanged = $false
$script:RemovedApps = New-Object System.Collections.Generic.List[string]
$script:OneDriveRemoved = $false
$script:NpuModeChanged = $true
$script:NpuDevicesEnabled = New-Object System.Collections.Generic.List[string]
$script:NpuDevicesEnabled.Add("PCI\VEN_1022&DEV_1502&SUBSYS_1D5C103C&REV_00\4&2B7B1A1&0&0008") | Out-Null
$restore = Build-RestoreScript
$rt = $null; $re = $null
[System.Management.Automation.Language.Parser]::ParseInput($restore, [ref]$rt, [ref]$re) | Out-Null
Check 'RESTORE generated parses' ($re.Count -eq 0)
Check 'RESTORE imports .reg backups explicitly (no folder glob)' (-not ($restore -match 'Get-ChildItem -LiteralPath `$bk'))
$iFileSys = $restore.IndexOf("Join-Path `$bk '002_FileSystem.reg'")
$iDg = $restore.IndexOf("Join-Path `$bk '003_DeviceGuard.reg'")
$iHvci = $restore.IndexOf("Join-Path `$bk '001_HVCI.reg'")
Check 'RESTORE import list present' ($iFileSys -ge 0 -and $iDg -ge 0 -and $iHvci -ge 0)
Check 'RESTORE imports shallower key before deeper key (same depth by file name)' ($iFileSys -lt $iDg)
Check 'RESTORE imports DeviceGuard (parent) before HVCI (child) even though child backup file is 001' ($iDg -lt $iHvci)
Check 'RESTORE value-level restore: old SvcHost value back (3670016), not whole Control hive' ($restore.Contains("New-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Control' -Name 'SvcHostSplitThresholdInKB' -Value 3670016 -PropertyType 'DWord' -Force -ErrorAction SilentlyContinue | Out-Null"))
Check 'RESTORE value-level restore: new value removed' ($restore.Contains("Remove-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Control' -Name 'TestNewValue' -Force -ErrorAction SilentlyContinue"))
Check 'RESTORE overlay 5f: old AC value 33 restored' ($restore.Contains("Remove-ItemProperty -LiteralPath '$OVKEY1' -Name 'ACSettingIndex' -Force -ErrorAction SilentlyContinue") -and $restore.Contains("New-ItemProperty -LiteralPath '$OVKEY1' -Name 'ACSettingIndex' -Value 33 -PropertyType 'DWord' -Force -ErrorAction SilentlyContinue | Out-Null"))
Check 'RESTORE overlay 5f: newly created AC value removed' ($restore.Contains("Remove-ItemProperty -LiteralPath '$OVKEY2' -Name 'ACSettingIndex' -Force -ErrorAction SilentlyContinue"))
Check 'RESTORE order: .reg imports first, then 2b value restore, then 5f overlay restore, then 6 overlay' ($restore.IndexOf('(Join-Path $bk ''' + '003_DeviceGuard.reg') -lt $restore.IndexOf('# 2b)') -and $restore.IndexOf('# 2b)') -lt $restore.IndexOf('# 5f)') -and $restore.IndexOf('# 5f)') -lt $restore.IndexOf('# 6) Windows 11 -tehotila'))
Check 'RESTORE activates old scheme' ($restore -match "& powercfg /setactive '381b4222-f694-41f0-9685-ff5bb260df2e'")
Check 'RESTORE deletes custom plan' ($restore -match "& powercfg /delete '11111111-2222-3333-4444-555555555555'")
Check 'RESTORE 5d net adapter restore' ($restore.Contains("Set-NetAdapterAdvancedProperty -Name 'Wi-Fi' -RegistryKeyword '*EEE' -RegistryValue 1 -NoRestart"))
Check 'RESTORE 5d WMI power restore' ($restore.Contains("MSPower_DeviceEnable WHERE InstanceName = 'PCI\VEN_14C3&DEV_7961&SUBSYS_1D5C103C&REV_00\4&2B7B1A1&0&0008'"))
Check 'RESTORE 5d tcp heuristics default' ($restore -match "netsh int tcp set heuristics default")
Check 'RESTORE 5e NPU xrt-smi default' ($restore.Contains("xrt-smi.exe'`r`nif (Test-Path -LiteralPath `$xrt) { & `$xrt configure --pmode default"))
Check 'RESTORE 5e NPU Disable-PnpDevice' ($restore.Contains("Disable-PnpDevice -InstanceId 'PCI\VEN_1022&DEV_1502&SUBSYS_1D5C103C&REV_00\4&2B7B1A1&0&0008' -Confirm:`$false"))
Check 'RESTORE overlay restore' ($restore -match 'VictusOptRestore\.Overlay')
Check 'RESTORE 5g display refresh restore present and parses' ($restore.Contains('# 5g) Näytön virkistystaajuus takaisin') -and $restore.Contains('VictusOptRestore.Display') -and $restore.Contains("Apply('\\.\DISPLAY1', 60)") -and $re.Count -eq 0)
Check 'RESTORE does not Start-Service for template-only per-user service' (-not $restore.Contains("Start-Service -Name 'CDPUserSvc'"))
Check 'RESTORE 5g display restore before final message' ($restore.IndexOf('# 5g)') -ge 0 -and $restore.IndexOf('# 5g)') -lt $restore.IndexOf('Palautus valmis'))

# ---- 9. Get-ProcessSummary (toimii myös Linuxissa) ----
$ps = Get-ProcessSummary
Check 'Get-ProcessSummary count > 0' ($ps.Count -gt 0 -and $ps.TotalMB -ge 0 -and $ps.Top.Length -gt 0)

# ---- 10. CPU-boostitesti (Invoke-CpuBoostCheck) ja C#-lataus ----
try {
    $m = [regex]::Match($src, "(?s)Add-Type -Language CSharp -ErrorAction Stop -TypeDefinition @'\r?\n(.*?)\r?\n'@")
    Check 'C# snippet found' $m.Success
    if ($m.Success) {
        Add-Type -Language CSharp -ErrorAction Stop -TypeDefinition $m.Groups[1].Value
        [VictusCpuLoad]::Start(1)
        Start-Sleep -Milliseconds 150
        [VictusCpuLoad]::Stop()
        Start-Sleep -Milliseconds 50
        Check 'C# VictusCpuLoad starts/stops' $true
    }
} catch {
    Check ('C# VictusCpuLoad compiles: ' + $_.Exception.Message) $false
}

$script:BoostRows = @()
$script:BoostThrow = $false
function Get-CimInstance {
    [CmdletBinding()]
    param([Parameter(Position = 0)][string]$ClassName = '', [string]$Filter = '', [string]$Query = '', [string]$Namespace = '')
    if ($ClassName -eq 'Win32_PerfFormattedData_Counters_ProcessorInformation') {
        if ($script:BoostThrow) { throw 'mock CIM failure' }
        return $script:BoostRows
    }
    if ($ClassName -eq 'BatteryStatus') {
        if ($script:BattThrow) { throw 'mock battery failure' }
        return $script:WmiBatt
    }
    if ($ClassName -eq 'Win32_Battery') {
        if ($script:BattThrow) { throw 'mock battery failure' }
        return $script:WinBatt
    }
    return @()
}
function Start-Sleep { param([int]$Milliseconds = 0, [int]$Seconds = 0) }
$script:AuditOnly = $false
$script:Log.Clear(); $script:Changed = 0; $script:Failed = 0; $script:Unsupported = 0

$script:BoostRows = @(
    [pscustomobject]@{ Name = '0'; PercentProcessorPerformance = 116 },
    [pscustomobject]@{ Name = '_Total'; PercentProcessorPerformance = 50 }
)
Invoke-CpuBoostCheck
Check 'boost test 116 % -> OK (5.0 GHz boost)' (($script:Log -join "`n") -match '\[OK - VALMIS\] CPU-boostitesti: suurin ydin 116 %')

$script:Log.Clear()
$script:BoostRows = @([pscustomobject]@{ Name = '0'; PercentProcessorPerformance = 104 })
Invoke-CpuBoostCheck
Check 'boost test 104 % -> partial warning' (($script:Log -join "`n") -match '\[HUOM\] CPU-boostitesti: suurin ydin 104 % perustasosta -> boost toimii vain osittain')

$script:Log.Clear()
$script:BoostRows = @([pscustomobject]@{ Name = '0'; PercentProcessorPerformance = 95 })
Invoke-CpuBoostCheck
Check 'boost test 95 % -> not boosting warning' (($script:Log -join "`n") -match '\[HUOM\] CPU-boostitesti: suurin ydin vain 95 % perustasosta')

$script:Log.Clear()
$script:BoostRows = @([pscustomobject]@{ Name = '0'; PercentProcessorPerformance = 0 })
Invoke-CpuBoostCheck
Check 'boost test 0 % -> skipped (no counter)' (($script:Log -join "`n") -match 'suorituskykymittaria ei saatu luettua \(ohitettu\)')

$script:Log.Clear(); $script:BoostThrow = $true
Invoke-CpuBoostCheck
$script:BoostThrow = $false
Check 'boost test CIM error -> skipped, no crash' (($script:Log -join "`n") -match 'suorituskykymittaria ei saatu luettua \(ohitettu\)')

$script:Log.Clear(); $script:AuditOnly = $true
Invoke-CpuBoostCheck
$script:AuditOnly = $false
Check 'boost test skipped in AuditOnly' ($script:Log.Count -eq 0)

# ---- 10b. Test-OnAc: AC/DC-tunnistus ----
$script:WmiBatt = @(); $script:WinBatt = @(); $script:BattThrow = $false
$script:WmiBatt = @([pscustomobject]@{ PowerOnline = $true })
Check 'AC: root/WMI PowerOnline=true -> AC' ((Test-OnAc) -eq $true)
$script:WmiBatt = @([pscustomobject]@{ PowerOnline = $false })
Check 'AC: root/WMI PowerOnline=false -> battery' ((Test-OnAc) -eq $false)
$script:WmiBatt = @()
$script:WinBatt = @([pscustomobject]@{ BatteryStatus = 2 })
Check 'AC: Win32_Battery 2 (AC) -> AC' ((Test-OnAc) -eq $true)
$script:WinBatt = @([pscustomobject]@{ BatteryStatus = 3 })
Check 'AC: Win32_Battery 3 (fully charged, plugged in) -> AC' ((Test-OnAc) -eq $true)
$script:WinBatt = @([pscustomobject]@{ BatteryStatus = 6 })
Check 'AC: Win32_Battery 6 (charging) -> AC' ((Test-OnAc) -eq $true)
$script:WinBatt = @([pscustomobject]@{ BatteryStatus = 11 })
Check 'AC: Win32_Battery 11 (partially charged) -> AC' ((Test-OnAc) -eq $true)
$script:WinBatt = @([pscustomobject]@{ BatteryStatus = 1 })
Check 'AC: Win32_Battery 1 (discharging) -> battery' ((Test-OnAc) -eq $false)
$script:WinBatt = @([pscustomobject]@{ BatteryStatus = 4 })
Check 'AC: Win32_Battery 4 (low) -> battery' ((Test-OnAc) -eq $false)
$script:WinBatt = @([pscustomobject]@{ BatteryStatus = 5 })
Check 'AC: Win32_Battery 5 (critical) -> battery' ((Test-OnAc) -eq $false)
$script:WmiBatt = @()
$script:WinBatt = @()
Check 'AC: no battery info -> safe default AC' ((Test-OnAc) -eq $true)
$script:BattThrow = $true
Check 'AC: CIM error -> safe default AC' ((Test-OnAc) -eq $true)
$script:BattThrow = $false

# ---- 10c. Add-ValueRestore: arvotason varmuuskopio (ei koko avainta) ----
$script:ValueRestore = New-Object System.Collections.Generic.List[object]
Add-ValueRestore -Path 'HKLM:\SYSTEM\CurrentControlSet\Control' -Name 'SvcHostSplitThresholdInKB' -Existed $true -Value 3670016 -Type DWord
Add-ValueRestore -Path 'HKLM:\SYSTEM\CurrentControlSet\Control' -Name 'SvcHostSplitThresholdInKB' -Existed $false -Value 999 -Type DWord
Check 'value restore: duplicate path+name ignored (first old value kept)' ($script:ValueRestore.Count -eq 1 -and $script:ValueRestore[0].Existed -eq $true -and $script:ValueRestore[0].Value -eq 3670016)
Add-ValueRestore -Path 'HKLM:\SYSTEM\CurrentControlSet\Control' -Name 'OtherValue' -Existed $false -Value $null -Type DWord
Check 'value restore: different name added' ($script:ValueRestore.Count -eq 2 -and $script:ValueRestore[1].Name -eq 'OtherValue' -and $script:ValueRestore[1].Existed -eq $false)

# ---- 11. Staattiset sopimustarkistukset ----
Check 'static: balanced template present' ($src -match "balancedGuid\s*=\s*'381b4222-f694-41f0-9685-ff5bb260df2e'")
Check 'static: ModernStandby detection used' ($src -match '\$script:ModernStandby = Test-ModernStandby' -and $src -match '\$script:PlanTemplate = \$balancedGuid')
Check 'static: boost policy GUID' ($src -match '45bcc044-d885-43e2-8605-ee0ec6e96b59')
Check 'static: EPP GUID AC 25 / DC 50' ($src -match "36687f9e-e3a5-4dbf-b1dc-15eb381c6863' -AC 25 -DC 50")
Check 'static: boost mode aggressive' ($src -match "be337238-0d82-4146-a960-4f3749d470c7' -AC 2 -DC 4")
Check 'static: PROCFREQMAX unlimited' ($src -match "75b0ae3f-bce0-45a7-8c89-c9611c25e100' -AC 0 -DC 0")
Check 'static: IDLEDISABLE 0' ($src -match "5d76a2ca-e8c0-402f-a133-2158492d58ad' -AC 0 -DC 0")
Check 'static: power registry reader no PwrDump' (-not ($src -match 'PwrDump|Clear-PowerCfgCache'))
Check 'static: PowerSchemes backup before changes' ($src -match "Backup-RegKey -Path \`$script:PowerSchemesReg -Tag 'PowerSchemes'")
Check 'static: SystemResponsiveness still 10' ($src -match "Set-Reg -Path \`$mmPath -Name 'SystemResponsiveness' -Value 10" -and -not ($src -match "SystemResponsiveness' -Value 0"))
Check 'static: NPU device IDs 1502/17F0' ($src -match 'VEN_1022&DEV_\(1502\|17F0\)')
Check 'static: NPU xrt-smi performance' ($src -match 'xrt-smi\.exe' -and $src -match 'configure --pmode performance')
Check 'static: boost check invoked' ($src -match 'Invoke-CpuBoostCheck' -and $src -match 'Win32_PerfFormattedData_Counters_ProcessorInformation')
Check 'static: process summary start and end' (([regex]::Matches($src, 'Get-ProcessSummary')).Count -ge 3)
Check 'static: old background policy removed, no background policy value written' ($src -match "-Name 'LetAppsRunInBackground' -Remove" -and -not ($src -match "LetAppsRunInBackground' -Value") -and -not ($src -match 'LetAppsRunInBackground_ForceDenyTheseApps'))
Check 'static: background apps user switch allows (GlobalUserDisabled=0, search 1)' ($src -match "BackgroundAccessApplications' -Name 'GlobalUserDisabled' -Value 0" -and $src -match "Search' -Name 'BackgroundAppGlobalToggle' -Value 1")
Check 'static: legacy blanket state detected before reset' ($src -match '\$bgaLegacy = \$false' -and $src -match '\$bgaOldGlobal\.Value -eq 1' -and $src -match '\$bgaOldPolicy\.Value -ne 0' -and $src -match '\$bgaOldToggle\.Value -eq 0')
Check 'static: no blanket background block left' (-not ($src -match "LetAppsRunInBackground' -Value 2") -and -not ($src -match "Name 'GlobalUserDisabled' -Value 1") -and -not ($src -match "Search' -Name 'BackgroundAppGlobalToggle' -Value 0"))
Check 'static: amdppm C-state leftovers cleared' ($src -match "DisableCstates', 'DisableCc6', 'DisableDfCstates'")
Check 'static: live log file write' ($src -match 'AppendAllText\(\$script:LogFile')
Check 'static: failure list at end' ($src -match 'EPÄONNISTUNEET KOHDAT')
Check 'static: NIC unsupported counted separately' ($src -match '\[EI TUETA \] \{0\} \(\{1\}\): ohjain ei salli muutosta' -and $src -match '\[EI TUETA \] Virransäästön poisto')
Check 'static: TRIM fallback uses registry' ($src -match '\$trimRegZero')

# Uusi kierros: AC-minimi 5 %, EPP 25 %, core parking pois AC:lla, overlay, RTX, RAM, bloat, palvelut, käsintyöt.
Check 'static: AC min state 5 %, DC 5 %' ($src -match "893dee8e-2bef-41e0-89c6-b55d0929964c' -AC 5 -DC 5")
Check 'static: AC core parking 100 % (off), DC 10 %' ($src -match "0cc5b647-c1df-4637-891a-dec35c318583' -AC 100 -DC 10")
Check 'static: core parking read back and warned if AC below 100' ($src -match '\$chkCp\s*=\s*Get-PowerCfgValue' -and $src -match '\$chkCp\.AC -lt 100')
Check 'static: AC boost message mentions always-on boost, min 5, parking off' ($src -match 'AC: boost on aina käytettävissä' -and $src -match 'Minimi 5 %' -and $src -match 'Core parking on AC:lla pois \(100 %\)')
Check 'static: min-state verification expects 5' ($src -match '\$chkMin\.AC -ne 5' -and $src -match 'vähimmäistila AC ei ole 5 %')
Check 'static: EPP verification warns over 35' ($src -match '\$chkEpp\.AC -gt 35')
Check 'static: no stale AC min 70 % text' (-not ($src -match 'AC-minimi 70 %|minimi 70 %|min 70 %|AC: 70 %|V = 70;|-ne 70\b'))
Check 'static: old AC 80 % min state removed' (-not ($src -match "893dee8e-2bef-41e0-89c6-b55d0929964c' -AC 80|V = 80;|Vähimmäistila 80|minimi 80 %|AC: 80 %|min 80 %|AC-minimi 80 %|-ne 80\b"))
Check 'static: "150 %" explained as boost clock, not setting' ($src -match '"150 %" ei ole asetus' -and $src -match '4\.3 -> 5\.0 GHz')
Check 'static: no power percentage over 100' ((@([regex]::Matches($src, '-(?:AC|DC)\s+(\d+)') | ForEach-Object { [int]$_.Groups[1].Value } | Where-Object { $_ -gt 100 } | Sort-Object -Unique) -join ',') -eq '300,600,900,1200,1800')
$ovGuidOk = $src.Contains("ded574b5-45a0-4f42-8737-46345c09c238")
Check 'static: overlay Best performance GUID' $ovGuidOk
$ovBlockMatch = [regex]::Match($src, "(?s)\`$ovSettings = @\((.*?)\r?\n    \)")
$ovBlock = if ($ovBlockMatch.Success) { $ovBlockMatch.Groups[1].Value } else { '' }
Check 'static: overlay has 9 processor settings' (([regex]::Matches($ovBlock, "S = '[0-9a-f-]{36}'; V = \d+;")).Count -eq 9)
Check 'static: overlay min 5' ($ovBlock -match "893dee8e-2bef-41e0-89c6-b55d0929964c'; V = 5;")
Check 'static: overlay max 100' ($ovBlock -match "bc5038f7-23e0-4960-96da-33abaf5935ec'; V = 100;")
Check 'static: overlay boost aggressive' ($ovBlock -match "be337238-0d82-4146-a960-4f3749d470c7'; V = 2;")
Check 'static: overlay boost policy 100' ($ovBlock -match "45bcc044-d885-43e2-8605-ee0ec6e96b59'; V = 100;")
Check 'static: overlay EPP 25' ($ovBlock -match "36687f9e-e3a5-4dbf-b1dc-15eb381c6863'; V = 25;")
Check 'static: overlay freq cap 0' ($ovBlock -match "75b0ae3f-bce0-45a7-8c89-c9611c25e100'; V = 0;")
Check 'static: overlay C-states 0' ($ovBlock -match "5d76a2ca-e8c0-402f-a133-2158492d58ad'; V = 0;")
Check 'static: overlay core parking 100 (AC off)' ($ovBlock -match "0cc5b647-c1df-4637-891a-dec35c318583'; V = 100;")
Check 'static: no AC core parking 10 left' (-not ($src -match "0cc5b647[^\r\n]*-AC 10\b") -and -not ($ovBlock -match "0cc5b647[^\r\n]*V = 10;"))
Check 'static: DC core parking stays 10 (not 100)' (-not ($src -match "0cc5b647[^\r\n]*-AC 100 -DC 100"))
Check 'static: overlay active cooling 1' ($ovBlock -match "94d3a615-a899-4ac5-ae2b-e4d8f634367f'; V = 1;")
Check 'static: overlay settings applied via helper' ($src -match 'Set-PowerOverlayAcValue -Overlay \$overlayMaxGuid -Sub \$subProc -Setting \$ovItem\.S -Value \$ovItem\.V')
Check 'static: overlay old values tracked for RESTORE' ($src -match '\$script:OverlayValueRestore\.Add\(' -and $src -match '\$ovKeyPath = \$script:PowerSchemesReg')
Check 'static: overlay skipped without PowerSchemes backup' ($src -match '-not \(\$script:Backups -contains \$script:PowerSchemesReg\)')
Check 'static: overlay changed count tracked' ($src -match '\$script:Changed \+= \$ovChanged')
Check 'static: windowed games SwapEffectUpgradeEnable=1' ($src -match "Set-DxPreferencePair -Name 'DirectXUserGlobalSettings' -Key 'SwapEffectUpgradeEnable' -Value '1'")
Check 'static: BoostGameExe full path -> GpuPreference=2' ($src -match "Set-DxPreferencePair -Name \`$exe -Key 'GpuPreference' -Value '2'")
Check 'static: BoostGameExe path regex drive/UNC' ($src.Contains("if (`$exe -match '^[A-Za-z]:\\' -or `$exe -match '^\\\\') {"))
Check 'static: RTX manual NVIDIA advice present' ($src -match 'NVIDIA Control Panel' -and $src -match 'Suosi enimmäissuorituskykyä')
Check 'static: SvcHost threshold guard 8 GB only' ($src -match 'if \(\$ramTotalGB -and \$ramTotalGB -le 9\)')
Check 'static: SvcHostSplitThresholdInKB 16 GB (16777216)' ($src -match "Name 'SvcHostSplitThresholdInKB' -Value 16777216 -Type DWord")
Check 'static: SvcHost tradeoff documented' ($src -match 'heikentää palveluiden eristystä')
Check 'static: NtfsDisable8dot3NameCreation=1' ($src -match "Name 'NtfsDisable8dot3NameCreation' -Value 1 -Type DWord")
Check 'static: new bloat patterns (YourPhone/DevHome/Journal)' ($src -match "'Microsoft\.YourPhone'" -and $src -match "'Microsoft\.Windows\.DevHome'" -and $src -match "'Microsoft\.MicrosoftJournal'")
Check 'static: HP bloat regex has ConnectedMusic/WorkWell' ($src -match 'HPConnectedMusic\|HPWorkWell')
Check 'static: AV trial manual note added' ($src -match 'McAfee\|Norton' -and $src -match 'Poista kokeiluturvaohjelma')
Check 'static: HP Support Assistant manual note added' ($src -match 'Poista HP Support Assistant käsin')
Check 'static: section 1 pending reboot check' ($src -match 'RebootPending' -and $src -match 'WindowsUpdate\\Auto Update\\RebootRequired')
Check 'static: section 1 AC/DC uses Test-OnAc helper' ($src -match '\$script:OnAc = Test-OnAc' -and $src -match 'function Test-OnAc' -and $src -match 'PowerOnline' -and $src -match 'BatteryStatus -in @\(1, 4, 5\)')
Check 'static: old BatteryStatus -eq 2 only logic removed' (-not ($src -match 'BatteryStatus -eq 2'))
Check 'static: section 1 C: free space check' ($src -match 'Win32_LogicalDisk' -and $src -match 'C: VAPAA TILA' -and $src -match 'alle 15 GB vapaata')
Check 'static: SvcHost uses value-level backup (-BackupValueOnly)' ($src -match "-Name 'SvcHostSplitThresholdInKB' -Value 16777216 -Type DWord -BackupValueOnly")
Check 'static: no whole Control root backup' (-not ($src -match "Backup-RegKey -Path 'HKLM:\\SYSTEM\\CurrentControlSet\\Control'") -and -not ($src -match "Set-Reg -Path 'HKLM:\\SYSTEM\\CurrentControlSet\\Control' -Name '(?!SvcHostSplitThresholdInKB')"))
$litPaths = @()
foreach ($ln in ($src -split "`n")) {
    if ($ln -match '^\s*(Set-Reg|Backup-RegKey)\b' -and $ln -notmatch '-BackupValueOnly') {
        $mPath = [regex]::Match($ln, "-Path '([^']+)'")
        if ($mPath.Success) { $litPaths += $mPath.Groups[1].Value }
    }
}
$litPaths = @($litPaths | Sort-Object -Unique)
$protectedKeys = @('HKLM:\SYSTEM\CurrentControlSet\Control\Power\User\PowerSchemes', 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa', 'HKLM:\SYSTEM\CurrentControlSet\Control\SecurityProviders')
$badAnc = @()
foreach ($lp in $litPaths) {
    foreach ($pk in $protectedKeys) {
        if ($pk.StartsWith($lp + '\', [System.StringComparison]::OrdinalIgnoreCase)) { $badAnc += ($lp + ' -> ' + $pk) }
    }
}
Check 'static: no literal Set-Reg/Backup path is ancestor of PowerSchemes/Lsa/SecurityProviders' ($badAnc.Count -eq 0)
if ($badAnc.Count -gt 0) { Write-Host ('  bad ancestors: ' + ($badAnc -join '; ')) -ForegroundColor Red }
Check 'static: manual notes printed at end' ($src -match 'KÄSIN TEHTÄVÄT \(tärkeät\)' -and $src -match '\$script:ManualNotes\s+= New-Object')
$mnInit = [regex]::Match($src, '\$script:ManualNotes\s+= New-Object').Index
Check 'static: manual notes initialized before section 1' ($mnInit -gt 0 -and $mnInit -lt $src.IndexOf('Odottaako Windows uudelleenkäynnistystä'))
Check 'static: no stale PowerSchemes.reg message' (-not ($src -match 'PowerSchemes\.reg palauttaa'))
Check 'static: no overclock (no bcdedit /set)' (-not ($src -match 'bcdedit\s+/set'))
Check 'static: no nvidia-smi clock/memory locking' (-not ($src -match '(?i)nvidia-smi[^\r\n]*(-lgc|-lmc|-pl\b|--lock-gpu-clocks|-rgc)'))
Check 'static: TdrDelay never written' (-not ($src -match '(?i)Set-Reg[^\r\n]*TdrDelay'))
Check 'static: no MSR/clock-lock tools' (-not ($src -match '(?i)WinRing0|Inspector\.exe|Ryzen Master|ammeter|smucmd'))
Check 'static: no powercfg writes with 150' (-not ($src -match '/set(ac|dc)valueindex[^\r\n]*\s150\b'))

# Palvelut: 79 kohdetta + 7 per-user-palvelumallia, ei suojattuja palveluja.
$svcMatch = [regex]::Match($src, '(?s)\$svcTrim = \[ordered\]@\{(.*?)\r?\n    \}')
$svcBlock = if ($svcMatch.Success) { $svcMatch.Groups[1].Value } else { '' }
Check 'static: svcTrim block found' ($svcBlock.Length -gt 100)
Check 'static: svcTrim has 79 services' (([regex]::Matches($svcBlock, "(?m)^\s*'[^']+'\s*=")).Count -eq 79)
Check 'static: SmsRouter in svcTrim' ($svcBlock -match "'SmsRouter'\s*=")
Check 'static: svcTrim has new services' ($svcBlock -match "'AJRouter'" -and $svcBlock -match "'diagsvc'" -and $svcBlock -match "'NvTelemetryContainer'")
Check 'static: svcTrim has new background services (diaghub/CscService/Wecsvc/lfsvc)' ($svcBlock -match "'diagnosticshub\.standardcollector\.service'" -and $svcBlock -match "'CscService'" -and $svcBlock -match "'Wecsvc'" -and $svcBlock -match "'lfsvc'")
Check 'static: svcTrim has earlier new services' ($svcBlock -match "'PcaSvc'" -and $svcBlock -match "'WerSvc'" -and $svcBlock -match "'DPS'" -and $svcBlock -match "'PushToInstall'" -and $svcBlock -match "'stisvc'")
$svcProtected = @('WinDefend','mpssvc','wuauserv','BITS','WaaSMedicSvc','SecurityHealthService','wscsvc','EventLog','BFE','Crypto','XblAuthManager','XblGameSave','XboxNetApiSvc','XboxGipSvc','Spooler','WpnService','Audiosrv','AudioEndpointBuilder','bthserv','BTAGService','FrameServer','TabletInputService','WbioSrvc','DsmSvc')
$svcLeaks = @($svcProtected | Where-Object { $svcBlock -match ("'" + $_ + "'") })
Check 'static: svcTrim has no protected services' ($svcLeaks.Count -eq 0)
if ($svcLeaks.Count -gt 0) { Write-Host ('  protected in svcTrim: ' + ($svcLeaks -join ', ')) -ForegroundColor Red }
Check 'static: svcTrim has round-6 safe services' ($svcBlock -match "'WinRM'" -and $svcBlock -match "'TroubleshootingSvc'" -and $svcBlock -match "'DmEnrollmentSvc'" -and $svcBlock -match "'NcdAutoSetup'" -and $svcBlock -match "'WebClient'" -and $svcBlock -match "'KtmRm'" -and $svcBlock -match "'MSDTC'" -and $svcBlock -match "'NetTcpPortSharing'" -and $svcBlock -match "'SNMPTRAP'")
Check 'static: svcTrim has sensor/peer/network-discovery services' ($svcBlock -match "'SensorService'" -and $svcBlock -match "'SensorDataService'" -and $svcBlock -match "'PNRPsvc'" -and $svcBlock -match "'p2psvc'" -and $svcBlock -match "'p2pimsvc'" -and $svcBlock -match "'PNRPAutoReg'" -and $svcBlock -match "'RpcLocator'" -and $svcBlock -match "'SSDPSRV'" -and $svcBlock -match "'upnphost'" -and $svcBlock -match "'lltdsvc'" -and $svcBlock -match "'fdPHost'" -and $svcBlock -match "'FDResPub'" -and $svcBlock -match "'WFDSConMgrSvc'" -and $svcBlock -match "'Wcncsvc'")
Check 'static: svcTrim has enterprise/legacy/radio services' ($svcBlock -match "'QWAVE'" -and $svcBlock -match "'WEPHOSTSVC'" -and $svcBlock -match "'WiaRpc'" -and $svcBlock -match "'MSiSCSI'" -and $svcBlock -match "'AxInstSV'" -and $svcBlock -match "'PeerDistSvc'" -and $svcBlock -match "'workfolderssvc'" -and $svcBlock -match "'autotimesvc'" -and $svcBlock -match "'wlpasvc'" -and $svcBlock -match "'WwanSvc'" -and $svcBlock -match "'shpamsvc'" -and $svcBlock -match "'spectrum'" -and $svcBlock -match "'perceptionsimulation'" -and $svcBlock -match "'smphost'")
Check 'static: DsmSvc left enabled (driver install safety)' (-not ($svcBlock -match "'DsmSvc'") -and $src -match 'DsmSvc \(Device Setup Manager\) jää päälle')
$userSvcMatch = [regex]::Match($src, '(?s)\$userSvcTrim = \[ordered\]@\{(.*?)\r?\n    \}')
$userSvcBlock = if ($userSvcMatch.Success) { $userSvcMatch.Groups[1].Value } else { '' }
Check 'static: userSvcTrim has 7 per-user templates' (([regex]::Matches($userSvcBlock, "(?m)^\s*'[^']+'\s*=")).Count -eq 7)
Check 'static: userSvcTrim templates present' ($userSvcBlock -match "'CDPUserSvc'" -and $userSvcBlock -match "'OneSyncSvc'" -and $userSvcBlock -match "'PimIndexMaintenanceSvc'" -and $userSvcBlock -match "'UnistoreSvc'" -and $userSvcBlock -match "'UserDataSvc'" -and $userSvcBlock -match "'BcastDVRUserService'" -and $userSvcBlock -match "'MessagingService'")
$userSvcProtected = @('WpnUserService','BluetoothUserService','cbdhsvc','CaptureService','PrintWorkflowUserSvc','DevicesFlowUserSvc')
$userSvcLeaks = @($userSvcProtected | Where-Object { $userSvcBlock -match ("'" + $_ + "'") })
Check 'static: userSvcTrim keeps notifications/Bluetooth/clipboard/capture/printing' ($userSvcLeaks.Count -eq 0)
Check 'static: Set-UserServiceTemplate used in loop' ($src -match 'function Set-UserServiceTemplate' -and $src -match 'foreach \(\$un in \$userSvcTrim\.Keys\)' -and $src -match 'Set-UserServiceTemplate -Name \$un -Start 4 -Why \$userSvcTrim\[\$un\]')

Check 'static: new tasks present' ($src -match 'StartupAppTask' -and $src -match 'PcaPatchDbTask' -and $src -match 'WinSAT' -and $src -match 'RunFullMemoryDiagnostic')
$taskMatch = [regex]::Match($src, '(?s)\$taskTrim\s*=\s*\[?ordered\]?@\{(.*?)\r?\n    \}')
$taskBlock = if ($taskMatch.Success) { $taskMatch.Groups[1].Value } else { '' }
Check 'static: taskTrim block found' ($taskBlock.Length -gt 100)
Check 'static: taskTrim has 43 tasks' (([regex]::Matches($taskBlock, "(?m)^\s*'[^']+'\s*=")).Count -eq 43)
Check 'static: new safe tasks (Metadata Refresh, Diagnosis Scheduled, WDI ResolutionHost)' ($taskBlock -match 'Device Setup\\Metadata Refresh' -and $taskBlock -match 'Windows\\Diagnosis\\Scheduled' -and $taskBlock -match 'WDI\\ResolutionHost')
Check 'static: telemetry tasks added (Device census, OneSettings, FeatureConfig, SQM, Sustainability)' ($taskBlock -match 'Device Information\\Device User' -and $taskBlock -match 'OneSettings\\RefreshCache' -and $taskBlock -match 'UsageDataFlushing' -and $taskBlock -match 'UsageDataReporting' -and $taskBlock -match 'BootstrapUsageDataReporting' -and $taskBlock -match 'PI\\Sqm-Tasks' -and $taskBlock -match 'SustainabilityTelemetry')
Check 'static: Sysmain tasks added' ($taskBlock -match 'Sysmain\\ResPriStaticDbSync' -and $taskBlock -match 'Sysmain\\WsSwapAssessmentTask')
Check 'static: round-6 tasks added (Workplace Join, SettingSync, Speech, Family Safety)' ($taskBlock -match 'Workplace Join\\Automatic-Device-Join' -and $taskBlock -match 'SettingSync\\BackgroundUploadTask' -and $taskBlock -match 'SettingSync\\NetworkStateChangeTask' -and $taskBlock -match 'Speech\\SpeechModelDownloadTask' -and $taskBlock -match 'Shell\\FamilySafetyMonitor' -and $taskBlock -match 'Shell\\FamilySafetyRefresh' -and $taskBlock -match 'Shell\\FamilySafetyUpload')
Check 'static: SettingSync NetworkStateManager left out' (-not ($taskBlock -match 'SettingSync\\NetworkStateManager'))
Check 'static: NVIDIA telemetry tasks merged dynamically (NvTm only)' ($src.Contains("if (`$name -notmatch '^NvTm(Rep|Mon|CR)') { continue }") -and $src.Contains("Add-NvidiaTelemetryTasks -TaskTrim `$taskTrim -Tasks `$nvRootTasks") -and $src.Contains("if (`$script:HasNvidia) {"))
$taskLeaks = @('WindowsUpdate', 'Defender', 'Firewall', 'ScheduledDefrag', 'Consolidator') | Where-Object { $taskBlock -match ("'" + $_ + "'") }
Check 'static: taskTrim has no protected tasks (WU/Defender/Firewall/defrag)' ($taskLeaks.Count -eq 0)

# Uusi kierros: telemetria, debloat, taustaprosessit, selaimet.
Check 'static: WER disabled' ($src -match "Windows Error Reporting' -Name 'Disabled' -Value 1" -and $src -match "DontSendAdditionalData' -Value 1")
Check 'static: DisableOneSettingsDownloads=1' ($src -match "N = 'DisableOneSettingsDownloads';\s*V = 1;")
Check 'static: input personalization and online speech off' ($src -match 'RestrictImplicitTextCollection' -and $src -match 'RestrictImplicitInkCollection' -and $src -match 'HarvestContacts' -and $src -match 'InsightsEnabled' -and $src -match 'OnlineSpeechPrivacy')
Check 'static: Start recommendations and account notifications off' ($src -match "N = 'Start_IrisRecommendations';\s*V = 0;" -and $src -match "N = 'Start_AccountNotifications';\s*V = 0;" -and $src -match "N = 'Start_TrackProgs';\s*V = 0;" -and $src -match "HideRecommendedSection' -Value 1" -and $src -match "HideRecommendedPersonalizedSites' -Value 1" -and $src -match "DisableAccountNotifications' -Value 1")
Check 'static: Spotlight lock screen images off' ($src -match "'RotatingLockScreenEnabled'")
Check 'static: Delivery Optimization policy mode 0' ($src.Contains("Policies\Microsoft\Windows\DeliveryOptimization' -Name 'DODownloadMode' -Value 0"))
Check 'static: Copilot policy in HKLM and HKCU' ($src.Contains("HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot' -Name 'TurnOffWindowsCopilot' -Value 1") -and $src.Contains("HKCU:\Software\Policies\Microsoft\Windows\WindowsCopilot' -Name 'TurnOffWindowsCopilot' -Value 1"))
Check 'static: Edge network prediction off' ($src -match "N = 'NetworkPredictionOptions'; V = 2;")
Check 'static: Chrome network prediction off and metrics off' ($src.Contains("Policies\Google\Chrome' -Name 'NetworkPredictionOptions' -Value 2") -and $src.Contains("Policies\Google\Chrome' -Name 'MetricsReportingEnabled' -Value 0"))
Check 'static: prefetch/superfetch off' ($src -match "Name 'EnablePrefetcher' -Value 0" -and $src -match "Name 'EnableSuperfetch' -Value 0")
Check 'static: new bloat patterns (Alarms/Family/CrossDevice/Copilot provider)' ($src -match "'Microsoft\.WindowsAlarms'" -and $src -match "'MicrosoftCorporationII\.MicrosoftFamily'" -and $src -match "'MicrosoftWindows\.CrossDevice'" -and $src -match "'Microsoft\.Windows\.Ai\.Copilot\.Provider'" -and $src -match "'Microsoft\.WindowsCopilot'")
Check 'static: CrossDevice tradeoff note present' ($src -match 'Puhelinintegrointi \(Phone Link / Cross Device\) ei toimi' -and $src -match 'Asennettavissa Storesta takaisin')

# Uusi kierros 2: AC 80 %, lisää bloatia/palveluja, HP-telemetria, esteettömyysnäppäimet, Widgets.
Check 'static: new bloat patterns (AIHub/M365/PCManager/Widgets/Whiteboard)' ($src -match "'Microsoft\.Windows\.AIHub'" -and $src -match "'Microsoft\.M365Companions'" -and $src -match "'Microsoft\.PCManager'" -and $src -match "'Microsoft\.MicrosoftPCManager'" -and $src -match "'Microsoft\.StartExperiencesApp'" -and $src -match "'Microsoft\.WidgetsPlatformRuntime'" -and $src -match "'MicrosoftWindows\.Client\.WebExperience'" -and $src -match "'Microsoft\.Whiteboard'" -and $src -match "'Microsoft\.NetworkSpeedTest'" -and $src -match "'Microsoft\.BingTranslator'" -and $src -match "'Microsoft\.BingTravel'" -and $src -match "'Microsoft\.3DBuilder'")
Check 'static: HP bloat regex has new HP apps' ($src -match 'HPAIExperienceCenter\|HPConnectedPhoto\|HPDesktopSupportUtilities\|HPEasyClean\|HPFileViewer\|HPRegistration')
Check 'static: widgets removal note present' ($src -match 'Widgets/Uutiset-poletin taustapaketit poistettiin')
$akBlockMatch = [regex]::Match($src, '(?s)\$ak in @\((.*?)\r?\n\)\) \{')
$akBlock = if ($akBlockMatch.Success) { $akBlockMatch.Groups[1].Value } else { '' }
Check 'static: accessibility hotkeys off (506/122/58, String)' ($akBlock -match "StickyKeys'; N = 'Flags'; V = '506'" -and $akBlock -match "Keyboard Response'; N = 'Flags'; V = '122'" -and $akBlock -match "ToggleKeys'; N = 'Flags'; V = '58'" -and $src -match 'Set-Reg -Path \$ak\.P -Name \$ak\.N -Value \$ak\.V -Type String')
Check 'static: svcTrim has AI/inventory/health/usage services' ($svcBlock -match "'InventorySvc'" -and $svcBlock -match "'WSAIFabricSvc'" -and $svcBlock -match "'whesvc'" -and $svcBlock -match "'wuqisvc'")
Check 'static: svcTrim has timezone/sensor/parental services' ($svcBlock -match "'Tzautoupdate'" -and $svcBlock -match "'SensrSvc'" -and $svcBlock -match "'WpcMonSvc'")
Check 'static: HP telemetry services detected and disabled' ($src.Contains("Select-HpTelemetryServices -Services @(Get-Service -ErrorAction SilentlyContinue)") -and $src.Contains("Set-ServiceStart -Name `$hn -Start 4"))
Check 'static: HP legacy Insights service names included' ($src.Contains("WXPInsightsAnalytics|HPInsightsAgent|HPInsightsAnalytics"))
Check 'static: whesvc energy saver tradeoff documented' ($src -match 'whesvc hoitaa myös energiansäästöautomaation' -and $src -match 'Adaptive Energy Saver')
Check 'static: AI service tradeoff documented' ($src -match 'Paikallinen AI-säntä \(WSAIFabricSvc\) on pois')
Check 'static: widgets and accessibility tradeoffs documented' ($src -match 'Widgets ja Win\+W eivät toimi' -and $src -match 'Sticky/Filter/Toggle Keys')
Check 'static: HP telemetry tradeoff and OMEN HSA untouched documented' ($src -match 'HP:n telemetriapalvelut \(Touchpoint/Insights Analytics\) ovat pois' -and $src -match 'HSA-palveluihin ei kosketa')
Check 'static: AMD chipset driver advice present' ($src -match 'AMD Chipset Driver \(HP:n tukisivu\)')

# Uusi kierros 3: taustasovellukset kaikilta, system.cpl, hiiri/HAGS, Ohman, XMP, PrintNotify.
Check 'static: mouse enhance pointer precision off' ($src -match "N = 'MouseSpeed';\s*V = '0'" -and $src -match "N = 'MouseThreshold1';\s*V = '0'" -and $src -match "N = 'MouseThreshold2';\s*V = '0'")
Check 'static: HAGS on (HwSchMode=2)' ($src -match "Name 'HwSchMode' -Value 2")
Check 'static: background apps per-app (Disabled/DisabledByUser, function + root)' ($src -match 'Set-BackgroundAppState -Root \$bgaRoot' -and $src -match "Name 'Disabled' -Value 1" -and $src -match "Name 'DisabledByUser' -Value 1" -and $src -match 'Get-ChildItem -LiteralPath \$Root -ErrorAction Stop' -and $src -match 'Select-BackgroundAppEntries -Keys')
Check 'static: per-app state call with legacy-gated reset' ($src -match 'Set-BackgroundAppState -Root \$bgaRoot -DenyList \$bgaDeny -EnsureDenyKeys -ResetNonDenied:\$bgaLegacy -OnWarning \$bgaWarn')
Check 'static: no ForceDeny policy written (Settings UI stays visible)' (-not ($src -match "LetAppsRunInBackground_ForceDenyTheseApps' -Value") -and -not ($src -match "AppPrivacy' -Name 'LetAppsRunInBackground' -Value") -and -not ($src -match "Policies\\\\Microsoft\\\\Windows\\\\AppPrivacy' -Name 'LetAppsRunInBackground' -Value"))
Check 'static: selective deny functions present and used' ($src -match 'function Get-BackgroundAppDenyList' -and $src -match 'function Test-BackgroundAppDenied' -and $src -match 'function Test-HpBloatApp' -and $src -match 'Test-HpBloatApp \$base' -and $src -match 'if \(Test-HpBloatApp \$Name\) \{ return \$true \}')
Check 'static: deny list resets non-listed apps (0/0) only with ResetNonDenied and skips already allowed' ($src -match "Name 'Disabled' -Value 0" -and $src -match "Name 'DisabledByUser' -Value 0" -and $src -match '\$wasDisabled' -and $src -match '\} elseif \(\$ResetNonDenied\) \{')
Check 'static: HP bloat guard protects OMEN/Hotkey/Diagnostics in Test-HpBloatApp' ($src -match "GamingHub\|OmenCommandCenter\|HPHotkey\|HPSystemEventUtility\|HPPCHardwareDiagnostics")
Check 'static: HttpAcceptLanguageOptOut=1' ($src -match "User Profile' -Name 'HttpAcceptLanguageOptOut' -Value 1")
Check 'static: VisualFXSetting=2 and MinAnimate=0' ($src -match "VisualEffects' -Name 'VisualFXSetting' -Value 2" -and $src -match "WindowMetrics' -Name 'MinAnimate' -Value '0'")
Check 'static: PrintNotify service in svcTrim' ($svcBlock -match "'PrintNotify'\s*=")
Check 'static: Ohman download verified (SHA-256, PE, no auto-run)' ($src -match 'api\.github\.com/repos/P4R1H/ohman/releases/latest' -and $src -match 'Select-OhmanAsset -Release' -and $src -match 'Get-FileSha256Hex -Path' -and $src -match 'SHA-256 ei täsmää' -and $src -match 'Test-PeFile -Path \$ohTmp' -and $src -match 'Ohman EI käynnistynyt automaattisesti')
Check 'static: Ohman not started automatically' (-not ($src -match 'Start-Process[^\r\n]*Ohman'))
Check 'static: XMP/EXPO not in Victus BIOS documented' ($src -match 'XMP/EXPO' -and $src -match 'ei ole XMP/EXPO-asetusta')

# Uusi kierros 4: valikoiva taustasovellusesto, uudet turvalliset tweakit, AC-asetukset.
Check 'static: Chat icon policy (ChatIcon=3)' ($src -match "Windows Chat' -Name 'ChatIcon' -Value 3")
Check 'static: search highlights policy' ($src -match "N = 'EnableDynamicContentInWSB'; V = 0;")
Check 'static: device metadata companion auto-install blocked (policy + local key)' ($src -match "Policies\\Microsoft\\Windows\\Device Metadata' -Name 'PreventDeviceMetadataFromNetwork' -Value 1" -and $src -match "CurrentVersion\\Device Metadata' -Name 'PreventDeviceMetadataFromNetwork' -Value 1")
Check 'static: transparency effects off' ($src -match "Themes\\Personalize' -Name 'EnableTransparency' -Value 0")
Check 'static: refresh rate check present and warns only for active adapter' ($src -match 'CurrentRefreshRate' -and $src -match 'MaxRefreshRate' -and $src -match 'NÄYTÖN TAATUUS' -and $src -match 'Virkistystaajuus' -and $src -match 'CurrentHorizontalResolution -gt 0\) -and \$curHz -lt \$maxHz')
Check 'static: no stale all-background-apps-off claim in script' (-not ($src -match 'taustasovellukset \(UWP/Store\) pois kaikilta' -or $src -match 'Taustasovellusten esto \(UWP/Store\) koskee kaikkia' -or $src -match 'on estetty kaikilta, myös Microsoftin omilta' -or $src -match 'Taustasovellukset \(UWP/Store\) pois kaikilta'))
Check 'static: no ForceDeny policy claim left in script text' (-not ($src -match 'ForceDeny-lista') -and -not ($src -match 'ForceDeny -lista') -and -not ($src -match 'per-app ForceDeny'))

# Uusi kierros 5: laajempi taustasovellusesto ja Wi-Fi maksimisuorituskyky.
Check 'static: deny list includes requested apps (Xbox/Game Pass, built-in, shell/start/search, frameworks, codecs, MSTeams, Quick Assist, HP apps)' ($src -match "'Microsoft\.GamingApp_8wekyb3d8bbwe'" -and $src -match "'Microsoft\.GamingServices_8wekyb3d8bbwe'" -and $src -match "'Microsoft\.XboxGamingOverlay_8wekyb3d8bbwe'" -and $src -match "'Microsoft\.Windows\.Photos_8wekyb3d8bbwe'" -and $src -match "'Microsoft\.WindowsCamera_8wekyb3d8bbwe'" -and $src -match "'Microsoft\.WindowsNotepad_8wekyb3d8bbwe'" -and $src -match "'Microsoft\.WindowsCalculator_8wekyb3d8bbwe'" -and $src -match "'Microsoft\.SecHealthUI_8wekyb3d8bbwe'" -and $src -match "'MicrosoftCorporationII\.QuickAssist_8wekyb3d8bbwe'" -and $src -match "'MSTeams_8wekyb3d8bbwe'" -and $src -match "'Microsoft\.Windows\.ShellExperienceHost_cw5n1h2txyewy'" -and $src -match "'Microsoft\.Windows\.StartMenuExperienceHost_cw5n1h2txyewy'" -and $src -match "'Microsoft\.Windows\.Search_cw5n1h2txyewy'" -and $src -match "'Microsoft\.VCLibs\.140\.00_8wekyb3d8bbwe'" -and $src -match "'Microsoft\.AV1VideoExtension_8wekyb3d8bbwe'" -and $src -match "'AD2F1837\.OMENCommandCenter_v10z8vjag6ke6'" -and $src -match "'AD2F1837\.HPHotkey_v10z8vjag6ke6'" -and $src -match "'AD2F1837\.HPSystemEventUtility_v10z8vjag6ke6'" -and $src -match "'AD2F1837\.HPPCHardwareDiagnosticsWindows_v10z8vjag6ke6'")
Check 'static: Store and App Installer not on deny list' (-not ($src -match "'Microsoft\.WindowsStore_8wekyb3d8bbwe'") -and -not ($src -match "'Microsoft\.DesktopAppInstaller_8wekyb3d8bbwe'"))
Check 'static: work Teams (MSTeams) only background-blocked, not removed by debloat' ($src -match "'MSTeams_8wekyb3d8bbwe'") -and -not ($src -match "(?m)^\s*'MSTeams'\s*$")
Check 'static: Wi-Fi power saving off on AC and DC' ($src -match "12bbebe6-58d6-4636-95bb-3217ef867c1a' -AC 0 -DC 0")
Check 'static: Wi-Fi power-save keywords off' ($src -match "'\*SelectiveSuspend'" -and $src -match "'\*uAPSD'" -and $src -match "'\*DeviceSleepOnDisconnect'")
Check 'static: TCP autotuning normal' ($src -match 'netsh int tcp set global autotuninglevel=normal')
Check 'static: no DNS writes' (-not ($src -match 'Set-DnsClientServerAddress|Set-DnsClientGlobalSetting|netsh\s+(?:interface\s+ip|int\s+ip)[^\r\n]*set\s+dns|Set-DnsServer'))

# Uusi kierros 6: 144 Hz näyttö, 79 palvelua + 7 käyttäjäpalvelumallia, 43 tehtävää, power-hienosäätö.
Check 'static: display max refresh rate section present' ($src -match '3b\. NÄYTTÖ: SUURIN TUETTU VIRKISTYSTAATUUS \(144 Hz\)')
Check 'static: display uses Win32 EnumDisplaySettingsW / ChangeDisplaySettingsExW / CDS_TEST / CDS_UPDATEREGISTRY' ($src -match 'EnumDisplaySettingsW' -and $src -match 'ChangeDisplaySettingsExW' -and $src -match 'CDS_TEST' -and $src -match 'CDS_UPDATEREGISTRY' -and $src -match 'public static int SetRate')
Check 'static: display section calls Set-DisplayMaxRefreshRate' ($src -match '\$dispRes = Set-DisplayMaxRefreshRate')
Check 'static: display RESTORE 5g embedded' ($src -match '# 5g\) Näytön virkistystaajuus takaisin' -and $src -match 'namespace VictusOptRestore' -and $src -match 'VictusOptRestore\.Display')
Check 'static: display change tracked for RESTORE' ($src -match '\$script:DisplayModeChanges\.Add\(' -and $src -match '\$script:DisplayModeChanges = New-Object')
Check 'static: section 1 refresh warning points to auto set' ($src -match 'Asetetaan suurin tuettu virkistystaajuus automaattisesti \(kohta 3b\)')
Check 'static: adaptive brightness off (AC 0 / DC 0)' ($src -match "fbd9aa66-9553-4097-ba44-ed6e9d65eab8' -AC 0 -DC 0")
Check 'static: USB 3 link power management AC 0 / DC 2' ($src -match "d4e98f31-5ffe-4ce1-be31-1b38b384c009' -AC 0 -DC 2")
Check 'static: overlay writes alias first then direct GUID fallback' ($src -match "/setacvalueindex 'OVERLAY_SCHEME_MAX'" -and $src.IndexOf("/setacvalueindex 'OVERLAY_SCHEME_MAX'") -lt $src.IndexOf('/setacvalueindex $Overlay $Sub $Setting $Value'))
Check 'static: overlay reapplies active scheme after changes' ($src -match '& powercfg /setactive \$scheme 2>\$null')
Check 'static: deny list includes Cortana and Print3D' ($src -match "'Microsoft\.549981C3F5F10_8wekyb3d8bbwe'" -and $src -match "'Microsoft\.Print3D_8wekyb3d8bbwe'")
Check 'static: HP Connection Optimizer / Sure Connect manual removal note' ($src -match 'HP Connection Optimizer\|HP Sure Connect' -and $src -match 'Poista HP Connection Optimizer \(HP Sure Connect\) käsin')
Check 'static: header documents per-user templates and DsmSvc' ($src -match '7 per-user-palvelumallia' -and $src -match 'DsmSvc \(Device Setup Manager\) jää päälle')
Check 'static: summary documents display and services tradeoffs' ($src -match 'Palvelut: 79 tavallista palvelua ja 7 per-user-palvelumallia pois' -and $src -match 'Näyttö: skripti asettaa suurimman tuetun virkistystaajuuden kiinteäksi')
Check 'static: display skips interlaced modes with DM_INTERLACED (0x2)' ($src -match 'dmDisplayFlags & 2' -and -not ($src -match 'dmDisplayFlags & 1'))
Check 'static: display preserves orientation and fixed-output scaling' ($src -match 'DM_DISPLAYORIENTATION' -and $src -match 'DM_DISPLAYFIXEDOUTPUT' -and $src -match '0x00000080' -and $src -match '0x20000000')
Check 'static: display error path adds manual note' ($src -match '(?s)\$dispRes\.Errors\.Count -gt 0.*?ManualNotes\.Add\(')
Check 'static: display change mentions DRR check' ($src -match 'Dynaaminen virkistystaajuus \(DRR\) -kytkimen, pidä se pois päältä' -and $src -match 'Tarkista, ettei Dynaaminen virkistystaajuus \(DRR\) ole päällä')

# Uusi kierros 7: Brave, Afterburner/Adrenalin/Ohman-varmistus ja prosessitavoite.
Check 'static: SkipApps mentions Brave' ($src -match 'älä asenna Bravea, MSI Afterburneria')
Check 'static: MaxProcesses param default 80' ($src -match '\[ValidateRange\(1, 1000\)\]\[int\]\$MaxProcesses = 80')
Check 'static: Brave install via winget Brave.Brave' ($src -match "Install-WingetApp -Winget \`$winget -Id 'Brave\.Brave' -FriendlyName 'Brave'")
Check 'static: Brave official fallback download (GitHub latest) with PE + signature + silent' ($src.Contains('https://github.com/brave/brave-browser/releases/latest/download/BraveBrowserStandaloneSetup.exe') -and $src -match 'Test-BraveInstallerSignature -Path \$braveTmp' -and $src -match 'Test-PeFile -Path \$braveTmp' -and $src -match 'Move-Item -LiteralPath \$braveTmp -Destination \$braveExe' -and $src -match 'Start-Process -FilePath \$braveExe -ArgumentList ''/silent'',''/install''' -and $src -match 'foreach \(\$bf in @\(\$braveTmp, \$braveExe\)\)')
Check 'static: Brave signature must be Valid and Brave Software' ($src -match '\$sig\.Status -ne ''Valid''' -and $src -match 'Brave Software')
Check 'static: Brave installed only when missing; detection paths + uninstall entry' ($src -match 'if \(Test-BraveInstalled\) \{' -and $src -match 'function Test-BraveInstalled' -and $src -match 'LOCALAPPDATA\\BraveSoftware\\Brave-Browser\\Application\\brave\.exe' -and $src -match '\^Brave\( Browser\)\?\$')
Check 'static: Brave browser not auto-started' (-not ($src -match 'Start-Process[^\r\n]*brave\.exe'))
Check 'static: Brave policies (background off, no preload, no metrics)' ($src.Contains("Set-Reg -Path 'HKLM:\SOFTWARE\Policies\BraveSoftware\Brave' -Name `$kv.N -Value `$kv.V -Type DWord -Why `$kv.W") -and ($src -match "N = 'NetworkPredictionOptions'; V = 2; W = 'Brave") -and ($src -match "N = 'MetricsReportingEnabled'; V = 0; W = 'Brave") -and ($src -match "N = 'BackgroundModeEnabled'; V = 0; W = 'Brave"))
Check 'static: Afterburner install still present (winget Guru3D.Afterburner, detection)' ($src.Contains("Install-WingetApp -Winget `$winget -Id 'Guru3D.Afterburner' -FriendlyName 'MSI Afterburner'") -and $src -match 'function Test-AfterburnerInstalled')
Check 'static: RTSS install still present' ($src.Contains("Install-WingetApp -Winget `$winget -Id 'Guru3D.RTSS' -FriendlyName 'RTSS'"))
Check 'static: AMD Adrenalin install still present (Auto-Detect + signature check)' ($src -match 'AMD-Software-Adrenalin-AutoDetect\.exe' -and $src -match 'Get-AuthenticodeSignature -FilePath \$amdExe' -and $src -match 'AMD Software: Adrenalin Edition')
Check 'static: Ohman fan control still downloaded (SHA-256 verified, not auto-started)' ($src -match 'Select-OhmanAsset -Release \$ohRel' -and $src -match 'Invoke-WebRequest -Uri \$ohAsset\.Url' -and $src -match 'Test-PeFile -Path \$ohTmp' -and $src -match 'Ohman EI käynnistynyt automaattisesti')
Check 'static: NPU, CPU and GPU optimizations still present' ($src -match 'configure --pmode performance' -and $src -match 'Set-PowerCfgValue -Scheme \$scheme -Sub \$subProc' -and $src -match "Name 'HwSchMode' -Value 2" -and $src -match "Set-DxPreferencePair -Name 'DirectXUserGlobalSettings'")
Check 'static: process limit helper used at start and end' (([regex]::Matches($src, 'Get-ProcessLimitStatus -Summary ')).Count -ge 2)
Check 'static: over process target lists third-party processes (start, end, manual note)' (([regex]::Matches($src, 'Get-ThirdPartyProcessSummary')).Count -ge 3 -and $src -match 'Suurimmat kolmannen osapuolen prosessit' -and $src -match 'Sulje tarpeettomat taustasovellukset; suurimmat kolmannen osapuolen prosessit')
Check 'static: start warns over process target; end reports OK/HUOM and manual note' ($src -match 'yli tavoitteen \(enintään' -and $src -match 'Prosessitavoite: \{0\} prosessia \(enintään \{1\}\)' -and $src -match 'Prosessitavoite: \{0\} prosessia, tavoite enintään \{1\}' -and $src -match 'Prosesseja oli ajon lopussa')
Check 'static: no broad user-process killing added' (-not ($src -match 'Get-Process[^\r\n]*\|\s*Stop-Process') -and -not ($src -match 'Stop-Process[^\r\n]*(chrome|brave|steam|discord)\.exe'))
Check 'static: header documents Brave, process target and no default-browser change' ($src -match 'Asentaa Brave-selaimen vain' -and $src -match 'prosessitavoitteeseen' -and $src -match 'Ei vaihda oletusselainta')

# ---- Yhteenveto ----
Write-Host ''
if ($script:Fail -gt 0) {
    Write-Host 'EPÄONNISTUNEET TESTIT:' -ForegroundColor Red
    foreach ($f in $script:FailedTests) { Write-Host "  - $f" -ForegroundColor Red }
    Write-Host ''
}
Write-Host ("TOTAL PASS: {0}  FAIL: {1}" -f $script:Pass, $script:Fail)
if ($script:Fail -gt 0) { exit 1 } else { exit 0 }
