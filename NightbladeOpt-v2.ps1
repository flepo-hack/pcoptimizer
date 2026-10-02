<#
==========================================================================================
  NIGHTBLADE X2 - ATLAS OS OPTIMIZER v2
  Kohde : MSI Nightblade X2 | i5-6400 (Skylake 4C/4T) | GTX 970 4GB | 16GB RAM | Win10 + AtlasOS
  Vaati : JÄRJESTELMÄNVALVOJA (muu kuin -Monitor ja -AuditOnly)

  KÄYTTÖ
    .\NightbladeOpt-v2.ps1                              oletus: Balanced
    .\NightbladeOpt-v2.ps1 -AuditOnly                   vain raportti, ei muutoksia
    .\NightbladeOpt-v2.ps1 -Profile Cool                sama pelisuoritus, vähemmän lämpöä idle
    .\NightbladeOpt-v2.ps1 -Profile Max                 kaikki päälle, kuumin
    .\NightbladeOpt-v2.ps1 -TrimServices -NetworkTuning  palvelut + verkkokortti
    .\NightbladeOpt-v2.ps1 -FsoExe "D:\Steam\...\game.exe"  FSO pois yhdestä pelistä
    .\NightbladeOpt-v2.ps1 -AfterburnerTask             Afterburner käynnistyy kirjautuessa
    .\NightbladeOpt-v2.ps1 -Monitor                     mittaa lämpöjä ja tehoa (ei admin)

  TÄMÄ SCRIPTI EI KOSKAAN
    - poista Defenderia, palomuuria, UAC:ta, Windows Updatea tai BitLockeria
    - kirjoita näytönohjaimen lukittuihin avaimiin (CoolBits tms. -> vain Afterburner)
    - koske tsc/HPET/disabledynamictick -kytkimiin muu kuin palauttaa ne oletukseen
==========================================================================================
#>
#Requires -Version 5.1
[CmdletBinding()]
param(
    [ValidateSet('Max','Balanced','Cool')][string]$Profile = 'Balanced',
    [switch]$AuditOnly,
    [switch]$NetworkTuning,
    [switch]$TrimServices,
    [switch]$SkipMpo,
    [string[]]$FsoExe = @(),
    [switch]$AfterburnerTask,
    [switch]$Monitor
)

$ErrorActionPreference = 'Continue'
$ProgressPreference    = 'SilentlyContinue'

# ==========================================================================================
# MONITORITILA  (ei tarvitse adminia, ei muuta mitään)
# ==========================================================================================
if ($Monitor) {
    Write-Host ''
    Write-Host '  LIVE-MITTAUS  (nvidia-smi 970:lle, CPU-kuorma, ACPI-lampotila)' -ForegroundColor Cyan
    Write-Host '  Pysahdy nayttolla tauolle  (Q poistuu)' -ForegroundColor DarkGray
    $smi = $null
    foreach ($c in @(
        "$env:ProgramFiles\NVIDIA Corporation\NVSMI\nvidia-smi.exe",
        "$env:SystemRoot\System32\nvidia-smi.exe",
        'nvidia-smi.exe')) {
        if ((Get-Command $c -ErrorAction SilentlyContinue)) { $smi = $c; break }
    }
    if (-not $smi) { Write-Host '  nvidia-smi ei loyty. Asenna NVIDIA ajuri uudelleen.' -ForegroundColor Red; exit 1 }

    $q = 'temperature.gpu,utilization.gpu,power.draw,power.limit,clocks.gr,clocks.mem'
    $qT = 'clocks_throttle_reasons.active'
    Write-Host ("  GPU: " + ((& $smi --query-gpu=name --format=csv,noheader) -join '')) -ForegroundColor White
    Write-Host '  aika   CPU   GPU-lampo  kayt  teho/limiitti  SM/Mem MHz  throttler' -ForegroundColor DarkGray
    while ($true) {
        $gpu = (& $smi --query-gpu=$q --format=csv,noheader,nounits 2>$null) -join ' | '
        $thr = ''
        try { $thr = (((& $smi --query-gpu=$qT --format=csv,noheader 2>$null) -join '') -replace 'Not Active','' ).Trim() } catch { }
        $cpu = [math]::Round((Get-CimInstance Win32_Processor).LoadPercentage)
        $tz  = ''
        try {
            $t = Get-CimInstance -Namespace 'root/wmi' -ClassName MSAcpi_ThermalZoneTemperature -ErrorAction Stop |
                 Where-Object { $_.CurrentTemperature -gt 0 } | Select-Object -First 1
            if ($t) { $tz = ' {0}C' -f [math]::Round(($t.CurrentTemperature / 10) - 273.15) }
        } catch { }
        Write-Host ("  {0} {1,3}%{2}  {3}  {4}" -f (Get-Date).ToString('HH:mm:ss'), $cpu, $tz, $gpu, $thr)
        Start-Sleep -Seconds 2
    }
}

# ==========================================================================================
# 0.  ALOITUS
# ==========================================================================================
$principal = [Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host ''
    Write-Host 'VIRHE: Aja skripti JÄRJESTELMÄNVALVOJANA.' -ForegroundColor Red
    Write-Host '       Haku > powershell > Suorita järjestelmänvalvojana' -ForegroundColor DarkGray
    Write-Host '       (HUOM: -Monitor ja -AuditOnly toimivat ilman adminia.)' -ForegroundColor DarkGray
    exit 1
}

$RootDir = Join-Path $env:ProgramData 'NightbladeOpt'
$Backup  = Join-Path $RootDir ('Backup-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
if (-not $AuditOnly) { New-Item -Path $Backup -ItemType Directory -Force | Out-Null }

$script:Log     = New-Object System.Collections.Generic.List[string]
$script:Backups = New-Object System.Collections.Generic.List[string]
$script:Created = New-Object System.Collections.Generic.List[string]
$script:Changed = 0
$script:Failed  = 0

function Write-Log {
    param([string]$Text, [System.ConsoleColor]$Color = 'Gray')
    $script:Log.Add($Text)
    Write-Host $Text -ForegroundColor $Color
}
function Write-Section {
    param([string]$Title)
    Write-Host ''
    Write-Host ('=' * 88) -ForegroundColor DarkCyan
    Write-Host "  $Title" -ForegroundColor Cyan
    Write-Host ('=' * 88) -ForegroundColor DarkCyan
}
function Write-Note { param([string]$Text) Write-Log "   $Text" -Color DarkGray }

$KindMap = @{
    'DWord'        = [Microsoft.Win32.RegistryValueKind]::DWord
    'QWord'        = [Microsoft.Win32.RegistryValueKind]::QWord
    'String'       = [Microsoft.Win32.RegistryValueKind]::String
    'ExpandString' = [Microsoft.Win32.RegistryValueKind]::ExpandString
    'MultiString'  = [Microsoft.Win32.RegistryValueKind]::MultiString
}

function Ensure-RegKey {
    param([Parameter(Mandatory)][string]$Path)
    if (Test-Path -LiteralPath $Path) { return }
    $parts = $Path -split '\\'
    if ($parts.Count -lt 3) { return }
    $cur = ($parts[0..1] -join '\')
    foreach ($p in $parts[2..($parts.Count - 1)]) {
        if ([string]::IsNullOrWhiteSpace($p)) { continue }
        $cur = "$cur\$p"
        if (-not (Test-Path -LiteralPath $cur)) { New-Item -Path $cur -Force -ErrorAction SilentlyContinue | Out-Null }
    }
}
function Get-RegRaw {
    param([Parameter(Mandatory)][string]$Path, [Parameter(Mandatory)][string]$Name)
    if (-not (Test-Path -LiteralPath $Path)) { return $null }
    try { $item = Get-Item -LiteralPath $Path -ErrorAction Stop } catch { return $null }
    try {
        return [pscustomobject]@{ Exists = $true; Kind = $item.GetValueKind($Name); Value = $item.GetValue($Name) }
    } catch { return [pscustomobject]@{ Exists = $false; Kind = $null; Value = $null } }
}

# v1-versio heitti virheen merkkijonoilla: [decimal]'Games' -> poikkeus -> aina "päivitetty".
function Test-SameValue {
    param($Cur, $Want)
    if ($null -eq $Cur -or -not $Cur.Exists) { return $false }
    $a = $Cur.Value; $b = $Want
    if ($a -is [array]) { $a = ($a -join "`0") }
    if ($b -is [array]) { $b = ($b -join "`0") }
    if ($a -is [string] -or $b -is [string]) { return ([string]$a -ceq [string]$b) }
    # DWORD: rekistri luetaan Int32, joten 0xFFFFFFFF voi tulla -1:na. Maskataan molemmat.
    try { return (([int64]$a -band 0xFFFFFFFF) -eq ([int64]$b -band 0xFFFFFFFF)) } catch { return ($a -eq $b) }
}

function Backup-RegKey {
    param([string]$Path, [string]$Tag)
    if ($script:Backups -contains $Path) { return }
    if (-not (Test-Path -LiteralPath $Path)) { return }
    $plain = $Path -replace '^Microsoft\.PowerShell\.Core\\Registry::', ''
    $plain = $plain -replace '^HK(LM|CU|CR|U):\\', 'HK$1\'
    $plain = $plain -replace '^HKEY_LOCAL_MACHINE\\', 'HKLM\'
    $plain = $plain -replace '^HKEY_CURRENT_USER\\',  'HKCU\'
    $file  = Join-Path $Backup ('{0}_{1}.reg' -f ($Tag -replace '[^A-Za-z0-9]', '_'), $script:Backups.Count)
    try {
        & reg.exe export $plain $file /y 2>$null | Out-Null
        if (Test-Path -LiteralPath $file) { $script:Backups.Add($Path) | Out-Null }
    } catch { }
}

function Set-Reg {
    param(
        [Parameter(Mandatory)][string]$Path,
        [Parameter(Mandatory)][string]$Name,
        [Parameter(Mandatory)][AllowNull()][object]$Value,
        [ValidateSet('DWord','QWord','String','ExpandString','MultiString')][string]$Type = 'DWord',
        [string]$Why = '',
        [switch]$Remove
    )
    $cur = Get-RegRaw -Path $Path -Name $Name
    $has = [bool]($cur -and $cur.Exists)
    $old = if ($has) { $cur.Value } else { '(puuttui)' }
    $lbl = if ($Remove) { '[POISTETAAN]' } else { "[$($Type)]   " }

    if ($AuditOnly) {
        if ($Remove) {
            if ($has) { Write-Log "   [TULISI   ] $Name = $old  ($Why)" -Color Yellow }
            else      { Write-Log "   [OK-VALMIS] $Name (ei poistettavaa)" -Color DarkGray }
        } elseif ($has -and $cur.Kind -eq $KindMap[$Type] -and (Test-SameValue $cur $Value)) {
            Write-Log "   [OK-VALMIS] $Name = $Value" -Color DarkGray
        } else {
            Write-Log "   [TULISI   ] $Name : $old -> $Value  ($Why)" -Color Green
        }
        return
    }

    Ensure-RegKey -Path $Path
    Backup-RegKey -Path $Path -Tag $Name

    if ($Remove) {
        if (-not $has) { Write-Log "   [OK-VALMIS] $Name (ei poistettavaa)" -Color DarkGray; return }
        try {
            Remove-ItemProperty -LiteralPath $Path -Name $Name -Force -ErrorAction Stop
            $script:Changed++
            Write-Log "   [POISTETTU ] $Name (oli $old)  ($Why)" -Color Yellow
        } catch { $script:Failed++; Write-Log "   [EI ONNISTU] $Name : $($_.Exception.Message)" -Color Red }
        return
    }

    if ($has -and $cur.Kind -eq $KindMap[$Type] -and (Test-SameValue $cur $Value)) {
        Write-Log "   [OK-VALMIS] $Name = $Value" -Color DarkGray
        return
    }
    try {
        if ($has) { Remove-ItemProperty -LiteralPath $Path -Name $Name -Force -ErrorAction SilentlyContinue }
        New-ItemProperty -LiteralPath $Path -Name $Name -Value $Value -PropertyType $Type -Force -ErrorAction Stop | Out-Null
        $check = Get-RegRaw -Path $Path -Name $Name
        if (-not ($check -and $check.Exists -and $check.Kind -eq $KindMap[$Type] -and (Test-SameValue $check $Value))) {
            throw 'avain lukittu tai kirjoitus estetty'
        }
        $script:Changed++
        if (-not $has) { $script:Created.Add(("{0}`t{1}" -f $Path, $Name)) | Out-Null }
        Write-Log "   [PAIVITETTY] $Name : $old -> $Value  ($Why)" -Color Green
    } catch {
        $script:Failed++
        Write-Log "   [EI ONNISTU] $Name : $old -> $Value : $($_.Exception.Message)" -Color Red
    }
}

function Set-ServiceStart {
    param([string]$Name, [int]$Start, [string]$Why, [switch]$Stop)
    Set-Reg -Path "HKLM:\SYSTEM\CurrentControlSet\Services\$Name" -Name 'Start' -Value $Start -Type DWord -Why $Why
    if ($Stop -and -not $AuditOnly) {
        try {
            if ((Get-Service -Name $Name -ErrorAction Stop).Status -ne 'Stopped') {
                Stop-Service -Name $Name -Force -ErrorAction Stop
                Write-Log "   [PYSAYTETTY] palvelu $Name" -Color Yellow
            }
        } catch { }
    }
}

# v1 kirjoitti arvot silmasta kysymatta nykyistä arvoa. Nyt ollaan rehellisiä.
function Get-PowerCfgValue {
    param([string]$Sub, [string]$Target)
    $out = & powercfg /query SCHEME_CURRENT $Sub $Target 2>$null
    if (-not $out) { return $null }
    $txt = ($out -join "`n")
    $m = [regex]::Match($txt, 'Current AC Power Setting Index:\s*0x([0-9a-fA-F]+)')
    if ($m.Success) { return [convert]::ToInt64($m.Groups[1].Value, 16) }
    return $null
}
function Set-PowerCfg {
    param(
        [Parameter(Mandatory)][string]$Sub,
        [string]$Alias = '',
        [string]$Guid = '',
        [Parameter(Mandatory)][int]$Value,
        [string]$Why = ''
    )
    $target = if ($Guid) { $Guid } else { $Alias }
    $cur    = Get-PowerCfgValue -Sub $Sub -Target $target
    $label  = "$Sub / $target"
    if ($null -eq $cur) { Write-Log "   [EI TUETA ] $label  ($Why)" -Color DarkGray; return }
    if ($cur -eq $Value) { Write-Log "   [OK-VALMIS] $label = $Value" -Color DarkGray; return }
    if ($AuditOnly)  { Write-Log "   [TULISI   ] $label : $cur -> $Value  ($Why)" -Color Green; return }
    & powercfg /setacvalueindex SCHEME_CURRENT $Sub $target $Value 2>$null | Out-Null
    & powercfg /setdcvalueindex SCHEME_CURRENT $Sub $target $Value 2>$null | Out-Null
    & powercfg /setactive SCHEME_CURRENT 2>$null | Out-Null
    $now = Get-PowerCfgValue -Sub $Sub -Target $target
    if ($now -eq $Value) {
        $script:Changed++
        Write-Log "   [SET      ] $label : $cur -> $Value  ($Why)" -Color Green
    } else {
        Write-Log "   [EI ONNISTU] $label (lukittu tai ei tuettu)  ($Why)" -Color DarkGray
    }
}

# ==========================================================================================
# REKISTRIPOLUT
# ==========================================================================================
$mmPath    = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile'
$gamesPath = "$mmPath\Tasks\Games"
$memPath   = 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management'
$gfxPath   = 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers'
$prioPath  = 'HKLM:\SYSTEM\CurrentControlSet\Control\PriorityControl'
$tcpPath   = 'HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces'
$dwmPath   = 'HKLM:\SOFTWARE\Microsoft\Windows\Dwm'
$hvciPath  = 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity'
$upScheme  = 'e9a42b02-d5df-448d-aa00-03f14749eb61'

Write-Host ''
Write-Host '##########################################################################################' -ForegroundColor Cyan
Write-Host '#  NIGHTBLADE X2  -  ATLAS OS OPTIMIZER v2                                                  #' -ForegroundColor Cyan
Write-Host ("#  i5-6400 (Skylake) / GTX 970 4GB / 16GB / Win10 + AtlasOS      Profiili: {0,-9}          #" -f $Profile) -ForegroundColor Cyan
Write-Host '##########################################################################################' -ForegroundColor Cyan
Write-Log "Varmuuskopiohakemisto : $Backup"
if ($AuditOnly) { Write-Log "Tila                  : VAIN TARKISTUS - mitään ei muutettu" -Color Cyan }
else            { Write-Log "Tila                  : KIRJOITETAAN rekistriin" -Color Cyan }
Write-Note 'HUOM: HKCU-asetukset kirjoitetaan tälle käyttäjälle. Älä aja toisella admin-tilillä.'

# ==========================================================================================
# 1.  TERVEYSTARKASTUS  (paljon tärkeampi kuin optimointi)
# ==========================================================================================
Write-Section '1. LAITERAPORTIT JA TERVEYSTARKASTUS'

$hw = [ordered]@{}
try {
    $cpu = Get-CimInstance Win32_Processor -ErrorAction Stop | Select-Object -First 1
    Write-Log ('   CPU    : {0}  {1}C/{2}T  nyky {3} GHz / max {4} GHz' -f $cpu.Name.Trim(), $cpu.NumberOfCores,
        $cpu.NumberOfLogicalProcessors, [math]::Round($cpu.CurrentClockSpeed/1000,2), [math]::Round($cpu.MaxClockSpeed/1000,2)) -Color White
} catch { Write-Log '   CPU    : ei luettavissa' -Color DarkGray }

try {
    foreach ($g in @(Get-CimInstance Win32_VideoController)) {
        Write-Log ('   GPU    : {0}  {1} MB  ajuri {2}' -f $g.Name.Trim(), $g.AdapterRAM, $g.DriverVersion) -Color White
    }
} catch { }

# --- RAM: kanava ja nopeus. Tämä on yleisin piilotettu pullonkaula. ---
try {
    $ram = @(Get-CimInstance Win32_PhysicalMemory -ErrorAction Stop)
    $totalGB = [math]::Round((($ram | Measure-Object Capacity -Sum).Sum / 1GB), 1)
    $spd = ($ram | Select-Object -First 1).ConfiguredClockSpeed
    $maxSpd = ($ram | Select-Object -First 1).MaxClockSpeed
    Write-Log ('   RAM    : {0} GB / {1} kpl  ({2})  {3} MHz (max {4} MHz)' -f $totalGB, $ram.Count,
        (($ram | ForEach-Object { "$($_.DeviceLocator):$([math]::Round($_.Capacity/1GB,1))GB" }) -join ', '), $spd, $maxSpd) -Color White
    $caps = @($ram | ForEach-Object { [decimal]$_.Capacity } | Sort-Object -Unique)
    if ($ram.Count -lt 2) {
        Write-Log '   ==> SINGLE CHANNEL. Yksi isoimmista FPS-pudotuksista + myös iGPU kärsii.' -Color Yellow
        Write-Note 'LISAA 2. MODUULI (mieluiten 2x8 GB tai 2x16 GB). Halvin yksittainen ostos tähän koneeseen.'
    } elseif ($caps.Count -gt 1) {
        Write-Log '   ==> EPASYMMETRINEN RAM. CPU pyörii single-channelilla. Korjaa tämä ensin.' -Color Yellow
    } else {
        Write-Log '   ==> RAM symmetrinen (dual channel mahdollinen). Varmista BIOSista.' -Color Green
    }
    if ($spd -and $maxSpd -and $spd -lt $maxSpd) {
        Write-Log ("   ==> RAM pyorii {0} MHz vaikka se kestaisi {1} MHz. Tarkista BIOS/XMP." -f $spd, $maxSpd) -Color Yellow
    } elseif ($spd -and $spd -lt 2400) {
        Write-Log '   ==> RAM hidas. Nightblade X2 tukee natiivisti 2400 MHz DDR4:ia.' -Color Yellow
    }
} catch { }

# --- Kiint levy: TRIM ja vapaa tila. ---
try {
    $trimOut = (& fsutil behavior query DisableDeleteNotify 2>$null) -join ' '
    if ($trimOut -match '= 0') { Write-Log '   TRIM   : PAELLE (oikein)' -Color Green }
    elseif ($trimOut -match '= 1') { Write-Log '   TRIM   : POIS! SSD alkaa hidastua ja kuluttaa enemman kirjoitusta.' -Color Red }
} catch { }
try {
    foreach ($d in @(Get-PSDrive -PSProvider FileSystem | Where-Object { $_.Used -ne $null })) {
        $freeGB = [math]::Round($d.Free / 1GB, 1)
        if ($freeGB -lt 30 -and $d.Root -ne $null) {
            Write-Log ('   LEVY   : {0} vapaa {1} GB  (alle 30 GB = SSD hidastuu, siivota C:)' -f $d.Root, $freeGB) -Color Yellow
        } elseif ($freeGB -ge 30) {
            Write-Log ('   LEVY   : {0} vapaa {1} GB' -f $d.Root, $freeGB) -Color DarkGray
        }
    }
} catch { }

# --- HVCI / VBS: yksi suurimmista aidosta nykyisistä pelihyödyistä, jos se on päällä. ---
$hvci = $null
try {
    $dg = Get-CimInstance -Namespace 'root\Microsoft\Windows\DeviceGuard' -ClassName Win32_DeviceGuard -ErrorAction Stop
    $hvci = $dg.SecurityServicesConfigured -contains 2
    $vbs  = $dg.VirtualizationBasedSecurityStatus -eq 1
} catch { }
if ($hvci) {
    Write-Log '   HVCI   : PAELLE (Muistien eheys). Kuluttaa 5-10 % suorituskykysta 4C/4T:lla.' -Color Yellow
    Set-Reg -Path $hvciPath -Name 'Enabled' -Value 0 -Type DWord -Why 'HVCI pois. 5-10 % pelis suorituskyky 4C/4T:lla.'
    Write-Note 'Vaatii uudelleenkaynnistyksen. Varmista et et meneta mitään tärkeaa kaynnistyksen jalkeen.'
} elseif ($null -eq $hvci) {
    Write-Note 'HVCI-tilaa ei voitu lukea (Win10 1903+ vaatii). Tarkista msinfo32 > "Suorituskykyvalvonta".'
} else {
    Write-Log '   HVCI   : pois päältä (oikein)' -Color DarkGray
}
if ($vbs) { Write-Note 'VBS (virtualisointipohjainen suojaus) on kaytossa - se nollaa suorituskykyja hieman.' }

# --- Defenderin todellinen tila. ATLAS OS vaihtaa sen päälle/pois itsestään. ---
try {
    $mp = Get-MpComputerStatus -ErrorAction Stop
    if ($mp.RealTimeProtectionEnabled) {
        Write-Log '   DEFENDER: Reaaliaikainen suojaus PAALLE. 5-25 % CPU kaikissa ohjelmissa.' -Color Yellow
        Write-Note 'Jos et halua sita: AtlasOS > Optimization > Security. Tai: Set-MpPreference -DisableRealtimeMonitoring $true'
    } else {
        Write-Log '   DEFENDER: reaaliaikainen suojaus pois' -Color DarkGray
    }
} catch { Write-Note 'Defenderin tilaa ei voitu lukea (AtlasOS voi olla muokannut sita).' }

# --- Taustat, jotka syövät suorituskykyä huomaamatta. ---
try {
    $bad = @(Get-Process -ErrorAction SilentlyContinue | Where-Object {
        $_.ProcessName -match '^(OneDrive|GameBar|GameBarPresenceWriter|XboxGameBar|obs64|NVIDIA Share|nvspsrv)$' })
    if ($bad) {
        Write-Log ('   TAUSTA : {0} kaynnissa' -f (($bad | ForEach-Object { $_.ProcessName } | Sort-Object -Unique) -join ', ')) -Color Yellow
        Write-Note 'Nvidia Share/OBS kaappaavat ruutua ja vievat 5-15 %. Sulje ne kun pelaat.'
    }
} catch { }

# --- Ajastin, joka on ykkostekijä nykimykseen. ---
$dyn = ((& bcdedit /enum '{current}' 2>$null) -join "`n")
if ($dyn -match 'disabledynamictick\s+Yes') {
    Write-Log '   BCDEDIT: disabledynamictick = Yes. NOLLAUSKOHDASSA korjataan (aiheuttaa napping-viivetta).' -Color Yellow
} else {
    Write-Log '   BCDEDIT: disabledynamictick = no (oikein)' -Color DarkGray
}

# ==========================================================================================
# 2.  VIRRANHALLINTA JA YDINPAKOFFI
# ==========================================================================================
Write-Section '2. VIRRANHALLINTA JA YDINPAKOFFI'

$prevScheme = $null
$curSchemeTxt = ((& powercfg /getactivescheme 2>$null) -join ' ')
if ($curSchemeTxt -match '([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})') { $prevScheme = $Matches[1] }
if ($AuditOnly) {
    Write-Log '   [TULISI  ] virransuunnitelma = Ultimate Performance' -Color DarkGray
} else {
    $list = ((& powercfg /list 2>$null) -join "`n")
    if ($list -notmatch [regex]::Escape($upScheme)) {
        Write-Log '   Ultimate Performance puuttuu -> kopioidaan High Performance' -Color Yellow
        & powercfg /duplicatescheme 8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c 2>$null | Out-Null
    }
    & powercfg /setactive $upScheme 2>$null | Out-Null
    $now = ((& powercfg /getactivescheme 2>$null) -join ' ')
    if ($now -match [regex]::Escape($upScheme)) {
        $script:Changed++
        Write-Log '   [SET     ] virransuunnitelma = Ultimate Performance' -Color Green
    } else { Write-Log "   [EI ONNISTU] virransuunnitelma ($now)" -Color Red }
}

# KRIITTINEN KORJAUS v1:een.
# be337238-... = "Processor performance boost mode", skala 0-100 (100 = Aggressive).
# v1 asetti arvoksi 2, joka pyysi Windowsia olemaan aggressiivisesti boostamatta.
# Skylakella tämä ON se nappi joka hallitsee turbotilaa - ei min cpu%.
Set-PowerCfg -Sub SUB_PROCESSOR -Guid 'be337238-0d82-4146-a960-4f3749d470c7' `
    -Value $(if ($Profile -eq 'Cool') { 40 } else { 100 }) `
    -Why 'Turbon ajuri. 100 = Aggressive. (v1 asetti tahan 2 = EI boostia.)'

# Skylake EI OMAA SpeedShiftia (se tuli 8. sukupolvesta). PROCTHROTTLEMIN toimii
# oikeasti ja 100 % = pakottaa ydintä PYSYMASTÄN 3.5 GHz -> +20-25 W ja +15 C turhaan.
# Siksi arvo pidetaan pienenä: vähintään idle on viileä, ja peli herättää ytimen heti.
$minPct = switch ($Profile) { 'Max' { 5 } 'Cool' { 1 } default { 5 } }
Set-PowerCfg -Sub SUB_PROCESSOR -Alias PROCTHROTTLEMIN -Value $minPct `
    -Why "Alin kellotaajuus $minPct%. Skylake ei omma SpeedShiftia - 100 % pitaisi ydinta 3.5 GHz asti."
Set-PowerCfg -Sub SUB_PROCESSOR -Alias PROCTHROTTLEMAX -Value 100 `
    -Why 'Ydin ei laske koskaan peruskellon alle. Turboa ohjaa ylla oleva boost mode.'

if ($Profile -ne 'Cool') {
    Set-PowerCfg -Sub SUB_PROCESSOR -Alias CPMINCORES -Value 100 -Why 'Core unparking: kaikki 4 ydinta pysyy heralla.'
}
if ($Profile -eq 'Max') {
    # GUID-muodot ovat varmoja; powercfg-alias vaihtelee Windows-versioiden valilla.
    Set-PowerCfg -Sub SUB_PROCESSOR -Guid '893dee8e-2bef-41e0-89c6-b55d0929964c' -Value 10 -Why 'P-state nousee jo 10 % kuormalla.'
    Set-PowerCfg -Sub SUB_PROCESSOR -Guid 'bc5038f7-23e0-4960-96da-33abaf5935ec' -Value  8 -Why 'P-state laskee vasta 8 % kuormalla.'
}

# PCIe ASPM. HUOM: v1 pakosti ASPM=0 aina. Se pitää GPU:n ja PCIe-linit valmiina,
# joten GPU ei pysty lepotilaan ja kone on tyhjempi lempimpi. Cool-profiilissa
# jätetään oletus, Max-profiilissa se auttaa vain latencyyn.
if ($Profile -eq 'Max') {
    Set-PowerCfg -Sub SUB_PCIEXPRESS -Alias ASPM -Value 0 -Why 'PCIe-lepotila pois: +5-15 W, pienempi heraysviive.'
}
Set-PowerCfg -Sub SUB_DISK -Alias DISKIDLE -Value 0 -Why 'Levy ei nuku (SSD:lla halpa).'
if ($Profile -ne 'Cool') {
    Set-PowerCfg -Sub SUB_USB -Alias USBSELECTIVE -Value 0 -Why 'USB-automaattisammutus pois (valkykkyva hiiri/kuulokkeet).'
} else {
    Set-PowerCfg -Sub SUB_USB -Alias USBSELECTIVE -Value 3 -Why 'USB-lepotila päälle (Cool): vähentää kuumuutta idle.'
}

# ==========================================================================================
# 3.  MMCSS JA PROSESSORIAJOITUS
# ==========================================================================================
Write-Section '3. MMCSS (MULTIMEDIA-AIKATAULU) JA AJOITUS'

# Windows jättää oletuksena aina ~20 % CPU:ta taustatyölle ja se estää MMCSS-tehtäviltä
# (peleiltä) yli 80 %:n. Tämä on oikea rekisteripohjainen Win10-korjaus.
Set-Reg -Path $mmPath -Name 'SystemResponsiveness' -Value 0 -Type DWord `
    -Why 'EI 20 % CPU-varausta taustalle. Suurin rekisteripohjainen yksittainen korjaus Win10:lla.'
Set-Reg -Path $mmPath -Name 'NetworkThrottlingIndex' -Value ([uint32]::MaxValue) -Type DWord `
    -Why 'Multimedian verkkothrottle pois.'
Set-Reg -Path $mmPath -Name 'Games' -Value 'Games' -Type String -Why 'Rekisteroi MMCSS Games-tehtava (muuten alla olevat arvot eivät kaytössä).'
Set-Reg -Path $gamesPath -Name 'SFIO Priority'      -Value 'High'  -Type String -Why 'Pelille korkea QoS.'
Set-Reg -Path $gamesPath -Name 'Priority'           -Value 6       -Type DWord  -Why 'MMCSS-prioriteettiluokka 6.'
Set-Reg -Path $gamesPath -Name 'GPU Priority'       -Value 8       -Type DWord  -Why 'GPU-prioriteetti maksimiin.'
Set-Reg -Path $gamesPath -Name 'Scheduling Category' -Value 'High'  -Type String -Why 'Ajastusluokka High.'
Set-Reg -Path $prioPath -Name 'Win32PrioritySeparation' -Value 38 -Type DWord -Why 'Oletusarvo 38 (lyhyt kvantti etualan prosessille).'

# Spectre-ohitus ei paranna mitään ja estää tulevat korjaukset.
Set-Reg -Path $memPath -Name 'FeatureSettingsOverride'     -Value $null -Type DWord -Remove -Why 'Turhan Spectre-ohituksen pois.'
Set-Reg -Path $memPath -Name 'FeatureSettingsOverrideMask' -Value $null -Type DWord -Remove -Why 'Sama koskee maskia.'

# ==========================================================================================
# 4.  MUISTI, SSD, KÄYNNISTYS
# ==========================================================================================
Write-Section '4. MUISTINHALLINTA, SSD JA KÄYNNISTYS'

Set-Reg -Path $memPath -Name 'NtfsDisableLastAccessUpdate' -Value 1 -Type DWord -Why 'Ei atime-kirjoituksia -> lyhyempi I/O-viive.'
Set-Reg -Path "$memPath\PrefetchSettings" -Name 'EnablePrefetcher'  -Value 3 -Type DWord -Why 'Prefetch muistissa + levylla (oikea arvo SSD:lla).'
Set-Reg -Path "$memPath\PrefetchSettings" -Name 'EnableSuperfetch'   -Value 0 -Type DWord -Why 'Superfetch on kiintolevy tekniikka.'
Set-Reg -Path "$memPath\PrefetchSettings" -Name 'EnableSourcePaging' -Value 0 -Type DWord -Why 'Paging-tiedostojen esilukeminen pois.'
Set-Reg -Path $memPath -Name 'ClearPageFileAtShutdown' -Value 0 -Type DWord -Why 'Ei turhaa levynkirjoitusta sammutettaessa.'
Set-Reg -Path $memPath -Name 'DisablePagingExecutive'  -Value 0 -Type DWord -Why 'Varmistetaan etta paging executive on paalla.'
Set-Reg -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power' -Name 'HiberbootEnabled' -Value 0 -Type DWord -Why 'Fast Startup pois: turha levynkirjoitus + hidas kaynnistys.'

# ==========================================================================================
# 5.  NVIDIA GTX 970 / DWM / PELITILA
# ==========================================================================================
Write-Section '5. NVIDIA GTX 970, DWM JA PELITILA'

# TDR. 970:n 4 GB VRAM loppuu helposti -> kulmayritys jumissa -> TDR nollaa kaistan.
# Tama on tyypillisin "peli toimii 3 minuuttia ja sitten kaatuu" -virhe.
Set-Reg -Path $gfxPath -Name 'TdrDelay' -Value 10 -Type DWord -Why 'TDR-nollaus 2 s -> 10 s. Kaatumiset loppuvat.'
Set-Reg -Path $gfxPath -Name 'TdrDDI'   -Value 20 -Type DWord -Why 'Kayttajalaitetilan nollaus 20 s.'

# HUOM: v1 kirjoitti disabledynamictick = Yes. Se on Windows 10 2004+:lla ohitettu ja
# kaytannossa se joko jaadyttaa koneen tai aiheuttaa 10 ms tason napping-viiveen.
# Palautus oletukseen tapahtuu kohdassa 9, ja kohdassa 1 se tarkistetaan.

# Game DVR / Game Bar taustatallennus vie 5-15 % kaikissa peleissa taustalla.
Set-Reg -Path 'HKCU:\System\GameConfigStore' -Name 'GameDVR_Enabled' -Value 0 -Type DWord -Why 'Pelitallennus pois paaltä.'
Set-Reg -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR' -Name 'AppCaptureEnabled' -Value 0 -Type DWord -Why 'Sama uudemmissa Windowseissa.'
Set-Reg -Path 'HKCU:\Software\Microsoft\GameBar' -Name 'UseNexusForGameBarEnabled' -Value 0 -Type DWord -Why 'Game Bar -helayksikko ei toimi Win10:ssä.'
Set-Reg -Path 'HKCU:\Software\Microsoft\GameBar' -Name 'AutoGameModeEnabled' -Value 1 -Type DWord -Why 'GAME MODE PAALLE. Yksi harvoista kytkimista joka oikeasti auttaa.'
Set-Reg -Path 'HKCU:\Software\Microsoft\GameBar' -Name 'AllowAutoGameMode' -Value 1 -Type DWord -Why 'Sallii Game Moden alle.'
Set-Reg -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\GameDVR' -Name 'AllowGameDVR' -Value 0 -Type DWord -Why 'Yhtenaistetty esto varmuuden vuoksi.'

# Fullscreen Optimizations. Win10 2004+ ottaa ne oletuksena paalle ja ne
# VAIVATTAVAT useilla ajureilla: kaistanvaihto, kuvien ylisuodatus, ruutukaappaus.
# Ylla oleva -FsoExe kirjoittaa tamän yhdelle pelille kerrallaan.
if ($FsoExe.Count -gt 0) {
    foreach ($exe in $FsoExe) {
        $key = 'HKCU:\System\GameConfigStore\' + $exe.Trim()
        Set-Reg -Path $key -Name 'FullscreenOptimizationEnabled' -Value 0 -Type DWord `
            -Why 'Fullscreen Optimizations pois tasta pelista.'
    }
} else {
    Write-Note 'HUOM: aja -FsoExe "D:\Steam\steamapps\common\<peli>\<peli>.exe" jos pelissa on nykimysta/bandingia.'
}

# DWM:n Multi-Plane Overlay. MPO paalla aiheuttaa ajoittain 1-5 % FPS-pudotuksen ja
# joillain koneilla jopa valkoisen ruudun. Kokemus: hyoyty on yleensä pieni mutta reaali.
if ($SkipMpo) {
    Write-Note 'MPO (OverlayTestMode) jätetään koskematta -SkipMpo -lipulla.'
} else {
    Set-Reg -Path $dwmPath -Name 'OverlayTestMode' -Value 5 -Type DWord `
        -Why 'MPO nayttooptimointi pois (vaatii kaynnistyksen; vaikuttaa vain DWM:hen, ei ajuriin).'
}

# HwSchMode = 1 (normaali ajastus). 4C/4T:lla laitteiston ajastus on yleensa huonompi.
Set-Reg -Path $gfxPath -Name 'HwSchMode' -Value 1 -Type DWord -Why 'Normaali ajastus (laitteiston ajastus ei sovi 4 ytimelle).'

# NVIDIA CoolBits / Triple Buffering / vakiokello jne.: NÄINÄ VAIN AFTERBURNERILLA.
# Näytönohjaimen avaimet ovat kirjoituslukittuja järjestelmänvalvojallekin, ja
# HKLM:\SOFTWARE\NVIDIA Corporation\Global\NVTweak on kuollut polku vuodesta 2004.
# Siksi tähän ei kirjoiteta mitään - se olisi pelkkää placeboa. Ohjeet kohdassa A.

# ==========================================================================================
# 6.  VERKKOLATENSSI
# ==========================================================================================
Write-Section '6. VERKKOLATENSSI'

# Windows kuittaa TCP-datagramit ~1/2 s valein -> 1 = kuittaa heti.
if ($AuditOnly) {
    Write-Log '   [TULISI  ] TcpAckFrequency=1 jokaiseen verkkoliitantaan' -Color DarkGray
} else {
    foreach ($nic in @(Get-ChildItem -Path $tcpPath -ErrorAction SilentlyContinue)) {
        Set-Reg -Path $nic.PSPath -Name 'TcpAckFrequency' -Value 1 -Type DWord -Why 'ACK heti, ei viiveellä.'
        if ($NetworkTuning) {
            Set-Reg -Path $nic.PSPath -Name 'TCPNoDelay' -Value 1 -Type DWord -Why 'Nagle pois.'
        }
    }
}

if ($NetworkTuning -and -not $AuditOnly) {
    try {
        $adapters = @(Get-NetAdapter -ErrorAction Stop | Where-Object { $_.Status -eq 'Up' -and -not $_.Virtual })
        foreach ($a in $adapters) {
            foreach ($p in @(
                @{ D = 'Interrupt Moderation';          V = 'Disabled' },
                @{ D = 'Flow Control';                  V = 'Disabled' },
                @{ D = 'Large Send Offload v2 (IPv4)';  V = 'Disabled' },
                @{ D = 'Large Send Offload v2 (IPv6)';  V = 'Disabled' },
                @{ D = 'Energy Efficient Ethernet';     V = 'Disabled' },
                @{ D = 'Green Ethernet';                V = 'Disabled' },
                @{ D = 'Power Saving Mode';             V = 'Disabled' }
            )) {
                try {
                    $cur = Get-NetAdapterAdvancedProperty -Name $a.Name -DisplayName $p.D -ErrorAction Stop
                    if ($cur.DisplayValue -ne $p.V) {
                        Set-NetAdapterAdvancedProperty -Name $a.Name -DisplayName $p.D -RegistryValue $p.V -NoRestart -ErrorAction Stop | Out-Null
                        Write-Log "   [SET     ] $($a.Name): $($p.D) = $($p.V)" -Color Green
                    } else {
                        Write-Log "   [OK      ] $($a.Name): $($p.D) = $($p.V)" -Color DarkGray
                    }
                } catch { }
            }
            try { Disable-NetAdapterPowerManagement -Name $a.Name -ErrorAction Stop | Out-Null } catch { }
        }
        Write-Log '   Verkkokortit ilman automaattista virransaastaa. HUOM: nostaa Idle-tehon ja aantaa.' -Color Yellow
    } catch { Write-Log "   Verkkokortin asetuksia ei voitu asettaa: $($_.Exception.Message)" -Color DarkGray }
} elseif ($AuditOnly) {
    Write-Log '   [TULISI  ] verkkokortin Interrupt Moderation pois (-NetworkTuning)' -Color DarkGray
}

# ==========================================================================================
# 7.  SYOTE
# ==========================================================================================
Write-Section '7. HIIRI JA SYOTEVIIVE'

# MouseSpeed=0 on oikea nykyinen asetus. MouseThreshold1/2 (joita moni optimizeri kirjoittaa)
# on Windows 95/98 -jaantymia ja tehdaan nykyään haittaa.
Set-Reg -Path 'HKCU:\Control Panel\Mouse' -Name 'MouseSpeed' -Value '0' -Type String -Why 'Hiiren kiihdytys pois (vaikuttaa vain vanhoihin ilman raw input -tilaa oleviin peleihin).'
Set-Reg -Path 'HKCU:\Control Panel\Mouse' -Name 'DoubleClickSpeed' -Value '600' -Type String -Why 'Kaksoisnapsautuksen raja 600 ms.'

# ==========================================================================================
# 8.  TAUSTAPALVELUT
# ==========================================================================================
Write-Section '8. TAUSTAPALVELUT'

if ($TrimServices) {
    $trim = [ordered]@{
        'DiagTrack'          = 'Microsoft-telemetria.'
        'dmwappushservice'   = 'Puhelimen sovelluspush.'
        'MapsBroker'         = 'Offline Maps.'
        'lfsvc'              = 'Paikannuspalvelu.'
        'Fax'                = 'Faksipalvelu.'
        'RetailDemo'         = 'Kauppakohtien esittely.'
        'WMPNetworkSvc'      = 'Media Player -verkkostriimaus.'
        'XblAuthManager'     = 'Xbox-tunnus.'
        'XblGameSave'        = 'Xbox Game Save -synkronointi.'
        'XboxNetApiSvc'      = 'Xbox-verkkopalvelu.'
        'XboxGipSvc'         = 'Xbox Input -palvelu.'
        'Spooler'            = 'Tulostusjonotus. POISTA VAIN jos et tulosta.'
        'WiaSvc'             = 'Kuvien hankinta. POISTA VAIN jos et kayta skanneria/kameraa.'
        'icssvc'             = 'Mobile Hotspot. POISTA VAIN jos et jaa wifia.'
        'TabletInputService' = 'Kynasyote. POISTA VAIN jos et kayta kynaa.'
    }
    foreach ($k in $trim.Keys) {
        if (-not (Get-Service -Name $k -ErrorAction SilentlyContinue)) {
            Write-Log "   [OHITETTU ] $k (ei asennettu)" -Color DarkGray
            continue
        }
        Set-ServiceStart -Name $k -Start 4 -Why $trim[$k] -Stop
    }
} else {
    Write-Log '   Ohitettu. Aja -TrimServices jos haluat poistaa turhat palvelut.' -Color DarkGray
}

# ==========================================================================================
# 9.  VAARALLISTEN JA PLACEBOJEN NOLLAUS
# ==========================================================================================
Write-Section '9. VAARALLISTEN JA PLACEBOJEN NOLLAUS'

# Jos jokin aiempi optimizeri tai asennusohjelma on jo asettanut nämä, ne ovat koneesi
# ykkaskilpailun aiheuttajia. Palautetaan Windowsin oletukset.
$bcdState = [ordered]@{}
foreach ($kv in @(
    @{ K = 'disabledynamictick'; V = 'no' },
    @{ K = 'useplatformtick';   V = 'no' },
    @{ K = 'useplatformclock';  V = 'no' }
)) {
    $bcdState[$kv.K] = if ((& bcdedit /enum '{current}' 2>$null) -match "$($kv.K)\s+(Yes|No)") { $Matches[1] } else { $null }
    if ($AuditOnly) { Write-Log "   [TULISI  ] bcdedit /set $($kv.K) $($kv.V)" -Color DarkGray; continue }
    $out = (& bcdedit /set $kv.K $kv.V 2>&1) -join ' '
    if ($out -match 'successfully') { Write-Log "   [SET     ] bcdedit $($kv.K) $($kv.V) (oli $($bcdState[$kv.K]))" -Color Green }
    else { Write-Log "   [EI ONNISTU] bcdedit $($kv.K): $out" -Color Red }
}
$hadTsc = (((& bcdedit /enum '{current}' 2>$null) -join "`n") -match 'tscsyncpolicy')
$bcdState['tscsyncpolicy'] = $hadTsc
if ($AuditOnly) {
    Write-Log '   [TULISI  ] bcdedit /deletevalue tscsyncpolicy' -Color DarkGray
} elseif ($hadTsc) {
    (& bcdedit /deletevalue tscsyncpolicy 2>&1) | Out-Null
    Write-Log '   [POISTETTU] bcdedit tscsyncpolicy (BIOS/ACPI-synk, vanhaa perua)' -Color Yellow
} else {
    Write-Log '   [OK-VALMIS] tscsyncpolicy ei ole asetettu' -Color DarkGray
}

# Intelli-PPM / PEP: Intel ei lue naita Windowsista lainkaan. Kirjoittaminen vain
# kuluttaa rekisteria ja nostaa tehonkulutusta 20-40 W ilman yhtaan lisafpsia.
$intelPpm = 'HKLM:\SYSTEM\CurrentControlSet\Services\intelppm\Parameters'
foreach ($v in @('L3_Cache_Foreground_Priority','LLC_ForegroundMonopoly','Cache_Locality_Strict',
                 'IMC_Scrubber_Disable','IMC_Power_Down_Enable','IMC_Opportunistic_Refresh_Disable',
                 'Ring_Bus_Priority_Mode','RingBusPriority','Cache_QoS_Enable','LatencyToleranceValue',
                 'InterruptToleranceValue','HWP_Enable','HWP_Interrupt_Mode','HWP_EPP',
                 'HWP_PerformanceSetting','Boost_Policy')) {
    Set-Reg -Path $intelPpm -Name $v -Value $null -Type DWord -Remove -Why 'PLACEBO - Intel ei lue taitä Windowsista.'
}
$intelPep = 'HKLM:\SYSTEM\CurrentControlSet\Services\intelpep\Parameters'
foreach ($v in @('DisableD3Hot','DisableRuntimePowerManagement','DisableL1Substates',
                 'DisablePchClockGating','PkgCStateLimit','DmiLinkPriority')) {
    Set-Reg -Path $intelPep -Name $v -Value $null -Type DWord -Remove -Why 'PLACEBO ja/tai lisaa tehonkulutusta.'
}
$kPath = 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\kernel'
foreach ($v in @('MaximumDpcStackDepth','MinimumDpcRate','LFH_Aggressive_Enable')) {
    Set-Reg -Path $kPath -Name $v -Value $null -Type DWord -Remove -Why 'PLACEBO - ei kaytossa Win10:ssa.'
}
foreach ($v in @('InterruptPrioritySeparation','IRQ12Priority')) {
    Set-Reg -Path $prioPath -Name $v -Value $null -Type DWord -Remove -Why 'PLACEBO / virheellinen arvo.'
}
$gfxPower = "$gfxPath\Power"
foreach ($v in @('InvalidateDynamicPstate','RmDisableRegistryCaching','DisableL1LowPower')) {
    Set-Reg -Path $gfxPower -Name $v -Value $null -Type DWord -Remove -Why 'PLACEBO - ei ole tuettu.'
}
$dispClass = 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}'
foreach ($v in @('DisableWriteCombining','RMPcieLinkSpeed','DisableVRAMCompression','MSISupported','DisableAspm')) {
    Set-Reg -Path $dispClass -Name $v -Value $null -Type DWord -Remove `
        -Why 'VAARALLINEN tai tehoton naytonohjaimen asetus - nykyinen arvo tallennetaan ja palautetaan.'
}
Set-Reg -Path 'HKLM:\SYSTEM\CurrentControlSet\Services\mouclass\Parameters' -Name 'MouseDataQueueSize' -Value $null -Type DWord -Remove `
    -Why 'Suurempi tapahtumajono aiheuttaa enemman DPC:tä ja epavakaampia frame-aikoja.'

# ==========================================================================================
# 10. AFTERBURNER-TEHTÄVÄ
# ==========================================================================================
Write-Section '10. AFTERBURNER KÄYNNISTYKSESSÄ'
$abExe = @(
    "${env:ProgramFiles}\MSI Afterburner\MSIAfterburner.exe",
    "${env:ProgramFiles}(x86)\MSI Afterburner\MSIAfterburner.exe"
) | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
if ($AfterburnerTask -and -not $AuditOnly) {
    if ($abExe) {
        try {
            Unregister-ScheduledTask -TaskName 'NightbladeAfterburner' -Confirm:$false -ErrorAction SilentlyContinue
            $act = New-ScheduledTaskAction -Execute $abExe -Argument '-Profile1 -m'
            $trg = New-ScheduledTaskTrigger -AtLogOn
            $st  = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries
            Register-ScheduledTask -TaskName 'NightbladeAfterburner' -Action $act -Trigger $trg -Settings $st `
                -RunLevel Highest -Force | Out-Null
            $script:Changed++
            Write-Log "   [SET     ] Tehtava 'NightbladeAfterburner' kaynnistää Afterburnerin profiililla 1." -Color Green
        } catch { $script:Failed++; Write-Log "   [EI ONNISTU] tehtavan luonti: $($_.Exception.Message)" -Color Red }
    } else {
        Write-Log '   MSI Afterburneria ei loyty. Asenna se (ilmainen) ja aja skripti uudelleen.' -Color Yellow
    }
} elseif ($AuditOnly) {
    Write-Log '   [TULISI  ] Afterburner-tehtava (-AfterburnerTask)' -Color DarkGray
} else {
    Write-Note 'Aja -AfterburnerTask jos haluat Afterburnerin paivittyksen automaattisesti kaynnistyksen yhteydessa.'
}

# ==========================================================================================
# 11. RAPORTTI JA PALAUTUS
# ==========================================================================================
Write-Section '11. RAPORTTI'
Write-Log ("   Muutoksia tehty : {0}" -f $script:Changed)
Write-Log ("   Epaonnistuneita: {0}" -f $script:Failed)
Write-Log ("   Varmuuskopioita : {0} .reg" -f $script:Backups.Count)
Write-Log ("   Uusia avaimia   : {0}" -f $script:Created.Count)

if (-not $AuditOnly) {
    $createdFile = Join-Path $Backup 'created-values.txt'
    if ($script:Created.Count -gt 0) {
        Set-Content -Path $createdFile -Value ($script:Created -join "`r`n") -Encoding UTF8
    }
    Set-Content -Path (Join-Path $Backup 'bcd-state.txt') `
        -Value (($bcdState.GetEnumerator() | ForEach-Object { "$($_.Key)=$($_.Value)" }) -join "`r`n") -Encoding UTF8

    # TAYSIN palautus: .reg-tiedostot + itse luodut avaimet pois + vanha virransuunnitelma
    # + bcdedit-arvot takaisin + Afterburner-tehtava pois. v1 jatti nämä kaikki kaytiin.
    $restore = @'
$ErrorActionPreference = 'Continue'
$dir = '__BACKUPDIR__'
$Scheme = '__PREVSCHEME__'
$task = 'NightbladeAfterburner'

Write-Host ''
Write-Host ("Palautetaan optimointi: " + $dir) -ForegroundColor Cyan

$regs = @(Get-ChildItem -Path $dir -Filter '*.reg' -ErrorAction SilentlyContinue)
foreach ($f in $regs) {
    & reg.exe import $f.FullName 2>$null | Out-Null
}
Write-Host ("  + " + $regs.Count + " rekisteriavainta tuotu") -ForegroundColor DarkGray

$cv = Join-Path $dir 'created-values.txt'
if (Test-Path -LiteralPath $cv) {
    $n = 0
    foreach ($line in @(Get-Content -LiteralPath $cv)) {
        if ([string]::IsNullOrWhiteSpace($line)) { continue }
        $p = $line -split "`t"
        if ($p.Count -lt 2) { continue }
        $path = $p[0]
        if ($path -like 'Microsoft.PowerShell.Core\Registry::*') { $path = 'Registry::' + $path.Substring(35) }
        try { Remove-ItemProperty -LiteralPath $path -Name $p[1] -Force -ErrorAction Stop; $n++ } catch { }
    }
    Write-Host ("  - " + $n + " itse luotua arvoa poistettu") -ForegroundColor DarkGray
}

$bs = Join-Path $dir 'bcd-state.txt'
if (Test-Path -LiteralPath $bs) {
    foreach ($line in @(Get-Content -LiteralPath $bs)) {
        if ($line -notmatch '^([^=]+)=(.*)$') { continue }
        $k = $Matches[1]; $v = $Matches[2]
        if ([string]::IsNullOrWhiteSpace($v)) { (& bcdedit /deletevalue $k 2>$null) | Out-Null }
        elseif ($v -in @('Yes','No')) { (& bcdedit /set $k $v 2>$null) | Out-Null }
    }
    Write-Host '  - bcdedit-arvot palautettu' -ForegroundColor DarkGray
}

if ($Scheme -and $Scheme -ne 'e9a42b02-d5df-448d-aa00-03f14749eb61') {
    & powercfg /setactive $Scheme 2>$null | Out-Null
    Write-Host ("  - virransuunnitelma palautettu: " + $Scheme) -ForegroundColor DarkGray
}
try { Unregister-ScheduledTask -TaskName $task -Confirm:$false -ErrorAction Stop } catch { }

Write-Host ''
Write-Host 'VALMIS. Kaynnista kone uudelleen.' -ForegroundColor Green
Write-Host ("Kopioita alkuperaisista avaimista: " + $dir) -ForegroundColor DarkGray
'@
    $restore = $restore.Replace('__BACKUPDIR__', $Backup).Replace('__PREVSCHEME__', [string]$prevScheme)
    Set-Content -Path (Join-Path $Backup 'RESTORE.ps1') -Value $restore -Encoding UTF8
    Set-Content -Path (Join-Path $Backup 'changes.log')  -Value ($script:Log -join "`r`n") -Encoding UTF8
    Write-Log "   Palautusskriptti : $Backup\RESTORE.ps1" -Color Cyan
}

# ==========================================================================================
# 12. MITÄ TEHDÄ TÄMÄN JÄLKEEN
# ==========================================================================================
Write-Host ''
Write-Host '##########################################################################################' -ForegroundColor Green
Write-Host '# OPTIMOINTI VALMIS                                                                  #' -ForegroundColor Green
Write-Host '##########################################################################################' -ForegroundColor Green
Write-Host ''
if ($AuditOnly) {
    Write-Host 'TAMA VAIN OLI TARKISTUS (-AuditOnly). Mitään ei muutettu.' -ForegroundColor Cyan
} else {
    Write-Host 'KAYNNISTA KONE UUDELLEEN (MPO + HVCI + virransuunnitelma vaativat sen).' -ForegroundColor Cyan
    Write-Host 'Täysi palautus: <varmuuskopiohakemisto>\RESTORE.ps1' -ForegroundColor DarkGray
}

Write-Host ''
Write-Host ' A. AIITOINEN: MSI AFTERBURNER - TAMA ON KOKO TARKOITUS' -ForegroundColor Yellow
Write-Host '    Power Limit  85-90 %   -> 97-100 % FPS, -5...-12 C GPU, -15 W. Suurin yksittäinen muutos.' -ForegroundColor White
Write-Host '    Core Voltage -50 mV    -> painetaan vain jos GPU < 80 C ja alemmas lämpötilaa.' -ForegroundColor White
Write-Host '    Memory Clock +200...+500 MHz (testaa 10 min) ja Fan Speed -käyrä 30 % = 75 C.' -ForegroundColor DarkGray
Write-Host '    Jos haluat KOHTEETON myohaisen FPS-pyhdyksen: RivaTuner, "Frame Limiter" 3 ms' -ForegroundColor DarkGray
Write-Host '    alle ruudun virkistys taajuuden alapuolelle. 970:lla tana on valtava hyöty fiiksiin.' -ForegroundColor DarkGray
Write-Host ''
Write-Host ' B. NVIDIA CONTROL PANEL > Hallitse 3D-asetukset (globaalit)' -ForegroundColor Yellow
Write-Host '    Virransaadostila Suurin suorituskyky | Viiveen optimointi Ultra | Tekstuurisuodatus' -ForegroundColor White
Write-Host '    Korkea suorituskyky | Varjostinvaramuisti Rajoittamaton | Pystysynkronointi POIS' -ForegroundColor White
Write-Host '    Moninayttotila pois | Low Latency Ultra VAIN ilman V-Syncia (ristiriidassa)' -ForegroundColor DarkGray
Write-Host '    HUOM: GTX 970 ei tue G-Syncia / VRR:ta lainkaan.' -ForegroundColor DarkGray
Write-Host ''
Write-Host ' C. VIILEYS: nämä tekevät enemmän kuin mikään rekisteri' -ForegroundColor Yellow
Write-Host '    1) Puhdista pöly: 970:n radial-jahdutin heittää pölyn SUORAAN jäähdytinharjoihin.' -ForegroundColor White
Write-Host '       2-3 vuotta pölyä -> 5-12 C. Avaa kotelo ja imuroi/harjaa jäähdytin ja tuulettimet.' -ForegroundColor DarkGray
Write-Host '    2) Vaihda tahma: GPU ja CPU. Kotelossa 4+ vuotta vanha tahma kuolee. Hyody 5-15 C.' -ForegroundColor DarkGray
Write-Host '    3) Vaihda ohuet alkuperaiset tuulettimet Arctic P12/P14:een (sama koko) - 5 EUR/kpl.' -ForegroundColor DarkGray
Write-Host '    4) Siirra kone pois lattiasta ja seinasta. Aja 1080p ja tarkista HWiNFO64:llä' -ForegroundColor DarkGray
Write-Host '       ettei kenessä ylitä 83 C (CPU) tai 80 C (GPU) - päähän yli tappaa boostin.' -ForegroundColor DarkGray
Write-Host '    5) BIOS: i5-6400 on lukittu, joten ylikellotusta ei ole. Voit kuitenkin laskea' -ForegroundColor DarkGray
Write-Host '       turbosuhdetta esim. 40/38 (4.0/3.8 GHz). -3 C, -1-2 % FPS. Jos haluat oikeasti' -ForegroundColor DarkGray
Write-Host '       viileampaa mut et meneta mitään: jätä se ja käytä Cool-profiilia.' -ForegroundColor DarkGray
Write-Host ''
Write-Host ' D. TODELLISEN FPS:RAJAN MÄÄRÄÄÄÄ 4 GB VRAM' -ForegroundColor Yellow
Write-Host '    1080p:ssa yli 4 GB peleissä VRAM loppuu ja kuva räpäisee. Yksikään rekisteri ei' -ForegroundColor White
Write-Host '    korjaa sitä. Asetuksilla: Tekstuurisuodatus Korkea suorituskyky, Varjot Low/Off,' -ForegroundColor White
Write-Host '    heijastukset pois, AA/SSAA pois. Joskus 4 GB riittää 1080p:lla - kun et käytä' -ForegroundColor White
Write-Host '    koko 4096x2160-tasoista ulkoista näyttöä. Testaa ensin, sitten kauppaa.' -ForegroundColor White
Write-Host ''
Write-Host ' E. ATLAS OS: mitä tämä skripti ei tee, ja miksi' -ForegroundColor Yellow
Write-Host '    - AtlasOS on jo tehnyt suuren osan tästä: MMCSS, GameDVR, telemetria, palvelut,' -ForegroundColor DarkGray
Write-Host '      High Performance, WSearch pois. Siksi täman skriptin rekisterit yhteensä = 0-3 %.' -ForegroundColor DarkGray
Write-Host '    - ÄLÄ laita AtlasOS:iin "Realtime Priority" -tilaa: se voi jättää järjestelmän' -ForegroundColor DarkGray
Write-Host '      ilman prioriteettia kun joku taustaprosessi lopettaa (audio/kello nollaa).' -ForegroundColor DarkGray
Write-Host '    - ÄLÄ ota Windows Update päälle turhaan: se vie taustalla CPU:ta ja levylle.' -ForegroundColor DarkGray
Write-Host '    - Jos Defenderin reaaliaikainen suojaus on päällä, se on suurin yksittäinen' -ForegroundColor DarkGray
Write-Host '      CPU-syöjä - tarkista kohta 1 (skripti ilmoittaa sen).' -ForegroundColor DarkGray
Write-Host ''
Write-Host ' F. PELIN ALOITUS: 5 asiaa jotka toimivat' -ForegroundColor Yellow
Write-Host '    - Steam: Asetukset > Tallennus > Steam Overlay = POIS. vie 5-10 % CPU:ta.' -ForegroundColor White
Write-Host '    - Sulje Nvidia Share, GeForce Experience overlay, Discord overlay, OneDrive, OneNote.' -ForegroundColor White
Write-Host '    - Aseta ruudun virkistystaajuus oikeaksi (75 Hz paneeli ei saa jadda 60 Hz:iin).' -ForegroundColor White
Write-Host '    - Taustakuorma = 0. Siirra isot kansiot toiselle levylle, synkkaa Dropbox/OneDrive pois.' -ForegroundColor White
Write-Host '    - Pelin exe > Ominaisuudet > Yhteensopivuus: "Poista koko nayton optimointi" ja' -ForegroundColor White
Write-Host '      "Suorita järjestelmänvalvojana" + Tehtavamanagerissa Ylätason prioriteetti (EI Reaaliaikaista).' -ForegroundColor White
Write-Host ''
Write-Host ' G. JOS HALUAT OIKEASTI ENEMMAN FPS:ÄÄ, TÄMÄ ON VAIN YKKÖNEN TOIMI' -ForegroundColor Yellow
Write-Host '    RX 6600 8GB noin 170-200 e = 2-2,5x GTX 970 ja 2x VRAM.' -ForegroundColor White
Write-Host '    Siina samalla 1080p-mitet loppuu. Yksikään optimointi ei korvaa sitä.' -ForegroundColor White
Write-Host '    Joskus 1x16 GB RAM + 2x8 GB (n. 40 e) antaa +15-30 % CPU-rajoitteisissa peleissa' -ForegroundColor White
Write-Host '    ja samalla vapauttaa puhaltimen, koska CPU ei enaa throttlaa. Se on toinen ostos.' -ForegroundColor White
Write-Host ''
Write-Host ' MITATU:  .\NightbladeOpt-v2.ps1 -Monitor   (nvidia-smi + CPU-kuorma, ennen ja jalkeen)' -ForegroundColor Cyan
Write-Host ''
