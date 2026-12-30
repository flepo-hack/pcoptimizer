<#
==========================================================================================
  HP VICTUS ULTIMATE OPTIMIZER  -  Optimize-Victus.ps1
  Kohde : HP Victus -laptop (2025/2026)
          AMD Ryzen 5 240 (6C/12T, Zen 4, Radeon 760M -integroitu grafiikka)
          NVIDIA GeForce RTX 5050 Laptop GPU, 8 GB GDDR7
          8 GB DDR5 SO-DIMM | NVMe SSD | Windows 11
  Vaati : AJA JÄRJESTELMÄNVALVOJANA OMALLA TILILLÄSI (PowerShell)
------------------------------------------------------------------------------------------
  PERUSKÄYTTÖ:
    .\Optimize-Victus.ps1 -AuditOnly      vain tarkistus: näyttää mitä tekisi, ei muuta mitään
    .\Optimize-Victus.ps1                 täysi optimointi (suositus)
    & "$env:ProgramData\VictusOpt\Backup-<aikaleima>\RESTORE.ps1"    kaikki takaisin

  LIPUT:
    -AuditOnly            ei muuta mitään, tulostaa suunnitelman
    -SkipApps             älä asenna MSI Afterburneria, RTSS:ää tai AMD Adrenalinia
    -SkipDebloat          älä poista esiasennettuja turhaohjelmia
    -KeepServices         älä poista palveluita (WSearch, SysMain, telemetria...)
    -KeepTasks            älä poista ajastettuja taustatehtäviä
    -KeepVbs              jätä VBS / muistin eheys (Core Isolation) päälle (oletus: pois)
    -KeepOneDrive         älä poista OneDrivea (oletus: poistetaan)
    -DisableHibernate     hibernaatio pois (vapauttaa hiberfil.sys-tiedoston tilan, Fast Startup on jo pois)
    -DefenderExclusion 'D:\Games'   yksi pelikansio Defenderin skannauksen ulkopuolelle (Defender jää päälle)
    -BoostGameExe 'cs2.exe'         yhden pelin prioriteetti High (ei Realtime)
    -NoRestorePoint       älä yritä luoda Windowsin palautuspistettä

  MITÄ SKRIPTI TEKEE (oletuksena):
    1.  Varmuuskopioi muutettavat rekisteriavaimeen ja tekee RESTORE.ps1-palautusskriptin.
    2.  Luo oman virransuunnitelman "HP Victus Ultimate": AC = peli/suorituskyky,
        akku = viileä ja säästeliäs. Asettaa Windows 11:n tehotilaksi AC:lla
        "Best performance" (akulla tehotilaa ei muuteta).
    3.  MMCSS-ajoitus: SystemResponsiveness = 10 (EI 0:aa), NetworkThrottlingIndex pois,
        Games-tehtävälle korkea prioriteetti, Win32PrioritySeparation = 38 (Programs).
    4.  Game Mode päälle, Game DVR / taustatallennus pois, Fullscreen Optimizations pois
        (koko kone), HAGS päälle (HwSchMode=2). VBS / muistin eheys (Core Isolation) pois
        oletuksena: TURVALLISUUS HEIKKENEE, vaatii uudelleenkäynnistyksen (-KeepVbs säilyttää).
    5.  Power Throttling PÄÄLLE (PowerThrottlingOff=0): taustalla olevat selaimet ja
        sovellukset ajetaan EcoQoS-tilassa, jotta peli saa koneen. Selainten tausta-ajo
        suljetaan; TRIM varmistetaan päälle; muistin pakkaus ja sivutiedosto kuntoon.
    6.  Verkko: TCP ACK / Nagle ja TCP-heuristiikka pois, verkkokorttien virransäästö
        (EEE, Green Ethernet, packet coalescing...) ja keskeytysten moderointi pois, RSS päälle.
        Hiiren kiihdytys pois.
    7.  Mainokset, ehdotukset, telemetria, Widgets/Copilot/Spotlight-politiikat, käynnistysviive
        ja NTFS-luontiaika pois sekä muut turvalliset rekisterihienosäädöt.
    8.  Esiasennetut turhaohjelmat pois (McAfee/Norton-kokeilut, HP-mainosohjelmat,
        some/uutiset/pelit) ja OneDrive poistetaan oletuksena (-KeepOneDrive säilyttää;
        henkilökohtaiset tiedostot säilyvät). OMEN Gaming Hub, Xbox Game Pass -osat, Store ja
        Windowsin perusohjelmat JÄÄVÄT.
    9.  Turhat palvelut ja ajastetut tehtävät pois. Defender, palomuuri, Windows Update,
        BitLocker, Event Log ja SSD:n TRIM-tehtävä (ScheduledDefrag) JÄÄVÄT PÄÄLLE.
    10. Asentaa MSI Afterburnerin (+ RTSS:n FPS-näyttöä varten) wingetillä ja AMD
        Software: Adrenalin Editionin AMD:n virallisella Auto-Detect-asennusohjelmalla,
        jos niitä ei vielä ole.
    11. Turvaverkko: korjaa aiempien "optimizer"-skriptien jättämiä haitallisia asetuksia
        (SystemResponsiveness 0/20, rikottu TRIM, poistettu muistin pakkaus, disabloitu
        HAGS, disabloitu pagefile, poistettu kirjoitusvälimuistin tyhjennys, tms.).

  MITÄ SKRIPTI EI TEE (tarkoituksella):
    - EI aseta SystemResponsiveness = 0. Microsoftin mukaan arvot < 10 rajataan 20:een,
      joten 0 ei edes toimi; arvo 10 antaa MMCSS:lle enemmän aikaa ja jättää taustalle 10 %.
    - EI poista Defenderiä, palomuuria, UAC:ta, Windows Updatea eikä BitLockeria.
      Ei estä Windowsin päivityksiä eikä ajureiden päivitystä.
    - EI poista sivutiedostoa (pagefile) eikä muistin pakkausta: 8 GB RAM tarvitsee ne.
    - VBS / muistin eheys (Core Isolation) sammutetaan oletuksena, koska käyttäjä pyysi sitä.
      TURVALLISUUS HEIKKENEE; -KeepVbs jättää sen päälle. Credential Guardiin, Kernel Shadow
      Stackiin eikä bcdedit-hypervisorasetuksiin kosketa.
    - EI ylikellota GPU:ta, ei lukitse kelloja eikä pakota tehorajaa (kannettavan VBIOS ja
      HP:n firmware hallitsevat niitä; Afterburnerilla voi säätää käsin omalla vastuulla).
    - EI koske bcdedit-ajastimiin (HPET/dynamictick/useplatformclock), ei disabloi MPO:ta,
      ei muuta DNS:ää eikä nosta audiodg.exe:n MMCSS-prioriteettia.
    - EI aseta rekisteriin kuolleita "GPU-teho" -avaimia (TdrDelay, MSI-tila, NVTweak...).
    - EI poista käyttäjän henkilökohtaisia tiedostoja (OneDrive-kansio ja tiedostot säilyvät).
    - EI tee BIOS-alivoltusta (FIVR/Curve Optimizer) eikä lisää RAM:ia: ne tehdään käsin.
    - Ei automaattista Windows- tai ajuripäivitystä eikä BIOS-päivitystä.

  SALAISUUS: Set-Reg ja Backup-RegKey estävät kirjoitukset ja viennin salaisuuspolkuihin
  (SAM, SECURITY, LSA, Credentials, Vault, DPAPI, Cryptography, verkkotunnusavaimet...).
  Lokiin ei kirjoiteta sarjanumeroa, MAC-osoitetta eikä käyttäjätunnusta tiedostoihin.
==========================================================================================
#>

#Requires -Version 5.1
[CmdletBinding()]
param(
    [switch]$AuditOnly,
    [switch]$SkipApps,
    [switch]$SkipDebloat,
    [switch]$KeepServices,
    [switch]$KeepTasks,
    [switch]$KeepVbs,
    [switch]$KeepOneDrive,
    [switch]$DisableHibernate,
    [string]$DefenderExclusion = '',
    [string[]]$BoostGameExe = @(),
    [switch]$NoRestorePoint
)

$ErrorActionPreference = 'Continue'
$ProgressPreference    = 'SilentlyContinue'
Set-StrictMode -Off

# ==========================================================================================
# 0.  PERUSTARKISTUKSET
# ==========================================================================================

try {
    $principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
} catch {
    Write-Host 'VIRHE: Tämä skripti on tarkoitettu Windowsille (PowerShell 5.1 tai uudempi).' -ForegroundColor Red
    exit 1
}
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host 'VIRHE: Aja skripti JÄRJESTELMÄNVALVOJANA.' -ForegroundColor Red
    Write-Host "  Windows-painikkeen vieressä: haku > 'powershell' > 'Suorita järjestelmänvalvojana'" -ForegroundColor DarkGray
    exit 1
}
if (-not [Environment]::Is64BitProcess) {
    Write-Host 'VIRHE: Käytä 64-bittistä PowerShellia (C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe).' -ForegroundColor Red
    exit 1
}

# ==========================================================================================
# APUTOIMINNOT
# ==========================================================================================

function Write-Log {
    param([string]$Text, [System.ConsoleColor]$Color = 'Gray')
    $script:Log.Add($Text)
    Write-Host $Text -ForegroundColor $Color
}

function Write-Section {
    param([string]$Title)
    Write-Host ''
    Write-Host ('=' * 94) -ForegroundColor DarkCyan
    Write-Host "  $Title" -ForegroundColor Cyan
    Write-Host ('=' * 94) -ForegroundColor DarkCyan
}

# --- SALAISUUSSUOJUS ----------------------------------------------------------------------
# Skripti optimoi järjestelmää. Se ei kirjoita, lue eikä tallenna käyttäjän salasanoja,
# tokeneita, API-avaimia tai avainmateriaalia. Siksi nämä polut on estetty sekä
# kirjoitukselta (Set-Reg) että varmuuskopioinnilta (Backup-RegKey).
$script:SecretPatterns = @(
    '(?i)\\SAM$'
    '(?i)\\SECURITY$'
    '(?i)\\SYSTEM\\CurrentControlSet\\Control\\LSA'
    '(?i)\\SecurityProviders$'
    '(?i)\\WDigest$'
    '(?i)\\Microsoft\\Cryptography$'
    '(?i)\\Credentials$'
    '(?i)\\Vault$'
    '(?i)\\Protect\\'
    '(?i)\\DPAPI'
    '(?i)\\SystemCertificates'
    '(?i)\\SmartCard'
    '(?i)\\IdentityCRL'
    '(?i)\\NetworkList\\Profiles'
    '(?i)\\LanmanServer\\Shares'
    '(?i)\\RemoteAccess'
    '(?i)\\RasAccounts'
    '(?i)\\Winsock2\\Parameters\\ProtocolCatalog'
    '(?i)\\Control\\Session Manager\\KnownDLLs$'
    '(?i)\\Enum\\(SCSI|IDE|USBSTOR|PCI)'
)

function Test-SecretPath {
    param([string]$Path)
    if (-not $Path) { return $false }
    foreach ($p in $script:SecretPatterns) {
        if ($Path -match $p) { return $true }
    }
    return $false
}

# Lokiin rivit puhdistetaan varalta: pitkät heksa-/base64-sarjat maskataan.
function Format-SafeValue {
    param($Value)
    if ($null -eq $Value) { return '(puuttui)' }
    $s = [string]$Value
    if ($s.Length -lt 24) { return $s }
    if ($s -match '^[0-9a-fA-F]{24,}$') { return "<maskattu heksasyyte $($s.Length) merkkiä>" }
    if ($s -match '^[A-Za-z0-9+/=]{40,}$') { return '<maskattu pitkä merkkijono>' }
    if ($s -match '^[\x20-\x7E]{40,}$') { return "<maskattu $($s.Length) merkin sarja>" }
    return $s
}

# PowerShell-tyyppi -> .NET RegistryValueKind
$script:KindMap = @{
    'DWord'        = [Microsoft.Win32.RegistryValueKind]::DWord
    'QWord'        = [Microsoft.Win32.RegistryValueKind]::QWord
    'String'       = [Microsoft.Win32.RegistryValueKind]::String
    'ExpandString' = [Microsoft.Win32.RegistryValueKind]::ExpandString
    'MultiString'  = [Microsoft.Win32.RegistryValueKind]::MultiString
}

# REG_DWORD on etumerkillinen 32-bittinen rekisterissä. 0xFFFFFFFF tallentuu arvona -1,
# joten kirjoitettava ja takaisin luettava arvo normalisoidaan samaan muotoon.
function ConvertTo-RegDwordValue {
    param([object]$Value)
    $n = [int64]$Value
    if ($n -gt [int32]::MaxValue) { return [int]($n - 4294967296) }
    return [int]$n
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
        if (-not (Test-Path -LiteralPath $cur)) {
            New-Item -Path $cur -Force -ErrorAction SilentlyContinue | Out-Null
        }
    }
}

function Get-RegRaw {
    param([Parameter(Mandatory)][string]$Path, [Parameter(Mandatory)][string]$Name)
    if (-not (Test-Path -LiteralPath $Path)) { return $null }
    try { $item = Get-Item -LiteralPath $Path -ErrorAction Stop } catch { return $null }
    try {
        return [pscustomobject]@{
            Exists = $true
            Kind   = $item.GetValueKind($Name)
            Value  = $item.GetValue($Name)
        }
    } catch {
        return [pscustomobject]@{ Exists = $false; Kind = $null; Value = $null }
    }
}

function Test-SameValue {
    param($Current, $Want)
    if ($null -eq $Current -or -not $Current.Exists) { return $false }
    $a = $Current.Value
    $b = $Want
    if ($a -is [array] -or $b -is [array]) {
        if ($a -isnot [array] -or $b -isnot [array] -or $a.Count -ne $b.Count) { return $false }
        for ($i = 0; $i -lt $a.Count; $i++) {
            if ([string]$a[$i] -cne [string]$b[$i]) { return $false }
        }
        return $true
    }
    if ($a -is [string] -or $b -is [string]) { return ([string]$a -eq [string]$b) }
    try { return ([decimal]$a -eq [decimal]$b) } catch { return $false }
}

function Backup-RegKey {
    param([string]$Path, [string]$Tag)
    if ($script:Backups -contains $Path) { return }
    if (-not (Test-Path -LiteralPath $Path)) { return }
    if (Test-SecretPath -Path $Path) {
        $script:SecretBlocks++
        Write-Log "   [OHITETTU ] varmuuskopio estetty (salaisuuspolku): $Tag" -Color Yellow
        return
    }
    $plain = $Path -replace '^Microsoft\.PowerShell\.Core\\Registry::', ''
    $plain = $plain -replace '^HK(LM|CU|CR|U):\\', 'HK$1\'
    $safeTag = ($Tag -replace '[^A-Za-z0-9]', '_')
    if ($safeTag.Length -gt 40) { $safeTag = $safeTag.Substring(0, 40) }
    $script:BackupIndex++
    $file = Join-Path $script:Backup ('{0:D3}_{1}.reg' -f $script:BackupIndex, $safeTag)
    try {
        & reg.exe export $plain $file /y 2>$null | Out-Null
        if (Test-Path -LiteralPath $file) { $script:Backups.Add($Path) | Out-Null }
    } catch { }
}

# Ydin: kirjoita vain jos arvo oikeasti eroaa. Varmuuskopioi ensin, kirjoita, LUKE TAKAISIN.
function Set-Reg {
    param(
        [Parameter(Mandatory)][string]$Path,
        [Parameter(Mandatory)][string]$Name,
        [AllowNull()][object]$Value = $null,
        [ValidateSet('DWord','QWord','String','ExpandString','MultiString')][string]$Type = 'DWord',
        [string]$Why = '',
        [switch]$Remove
    )

    $cur = Get-RegRaw -Path $Path -Name $Name
    $has = [bool]($cur -and $cur.Exists)

    if (Test-SecretPath -Path $Path) {
        $script:SecretBlocks++
        Write-Log "   [ESTETTY  ] $Path\$Name - salaisuuspolku, ei kosketa" -Color Yellow
        return
    }

    $writeValue = $Value
    if (-not $Remove -and $Type -eq 'DWord') { $writeValue = ConvertTo-RegDwordValue $Value }
    $showOld = Format-SafeValue $cur.Value
    $showNew = Format-SafeValue $Value

    if ($AuditOnly) {
        if ($Remove) {
            if ($has) { Write-Log "   [POISTETAISIIN] $Name = $showOld   ($Why)" -Color Yellow }
            else      { Write-Log "   [OK - VALMIS] $Name (ei poistettavaa)" -Color DarkGray }
            return
        }
        if ($has -and $cur.Kind -eq $script:KindMap[$Type] -and (Test-SameValue $cur $writeValue)) {
            Write-Log "   [OK - VALMIS] $Name = $showNew" -Color DarkGray
        } else {
            $old = if ($has) { Format-SafeValue $cur.Value } else { '(puuttui)' }
            Write-Log "   [PÄIVITETTÄISIIN] $Name : $old -> $showNew   ($Why)" -Color Green
        }
        return
    }

    if ($Remove) {
        if (-not $has) { Write-Log "   [OK - VALMIS] $Name (ei poistettavaa)" -Color DarkGray; return }
        Backup-RegKey -Path $Path -Tag $Name
        try {
            Remove-ItemProperty -LiteralPath $Path -Name $Name -Force -ErrorAction Stop
            for ($i = $script:NewValues.Count - 1; $i -ge 0; $i--) {
                if ($script:NewValues[$i].Path -eq $Path -and $script:NewValues[$i].Name -eq $Name) { $script:NewValues.RemoveAt($i) }
            }
            Write-Log "   [POISTETTU] $Name (oli $showOld)   ($Why)" -Color Yellow
            $script:Changed++
            $script:Reverted++
        } catch {
            $script:Failed++
            Write-Log "   [EI ONNISTU] $Name : $($_.Exception.Message)" -Color Red
        }
        return
    }

    if ($has -and $cur.Kind -eq $script:KindMap[$Type] -and (Test-SameValue $cur $writeValue)) {
        Write-Log "   [OK - VALMIS] $Name = $showNew" -Color DarkGray
        return
    }

    Ensure-RegKey -Path $Path
    Backup-RegKey -Path $Path -Tag $Name

    $old = if ($has) { Format-SafeValue $cur.Value } else { '(puuttui)' }
    try {
        if ($has) { Remove-ItemProperty -LiteralPath $Path -Name $Name -Force -ErrorAction SilentlyContinue }
        New-ItemProperty -LiteralPath $Path -Name $Name -Value $writeValue -PropertyType $Type -Force -ErrorAction Stop | Out-Null
        $check = Get-RegRaw -Path $Path -Name $Name
        if (-not ($check -and $check.Exists -and $check.Kind -eq $script:KindMap[$Type] -and (Test-SameValue $check $writeValue))) {
            throw 'avain lukittu / kirjoitus estetty'
        }
        if (-not $has) {
            $script:NewValues.Add([pscustomobject]@{ Path = $Path; Name = $Name }) | Out-Null
        }
        $script:Changed++
        Write-Log "   [PÄIVITETTY] $Name : $old -> $showNew   ($Why)" -Color Green
    } catch {
        $script:Failed++
        Write-Log "   [EI ONNISTU] $Name : $old -> $showNew : $($_.Exception.Message)" -Color Red
    }
}

function Set-ServiceStart {
    param([string]$Name, [int]$Start, [string]$Why, [switch]$Stop)
    $svc = Get-Service -Name $Name -ErrorAction SilentlyContinue
    if (-not $svc) { Write-Log "   [OHITETTU ] palvelu $Name (ei asennettu tähän Windowsiin)" -Color DarkGray; return }
    $key = "HKLM:\SYSTEM\CurrentControlSet\Services\$Name"
    $cur = Get-RegRaw -Path $key -Name 'Start'
    $oldStart = if ($cur -and $cur.Exists) { [int]$cur.Value } else { $null }
    $wasRunning = ($svc.Status -ne 'Stopped')

    if ($AuditOnly) {
        if ($oldStart -eq $Start) { Write-Log "   [OK - VALMIS] palvelu $Name (Start=$Start)   ($Why)" -Color DarkGray }
        else { Write-Log "   [PÄIVITETTÄISIIN] palvelu ${Name}: Start $oldStart -> $Start   ($Why)" -Color Green }
        return
    }

    if ($oldStart -ne $Start) {
        Set-Reg -Path $key -Name 'Start' -Value $Start -Type DWord -Why $Why
        if (-not $script:ServicesDisabled.ContainsKey($Name)) {
            $script:ServicesDisabled[$Name] = [pscustomobject]@{ OldStart = $oldStart; WasRunning = $wasRunning }
        }
    }
    if ($Stop -and $wasRunning) {
        try {
            Stop-Service -Name $Name -Force -ErrorAction Stop
            Write-Log "   [PYSÄYTETTY] palvelu $Name" -Color Yellow
        } catch {
            Write-Log "   [HUOM] palvelun $Name pysäytys ei onnistunut: $($_.Exception.Message)" -Color DarkGray
        }
    }
}

# --- VIRRANHALLINTA: kieliriippumaton lukija powercfg:lle ---------------------------------
# powercfg:n tuloste on Windowsin kielellä. Siksi otsikoita ei lueta: haetaan asetuksen GUID,
# otetaan sen jälkeinen lohko seuraavaan GUID-riviin asti ja poimitaan kaksi viimeistä
# 0x-arvoa (AC ensin, DC toiseksi).
$script:PwrDump = @{}

function Get-PowerCfgValue {
    param([Parameter(Mandatory)][string]$Scheme, [Parameter(Mandatory)][string]$Sub, [Parameter(Mandatory)][string]$Setting)
    if ($null -eq $script:PwrDump) { $script:PwrDump = @{} }
    $cacheKey = "$Scheme|$Sub"
    if (-not $script:PwrDump.ContainsKey($cacheKey)) {
        $script:PwrDump[$cacheKey] = ((& powercfg /query $Scheme $Sub 2>$null) -join "`n")
    }
    $full = $script:PwrDump[$cacheKey]
    if (-not $full) { return [pscustomobject]@{ AC = $null; DC = $null } }

    $i = $full.IndexOf($Setting, [System.StringComparison]::OrdinalIgnoreCase)
    if ($i -lt 0) { return [pscustomobject]@{ AC = $null; DC = $null } }

    $rest = $full.Substring($i + $Setting.Length)
    $next = [regex]::Match($rest, '(?im)^\s*[^\r\n]*?[0-9a-f]{8}-([0-9a-f]{4}-){3}[0-9a-f]{12}')
    if ($next.Success) { $rest = $rest.Substring(0, $next.Index) }

    $hex = @([regex]::Matches($rest, '0x([0-9a-fA-F]{1,8})') | ForEach-Object { $_.Groups[1].Value })
    if ($hex.Count -lt 2) { return [pscustomobject]@{ AC = $null; DC = $null } }
    return [pscustomobject]@{
        AC = [Convert]::ToInt64($hex[-2], 16)
        DC = [Convert]::ToInt64($hex[-1], 16)
    }
}

function Clear-PowerCfgCache {
    param([string]$Scheme, [string]$Sub)
    if ($null -eq $script:PwrDump) { $script:PwrDump = @{}; return }
    if ($Scheme -and $Sub) { [void]$script:PwrDump.Remove("$Scheme|$Sub") }
    else { $script:PwrDump.Clear() }
}

function Set-PowerCfgValue {
    param(
        [Parameter(Mandatory)][string]$Scheme,
        [Parameter(Mandatory)][string]$Sub,
        [Parameter(Mandatory)][string]$Setting,
        [Parameter(Mandatory)][int]$AC,
        [Parameter(Mandatory)][int]$DC,
        [string]$Label = '',
        [string]$Why = ''
    )
    if (-not $Label) { $Label = $Setting }

    if ($AuditOnly) {
        Write-Log ("   [TULISI   ] {0}: AC={1}, DC={2}   ({3})" -f $Label, $AC, $DC, $Why) -Color DarkGray
        return
    }

    $now = Get-PowerCfgValue -Scheme $Scheme -Sub $Sub -Setting $Setting
    if ($null -ne $now.AC -and $now.AC -eq $AC -and $null -ne $now.DC -and $now.DC -eq $DC) {
        Write-Log ("   [OK - VALMIS] {0}: AC={1}, DC={2}" -f $Label, $AC, $DC) -Color DarkGray
        return
    }

    & powercfg /setacvalueindex $Scheme $Sub $Setting $AC 2>$null | Out-Null
    $ecA = $LASTEXITCODE
    & powercfg /setdcvalueindex $Scheme $Sub $Setting $DC 2>$null | Out-Null
    $ecD = $LASTEXITCODE

    Clear-PowerCfgCache -Scheme $Scheme -Sub $Sub
    $after = Get-PowerCfgValue -Scheme $Scheme -Sub $Sub -Setting $Setting
    if ($null -eq $after.AC -or $null -eq $after.DC) {
        $script:Unsupported++
        Write-Log ("   [EI TUETA ] {0} (asetus puuttuu tästä suunnitelmasta tai ei ole luettavissa)" -f $Label) -Color Yellow
    } elseif ($after.AC -eq $AC -and $after.DC -eq $DC) {
        $script:Changed++
        Write-Log ("   [PÄIVITETTY] {0}: AC={1}, DC={2}   ({3})" -f $Label, $AC, $DC, $Why) -Color Green
    } else {
        $script:Failed++
        Write-Log ("   [EI ONNISTU] {0}: pyydetty AC={1}/DC={2}, luettu AC={3}/DC={4} (powercfg 0x{5:X}/0x{6:X})" -f `
            $Label, $AC, $DC, $after.AC, $after.DC, $ecA, $ecD) -Color Red
    }
}

# --- WINDOWS 11:N TEHOTILA (Power mode -overlay) ------------------------------------------
# Tehotila (Best power efficiency / Balanced / Best performance) on erillinen "overlay", joka
# asetetaan Windowsin omalla powrprof.dll-kutsulla (sama jota Asetukset-ikkuna kayttaa).
# Suora rekisterikirjoitus ActiveOverlayAcPowerScheme-arvoon ei yksin riitä.
$script:OverlayOldEffective = $null
$script:OverlayChanged = $false
function Initialize-PowerOverlayApi {
    if ('VictusOpt.PowerOverlay' -as [type]) { return $true }
    try {
        Add-Type -ErrorAction Stop -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
namespace VictusOpt {
    public static class PowerOverlay {
        [DllImport("powrprof.dll")]
        public static extern uint PowerSetActiveOverlayScheme(Guid OverlaySchemeGuid);
        [DllImport("powrprof.dll")]
        public static extern uint PowerGetEffectiveOverlayScheme(out Guid EffectiveOverlayGuid);
    }
}
'@
        return $true
    } catch {
        return $false
    }
}

# --- ASENNETTUJEN OHJELMIEN TUNNISTUS (vain luku) -----------------------------------------
function Get-UninstallEntries {
    $roots = @(
        'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall',
        'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall',
        'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall'
    )
    $out = New-Object System.Collections.Generic.List[object]
    foreach ($r in $roots) {
        if (-not (Test-Path -LiteralPath $r)) { continue }
        foreach ($k in @(Get-ChildItem -LiteralPath $r -ErrorAction SilentlyContinue)) {
            try {
                $p = Get-ItemProperty -LiteralPath $k.PSPath -ErrorAction Stop
                if ($p.DisplayName) {
                    $out.Add([pscustomobject]@{
                        DisplayName    = [string]$p.DisplayName
                        DisplayVersion = [string]$p.DisplayVersion
                        Publisher      = [string]$p.Publisher
                    }) | Out-Null
                }
            } catch { }
        }
    }
    return $out.ToArray()
}

function Test-PeFile {
    param([string]$Path)
    try {
        if (-not (Test-Path -LiteralPath $Path)) { return $false }
        $fs = [System.IO.File]::OpenRead($Path)
        try {
            $b = New-Object byte[] 2
            $n = $fs.Read($b, 0, 2)
            return ($n -eq 2 -and $b[0] -eq 0x4D -and $b[1] -eq 0x5A)
        } finally { $fs.Dispose() }
    } catch { return $false }
}
# Päättää, mitä verkkokortin advanced-asetukselle tehdään. Palauttaa halutun rekisteriarvon
# (0 tai 1) tai $null, jos asetukseen ei kosketa. Vain kaksitilaiset (0/1) asetukset kelpaavat:
# moniarvoisiin (nopeus, kanava, lähetysteho...) ei kosketa.
function Get-NicAdvancedTarget {
    param([string]$Keyword, [string]$DisplayName, $ValidRegistryValues, $CurrentValue)
    if ($null -eq $CurrentValue) { return $null }
    $vals = @()
    foreach ($v in @($ValidRegistryValues)) {
        $n = $null
        try { $n = [int]$v } catch { $n = $null }
        if ($null -ne $n -and ($vals -notcontains $n)) { $vals += $n }
    }
    if ($vals.Count -ne 2 -or ($vals -notcontains 0) -or ($vals -notcontains 1)) { return $null }
    $kw = ([string]$Keyword).Trim()
    $dn = [string]$DisplayName
    $offKeywords = @(
        '*InterruptModeration', 'InterruptModeration', '*EEE', 'EEE', 'AdvancedEEE', 'EEELinkAdvertisement',
        '*GreenEthernet', 'GreenEthernet', 'GigaLite', '*PacketCoalescing', 'PacketCoalescing',
        'PowerSaveMode', '*PowerSaveMode', 'ULPMode', '*ULPMode'
    )
    if ($offKeywords -contains $kw) { return 0 }
    if ($kw -eq '*RSS' -or $kw -eq 'RSS') { return 1 }
    if ($dn -match '(?i)energy.?efficient|\bEEE\b|green ethernet|gigabit lite|power saving|ultra low power|virransääst|energiatehokas|interrupt moderation|keskeytyksen moderointi|packet coalescing|pakettien yhdist') { return 0 }
    return $null
}
# --- PALAUTUSSKRIPTIN RAKENTAJA ------------------------------------------------------------
function Build-RestoreScript {
    $r = New-Object System.Collections.Generic.List[string]
    $r.Add('# HP VICTUS ULTIMATE OPTIMIZER - TÄYDELLINEN PALAUTUS')
    $r.Add('# Aja järjestelmänvalvojana PowerShellissa:')
    $r.Add('#   powershell -ExecutionPolicy Bypass -File "' + (Join-Path $script:Backup 'RESTORE.ps1') + '"')
    $r.Add('# Palauttaa rekisteriarvot, virransuunnitelman, tehotilan ja ajastetut tehtävät.')
    $r.Add('$ErrorActionPreference = ''Continue''')
    $r.Add('Write-Host ''Palautetaan VictusOpt-asetukset...'' -ForegroundColor Cyan')
    $r.Add('')
    $r.Add('# 1) Rekisterin varmuuskopiot takaisin')
    $r.Add('$bk = ''' + ($script:Backup -replace "'", "''") + '''')
    $r.Add('if (Test-Path -LiteralPath $bk) {')
    $r.Add('    Get-ChildItem -LiteralPath $bk -Filter ''*.reg'' | Sort-Object Name | ForEach-Object { & reg.exe import $_.FullName 2>$null | Out-Null }')
    $r.Add('}')

    if ($script:NewValues.Count -gt 0) {
        $r.Add('')
        $r.Add('# 2) Poistetaan arvot, joita ei ollut ennen tätä skriptiä')
        foreach ($nv in $script:NewValues) {
            $pEsc = ([string]$nv.Path -replace "'", "''")
            $nEsc = ([string]$nv.Name -replace "'", "''")
            $r.Add('Remove-ItemProperty -LiteralPath ''' + $pEsc + ''' -Name ''' + $nEsc + ''' -ErrorAction SilentlyContinue')
        }
    }

    $r.Add('')
    $r.Add('# 3) Palvelut takaisin käyntiin (käynnistystyyppi palautui .reg-tiedostoista)')
    foreach ($svcName in @($script:ServicesDisabled.Keys)) {
        $svcInfo = $script:ServicesDisabled[$svcName]
        if ($svcInfo.WasRunning) {
            $r.Add('Start-Service -Name ''' + $svcName + ''' -ErrorAction SilentlyContinue')
        }
    }

    $r.Add('')
    $r.Add('# 4) Ajastetut tehtävät takaisin päälle')
    foreach ($t in $script:TasksDisabled) {
        $tPEsc = ([string]$t.Path -replace "'", "''")
        $tNEsc = ([string]$t.Name -replace "'", "''")
        $r.Add('Enable-ScheduledTask -TaskPath ''' + $tPEsc + ''' -TaskName ''' + $tNEsc + ''' -ErrorAction SilentlyContinue | Out-Null')
    }

    $r.Add('')
    $r.Add('# 5) Virransuunnitelma takaisin')
    $r.Add('& powercfg /setactive ''' + $script:PwrBeforeGuid + ''' | Out-Null')
    if ($script:PlanCreated -and $script:PlanGuid) {
        $r.Add('& powercfg /delete ''' + $script:PlanGuid + ''' 2>$null | Out-Null')
    }
    if ($script:HibernateDisabled) {
        $r.Add('& powercfg /hibernate on 2>$null | Out-Null')
    }
    if ($script:DefenderExclusionAdded) {
        $depEsc = ($script:DefenderExclusionAdded -replace "'", "''")
        $r.Add('')
        $r.Add('# 5b) Defenderin poikkeus pois')
        $r.Add('Remove-MpPreference -ExclusionPath ''' + $depEsc + ''' -ErrorAction SilentlyContinue')
    }
    if ($script:MemCompChanged) {
        $r.Add('')
        $r.Add('# 5c) Muistin pakkaus takaisin pois (se oli pois ennen skriptiä)')
        $r.Add('Disable-MMAgent -MemoryCompression -ErrorAction SilentlyContinue')
    }
    if ($script:NetAdapterChanges.Count -gt 0 -or $script:NetPowerChanges.Count -gt 0 -or $script:TcpHeuristicsChanged) {
        $r.Add('')
        $r.Add('# 5d) Verkkokorttiasetukset takaisin (vaatii uudelleenkäynnistyksen)')
        $r.Add('try {')
        foreach ($nc in $script:NetAdapterChanges) {
            $r.Add('    Set-NetAdapterAdvancedProperty -Name ''' + ([string]$nc.Adapter -replace "'", "''") + ''' -RegistryKeyword ''' + ([string]$nc.Keyword -replace "'", "''") + ''' -RegistryValue ' + [int]$nc.OldValue + ' -NoRestart -ErrorAction SilentlyContinue | Out-Null')
        }
        foreach ($np in $script:NetPowerChanges) {
            $instEsc = ([string]$np.InstanceName -replace "'", "''")
            $r.Add('    Set-CimInstance -Query "SELECT * FROM MSPower_DeviceEnable WHERE InstanceName = ''' + $instEsc + '''" -Namespace ''root\WMI'' -Property @{ Enable = $true } -ErrorAction SilentlyContinue')
        }
        if ($script:TcpHeuristicsChanged) {
            $r.Add('    & netsh int tcp set heuristics default 2>$null | Out-Null')
        }
        $r.Add('} catch { }')
        $r.Add('Write-Host ''HUOM: Verkkokorttien asetukset palautuvat kunnolla vasta uudelleenkäynnistyksen jälkeen.'' -ForegroundColor Yellow')
    }
    if ($script:OverlayChanged -and $script:OverlayOldEffective) {
        $r.Add('')
        $r.Add('# 6) Windows 11 -tehotila takaisin (powrprof.dll)')
        $r.Add('try {')
        $r.Add('    Add-Type -TypeDefinition ''using System; using System.Runtime.InteropServices; namespace VictusOptRestore { public static class Overlay { [DllImport("powrprof.dll")] public static extern uint PowerSetActiveOverlayScheme(Guid g); } }'' -ErrorAction SilentlyContinue')
        $r.Add('    [VictusOptRestore.Overlay]::PowerSetActiveOverlayScheme([Guid]''' + $script:OverlayOldEffective + ''') | Out-Null')
        $r.Add('} catch { }')
        $r.Add('Write-Host ''HUOM: Aja tämä palautus verkkovirralla (AC), jotta AC-tehotila palautuu oikein.'' -ForegroundColor Yellow')
    }

    $r.Add('')
    $r.Add('Write-Host ''Palautus valmis. Käynnistä kone uudelleen.'' -ForegroundColor Green')
    if ($script:PagefileChanged) {
        $r.Add('Write-Host ''HUOM: Sivutiedosto jätettiin automaattiseksi (Windowsin suositus), koska se oli rikki.'' -ForegroundColor Yellow')
    }
    if ($script:RemovedApps.Count -gt 0) {
        $r.Add('Write-Host ''HUOM: Poistetut sovellukset (ks. removed-apps.txt) eivät palaudu automaattisesti. Asenna ne tarvittaessa Microsoft Storesta.'' -ForegroundColor Yellow')
    }
    if ($script:OneDriveRemoved) {
        $r.Add('Write-Host ''HUOM: OneDrive ei palaudu automaattisesti. Asenna se osoitteesta onedrive.live.com.'' -ForegroundColor Yellow')
    }
    return ($r -join "`r`n")
}
# ==========================================================================================
# 1.  ALOITUS, LOKI, VARMUUSKOPIO JA LAITERAPORTIT (vain lukee)
# ==========================================================================================

$script:Log             = New-Object System.Collections.Generic.List[string]
$script:Backups         = New-Object System.Collections.Generic.List[string]
$script:NewValues       = New-Object System.Collections.Generic.List[object]
$script:BackupIndex     = 0
$script:Changed         = 0
$script:Failed          = 0
$script:Reverted        = 0
$script:Unsupported     = 0
$script:SecretBlocks    = 0
$script:ServicesDisabled = @{}
$script:TasksDisabled   = New-Object System.Collections.Generic.List[object]
$script:RemovedApps     = New-Object System.Collections.Generic.List[string]
$script:HibernateDisabled = $false
$script:PagefileChanged = $false
$script:MemCompChanged = $false
$script:OneDriveRemoved = $false
$script:NetAdapterChanges = New-Object System.Collections.Generic.List[object]
$script:NetPowerChanges   = New-Object System.Collections.Generic.List[object]
$script:TcpHeuristicsChanged = $false
$script:DefenderExclusionAdded = ''
$script:PlanName        = 'HP Victus Ultimate'
$script:PlanGuid        = $null
$script:PlanCreated     = $false
$script:IsWin11         = $false
$script:BuildNumber     = 0
$script:HasNvidia       = $false
$script:HasAmdIgpu      = $false
$script:SmiPath         = $null
$script:PwrBeforeGuid   = '381b4222-f694-41f0-9685-ff5bb260df2e'
$script:UninstallEntries = @()

Write-Host ''
Write-Host '  ####################################################################################' -ForegroundColor Cyan
Write-Host '  #  HP VICTUS ULTIMATE OPTIMIZER  -  Optimize-Victus.ps1                              #' -ForegroundColor Cyan
Write-Host '  #  AMD Ryzen 5 240 | NVIDIA RTX 5050 Laptop 8 GB | 8 GB DDR5 | Windows 11               #' -ForegroundColor Cyan
Write-Host '  ####################################################################################' -ForegroundColor Cyan
Write-Host ''

$script:RootDir = Join-Path $env:ProgramData 'VictusOpt'
if ($AuditOnly) {
    $script:Backup = $null
    Write-Log 'TILA                  : VAIN TARKISTUS (-AuditOnly) - mitään ei muuteta.' -Color Cyan
} else {
    $script:Backup = Join-Path $script:RootDir ('Backup-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
    New-Item -Path $script:Backup -ItemType Directory -Force | Out-Null
    # Varmuuskopioissa on koneen sisäistä tilaa -> pääsy vain Administrators + SYSTEM.
    try {
        $acl = Get-Acl -LiteralPath $script:Backup
        foreach ($who in @('BUILTIN\Administrators', 'NT AUTHORITY\SYSTEM')) {
            $acl.SetAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule(
                $who, 'FullControl', 'ContainerInherit,ObjectInherit', 'None', 'Allow')))
        }
        $acl.SetAccessRuleProtection($true, $false)
        Set-Acl -LiteralPath $script:Backup -AclObject $acl
    } catch { }
    Write-Log "Varmuuskopiohakemisto: $($script:Backup)" -Color DarkGray
}

$script:UninstallEntries = @(Get-UninstallEntries)

Write-Section '1. LAITE- JA TILARAPORTIT (vain lukee)'

# --- OS ---
$os = $null
try { $os = Get-CimInstance Win32_OperatingSystem -ErrorAction Stop } catch { }
if ($os) {
    $script:BuildNumber = [int]$os.BuildNumber
    $script:IsWin11 = ($script:BuildNumber -ge 22000)
    Write-Log ("   KÄYTTÖJÄRJESTELMÄ : {0} (koontiversio {1})" -f $os.Caption.Trim(), $os.BuildNumber) -Color White
    if (-not $script:IsWin11) {
        Write-Log '   HUOM: Windows 11 -kohtaiset asetukset (tehotila-overlay, HAGS-oletukset) ohitetaan tai voivat olla tuettuja vain osittain.' -Color Yellow
    }
} else {
    Write-Log '   KÄYTTÖJÄRJESTELMÄ : ei luettavissa' -Color DarkGray
}

# --- Malli ---
try {
    $cs0 = Get-CimInstance Win32_ComputerSystem -ErrorAction Stop
    $model = ("{0} {1}" -f $cs0.Manufacturer, $cs0.Model).Trim()
    Write-Log "   LAITE              : $model" -Color White
    if ($model -notmatch '(?i)Victus|HP') {
        Write-Log '   HUOM: Tämä skripti on tehty HP Victus -kannettavalle (AMD Ryzen + NVIDIA RTX). Yleiset asetukset ovat turvallisia, mutta tarkista silti tulos.' -Color Yellow
    }
} catch { Write-Log '   LAITE              : ei luettavissa' -Color DarkGray }

# --- Oikea käyttäjä? HKCU-asetukset menevät aina sen tilin rekisteriin, jona skripti ajetaan. ---
try {
    $interactive = (Get-CimInstance Win32_ComputerSystem -ErrorAction Stop).UserName
    $running = "$env:USERDOMAIN\$env:USERNAME"
    if ($interactive) {
        if ($interactive -ieq $running) {
            # Tulostetaan vain näytölle: käyttäjätunnusta ei kirjoiteta lokitiedostoon.
            Write-Host "   KÄYTTÄJÄ           : $interactive (oikea tili, HKCU-asetukset menevät sinulle)" -ForegroundColor DarkGray
        } else {
            Write-Host '   ==> HUOMIO: kirjautunut käyttäjä on eri kuin tämä skripti!' -ForegroundColor Yellow
            Write-Host "       Kirjautunut: $interactive | Skripti: $running" -ForegroundColor DarkGray
            Write-Host '       HKCU-asetukset (Game Bar, hiiri, mainokset) menevät väärälle tilille. Kirjaudu omalla tililläsi ja aja uudelleen.' -ForegroundColor DarkGray
        }
    }
} catch { }

# --- CPU ---
try {
    $cpu = Get-CimInstance Win32_Processor -ErrorAction Stop | Select-Object -First 1
    Write-Log ('   CPU                : {0} ({1}C/{2}T, max {3} GHz)' -f `
        $cpu.Name.Trim(), $cpu.NumberOfCores, $cpu.NumberOfLogicalProcessors, [math]::Round($cpu.MaxClockSpeed / 1000, 2)) -Color White
} catch { Write-Log '   CPU                : ei luettavissa' -Color DarkGray }

# --- RAM ---
try {
    $ram = @(Get-CimInstance Win32_PhysicalMemory -ErrorAction Stop)
    $ramTotalGB = [math]::Round((($ram | Measure-Object -Property Capacity -Sum).Sum / 1GB), 1)
    $slotCount = $null
    try { $slotCount = [int](Get-CimInstance Win32_PhysicalMemoryArray -ErrorAction Stop | Select-Object -First 1).MemoryDevices } catch { }
    $slotText = if ($slotCount) { "$slotCount SO-DIMM-paikkaa" } else { 'paikkamäärä ei luettavissa' }
    Write-Log ("   RAM                : {0} GB, {1} moduulia ({2})" -f $ramTotalGB, $ram.Count, $slotText) -Color White
    foreach ($m in $ram) {
        $rated = if ($m.Speed) { "$($m.Speed) MHz" } else { 'n/k' }
        $conf  = if ($m.ConfiguredClockSpeed) { "$($m.ConfiguredClockSpeed) MHz" } else { 'n/k' }
        Write-Log ("                        {0}: {1} GB @ {2} (käytössä {3})" -f $m.DeviceLocator, [math]::Round($m.Capacity / 1GB, 1), $rated, $conf) -Color DarkGray
    }
    if ($ram.Count -le 1) {
        Write-Log '   ==> VAIN YKSI RAM-MODUULI = SINGLE CHANNEL. Tämä on 8 GB:n koneen pahin pullonkaula.' -Color Yellow
        Write-Log '       Toinen samanlainen 8 GB DDR5 SO-DIMM -> 16 GB ja dual-channel. Voi tuoda +20...40 %' -Color DarkGray
        Write-Log '       CPU-painotteisissa peleissä ja poistaa muistipulan. Tarkista: Tehtävänhallinta > Suorituskyky > Muisti.' -Color DarkGray
    } elseif ($ramTotalGB -lt 12) {
        Write-Log ("   ==> RAM on dual-channel, mutta vain {0} GB. 16 GB auttaa raskaimmissa peleissä ja selaimen kanssa." -f $ramTotalGB) -Color Yellow
    } else {
        Write-Log '   ==> RAM: kaksi tai useampi moduuli: dual-channel käytössä (varmista tarvittaessa Tehtävänhallinnasta).' -Color Green
    }
    if ($ramTotalGB -le 8.5) {
        Write-Log '   MUISTIVINKKI: 8 GB:llä sulje selaimen ylimääräiset välilehdet ennen peliä. Skripti poistaa taustakuormaa,' -Color DarkGray
        Write-Log '   kytkee muistin pakkauksen päälle ja varmistaa sivutiedoston, mutta 16 GB dual-channel on oikea korjaus.' -Color DarkGray
    }
} catch { Write-Log '   RAM                : ei luettavissa' -Color DarkGray }

# --- GPU:t ---
try {
    $vcs = @(Get-CimInstance Win32_VideoController -ErrorAction Stop)
    foreach ($g in $vcs) {
        Write-Log ('   NÄYTÖNOHJAIN      : {0} (ajuri {1})' -f $g.Name.Trim(), $g.DriverVersion) -Color White
    }
    $script:HasNvidia  = [bool](@($vcs | Where-Object { $_.Name -match '(?i)NVIDIA' }))
    $script:HasAmdIgpu = [bool](@($vcs | Where-Object { $_.Name -match '(?i)AMD|Radeon' }))
} catch { Write-Log '   NÄYTÖNOHJAIN      : ei luettavissa' -Color DarkGray }

# --- nvidia-smi (vain luku) ---
foreach ($cand in @("$env:ProgramFiles\NVIDIA Corporation\NVSMI\nvidia-smi.exe",
                    "${env:ProgramFiles(x86)}\NVIDIA Corporation\NVSMI\nvidia-smi.exe",
                    "$env:SystemRoot\System32\nvidia-smi.exe")) {
    if (Test-Path -LiteralPath $cand) { $script:SmiPath = $cand; break }
}
if (-not $script:SmiPath) {
    $cmdSmi = Get-Command 'nvidia-smi.exe' -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($cmdSmi) { $script:SmiPath = $cmdSmi.Source }
}
function Get-SmiField {
    param([string]$Field)
    if (-not $script:SmiPath) { return $null }
    try {
        $line = & $script:SmiPath "--query-gpu=$Field" '--format=csv,noheader,nounits' 2>$null | Select-Object -First 1
        if (-not $line) { return $null }
        return (($line -split ',')[0]).Trim()
    } catch { return $null }
}
if ($script:SmiPath) {
    $gpuName = Get-SmiField 'name'
    $gpuDrv  = Get-SmiField 'driver_version'
    $vram    = Get-SmiField 'memory.total'
    $temp    = Get-SmiField 'temperature.gpu'
    $pDraw   = Get-SmiField 'power.draw'
    $pLimit  = Get-SmiField 'power.limit'
    $genCur  = Get-SmiField 'pcie.link.gen.current'
    $genMax  = Get-SmiField 'pcie.link.gen.max'
    $widCur  = Get-SmiField 'pcie.link.width.current'
    $widMax  = Get-SmiField 'pcie.link.width.max'
    if ($gpuName) {
        Write-Log ("   NVIDIA             : {0}, {1} MB VRAM, ajuri {2}" -f $gpuName, $vram, $gpuDrv) -Color White
        Write-Log ("                        Lämpö {0} C, teho {1} W / raja {2} W, PCIe Gen{3} x{4} (max Gen{5} x{6})" -f `
            $temp, $pDraw, $pLimit, $genCur, $widCur, $genMax, $widMax) -Color DarkGray
        if ($genCur -and $genMax -and $widCur -and $widMax -and ([int]$genCur -lt [int]$genMax -or [int]$widCur -lt [int]$widMax)) {
            Write-Log '                        HUOM: lepotilassa PCIe-linkki laskee usein Gen1:een ja nousee kuormassa. Tarkista pelin aikana (GPU-Z / Afterburner).' -Color DarkGray
        }
    } else {
        Write-Log '   NVIDIA             : nvidia-smi ei vastannut (päivitä NVIDIA-ajuri).' -Color DarkGray
    }
} else {
    Write-Log '   NVIDIA             : nvidia-smi ei löytynyt (ei haittaa: GPU-asetuksia ei pakoteta).' -Color DarkGray
}

# --- Levyt ---
try {
    foreach ($d in @(Get-PhysicalDisk -ErrorAction SilentlyContinue)) {
        Write-Log ('   LEVY               : {0} ({1}, {2}, {3} GB)' -f $d.FriendlyName, $d.MediaType, $d.BusType, [math]::Round($d.Size / 1GB)) -Color DarkGray
    }
} catch { }

# --- Suojaus: Defender, VBS, palvelut ---
try {
    $mp = Get-MpComputerStatus -ErrorAction Stop
    if ($mp.RealTimeProtectionEnabled) {
        Write-Log '   DEFENDER           : päällä (reaaliaikainen suojaus). Skripti ei poista sitä.' -Color Green
    } else {
        Write-Log '   DEFENDER           : reaaliaikainen suojaus EI ole päällä! Tarkista Windowsin tietoturva.' -Color Yellow
    }
} catch { Write-Log '   DEFENDER           : tilaa ei voitu lukea.' -Color DarkGray }

$vbsOn = $false
$hvci = Get-RegRaw -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity' -Name 'Enabled'
$vbsMaster = Get-RegRaw -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard' -Name 'EnableVirtualizationBasedSecurity'
if ($hvci -and $hvci.Exists -and [int]$hvci.Value -eq 1) { $vbsOn = $true }
if ($vbsMaster -and $vbsMaster.Exists -and [int]$vbsMaster.Value -eq 1) { $vbsOn = $true }
if ($vbsOn) {
    Write-Log '   VBS / MUISTIN EHEYS: PÄÄLLÄ. 8 GB RAM:lla se vie muistia ja hieman suorituskykyä.' -Color Yellow
    Write-Log '                        Skripti sammuttaa sen oletuksena (-KeepVbs säilyttää; turvallisuus heikkenee).' -Color DarkGray
} else {
    Write-Log '   VBS / MUISTIN EHEYS: ei päällä.' -Color DarkGray
}

foreach ($secSvc in @('WinDefend', 'mpssvc', 'wuauserv', 'wscsvc', 'BFE', 'EventLog')) {
    try {
        $s = Get-Service -Name $secSvc -ErrorAction Stop
        $stCur = Get-RegRaw -Path "HKLM:\SYSTEM\CurrentControlSet\Services\$secSvc" -Name 'Start'
        if ($stCur -and $stCur.Exists -and [int]$stCur.Value -eq 4) {
            Write-Log "   ==> VAROITUS: tietoturva-/ydinpalvelu $secSvc on DISABLED. Palauta se (Start=2/3) ennen kuin jatkat." -Color Yellow
        }
    } catch { }
}

# --- Käynnistysohjelmien nimet (vain luku, ei muuteta) ---
try {
    $runNames = New-Object System.Collections.Generic.List[string]
    foreach ($rp in @('HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run',
                      'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run',
                      'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run')) {
        if (Test-Path -LiteralPath $rp) {
            $k = Get-Item -LiteralPath $rp -ErrorAction SilentlyContinue
            if ($k) { foreach ($n in $k.GetValueNames()) { if ($n) { $runNames.Add($n) | Out-Null } } }
        }
    }
    if ($runNames.Count) {
        Write-Log ("   KÄYNNISTYSOHELMAT  : {0} (poista turhat itse: Tehtävänhallinta > Käynnistys)" -f ($runNames -join ', ')) -Color DarkGray
    } else {
        Write-Log '   KÄYNNISTYSOHELMAT  : ei rekisterin Run-kohteita.' -Color DarkGray
    }
} catch { }

# --- Virransuunnitelma, overlay, TRIM, sivutiedosto, bcdedit ---
$actLine = ((& powercfg /getactivescheme 2>$null) -join ' ').Trim()
if ($actLine -match '([0-9a-fA-F]{8}-([0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12})') {
    $script:PwrBeforeGuid = $Matches[1].ToLower()
}
Write-Log "   VIRTA (nyt)        : $actLine" -Color DarkGray

$ovRegPath = 'HKLM:\SYSTEM\CurrentControlSet\Control\Power\User\PowerSchemes'
foreach ($ovn in @('ActiveOverlayAcPowerScheme', 'ActiveOverlayDcPowerScheme')) {
    $ovc = Get-RegRaw -Path $ovRegPath -Name $ovn
    if ($ovc -and $ovc.Exists) { Write-Log "   $ovn : $([string]$ovc.Value)" -Color DarkGray }
    else { Write-Log "   $ovn : (ei asetettu)" -Color DarkGray }
}

$trimQ0 = ((& fsutil behavior query DisableDeleteNotify 2>$null) -join ' ').Trim()
if ($trimQ0) { Write-Log "   SSD TRIM (nyt)     : $trimQ0" -Color DarkGray }

try {
    $csNow0 = Get-CimInstance Win32_ComputerSystem -ErrorAction Stop
    $pf0 = @(Get-CimInstance Win32_PageFileUsage -ErrorAction SilentlyContinue)
    $pfMB0 = 0; foreach ($p in $pf0) { $pfMB0 += [int]$p.AllocatedBaseSize }
    Write-Log ("   SIVUTIEDOSTO (nyt) : automaattinen={0}, koko={1} MB" -f [bool]$csNow0.AutomaticManagedPagefile, $pfMB0) -Color DarkGray
} catch { }

try {
    $bcdText = ((& bcdedit /enum '{current}' 2>$null) -join "`n")
    $badBcd = @()
    foreach ($key in @('disabledynamictick', 'useplatformclock', 'useplatformtick', 'tscsyncpolicy')) {
        if ($bcdText -match ("(?im)^\s*" + [regex]::Escape($key) + "\s+\S+")) { $badBcd += $key }
    }
    if ($badBcd.Count) {
        Write-Log ("   ==> HUOM: bcdedit-ajastinasetuksia on muutettu: {0}. Skripti ei koske niihin." -f ($badBcd -join ', ')) -Color Yellow
        Write-Log ("       Palauta käsin (järjestelmänvalvoja): bcdedit /deletevalue <nimi>  (tai disabledynamictick no) ja käynnistä uudelleen.") -Color DarkGray
    } else {
        Write-Log '   BCDEDIT            : ajastinasetukset ovat Windowsin oletuksissa.' -Color DarkGray
    }
} catch { }

# --- Windowsin palautuspiste (paras yritys, ei pakollinen) ---
if (-not $AuditOnly) {
    Write-Section '2. PALAUTUSPISTE'
    if ($NoRestorePoint) {
        Write-Log '   Ohitettu (-NoRestorePoint).' -Color DarkGray
    } else {
        try {
            if (-not (Get-Command Checkpoint-Computer -ErrorAction SilentlyContinue)) {
                Write-Log '   Checkpoint-Computer ei ole käytettävissä (PowerShell 7?). Ohitettu; RESTORE.ps1 tehdään silti.' -Color DarkGray
            } else {
                Checkpoint-Computer -Description 'VictusOpt ennen optimointia' -RestorePointType 'MODIFY_SETTINGS' -ErrorAction Stop
                Write-Log '   [OK] Windowsin palautuspiste luotu (Järjestelmän palautus).' -Color Green
            }
        } catch {
            Write-Log '   Palautuspistettä ei voitu luoda (Järjestelmän suojaus ei ehkä ole päällä). RESTORE.ps1 tehdään silti.' -Color DarkGray
        }
    }
}

# ==========================================================================================
# 3.  TURVAVERKKO: AIEMPIEN "OPTIMIZER"-SKRIPTIEN HAITALLISET JÄLJET
# ==========================================================================================
Write-Section '3. TURVAVERKKO: AIEMPIEN OPTIMOINTIEN JÄLJET'

$memPath  = 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management'
$gfxPath  = 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers'
$prioPath = 'HKLM:\SYSTEM\CurrentControlSet\Control\PriorityControl'

# 3a. Muistinhallinnan "turvouudet", jotka oikeasti haittaavat (8 GB:llä erityisesti)
$memBad = @(
    @{ N = 'FeatureSettingsOverride';     W = 'vanha Spectre/Meltdown-ohitus: ei hyötyä, estää päivitysten korjaukset' }
    @{ N = 'FeatureSettingsOverrideMask'; W = 'sama kuin yllä' }
    @{ N = 'FeatureSettings';             W = 'vanhentunut Spectre-asetus' }
    @{ N = 'DisableMemoryCompression';    W = 'muistin pakkaus pois: 8 GB:llä tämä lisää pagefile-kirjoitusta ja nykimistä' }
    @{ N = 'DisableMemoryThrottling';     W = 'muistin throttlaus pois: voi jäädyttää järjestelmän' }
    @{ N = 'DisablePagingOfKernelStacks'; W = 'ydinpinot pois muistista' }
    @{ N = 'DisableKernelStackPaging';    W = 'sama kuin yllä' }
)
$foundBad = 0
foreach ($b in $memBad) {
    $cur = Get-RegRaw -Path $memPath -Name $b.N
    if ($cur -and $cur.Exists) { Set-Reg -Path $memPath -Name $b.N -Value $null -Type DWord -Remove -Why $b.W; $foundBad++ }
}
if ($foundBad -eq 0) { Write-Log '   Muistinhallinnan haitallisia jäänteitä ei löytynyt.' -Color DarkGray }

# 3b. Suorituskykymittarit: jos joku on disabloinut ne, Task Manager / Afterburner / HWiNFO ovat sokeita
foreach ($pp in @(
    @{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Services\PerfData'; Name = 'Disable Performance Counters' },
    @{ Path = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Perflib'; Name = 'Disable Performance Counters' }
)) {
    $cur = Get-RegRaw -Path $pp.Path -Name $pp.Name
    if ($cur -and $cur.Exists -and [int]$cur.Value -ne 0) {
        Set-Reg -Path $pp.Path -Name $pp.Name -Value 0 -Type DWord -Why 'Suorituskykymittarit päälle: ilman niitä FPS/lämpötilat eivät näy.'
    }
}

# 3c. NVMe-kirjoitusvälimuistin tyhjennyksen poisto = datan menetys virran katketessa
$nvmeDev = 'HKLM:\SYSTEM\CurrentControlSet\Services\stornvme\Parameters\Device'
$cur = Get-RegRaw -Path $nvmeDev -Name 'DisableWriteCacheBufferFlush'
if ($cur -and $cur.Exists) {
    Set-Reg -Path $nvmeDev -Name 'DisableWriteCacheBufferFlush' -Value $null -Type DWord -Remove -Why 'VAARALLINEN: kirjoitusvälimuistin tyhjennys pois -> dataa voi kadota virran katketessa.'
}
$diskKey = 'HKLM:\SYSTEM\CurrentControlSet\Services\disk'
$cur = Get-RegRaw -Path $diskKey -Name 'EnableCache'
if ($cur -and $cur.Exists) {
    Set-Reg -Path $diskKey -Name 'EnableCache' -Value $null -Type DWord -Remove -Why 'Vanha/ristiriitainen levyvälimuisti-asetus.'
}
$cur = Get-RegRaw -Path $diskKey -Name 'TimeoutValue'
if ($cur -and $cur.Exists -and [int]$cur.Value -lt 120 -and [int]$cur.Value -gt 0) {
    Set-Reg -Path $diskKey -Name 'TimeoutValue' -Value 180 -Type DWord -Why ("Levyn aikakatkaisu oli {0} s (liian lyhyt) -> 180 s." -f [int]$cur.Value)
}

# 3d. Näytönohjaimen "optimointi"-avaimet, jotka hidastavat tai rikkovat
$dispClass = 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}'
$gpuBad = @(
    @{ N = 'DisableWriteCombining';   W = 'poistaa GPU:n kirjoitusten yhdistämisen -> HIDASTAA näytönohjainta' }
    @{ N = 'RMPcieLinkSpeed';         W = 'voi pakottaa PCIe-väylän hitaalle nopeudelle' }
    @{ N = 'DisableVRAMCompression';  W = 'turha; voi haitata muistin käyttöä' }
    @{ N = 'DisableD3D11';            W = 'estää Direct3D 11:n: pelit eivät käynnisty' }
)
$gpuKeys = New-Object System.Collections.Generic.List[string]
if (Test-Path -LiteralPath $dispClass) {
    $gpuKeys.Add($dispClass) | Out-Null
    foreach ($gk in @(Get-ChildItem -LiteralPath $dispClass -ErrorAction SilentlyContinue | Where-Object { $_.PSChildName -match '^\d{4}$' })) {
        $gpuKeys.Add($gk.PSPath) | Out-Null
    }
}
$foundGpuBad = 0
foreach ($gk in $gpuKeys) {
    foreach ($b in $gpuBad) {
        $cur = Get-RegRaw -Path $gk -Name $b.N
        if ($cur -and $cur.Exists) { Set-Reg -Path $gk -Name $b.N -Value $null -Type DWord -Remove -Why $b.W; $foundGpuBad++ }
    }
}
if ($foundGpuBad -eq 0) { Write-Log '   GPU-ajurin haitallisia "optimointi"-avaimia ei löytynyt.' -Color DarkGray }

# 3e. Win32PrioritySeparation asetetaan oikeaan arvoon kohdassa 5 (38 = Programs).

# ==========================================================================================
# 4.  VIRRANSUUNNITELMA: "HP VICTUS ULTIMATE"
# ==========================================================================================
Write-Section '4. VIRRANSUUNNITELMA: HP VICTUS ULTIMATE'

$hpTemplate = '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c'   # High Performance (toimii myös Home-versiossa)
$subProc    = '54533251-82be-4824-96c1-47b60b740d00'   # Processor
$subPcie    = '501a4d13-42af-4429-9fd1-a8218c268e20'   # PCI Express
$subDisk    = '0012ee47-9041-4b5d-9b77-535fba8b1442'   # Hard disk
$subUsb     = '2a737441-1930-4402-8d77-b2bebba308a3'   # USB
$subVideo   = '7516b95f-f776-4464-8c53-06167f40cc99'   # Display
$subSleep   = '238c9fa8-0aad-41ed-83f4-97be242c8f20'   # Sleep
$subWireless = '19cbb8fa-5279-450e-9fac-8a3d5fedd0c1'  # Wireless Adapter Settings

$scheme = $null
if ($AuditOnly) {
    Write-Log ("   [TULISI   ] Luodaan suunnitelma '{0}' (pohja: High Performance) ja aktivoidaan se." -f $script:PlanName) -Color DarkGray
    $scheme = 'TULEVA'
} else {
    # Onko suunnitelma jo olemassa? (toinen ajo ei luo duplikaatteja)
    $existingGuid = $null
    $listText = ((& powercfg /list 2>$null) -join "`n")
    foreach ($line in ($listText -split "`r?`n")) {
        if ($line -like "*$($script:PlanName)*") {
            if ($line -match '([0-9a-fA-F]{8}-([0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12})') { $existingGuid = $Matches[1].ToLower(); break }
        }
    }
    $planStateFile = Join-Path $script:RootDir 'plan-state.txt'
    if ($existingGuid) {
        $script:PlanGuid = $existingGuid
        $script:PlanCreated = $false
        # Jos suunnitelma luotiin tällä skriptillä aiemmalla ajolla, muistissa on alkuperäinen
        # suunnitelma (plan-state.txt). Silloin palautus osaa palata siihen ja poistaa tämän.
        if (Test-Path -LiteralPath $planStateFile) {
            $st = @(Get-Content -LiteralPath $planStateFile -ErrorAction SilentlyContinue)
            $origGuid = ''
            if ($st.Count -ge 1) { $origGuid = ([string]$st[0]).Trim().ToLower() }
            if ($origGuid -match '^[0-9a-f]{8}-([0-9a-f]{4}-){3}[0-9a-f]{12}$' -and $origGuid -ne $existingGuid) {
                $script:PwrBeforeGuid = $origGuid
                $script:PlanCreated = $true
                Write-Log ("   Aiemman ajon tiedot: alkuperäinen suunnitelma {0}. Palautus poistaa tämän suunnitelman." -f $origGuid) -Color DarkGray
            }
        }
        Write-Log ("   Suunnitelma '{0}' löytyi jo: {1} (käytetään uudelleen)" -f $script:PlanName, $script:PlanGuid) -Color DarkGray
    } else {
        $dupOut = ((& powercfg /duplicatescheme $hpTemplate 2>&1) -join "`n")
        if ($dupOut -match '([0-9a-fA-F]{8}-([0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12})') {
            $script:PlanGuid = $Matches[1].ToLower()
            $script:PlanCreated = $true
            & powercfg /changename $script:PlanGuid $script:PlanName 'HP Victus: AC = peli ja suorituskyky, akku = viileä ja säästeliäs' 2>$null | Out-Null
            try {
                Set-Content -LiteralPath $planStateFile -Value @($script:PwrBeforeGuid, $script:PlanGuid) -Encoding ASCII -ErrorAction Stop
            } catch { }
            Write-Log ("   [PÄIVITETTY] Uusi virransuunnitelma luotu: {0}" -f $script:PlanGuid) -Color Green
            $script:Changed++
        } else {
            $script:Failed++
            Write-Log ("   [EI ONNISTU] Virransuunnitelman luonti: {0}" -f $dupOut) -Color Red
        }
    }
    if ($script:PlanGuid) {
        & powercfg /setactive $script:PlanGuid 2>$null | Out-Null
        $actNow = ((& powercfg /getactivescheme 2>$null) -join ' ')
        if ($actNow -match [regex]::Escape($script:PlanGuid)) {
            Write-Log ("   [OK - VALMIS] Aktiivinen virransuunnitelma: {0}" -f $script:PlanName) -Color Green
        } else {
            $script:Failed++
            Write-Log ("   [EI ONNISTU] Suunnitelman aktivointi (aktiivinen: {0})" -f $actNow) -Color Red
        }
        $scheme = $script:PlanGuid
    }
}

if ($AuditOnly -or $scheme) {
    Write-Log '   AC = verkkovirta (peli/suorituskyky) | DC = akku (viileä ja säästeliäs)' -Color White

    # Prosessori: 5 % minimi riittää lepoon; kuormassa kello nousee itsestään.
    # PERFBOOSTMODE: 2 = Aggressive (AC), 4 = Efficient Aggressive (DC).
    # CPMINCORES: 100 = kaikki 6 ydintä hereillä AC:lla, 10 = ytimiä parkkiin akulla.
    # PERFEPP jätetään AMD:n PPM-ajurin huoleksi (0 lisäisi idle-lämpöä).
    Set-PowerCfgValue -Scheme $scheme -Sub $subProc -Setting '893dee8e-2bef-41e0-89c6-b55d0929964c' -AC 5 -DC 5 `
        -Label 'Prosessorin vähimmäistila' -Why '5 %: viileä lepo, täysi boost kuormassa. Ei 100 %:a (turha lämpö).'
    Set-PowerCfgValue -Scheme $scheme -Sub $subProc -Setting 'bc5038f7-23e0-4960-96da-33abaf5935ec' -AC 100 -DC 100 `
        -Label 'Prosessorin enimmäistila' -Why '100 %: molemmilla, jotta suorituskykyä ei rajoiteta.'
    Set-PowerCfgValue -Scheme $scheme -Sub $subProc -Setting 'be337238-0d82-4146-a960-4f3749d470c7' -AC 2 -DC 4 `
        -Label 'Boost-tila (PERFBOOSTMODE)' -Why 'AC: Aggressive (2), akku: Efficient Aggressive (4).'
    Set-PowerCfgValue -Scheme $scheme -Sub $subProc -Setting '0cc5b647-c1df-4637-891a-dec35c318583' -AC 100 -DC 10 `
        -Label 'Core parking -minimiydinmäärä' -Why 'AC: kaikki 6 ydintä/12 säiettä hereillä (ei parkkiviivettä), akku: 10 %.'
    Set-PowerCfgValue -Scheme $scheme -Sub $subProc -Setting '94d3a615-a899-4ac5-ae2b-e4d8f634367f' -AC 1 -DC 0 `
        -Label 'Jäähdytyskäytäntö' -Why 'AC: Active (tuuletin ensin, ei throttlaa), akku: Passive (hiljainen).'

    Set-PowerCfgValue -Scheme $scheme -Sub $subPcie -Setting 'ee12f906-d277-404b-b6da-e5fa1a576df5' -AC 0 -DC 2 `
        -Label 'PCIe ASPM (linkin virransäästö)' -Why 'AC: pois (ei heräämisviivettä GPU/NVMe), akku: max säästö.'
    Set-PowerCfgValue -Scheme $scheme -Sub $subDisk -Setting '6738e2c4-e8a5-4a42-b16a-e040e769756e' -AC 0 -DC 1200 `
        -Label 'Kiintolevyn sammutusviive (s)' -Why 'AC: 0 (ei koskaan), akku: 1200 s (20 min).'
    Set-PowerCfgValue -Scheme $scheme -Sub $subUsb -Setting '48e6b7a6-50f5-4782-a5d4-53bb8f07e226' -AC 0 -DC 1 `
        -Label 'USB-valikoiva keskeytys' -Why 'AC: pois (hiiri/näppäimistö/headset ei nuku kesken pelin), akku: päälle.'
    Set-PowerCfgValue -Scheme $scheme -Sub $subVideo -Setting '3c0bc021-c8a8-4e07-a973-6b14cbcb2b7e' -AC 600 -DC 300 `
        -Label 'Näytön sammutus (s)' -Why 'AC: 10 min, akku: 5 min.'
    Set-PowerCfgValue -Scheme $scheme -Sub $subSleep -Setting '29f6c1db-86da-48c5-9fdb-f2b67b1f44da' -AC 1800 -DC 900 `
        -Label 'Lepotila (s)' -Why 'AC: 30 min, akku: 15 min. (Modern Standby voi ohittaa tämän.)'
    Set-PowerCfgValue -Scheme $scheme -Sub $subWireless -Setting '12bbebe6-58d6-4636-95bb-3217ef867c1a' -AC 0 -DC 2 `
        -Label 'Wi-Fi:n virransäästö' -Why 'AC: max suorituskyky (pienempi viive), akku: keskitason säästö.'

    if (-not $AuditOnly -and $scheme) {
        & powercfg /setactive $scheme 2>$null | Out-Null
    }
}

# Windows 11:n tehotila (Power mode): AC:lla "Best performance" (ded574b5-...).
# Asetetaan Windowsin omalla PowerSetActiveOverlayScheme-kutsulla. Akulla tehotilaa EI
# muuteta: koneen oma tila (yleensä Balanced) jää akulle ja oma virransuunnitelma hoitaa
# akun säästöt. Jos skripti ajetaan akulla, overlay ohitetaan ja siitä kerrotaan.
if ($script:IsWin11) {
    $onAc = $true
    try {
        $bats = @(Get-CimInstance Win32_Battery -ErrorAction Stop)
        if ($bats.Count -gt 0) { $onAc = (@($bats | Where-Object { $_.BatteryStatus -eq 2 }).Count -gt 0) }
    } catch { }

    if (-not (Initialize-PowerOverlayApi)) {
        Write-Log '   [OHITETTU ] Tehotila-overlay: powrprof.dll-kutsua ei voitu valmistella.' -Color DarkGray
    } else {
        $eff = [Guid]::Empty
        $rcEff = [VictusOpt.PowerOverlay]::PowerGetEffectiveOverlayScheme([ref]$eff)
        if ($rcEff -eq 0) { $script:OverlayOldEffective = $eff.ToString() }
        $targetOverlay = [Guid]'ded574b5-45a0-4f42-8737-46345c09c238'   # Best performance

        if ($AuditOnly) {
            if ($rcEff -eq 0 -and $eff -eq $targetOverlay) {
                Write-Log '   [OK - VALMIS] Windows 11 -tehotila on jo Best performance.' -Color DarkGray
            } else {
                Write-Log ("   [PÄIVITETTÄISIIN] Windows 11 -tehotila (AC): {0} -> ded574b5-45a0-4f42-8737-46345c09c238" -f $eff) -Color Green
            }
        } elseif (-not $onAc) {
            Write-Log '   [OHITETTU ] Tehotila-overlay: kone käyttää akkua. Aja skripti verkkovirralla, jos haluat Best performance -tilan.' -Color Yellow
        } elseif ($rcEff -eq 0 -and $eff -eq $targetOverlay) {
            Write-Log '   [OK - VALMIS] Windows 11 -tehotila on jo Best performance.' -Color DarkGray
        } else {
            $rcSet = [VictusOpt.PowerOverlay]::PowerSetActiveOverlayScheme($targetOverlay)
            Start-Sleep -Milliseconds 300
            $effAfter = [Guid]::Empty
            $rcAfter = [VictusOpt.PowerOverlay]::PowerGetEffectiveOverlayScheme([ref]$effAfter)
            if ($rcSet -eq 0 -and $rcAfter -eq 0 -and $effAfter -eq $targetOverlay) {
                $script:OverlayChanged = $true
                $script:Changed++
                Write-Log '   [PÄIVITETTY] Windows 11 -tehotila: Best performance.' -Color Green
            } else {
                $script:Failed++
                Write-Log ("   [EI ONNISTU] Tehotila-overlay: asetus {0}, luku {1}, tulos {2}" -f $rcSet, $rcAfter, $effAfter) -Color Red
            }
        }
    }
} else {
    Write-Log '   Tehotila-overlay ohitettu (Windows 11 -ominaisuus).' -Color DarkGray
}

# Hibernaatio pois vain pyydettäessä. Fast Startup sammuu jo kohdassa 7 (HiberbootEnabled=0).
if ($DisableHibernate) {
    if ($AuditOnly) {
        Write-Log '   [TULISI   ] powercfg /hibernate off (vapauttaa hiberfil.sys-tiedoston)' -Color DarkGray
    } else {
        & powercfg /hibernate off 2>$null | Out-Null
        if ($LASTEXITCODE -eq 0) {
            $script:HibernateDisabled = $true
            $script:Changed++
            Write-Log '   [PÄIVITETTY] Hibernaatio pois (-DisableHibernate). Fast Startup oli jo pois.' -Color Green
        } else {
            Write-Log '   [HUOM] powercfg /hibernate off ei onnistunut.' -Color Yellow
        }
    }
}

# ==========================================================================================
# 5.  MMCSS, AJOITUS JA TAUSTAKUORMA (selaimet eivät vie kaikkea)
# ==========================================================================================
Write-Section '5. MMCSS, AJOITUS JA TAUSTAKUORMA'

$mmPath    = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile'
$gamesPath = "$mmPath\Tasks\Games"

# SystemResponsiveness: 10 = MMCSS-työt (peli) saavat lisää aikaa, taustalle jää 10 %.
# EI 0:aa: Microsoftin dokumentaation mukaan arvot < 10 rajataan 20:een, joten 0 on
# merkityksetön eikä anna pelille yhtään enempää kuin 10. 10 on turvallinen ja toimiva.
$srCur = Get-RegRaw -Path $mmPath -Name 'SystemResponsiveness'
if ($srCur -and $srCur.Exists -and [int]$srCur.Value -eq 0) {
    Write-Log '   HUOM: SystemResponsiveness oli 0 (aiemman optimoijan jäänne). Windows rajaa sen itse takaisin 20:een; asetetaan 10.' -Color Yellow
}
Set-Reg -Path $mmPath -Name 'SystemResponsiveness' -Value 10 -Type DWord `
    -Why 'Peli/MMCSS saa enemmän CPU-aikaa, taustalle jää 10 %. Ei 0:aa (0 rajautuu 20:een eikä ole turvallinen tapa).'
Set-Reg -Path $mmPath -Name 'NetworkThrottlingIndex' -Value ([uint32]::MaxValue) -Type DWord `
    -Why 'Multimedian verkkothrottle pois (0xFFFFFFFF). Oletus 10 hidastaa MMCSS-liikennettä.'

foreach ($kv in @(
    @{ N = 'GPU Priority';       V = 8;      T = 'DWord';  W = 'Pelille korkein MMCSS GPU-prioriteetti.' }
    @{ N = 'Priority';           V = 6;      T = 'DWord';  W = 'MMCSS-prioriteettiluokka 6.' }
    @{ N = 'Scheduling Category'; V = 'High'; T = 'String'; W = 'Korkea ajastusluokka.' }
    @{ N = 'SFIO Priority';      V = 'High'; T = 'String'; W = 'Korkea pieniviiveinen I/O-prioriteetti.' }
    @{ N = 'Affinity';           V = 0;      T = 'DWord';  W = 'Ei ydinrajoitusta (0 = kaikki ytimet).' }
    @{ N = 'Background Only';    V = 'False'; T = 'String'; W = 'Games-tehtävä ei ole vain taustatehtävä.' }
    @{ N = 'Latency Sensitive';  V = 'True'; T = 'String'; W = 'Latenssiherkkä tehtävä.' }
)) {
    Set-Reg -Path $gamesPath -Name $kv.N -Value $kv.V -Type $kv.T -Why $kv.W
}

# Win32PrioritySeparation = 38 (0x26) = "Programs": lyhyt, muuttuva kvantti ja 3:1
# etualan hyväksi. Windowsin dokumentoitu "Programs"-arvo; turvallinen, palautettavissa.
Set-Reg -Path $prioPath -Name 'Win32PrioritySeparation' -Value 38 -Type DWord `
    -Why 'Etualan peli saa enemmän CPU-aikaa kuin tausta (0x26 = Programs). Oletus 2 on "automaattinen".'

# TAUSTAN ECOQOS: PowerThrottlingOff = 0 tarkoittaa, että taustasovellukset (selaimet,
# päivitykset, synkronointi) ajetaan Windowsin energiatehokkaassa tilassa. Etualan peliä
# tämä ei hidasta. Tämä on tärkein yksittäinen asetus "selaimet eivät vie kaikkea" -toiveeseen.
Set-Reg -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Power\PowerThrottling' -Name 'PowerThrottlingOff' -Value 0 -Type DWord `
    -Why 'Power Throttling/EcoQoS PÄÄLLE: taustalla olevat selaimet ja sovellukset hidastuvat, peli ei. (1 = pois, ei käytetä.)'

Write-Log '   MMCSS Audio / Low Latency -tehtäviä EI nosteta: audiodg.exe alkaisi kuluttaa CPU:ta turhaan.' -Color DarkGray

# ==========================================================================================
# 6.  PELITILA, GAME DVR, GPU-AJASTUS JA PELIEN PRIORITEETIT
# ==========================================================================================
Write-Section '6. PELITILA, GAME DVR JA GPU-AJASTUS'

# Game Mode ON: Windows antaa etualan pelille resurssit ja lykkää taustatyötä.
Set-Reg -Path 'HKCU:\Software\Microsoft\GameBar' -Name 'AutoGameModeEnabled' -Value 1 -Type DWord `
    -Why 'Game Mode päälle. Auttaa oikeasti taustakuorman kanssa.'
Set-Reg -Path 'HKCU:\Software\Microsoft\GameBar' -Name 'AllowAutoGameMode' -Value 1 -Type DWord `
    -Why 'Sallii Game Moden automaattisen käynnistymisen peleissä.'
Set-Reg -Path 'HKCU:\Software\Microsoft\GameBar' -Name 'ShowStartupPanel' -Value 0 -Type DWord `
    -Why 'Ei Game Bar -aloituspaneelia pelin käynnistyessä.'

# Game DVR / taustatallennus pois (vie suorituskykyä ja kirjoittaa levyä).
Set-Reg -Path 'HKCU:\System\GameConfigStore' -Name 'GameDVR_Enabled' -Value 0 -Type DWord `
    -Why 'Game DVR -taustatallennus pois.'
Set-Reg -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR' -Name 'AppCaptureEnabled' -Value 0 -Type DWord `
    -Why 'Sovelluksen ruudunkaappaus pois.'
Set-Reg -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR' -Name 'AudioCaptureEnabled' -Value 0 -Type DWord `
    -Why 'Peliäänen tallennus pois.'
Set-Reg -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR' -Name 'CursorCaptureEnabled' -Value 0 -Type DWord `
    -Why 'Kursorin tallennus pois.'
Set-Reg -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR' -Name 'HistoricalCaptureEnabled' -Value 0 -Type DWord `
    -Why 'Taustapuskurin tallennus pois.'
Set-Reg -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\GameDVR' -Name 'AllowGameDVR' -Value 0 -Type DWord `
    -Why 'Koneenlaajuinen Game DVR pois. Game Bar (Win+G) ja Game Mode toimivat edelleen.'
Set-Reg -Path 'HKLM:\SOFTWARE\Microsoft\PolicyManager\default\ApplicationManagement\AllowGameDVR' -Name 'value' -Value 0 -Type DWord `
    -Why 'Asetukset-sovelluksen pelitallennusvalinta pois (sama asia kuin GameDVR-politiikka).'

# Fullscreen Optimizations (FSO) pois päältä koko koneelta. Pelit saavat aitoon koko näytön
# tilaan ilman, että Windows pakottaa ne reunattomaan ikkunaan. Globaali GameConfigStore-asetus
# vastaa jokaisen pelin "Disable fullscreen optimizations" -rastia. Palautuu RESTORE.ps1:llä.
$gcsPath = 'HKCU:\System\GameConfigStore'
foreach ($kv in @(
    @{ N = 'GameDVR_FSEBehavior';                  V = 2; W = 'FSO pois: peli saa aidon koko näytön tilan.' }
    @{ N = 'GameDVR_FSEBehaviorMode';              V = 2; W = 'FSO pois päältä (globaali asetus).' }
    @{ N = 'GameDVR_HonorUserFSEBehaviorMode';     V = 1; W = 'Windows kunnioittaa käyttäjän FSO-valintaa.' }
    @{ N = 'GameDVR_DXGIHonorFSEWindowsCompatible'; V = 1; W = 'DXGI ei käytä FSO-yhteensopivuustilaa.' }
    @{ N = 'GameDVR_EFSEFeatureFlags';             V = 0; W = 'Ei FSO-erikoisominaisuuksia.' }
    @{ N = 'GameDVR_DSEBehavior';                  V = 2; W = 'DirectStorage-FSE pois (sama valinta).' }
)) {
    Set-Reg -Path $gcsPath -Name $kv.N -Value $kv.V -Type DWord -Why $kv.W
}
Write-Log '   Fullscreen Optimizations pois (globaali asetus). Jos jokin peli ei tottele, valitse pelin .exe-tiedoston Ominaisuudet > Yhteensopivuus > Poista koko näytön optimoinnit käytöstä.' -Color DarkGray

# HAGS (Hardware-accelerated GPU scheduling): RTX 5050 tukee; Windows 11 käyttää oletuksena.
# HwSchMode 2 = päällä. Tämä on oikea arvo, EI 1 (monet vanhat "optimoijat" kytkevät tämän väärin).
Set-Reg -Path $gfxPath -Name 'HwSchMode' -Value 2 -Type DWord `
    -Why 'Laitteistopohjainen GPU-ajastus (HAGS) päälle. RTX 5050 hyötyy; vaatii uudelleenkäynnistyksen jos oli pois.'

# TdrDelay / TdrDDI / RmGpsPsEnablePerCpuCoreDpc: jätetään koskematta. RTX 5050:lla ei ole
# GTX 970:n VRAM-loppumisongelmaa, ja TDR-viiveen nosto vain piilottaa oikeat kaatumiset.

# Valinnaiset pelien prioriteetit (IFEO PerfOptions, ei Realtime).
if ($BoostGameExe -and $BoostGameExe.Count -gt 0) {
    $ifeo = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options'
    foreach ($exe in $BoostGameExe) {
        if ([string]::IsNullOrWhiteSpace($exe)) { continue }
        $leaf = Split-Path $exe -Leaf
        if ($leaf -notmatch '^[A-Za-z0-9_.\- ]+\.exe$') {
            Write-Log "   [OHITETTU ] -BoostGameExe '$exe' ei ole kelvollinen .exe-nimi." -Color Yellow
            continue
        }
        Set-Reg -Path "$ifeo\$leaf\PerfOptions" -Name 'CpuPriorityClass' -Value 3 -Type DWord `
            -Why "Pelin $leaf CPU-prioriteetti High (3). EI Realtime (4) - se jäädyttää koko järjestelmän."
    }
} else {
    Write-Log '   Pelien .exe-prioriteetteja ei muutettu (Game Mode + Win32PrioritySeparation hoitavat etualan).' -Color DarkGray
    Write-Log '   Halutessasi:  -BoostGameExe cs2.exe' -Color DarkGray
}

# Core Isolation / muistin eheys (VBS + HVCI) pois oletuksena. Tämä on käyttäjän nimenomainen
# toive: 8 GB:n koneella VBS vie muistia ja osan suorituskyvystä. TURVALLISUUS HEIKKENEE.
# Credential Guardiin, Kernel Shadow Stackiin eikä bcdedit-hypervisorasetuksiin kosketa.
# -KeepVbs jättää kaiken ennalleen.
$dgPath   = 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard'
$hvciPath = "$dgPath\Scenarios\HypervisorEnforcedCodeIntegrity"
if ($KeepVbs) {
    Write-Log '   VBS / muistin eheys: säilytetään ennallaan (-KeepVbs).' -Color DarkGray
} else {
    # 1) Mitä nyt oikeasti on käynnissä? Win32_DeviceGuard kertoo käynnissä olevan tilan.
    $vbsRunning = $false
    $hvciRunning = $false
    $cgRunning = $false
    try {
        $dgStat = Get-CimInstance -Namespace 'root\Microsoft\Windows\DeviceGuard' -ClassName 'Win32_DeviceGuard' -ErrorAction Stop | Select-Object -First 1
        if ($dgStat) {
            $vbsRunning = ([int]$dgStat.VirtualizationBasedSecurityStatus -eq 2)
            $svcRun = @($dgStat.SecurityServicesRunning)
            $cgRunning = ($svcRun -contains 1 -or $svcRun -contains 3)
            $hvciRunning = ($svcRun -contains 2 -or $svcRun -contains 3)
        }
    } catch { }
    $dgLock = Get-RegRaw -Path $dgPath -Name 'Locked'
    $hvLock = Get-RegRaw -Path $hvciPath -Name 'Locked'
    $uefiLocked = (($dgLock -and $dgLock.Exists -and [int]$dgLock.Value -eq 1) -or ($hvLock -and $hvLock.Exists -and [int]$hvLock.Value -eq 1))
    $cgCur = Get-RegRaw -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa' -Name 'LsaCfgFlags'
    $cgReg = ($cgCur -and $cgCur.Exists -and ([int]$cgCur.Value -eq 1 -or [int]$cgCur.Value -eq 2))
    $credGuardOn = ($cgReg -or $cgRunning)

    Write-Log ("   Nyt käynnissä: VBS={0}, muistin eheys={1}, Credential Guard={2}" -f $(if ($vbsRunning) { 'päällä' } else { 'pois' }), $(if ($hvciRunning) { 'päällä' } else { 'pois' }), $(if ($credGuardOn) { 'päällä' } else { 'pois' })) -Color DarkGray

    if ($credGuardOn) {
        # Credential Guard on osa VBS:ää. Siihen ei kosketa, joten VBS:ää ei sammuteta.
        Write-Log '   [OHITETTU ] Credential Guard on päällä (LsaCfgFlags=1/2 tai käynnissä). Siihen ei kosketa, joten VBS:ää ja muistin eheyttä ei sammuteta automaattisesti.' -Color Yellow
        Write-Log '               Sammuta muistin eheys käsin: Windowsin tietoturva > Laitteen suojaus > Ydinten eristys > Muistin eheys pois, ja käynnistä kone uudelleen.' -Color DarkGray
    } else {
        if ($uefiLocked) {
            Write-Log '   HUOM: DeviceGuard on UEFI-lukittu (Locked=1). Rekisteriasetus ei välttämättä riitä: jos muistin eheys jää päälle, sammuta se Windowsin tietoturvasta (Ydinten eristys) tai BIOSin Secure Boot -asetuksesta.' -Color Yellow
        }
        Set-Reg -Path $hvciPath -Name 'Enabled' -Value 0 -Type DWord `
            -Why 'Muistin eheys (HVCI) pois. TURVALLISUUS HEIKKENEE; vaatii uudelleenkäynnistyksen.'
        Set-Reg -Path $dgPath -Name 'EnableVirtualizationBasedSecurity' -Value 0 -Type DWord `
            -Why 'VBS pois. TURVALLISUUS HEIKKENEE; vaatii uudelleenkäynnistyksen.'
        # Jos UEFI-lukko on rekisterissä, se poistetaan, jotta sammutus voi toteutua (palautuu .reg:stä).
        foreach ($lk in @(@{ P = $dgPath; N = 'Locked' }, @{ P = $hvciPath; N = 'Locked' })) {
            $c = Get-RegRaw -Path $lk.P -Name $lk.N
            if ($c -and $c.Exists -and [int]$c.Value -eq 1) {
                Set-Reg -Path $lk.P -Name $lk.N -Value $null -Type DWord -Remove `
                    -Why 'UEFI-lukko pois, jotta muistin eheys voidaan sammuttaa. Palautuu .reg-varmuuskopiosta.'
            }
        }
        # Politiikat, jotka voisivat pakottaa VBS:n/HVCI:n takaisin päälle.
        $dgPolPath = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DeviceGuard'
        foreach ($pn in @('EnableVirtualizationBasedSecurity', 'HypervisorEnforcedCodeIntegrity')) {
            $pc = Get-RegRaw -Path $dgPolPath -Name $pn
            if ($pc -and $pc.Exists -and [int]$pc.Value -ne 0) {
                Set-Reg -Path $dgPolPath -Name $pn -Value 0 -Type DWord -Why 'DeviceGuard-politiikka ei saa pakottaa VBS:ää takaisin päälle.'
            }
        }
        if ($AuditOnly) {
            Write-Log '   [TULISI   ] Muistin eheys (Core Isolation) ja VBS pois (vaatii uudelleenkäynnistyksen, TURVALLISUUS HEIKKENEE).' -Color Yellow
        } else {
            Write-Log '   VBS / muistin eheys -asetukset kirjoitettu (vaatii uudelleenkäynnistyksen). TURVALLISUUS HEIKKENEE.' -Color Yellow
            Write-Log '   Tarkista uudelleenkäynnistyksen jälkeen: Windowsin tietoturva > Laitteen suojaus > Ydinten eristys. Jos muistin eheys on yhä päällä, sammuta se samasta valikosta ja käynnistä uudelleen.' -Color DarkGray
        }
    }
}

# ==========================================================================================
# 7.  MUISTI, SIVUTIEDOSTO, SSD TRIM JA KÄYNNISTYS
# ==========================================================================================
Write-Section '7. MUISTI, SIVUTIEDOSTO, SSD TRIM JA KÄYNNISTYS'

# 8 GB RAM: kaikki mikä säästää muistia ja estää nykimisen on tärkeää.
Set-Reg -Path $memPath -Name 'LargeSystemCache' -Value 0 -Type DWord `
    -Why 'Ei varaa RAM-muistia levypuskuriksi (0 on oikea arvo työasemalle/pelikoneelle).'
Set-Reg -Path $memPath -Name 'DisablePagingExecutive' -Value 0 -Type DWord `
    -Why 'Kernel pysyy sivutettavana: 8 GB:llä DisablePagingExecutive=1 aiheuttaisi muistipulan.'
Set-Reg -Path $memPath -Name 'ClearPageFileAtShutdown' -Value 0 -Type DWord `
    -Why 'Turha levynkirjoitus sammutuksessa pois.'

# NTFS: viimeisen käyttöajan päivitys pois (vähemmän turhia levykirjoituksia taustalla).
Set-Reg -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem' -Name 'NtfsDisableLastAccessUpdate' -Value 1 -Type DWord `
    -Why 'NTFS ei päivitä tiedostojen viimeistä käyttöaikaa -> vähemmän levykirjoituksia. (Windowsin oletus on jo lähes sama.)'

# Muistin pakkaus (Memory Compression) ON: 8 GB:llä se vähentää pagefile-kirjoitusta.
if ($AuditOnly) {
    Write-Log '   [TARKISTUS] Muistin pakkaus (Memory Compression) varmistettaisiin päälle.' -Color DarkGray
} else {
    try {
        $mm = Get-MMAgent -ErrorAction Stop
        if (-not $mm.MemoryCompression) {
            Enable-MMAgent -MemoryCompression -ErrorAction Stop
            $script:MemCompChanged = $true
            $script:Changed++
            Write-Log '   [PÄIVITETTY] Muistin pakkaus (Memory Compression) päälle.' -Color Green
        } else {
            Write-Log '   [OK - VALMIS] Muistin pakkaus on jo päällä.' -Color DarkGray
        }
    } catch {
        Write-Log "   [HUOM] Muistin pakkausta ei voitu tarkistaa: $($_.Exception.Message)" -Color DarkGray
    }
}

# Sivutiedosto: Windowsin automaattinen hallinta on oikea asetus 8 GB:n koneelle.
# Jos joku optimoija on disabloinut sen tai kutistanut sen olemattomaksi, palautetaan automaattiseksi.
try {
    $csPf = Get-CimInstance Win32_ComputerSystem -ErrorAction Stop
    $autoPf = [bool]$csPf.AutomaticManagedPagefile
    $pfNow = @(Get-CimInstance Win32_PageFileUsage -ErrorAction SilentlyContinue)
    $pfMB = 0; foreach ($p in $pfNow) { $pfMB += [int]$p.AllocatedBaseSize }
    if ($autoPf) {
        Write-Log ("   [OK - VALMIS] Sivutiedosto on Windowsin automaattisessa hallinnassa (varattu {0} MB)." -f $pfMB) -Color DarkGray
    } elseif ($pfNow.Count -gt 0 -and $pfMB -ge 2048) {
        Write-Log ("   Sivutiedosto ei ole automaattinen, mutta koko on {0} MB -> riittävä." -f $pfMB) -Color DarkGray
    } else {
        if ($AuditOnly) {
            Write-Log ("   [PÄIVITETTÄISIIN] Sivutiedosto on rikki (automaattinen={0}, koko={1} MB) -> palautetaan automaattiseksi." -f $autoPf, $pfMB) -Color Green
        } else {
            try {
                Set-CimInstance -InputObject $csPf -Property @{ AutomaticManagedPagefile = $true } -ErrorAction Stop
                $script:PagefileChanged = $true
                $script:Changed++
                Write-Log '   [PÄIVITETTY] Sivutiedosto palautettu Windowsin automaattiseksi (vaatii uudelleenkäynnistyksen).' -Color Green
                Write-Log '   Syy: 8 GB RAM + pelit tarvitsevat sivutiedoston; sen poistaminen aiheuttaa kaatumisia ja nykimistä.' -Color DarkGray
            } catch {
                $script:Failed++
                Write-Log ("   [EI ONNISTU] Sivutiedoston palautus: {0}" -f $_.Exception.Message) -Color Red
                Write-Log '   tee käsin: Järjestelmä > Tietoja > Lisäasetukset > Suorituskyky > Virtuaalimuisti > Automaattinen.' -Color DarkGray
            }
        }
    }
} catch {
    Write-Log '   Sivutiedoston tilaa ei voitu lukea.' -Color DarkGray
}

# SSD TRIM: tarkistetaan sekä rekisteristä että fsutil-työkalulla.
Set-Reg -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem' -Name 'DisableDeleteNotify' -Value 0 -Type DWord `
    -Why 'SSD TRIM päälle (0 = päällä, 1 = pois). Ilman TRIM:iä SSD hidastuu ajan myötä.'
if ($AuditOnly) {
    Write-Log '   [TULISI   ] fsutil behavior set DisableDeleteNotify 0' -Color DarkGray
} else {
    $trimSet = ((& fsutil behavior set DisableDeleteNotify 0 2>&1) -join ' ').Trim()
    $trimQ = ((& fsutil behavior query DisableDeleteNotify 2>&1) -join ' ').Trim()
    if ($trimQ) { Write-Log "   fsutil: $trimQ" -Color DarkGray }
    if ($trimQ -match 'DisableDeleteNotify\s*=\s*0') {
        Write-Log '   [OK - VALMIS] SSD TRIM on päällä (NTFS).' -Color DarkGray
    } else {
        $script:Failed++
        Write-Log "   [EI ONNISTU] TRIM-tarkistus: fsutil ei vahvistanut arvoa 0 ($trimSet)" -Color Red
    }
}
Write-Log '   Ajastettu eheytys/TRIM-tehtävä (ScheduledDefrag) JÄÄ päälle: se ajaa SSD:lle TRIM:n.' -Color DarkGray

# Fast Startup pois: "Sammuta" ei enää tallenna ytimen/ajurin tilaa levylle. Näin ajurit ja
# GPU:n tila alkavat aina puhtaalta pöydältä. NVMe-levyllä käynnistys on silti nopea.
Set-Reg -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power' -Name 'HiberbootEnabled' -Value 0 -Type DWord `
    -Why 'Fast Startup pois: puhdas käynnistys, ei vanhoja ajuri-/GPU-tiloja. Hibernaatio säilyy, jos sitä ei erikseen poisteta.'
# ==========================================================================================
# 8.  VERKKO: TCP, VERKKOKORTTIEN AJURIASETUKSET JA VIRRANSÄÄSTÖ
# ==========================================================================================
Write-Section '8. VERKKO: TCP JA VERKKOKORTIT'

# 8a. TCP-kuittaukset ja Nagle. Vaikuttaa TCP-liikenteeseen; useimmat pelit käyttävät UDP:tä,
# joten tämä on pieni lisä (ei haittaa). DNS:ään EI kosketa.
$tcpPath = 'HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces'
$ifKeys = @()
if (Test-Path -LiteralPath $tcpPath) { $ifKeys = @(Get-ChildItem -LiteralPath $tcpPath -ErrorAction SilentlyContinue) }
if ($ifKeys.Count -eq 0) {
    Write-Log '   Verkkoliitäntöjä ei löytynyt rekisteristä - TCP-asetukset ohitettu.' -Color DarkGray
} else {
    foreach ($ifKey in $ifKeys) {
        Set-Reg -Path $ifKey.PSPath -Name 'TcpAckFrequency' -Value 1 -Type DWord `
            -Why 'TCP ACK heti eikä viiveellä -> pienempi TCP-viive.'
        Set-Reg -Path $ifKey.PSPath -Name 'TCPNoDelay' -Value 1 -Type DWord `
            -Why 'Nagle pois -> lyhyt vuorottelu TCP-yhteyksissä nopeammin.'
    }
    Write-Log ("   TCP-asetukset (ACK/Nagle) asetettu liitännöille: {0}. DNS:ää ei muutettu." -f $ifKeys.Count) -Color DarkGray
}

# 8b. TCP-heuristiikka pois: Windows ei enää pienennä automaattista vastaanottoikkunaa
# arvailujen perusteella. Palautetaan RESTORE.ps1:ssä komennolla ... heuristics default.
if ($AuditOnly) {
    Write-Log '   [TULISI   ] netsh int tcp set heuristics disabled' -Color DarkGray
} else {
    try {
        $hBefore = ((& netsh int tcp show global 2>$null) -join "`n")
        $hOut = ((& netsh int tcp set heuristics disabled 2>&1) -join ' ').Trim()
        if ($LASTEXITCODE -eq 0) {
            $hAfter = ((& netsh int tcp show global 2>$null) -join "`n")
            # Kieliriippumaton vertailu: jos tuloste ei muuttunut, heuristiikka oli jo pois.
            $hKnown = ($hBefore -match '(?i)heuris|heuristi') -and ($hAfter -match '(?i)heuris|heuristi')
            if ($hKnown -and $hBefore -eq $hAfter) {
                Write-Log '   [OK - VALMIS] TCP-heuristiikka on jo pois päältä.' -Color DarkGray
            } else {
                $script:TcpHeuristicsChanged = $true
                $script:Changed++
                Write-Log '   [PÄIVITETTY] TCP-heuristiikka pois päältä.' -Color Green
            }
        } else {
            $script:Failed++
            Write-Log ("   [EI ONNISTU] TCP-heuristiikka: {0}" -f $hOut) -Color Red
        }
    } catch {
        $script:Failed++
        Write-Log ("   [EI ONNISTU] TCP-heuristiikka: {0}" -f $_.Exception.Message) -Color Red
    }
}

# 8c. Verkkokorttien ajuriasetukset (NetAdapter-cmdletit, ei arvattuja rekisterinimiä).
# - Virransäästö pois: Energy Efficient Ethernet / Green Ethernet / Gigabit Lite /
#   Packet Coalescing / Power Saving Mode. Nämä herättävät kortin viiveellä -> nykiviä pingejä.
# - Keskeytysten moderointi pois: kortti ilmoittaa paketeista heti (hieman enemmän CPU:ta).
# - Receive Side Scaling (RSS) päälle: pakettien käsittely jakautuu usealle ytimelle.
# Asetukset kirjoitetaan ajurin rekisteriarvoina (0/1), joten ne toimivat myös suomenkielisessä
# Windowsissa. Muutokset tulevat voimaan uudelleenkäynnistyksellä (-NoRestart).
if (-not (Get-Command Get-NetAdapter -ErrorAction SilentlyContinue)) {
    Write-Log '   NetAdapter-cmdletit eivät ole käytettävissä - verkkokorttien ajuriasetukset ohitettu.' -Color DarkGray
} else {
    $physNics = @(Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object { $_.Status -ne 'Not Present' })
    if ($physNics.Count -eq 0) {
        Write-Log '   Fyysisiä verkkokortteja ei löytynyt - ajuriasetukset ohitettu.' -Color DarkGray
    } else {
        $nicCount = 0
        foreach ($nic in $physNics) {
            Write-Log ("   Verkkokortti: {0} ({1})" -f $nic.Name, $nic.InterfaceDescription) -Color DarkGray
            # 8c-1) Ajurin advanced-asetukset
            try {
                $advProps = @(Get-NetAdapterAdvancedProperty -Name $nic.Name -ErrorAction Stop)
                foreach ($p in $advProps) {
                    $kw = [string]$p.RegistryKeyword
                    $want = Get-NicAdvancedTarget -Keyword $kw -DisplayName ([string]$p.DisplayName) -ValidRegistryValues $p.ValidRegistryValues -CurrentValue $p.RegistryValue
                    if ($null -eq $want) { continue }
                    $curVal = $null
                    try { $curVal = [int]$p.RegistryValue } catch { continue }
                    if ($curVal -eq $want) { continue }
                    if ($AuditOnly) {
                        Write-Log ("      [PÄIVITETTÄISIIN] {0} ({1}): {2} -> {3}" -f $p.DisplayName, $kw, $curVal, $want) -Color Green
                        continue
                    }
                    try {
                        Set-NetAdapterAdvancedProperty -Name $nic.Name -RegistryKeyword $kw -RegistryValue $want -NoRestart -ErrorAction Stop | Out-Null
                        $chk = @(Get-NetAdapterAdvancedProperty -Name $nic.Name -ErrorAction Stop | Where-Object { [string]$_.RegistryKeyword -eq $kw } | Select-Object -First 1)
                        if ($chk.Count -gt 0 -and [int]$chk[0].RegistryValue -eq $want) {
                            $script:NetAdapterChanges.Add([pscustomobject]@{ Adapter = [string]$nic.Name; Keyword = $kw; OldValue = [int]$curVal }) | Out-Null
                            $script:Changed++
                            $nicCount++
                            Write-Log ("      [PÄIVITETTY] {0} ({1}): {2} -> {3}" -f $p.DisplayName, $kw, $curVal, $want) -Color Green
                        } else {
                            $script:Failed++
                            Write-Log ("      [EI ONNISTU] {0} ({1}): asetus ei vahvistunut." -f $p.DisplayName, $kw) -Color Red
                        }
                    } catch {
                        $script:Failed++
                        Write-Log ("      [EI ONNISTU] {0} ({1}): {2}" -f $p.DisplayName, $kw, $_.Exception.Message) -Color Red
                    }
                }
            } catch {
                Write-Log ("      Ajuriasetuksia ei voitu lukea: {0}" -f $_.Exception.Message) -Color DarkGray
            }

            # 8c-2) "Salli tietokoneen sammuttaa tämä laite virran säästämiseksi" pois (WMI).
            $pnp = [string]$nic.PnPDeviceID
            if ($pnp) {
                try {
                    $pmList = @(Get-CimInstance -Namespace 'root\WMI' -ClassName 'MSPower_DeviceEnable' -ErrorAction Stop |
                        Where-Object { ([string]$_.InstanceName).StartsWith($pnp, [System.StringComparison]::OrdinalIgnoreCase) })
                    if ($pmList.Count -eq 0) {
                        Write-Log '      Virransäästömerkintää (MSPower_DeviceEnable) ei löytynyt tälle kortille - ohitettu.' -Color DarkGray
                    }
                    foreach ($pm in $pmList) {
                        if (-not [bool]$pm.Enable) { continue }
                        if ($AuditOnly) {
                            Write-Log '      [PÄIVITETTÄISIIN] Virransäästö (laite voi sammua): pois' -Color Green
                            continue
                        }
                        $instName = [string]$pm.InstanceName
                        $instEsc = $instName -replace "'", "''"
                        $pmQuery = "SELECT * FROM MSPower_DeviceEnable WHERE InstanceName = '$instEsc'"
                        try {
                            Set-CimInstance -Query $pmQuery -Namespace 'root\WMI' -Property @{ Enable = $false } -ErrorAction Stop
                            $chkPm = @(Get-CimInstance -Namespace 'root\WMI' -ClassName 'MSPower_DeviceEnable' -Filter ("InstanceName = '" + $instEsc + "'") -ErrorAction Stop | Select-Object -First 1)
                            if ($chkPm.Count -gt 0 -and -not [bool]$chkPm[0].Enable) {
                                $script:NetPowerChanges.Add([pscustomobject]@{ Adapter = [string]$nic.Name; InstanceName = $instName }) | Out-Null
                                $script:Changed++
                                $nicCount++
                                Write-Log '      [PÄIVITETTY] Virransäästö (laite voi sammua): pois' -Color Green
                            } else {
                                $script:Failed++
                                Write-Log '      [EI ONNISTU] Virransäästön poisto ei vahvistunut.' -Color Red
                            }
                        } catch {
                            $script:Failed++
                            Write-Log ("      [EI ONNISTU] Virransäästön poisto: {0}" -f $_.Exception.Message) -Color Red
                        }
                    }
                } catch {
                    Write-Log ("      Virransäästön tilaa ei voitu lukea: {0}" -f $_.Exception.Message) -Color DarkGray
                }
            }
        }
        if (-not $AuditOnly) {
            Write-Log ("   Verkkokorttiasetuksia muutettu: {0}. Ne tulevat voimaan uudelleenkäynnistyksellä." -f $nicCount) -Color DarkGray
        }
    }
}

# ==========================================================================================
# 9.  HIIRI
# ==========================================================================================
Write-Section '9. HIIRI'

# "Enhance pointer precision" pois. Raw input -peleissä tällä ei ole vaikutusta; vanhemmissa
# peleissä ja työpöydällä hiiri liikkuu lineaarisesti.
foreach ($kv in @(
    @{ N = 'MouseSpeed';      V = '0'; W = 'Hiiren kiihdytys pois (Enhance pointer precision).' }
    @{ N = 'MouseThreshold1'; V = '0'; W = 'Kiihdytyksen kynnys 1 pois.' }
    @{ N = 'MouseThreshold2'; V = '0'; W = 'Kiihdytyksen kynnys 2 pois.' }
)) {
    Set-Reg -Path 'HKCU:\Control Panel\Mouse' -Name $kv.N -Value $kv.V -Type String -Why $kv.W
}

# ==========================================================================================
# 10.  MAINOKSET, TELEMETRIA, YKSITYISYYS JA SELAINTEN TAUSTA-AJO
# ==========================================================================================
Write-Section '10. MAINOKSET, TELEMETRIA JA SELAINTEN TAUSTA-AJO'

Write-Log '   Osa politiikoista (polkit) toimii vain Windows Pro/Enterprise-versioissa; Home ohittaa ne, mutta arvot ovat harmittomia.' -Color DarkGray

# 10a. Windowsin ehdotukset, mainokset ja "suositellut" sisällöt
foreach ($n in @('DisableWindowsConsumerFeatures', 'DisableConsumerAccountStateContent', 'DisableCloudOptimizedContent', 'DisableSoftLanding', 'DisableWindowsSpotlightFeatures')) {
    Set-Reg -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent' -Name $n -Value 1 -Type DWord `
        -Why 'Ei pakoteta mainos-/kuluttajasovelluksia eikä suositella sisältöä.'
}

$cdmPath = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'
foreach ($n in @(
    'ContentDeliveryAllowed', 'FeatureManagementEnabled', 'PreInstalledAppsEverEnabled', 'SubscribedContentEnabled',
    'SystemPaneSuggestionsEnabled', 'SubscribedContent-310093Enabled', 'SubscribedContent-338386Enabled',
    'SubscribedContent-338387Enabled', 'SubscribedContent-338388Enabled', 'SubscribedContent-338389Enabled',
    'SubscribedContent-338393Enabled', 'SubscribedContent-353694Enabled', 'SubscribedContent-353696Enabled',
    'SubscribedContent-353698Enabled', 'SilentInstalledAppsEnabled', 'PreInstalledAppsEnabled',
    'OemPreInstalledAppsEnabled', 'SoftLandingEnabled', 'RotatingLockScreenOverlayEnabled'
)) {
    Set-Reg -Path $cdmPath -Name $n -Value 0 -Type DWord `
        -Why 'Mainokset, vinkit, ehdotukset ja hiljainen sovellusasennus pois.'
}

# 10b. Mainos-ID ja toimintahistoria
Set-Reg -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo' -Name 'Enabled' -Value 0 -Type DWord `
    -Why 'Mainos-ID pois.'
Set-Reg -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AdvertisingInfo' -Name 'DisabledByGroupPolicy' -Value 1 -Type DWord `
    -Why 'Mainos-ID pois (koneenlaajuinen politiikka).'
foreach ($kv in @(
    @{ N = 'EnableActivityFeed';     V = 0; W = 'Toimintahistoria pois.' }
    @{ N = 'PublishUserActivities';  V = 0; W = 'Toimintojen julkaisu pois.' }
    @{ N = 'UploadUserActivities';   V = 0; W = 'Toimintojen pilvitallennus pois.' }
)) {
    Set-Reg -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System' -Name $kv.N -Value $kv.V -Type DWord -Why $kv.W
}
# Räätälöidyt kokemukset ja "viimeistele laitteen käyttöönotto" -ehdotukset pois.
Set-Reg -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Privacy' -Name 'TailoredExperiencesWithDiagnosticDataEnabled' -Value 0 -Type DWord `
    -Why 'Ei räätälöityjä mainoksia/ehdotuksia diagnostiikkatietojen perusteella.'
Set-Reg -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\UserProfileEngagement' -Name 'ScoobeSystemSettingEnabled' -Value 0 -Type DWord `
    -Why 'Ei "viimeistele laitteen käyttöönotto" -ehdotuksia.'

# 10c. Palaute ja telemetria
Set-Reg -Path 'HKCU:\Software\Microsoft\Siuf\Rules' -Name 'NumberOfSIUFInPeriod' -Value 0 -Type DWord `
    -Why 'Windows ei kysy palautetta kesken käytön.'
foreach ($kv in @(
    @{ N = 'AllowTelemetry';                  V = 0; W = 'Telemetria minimiin (Home: perustaso, Pro/Enterprise: pois).' }
    @{ N = 'AllowDeviceNameInTelemetry';      V = 0; W = 'Laitteen nimeä ei lähetetä.' }
    @{ N = 'DoNotShowFeedbackNotifications';  V = 1; W = 'Ei palautepyyntöjä.' }
    @{ N = 'LimitDiagnosticLogCollection';    V = 1; W = 'Diagnostiikkalokien keruu rajoitettu.' }
    @{ N = 'LimitDumpCollection';             V = 1; W = 'Muistivedosten keruu rajoitettu.' }
)) {
    Set-Reg -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection' -Name $kv.N -Value $kv.V -Type DWord -Why $kv.W
}
# Vanha (Windows 10 -aikainen) telemetriapolitiikan sijainti ja SQM/CEIP-keräys pois.
Set-Reg -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\DataCollection' -Name 'AllowTelemetry' -Value 0 -Type DWord `
    -Why 'Vanha telemetriapolitiikan sijainti: telemetria minimiin.'
Set-Reg -Path 'HKLM:\SOFTWARE\Microsoft\SQMClient\Windows' -Name 'CEIPEnable' -Value 0 -Type DWord `
    -Why 'Asiakaskokemusohjelman (CEIP) tiedonkeruu pois.'

# 10d. Haku: ei Bing-verkkoehdotuksia, ei Cortanaa, ei hakukorostuksia
Set-Reg -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Search' -Name 'BingSearchEnabled' -Value 0 -Type DWord `
    -Why 'Ei Bing-verkkotuloksia Start-valikon hakuun.'
Set-Reg -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Search' -Name 'CortanaConsent' -Value 0 -Type DWord `
    -Why 'Cortana-pilvi pois.'
Set-Reg -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\SearchSettings' -Name 'IsDynamicSearchBoxEnabled' -Value 0 -Type DWord `
    -Why 'Hakukorostukset/mainokset pois hakuikkunasta.'
foreach ($kv in @(
    @{ N = 'DisableWebSearch';       V = 1; W = 'Ei verkkohakua Start-valikossa.' }
    @{ N = 'ConnectedSearchUseWeb';  V = 0; W = 'Ei verkkotuloksia.' }
    @{ N = 'AllowCloudSearch';       V = 0; W = 'Ei pilvihakua.' }
    @{ N = 'AllowCortana';           V = 0; W = 'Cortana pois.' }
)) {
    Set-Reg -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search' -Name $kv.N -Value $kv.V -Type DWord -Why $kv.W
}
Set-Reg -Path 'HKCU:\Software\Policies\Microsoft\Windows\Explorer' -Name 'DisableSearchBoxSuggestions' -Value 1 -Type DWord `
    -Why 'Ei verkkosuosituksia tai mainoksia Start-valikon hakuun (toimii myös uusissa Windows 11 -versioissa).'

# 10e. Widgets, Chat-painike ja Copilot pois
foreach ($kv in @(
    @{ N = 'TaskbarDa';          V = 0; W = 'Widgets-painike pois: säästää RAM:ia ja verkkoliikennettä.' }
    @{ N = 'TaskbarMn';          V = 0; W = 'Chat/Teams-painike pois tehtäväpalkista.' }
    @{ N = 'ShowCopilotButton';  V = 0; W = 'Copilot-painike pois.' }
    @{ N = 'ShowSyncProviderNotifications'; V = 0; W = 'Ei mainoksia Resurssienhallintaan.' }
)) {
    Set-Reg -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' -Name $kv.N -Value $kv.V -Type DWord -Why $kv.W
}
Set-Reg -Path 'HKCU:\Software\Policies\Microsoft\Windows\WindowsCopilot' -Name 'TurnOffWindowsCopilot' -Value 1 -Type DWord `
    -Why 'Windows Copilot pois (ei taustaprosessia/verkkoa).'
Set-Reg -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI' -Name 'DisableAIDataAnalysis' -Value 1 -Type DWord `
    -Why 'Recall/AI-analyysi pois (koskee Copilot+ -koneita, muilla harmiton).'
Set-Reg -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI' -Name 'AllowRecallEnablement' -Value 0 -Type DWord `
    -Why 'Recall ei tallenna ruudun sisältöä.'
Set-Reg -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Dsh' -Name 'AllowNewsAndInterests' -Value 0 -Type DWord `
    -Why 'Widgets/Uutiset ja kiinnostuksen kohteet pois päältä (ei taustaprosessia tai verkkoliikennettä).'

# 10f. Delivery Optimization: ei P2P-vertaisjakamista (ei ylimääräistä kaistaa/CPU:ta)
Set-Reg -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\DeliveryOptimization\Config' -Name 'DODownloadMode' -Value 0 -Type DWord `
    -Why 'Päivitykset suoraan Microsoftilta (HTTP), ei vertaisverkosta.'

# 10g. Selaimet: tausta-ajo ja "startup boost" pois sulkemisen jälkeen.
# Nämä ovat selainten omia dokumentoituja politiikkoja. Ne eivät muuta selaimen toimintaa
# sen ollessa auki, mutta estävät sitä jäämästä taustalle ja käynnistymästä etukäteen.
foreach ($kv in @(
    @{ N = 'BackgroundModeEnabled'; V = 0; W = 'Edge ei jää taustalle, kun viimeinen ikkuna suljetaan.' }
    @{ N = 'StartupBoostEnabled';   V = 0; W = 'Edge ei käynnisty etukäteen taustalle.' }
)) {
    Set-Reg -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' -Name $kv.N -Value $kv.V -Type DWord -Why $kv.W
}
Set-Reg -Path 'HKLM:\SOFTWARE\Policies\Google\Chrome' -Name 'BackgroundModeEnabled' -Value 0 -Type DWord `
    -Why 'Chrome ei jää taustalle, kun viimeinen ikkuna suljetaan.'
Set-Reg -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Communications' -Name 'ConfigureChatAutoInstall' -Value 0 -Type DWord `
    -Why 'Teams/Chat-sovelluksen automaattinen asennus pois.'

# 10h. Käynnistys ja käyttöliittymä: turha viive pois.
Set-Reg -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Serialize' -Name 'StartupDelayInMSec' -Value 0 -Type DWord `
    -Why 'Käynnistysohjelmat käynnistyvät heti ilman Windowsin tahallista viivettä.'
Set-Reg -Path 'HKCU:\Control Panel\Desktop' -Name 'MenuShowDelay' -Value '0' -Type String `
    -Why 'Valikot avautuvat heti (ei 400 ms viivettä).'

# ==========================================================================================
# 11.  ESIASENNETUT TURHAOHJELMAT (debloat)
# ==========================================================================================
Write-Section '11. ESIASENNETUT TURHAOHJELMAT'

function Test-BloatAppx {
    param([string]$Name)
    if ([string]::IsNullOrWhiteSpace($Name)) { return $false }
    # OMEN Gaming Hub on HP:n suorituskykypaneeli: sitä EI koskaan poisteta.
    if ($Name -match '(?i)OMEN|GamingHub') { return $false }
    $patterns = @(
        'Microsoft.549981C3F5F10'
        'Microsoft.BingNews'
        'Microsoft.BingWeather'
        'Microsoft.BingFinance'
        'Microsoft.BingSports'
        'Microsoft.GetHelp'
        'Microsoft.Getstarted'
        'Microsoft.Microsoft3DViewer'
        'Microsoft.Print3D'
        'Microsoft.MicrosoftOfficeHub'
        'Microsoft.MicrosoftSolitaireCollection'
        'Microsoft.MixedReality.Portal'
        'Microsoft.OneConnect'
        'Microsoft.People'
        'Microsoft.SkypeApp'
        'Microsoft.WindowsCommunicationsApps'
        'Microsoft.WindowsFeedbackHub'
        'Microsoft.WindowsMaps'
        'Microsoft.ZuneVideo'
        'Microsoft.Todos'
        'Microsoft.PowerAutomateDesktop'
        'MicrosoftTeams'
        'MSTeams'
        'Microsoft.XboxApp'
        'Microsoft.Copilot'
        'Clipchamp.Clipchamp'
        'SpotifyAB.SpotifyMusic'
        '*TikTok*'
        'Disney.*'
        '*Netflix*'
        'AmazonVideo.PrimeVideo'
        'Facebook.*'
        'Instagram.*'
    )
    foreach ($p in $patterns) { if ($Name -like $p) { return $true } }
    # HP:n omat mainos-/tukisovellukset (Appx-nimi alkaa HP:n julkaisijatunnuksella AD2F1837)
    if ($Name -match '^AD2F1837\.' -and $Name -match '(?i)HPSupportAssistant|myHP|HPDocumentation|HPQuickDrop|HPPrivacySettings|HPWelcome|HPAnalytics|HPConnectedDrive|HPPrinterControl|HPSmart|HPSureClick|HPAudioSwitch|HPDisplayControl') {
        return $true
    }
    # Kokeiluturvaohjelmat (Appx)
    if ($Name -match '^(McAfee|Norton)\.') { return $true }
    return $false
}

if ($SkipDebloat) {
    Write-Log '   Ohitettu (-SkipDebloat).' -Color DarkGray
} else {
    $allAppx = @(Get-AppxPackage -AllUsers -ErrorAction SilentlyContinue)
    $provAppx = @(Get-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue)
    $bloatNames = New-Object System.Collections.Generic.List[string]
    foreach ($p in $allAppx) {
        if ((Test-BloatAppx ([string]$p.Name)) -and ($bloatNames -notcontains [string]$p.Name)) { $bloatNames.Add([string]$p.Name) | Out-Null }
    }
    foreach ($pp in $provAppx) {
        $dn = ([string]$pp.DisplayName).Split('_')[0]
        if ((Test-BloatAppx $dn) -and ($bloatNames -notcontains $dn)) { $bloatNames.Add($dn) | Out-Null }
    }

    $removedNow = 0
    foreach ($name in $bloatNames) {
        $pkgs = @(Get-AppxPackage -Name $name -ErrorAction SilentlyContinue)
        if ($AuditOnly) {
            Write-Log ("   [POISTETTAISIIN] {0}" -f $name) -Color Green
            continue
        }
        $okOne = $false
        foreach ($pkg in $pkgs) {
            try {
                Remove-AppxPackage -Package $pkg.PackageFullName -ErrorAction Stop
                $okOne = $true
            } catch {
                try { Remove-AppxPackage -Package $pkg.PackageFullName -AllUsers -ErrorAction Stop; $okOne = $true } catch { }
            }
        }
        if ($okOne) {
            $script:RemovedApps.Add($name) | Out-Null
            $removedNow++
            $script:Changed++
            Write-Log ("   [POISTETTU] {0}" -f $name) -Color Green
        } elseif ($pkgs.Count -gt 0) {
            Write-Log ("   [EI ONNISTU] {0} (käytössä tai suojattu)" -f $name) -Color Yellow
        }
    }

    # Esiasennukset (provisioned): estetään uusien käyttäjien asennus
    foreach ($pp in $provAppx) {
        $dn = ([string]$pp.DisplayName).Split('_')[0]
        if (-not (Test-BloatAppx $dn)) { continue }
        if ($AuditOnly) { Write-Log ("   [POISTETTAISIIN] esiasennus: {0}" -f $dn) -Color Green; continue }
        try {
            Remove-AppxProvisionedPackage -Online -PackageName $pp.PackageName -ErrorAction Stop | Out-Null
            if ($script:RemovedApps -notcontains $dn) { $script:RemovedApps.Add($dn) | Out-Null; $removedNow++ }
            Write-Log ("   [POISTETTU] esiasennus {0}" -f $dn) -Color Green
        } catch {
            Write-Log ("   [HUOM] esiasennuksen {0} poisto ei onnistunut: {1}" -f $dn, $_.Exception.Message) -Color DarkGray
        }
    }

    if ($AuditOnly) {
        Write-Log ("   Poistettavia sovelluksia: {0} (Game Pass/Xbox, Store, OMEN Gaming Hub, kuvat, laskin ja muistio jäävät)." -f $bloatNames.Count) -Color Cyan
    } else {
        Write-Log ("   Sovelluksia poistettu: {0}. Xbox/Game Pass -osat, Store, OMEN Gaming Hub, kuvat, laskin ja muistio jäivät." -f $removedNow) -Color Cyan
    }
}

# 11b. Win32-turvaohjelmat (McAfee/Norton) ja HP Support Assistant: tunnistus ja ohje
$avFound = @($script:UninstallEntries | Where-Object { $_.DisplayName -match '(?i)^(McAfee|Norton)\b|McAfee LiveSafe|Norton 360|WebAdvisor' })
foreach ($a in $avFound) {
    Write-Log ("   [HUOM] Kokeiluturvaohjelma: {0} {1}. Poista se käsin: Asetukset > Sovellukset > Asennetut sovellukset." -f $a.DisplayName, $a.DisplayVersion) -Color Yellow
    Write-Log '          Kolmannen osapuolen turvaohjelma hidastaa pelejä ja on turha, koska Defender on jo päällä.' -Color DarkGray
}
$hpSA = @($script:UninstallEntries | Where-Object { $_.DisplayName -match '(?i)HP Support Assistant' })
if ($hpSA.Count -gt 0 -and -not $SkipDebloat) {
    Write-Log '   [HUOM] HP Support Assistant (Win32) löytyi. Jos se on turha, poista se Asetuksista. BIOS-päivitykset saat hp.com-sivustolta.' -Color DarkGray
}

# 11c. OneDrive pois oletuksena (-KeepOneDrive säilyttää). Henkilökohtaisia tiedostoja
# (esim. %USERPROFILE%\OneDrive) EI poisteta koskaan.
if ($KeepOneDrive) {
    Write-Log '   OneDrive: säilytetään (-KeepOneDrive).' -Color DarkGray
} else {
    $odBins = @(
        (Join-Path $env:LOCALAPPDATA 'Microsoft\OneDrive\OneDrive.exe'),
        (Join-Path $env:ProgramFiles 'Microsoft OneDrive\OneDrive.exe'),
        (Join-Path ${env:ProgramFiles(x86)} 'Microsoft OneDrive\OneDrive.exe')
    )
    $odSetups = @(
        (Join-Path $env:SystemRoot 'SysWOW64\OneDriveSetup.exe'),
        (Join-Path $env:SystemRoot 'System32\OneDriveSetup.exe'),
        (Join-Path $env:LOCALAPPDATA 'Microsoft\OneDrive\OneDriveSetup.exe')
    )
    $odExeFound = (@($odBins | Where-Object { $_ -and (Test-Path -LiteralPath $_) }).Count -gt 0)
    $odSetupPath = @($odSetups | Where-Object { $_ -and (Test-Path -LiteralPath $_) } | Select-Object -First 1)[0]
    $odProcs = @(Get-Process -Name 'OneDrive' -ErrorAction SilentlyContinue)
    $odAppx = @(Get-AppxPackage -AllUsers -ErrorAction SilentlyContinue | Where-Object { $_.Name -like '*OneDriveSync*' })
    $odProv = @(Get-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue | Where-Object { ([string]$_.DisplayName) -like '*OneDriveSync*' })
    $odPresent = ($odExeFound -or $odProcs.Count -gt 0 -or $odAppx.Count -gt 0 -or $odProv.Count -gt 0)

    if ($AuditOnly) {
        if ($odPresent) { Write-Log '   [POISTETTAISIIN] OneDrive (ohjelma poistetaan; henkilökohtaiset tiedostot säilyvät)' -Color Green }
        else { Write-Log '   [OK - VALMIS] OneDrivea ei ole asennettu.' -Color DarkGray }
    } elseif (-not $odPresent) {
        Write-Log '   [OK - VALMIS] OneDrivea ei ole asennettu.' -Color DarkGray
    } else {
        $odRemovedNow = $false
        # 1) Prosessit kiinni
        foreach ($op in $odProcs) { try { Stop-Process -Id $op.Id -Force -ErrorAction Stop } catch { } }
        # 2) Store-paketti (Microsoft.OneDriveSync), jos sellainen on
        foreach ($pkg in $odAppx) {
            try {
                Remove-AppxPackage -Package $pkg.PackageFullName -AllUsers -ErrorAction Stop
                $odRemovedNow = $true
            } catch {
                try { Remove-AppxPackage -Package $pkg.PackageFullName -ErrorAction Stop; $odRemovedNow = $true } catch { }
            }
        }
        foreach ($pp in $odProv) {
            try { Remove-AppxProvisionedPackage -Online -PackageName $pp.PackageName -ErrorAction Stop | Out-Null } catch { }
        }
        # 3) Perinteinen Win32-OneDrive: virallinen asennusohjelma /uninstall
        if ($odSetupPath) {
            try {
                $odProc = Start-Process -FilePath $odSetupPath -ArgumentList '/uninstall' -PassThru -Wait -ErrorAction Stop
                Write-Log ("   OneDrive-asennusohjelman paluukoodi: {0}" -f $odProc.ExitCode) -Color DarkGray
                $odRemovedNow = $true
            } catch {
                Write-Log ("   [HUOM] OneDriven asennusohjelma ei onnistunut: {0}" -f $_.Exception.Message) -Color Yellow
            }
        }
        Start-Sleep -Milliseconds 500
        # 4) Tarkistus: jäljellä olevat OneDrive-tiedostot / paketit
        $odLeftExe = (@($odBins | Where-Object { $_ -and (Test-Path -LiteralPath $_) }).Count -gt 0)
        $odLeftAppx = (@(Get-AppxPackage -AllUsers -ErrorAction SilentlyContinue | Where-Object { $_.Name -like '*OneDriveSync*' }).Count -gt 0)
        $odLeftProv = (@(Get-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue | Where-Object { ([string]$_.DisplayName) -like '*OneDriveSync*' }).Count -gt 0)
        if (-not $odLeftExe -and -not $odLeftAppx -and -not $odLeftProv) {
            if ($odRemovedNow) {
                $script:OneDriveRemoved = $true
                $script:Changed++
                Write-Log '   [POISTETTU] OneDrive. Henkilökohtaiset tiedostot (esim. OneDrive-kansio) säilyvät ennallaan.' -Color Green
            } else {
                Write-Log '   [OK - VALMIS] OneDrivea ei enää ole.' -Color DarkGray
            }
        } else {
            $script:Failed++
            Write-Log '   [EI ONNISTU] OneDrivea ei saatu kokonaan poistettua. Poista se käsin: Asetukset > Sovellukset > Asennetut sovellukset > Microsoft OneDrive > Poista asennus.' -Color Yellow
        }
        # 5) Varmistus: estä synkronointi ja poista käynnistysmerkintä (palautuvat .reg:stä)
        Set-Reg -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\OneDrive' -Name 'DisableFileSyncNGSC' -Value 1 -Type DWord `
            -Why 'OneDrive-synkronointi estetty politiikalla, jotta OneDrive ei palaa hiljaa takaisin.'
        foreach ($runKey in @('HKCU:\Software\Microsoft\Windows\CurrentVersion\Run', 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run')) {
            $rc = Get-RegRaw -Path $runKey -Name 'OneDrive'
            if ($rc -and $rc.Exists) {
                Set-Reg -Path $runKey -Name 'OneDrive' -Value $null -Type String -Remove -Why 'OneDriven vanha käynnistysmerkintä pois.'
            }
        }
    }
}

# ==========================================================================================
# 12.  PALVELUT
# ==========================================================================================
Write-Section '12. PALVELUT'

# Valikoitu lista. EI KOSKAAN: WinDefend, mpssvc, wuauserv, BITS, WaaSMedicSvc, SecurityHealthService,
# wscsvc, EventLog, BFE, Crypto, Xbox-palvelut (Game Pass/ohjaimet), Spooler (tulostus).
if ($KeepServices) {
    Write-Log '   Ohitettu (-KeepServices).' -Color DarkGray
} else {
    $svcTrim = [ordered]@{
        'DiagTrack'        = 'Yhdistetty käyttökokemus ja telemetria. Ei tarvita pelaamiseen.'
        'dmwappushservice' = 'Puhelimen WAP-push-viestit. Ei tarvita.'
        'MapsBroker'       = 'Offline-karttojen lataus. Ei tarvita.'
        'RetailDemo'       = 'Kauppojen esittelytila-apuri.'
        'Fax'              = 'Faksipalvelu (perintöä).'
        'WMPNetworkSvc'    = 'Windows Media Player -verkkostreamaus.'
        'RemoteRegistry'   = 'Etähallintarekisteri.'
        'SysMain'          = 'Superfetch: esilataa sovelluksia muistiin. NVMe-levyllä ja 8 GB RAM:lla turha muistin/levyn kuluttaja.'
        'WSearch'          = 'Windows-haku: indeksoi levyä taustalla ja vie RAM:ia. HUOM: Explorerin tiedostohaku ei toimi ilman tätä; palauta RESTORE.ps1:llä tai käytä -KeepServices.'
    }
    foreach ($sn in $svcTrim.Keys) {
        Set-ServiceStart -Name $sn -Start 4 -Why $svcTrim[$sn] -Stop
    }
    if (-not $AuditOnly) {
        Write-Log '   Xbox-palvelut, Defender, Windows Update, palomuuri, tulostus ja Event Log jätettiin ennalleen.' -Color DarkGray
    }
}

# ==========================================================================================
# 13.  AJASTETUT TEHTÄVÄT
# ==========================================================================================
Write-Section '13. AJASTETUT TEHTÄVÄT'

# Vain turhia taustatehtäviä. EI KOSKAAN: Defender, Windows Update, WaaSMedic, Servicing,
# \Microsoft\Windows\Defrag\ScheduledDefrag (ajaa SSD:n TRIM:n!), Storage Tiers Management.
if ($KeepTasks) {
    Write-Log '   Ohitettu (-KeepTasks).' -Color DarkGray
} else {
    $taskTrim = [ordered]@{
        '\Microsoft\Windows\Customer Experience Improvement Program\Consolidator'          = 'CEIP-kerääjä.'
        '\Microsoft\Windows\Customer Experience Improvement Program\UsbCeip'                = 'USB-käyttötilastot.'
        '\Microsoft\Windows\Application Experience\ProgramDataUpdater'                     = 'Sovellusten yhteensopivuustietojen päivitys.'
        '\Microsoft\Windows\Application Experience\Microsoft Compatibility Appraiser'       = 'Yhteensopivuusarviointi, raskas taustatehtävä.'
        '\Microsoft\Windows\Autochk\Proxy'                                                  = 'CHKDSK-välitys (ei tarvita normaalikäytössä).'
        '\Microsoft\Windows\DiskDiagnostic\Microsoft-Windows-DiskDiagnosticDataCollector'  = 'Levydiagnostiikan tiedonkeruu.'
        '\Microsoft\Windows\Windows Error Reporting\QueueReporting'                         = 'Virheraporttien lähetysjono.'
        '\Microsoft\Windows\Feedback\Siuf\DmClient'                                        = 'Palaute-pyynnöt.'
        '\Microsoft\Windows\Feedback\Siuf\DmClientOnScenarioDownload'                       = 'Palaute-pyynnöt (lataus).'
        '\Microsoft\Windows\Windows Media Sharing\UpdateLibrary'                            = 'Mediakirjaston taustapäivitys.'
    }
    $tCount = 0
    foreach ($tn in $taskTrim.Keys) {
        $tPath = ($tn -replace '\\[^\\]+$', '\')
        $tName = ($tn -split '\\')[-1]
        $task = Get-ScheduledTask -TaskPath $tPath -TaskName $tName -ErrorAction SilentlyContinue
        if (-not $task) {
            Write-Log ("   [OHITETTU ] {0} (ei tässä Windowsissa)" -f $tName) -Color DarkGray
            continue
        }
        if ($task.State -eq 'Disabled') {
            Write-Log ("   [OK - VALMIS] {0} on jo pois." -f $tName) -Color DarkGray
            continue
        }
        if ($AuditOnly) {
            Write-Log ("   [PÄIVITETTÄISIIN] ajastettu tehtävä pois: {0}   ({1})" -f $tn, $taskTrim[$tn]) -Color Green
            continue
        }
        try {
            $taskDir = Join-Path $script:Backup 'Tasks'
            New-Item -Path $taskDir -ItemType Directory -Force | Out-Null
            $safe = ($tn -replace '[^A-Za-z0-9]', '_')
            if ($safe.Length -gt 80) { $safe = $safe.Substring($safe.Length - 80) }
            try { Export-ScheduledTask -TaskName $tName -TaskPath $tPath -ErrorAction Stop | Set-Content -LiteralPath (Join-Path $taskDir ($safe + '.xml')) -Encoding UTF8 } catch { }
            Disable-ScheduledTask -TaskPath $tPath -TaskName $tName -ErrorAction Stop | Out-Null
            $script:TasksDisabled.Add([pscustomobject]@{ Path = $tPath; Name = $tName }) | Out-Null
            $tCount++
            $script:Changed++
            Write-Log ("   [PÄIVITETTY] {0} pois   ({1})" -f $tName, $taskTrim[$tn]) -Color Green
        } catch {
            $script:Failed++
            Write-Log ("   [EI ONNISTU] {0} : {1}" -f $tn, $_.Exception.Message) -Color Red
        }
    }
    Write-Log ("   Ajastettuja tehtäviä pois: {0}. Defender-, Windows Update-, WaaSMedic- ja ScheduledDefrag-tehtäviin EI kosketa." -f $tCount) -Color Cyan
}

# ==========================================================================================
# 14.  OHJELMISTOJEN ASENNUS: MSI AFTERBURNER, RTSS, AMD SOFTWARE: ADRENALIN
# ==========================================================================================
Write-Section '14. OHJELMISTOJEN ASENNUS'

function Get-WingetPath {
    $c = Get-Command 'winget.exe' -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($c -and $c.Source) { return $c.Source }
    $alias = Join-Path $env:LOCALAPPDATA 'Microsoft\WindowsApps\winget.exe'
    if (Test-Path -LiteralPath $alias) { return $alias }
    return $null
}
function Test-AfterburnerInstalled {
    foreach ($p in @("${env:ProgramFiles(x86)}\MSI Afterburner\MSIAfterburner.exe", "$env:ProgramFiles\MSI Afterburner\MSIAfterburner.exe")) {
        if (Test-Path -LiteralPath $p) { return $true }
    }
    foreach ($u in $script:UninstallEntries) { if ($u.DisplayName -match '(?i)^MSI Afterburner') { return $true } }
    return $false
}
function Test-RtssInstalled {
    foreach ($p in @("${env:ProgramFiles(x86)}\RivaTuner Statistics Server\RTSS.exe", "$env:ProgramFiles\RivaTuner Statistics Server\RTSS.exe")) {
        if (Test-Path -LiteralPath $p) { return $true }
    }
    foreach ($u in $script:UninstallEntries) { if ($u.DisplayName -match '(?i)RivaTuner Statistics Server|^RTSS') { return $true } }
    return $false
}
function Get-AmdSoftwareInfo {
    foreach ($p in @("$env:ProgramFiles\AMD\CNext\CNext\RadeonSoftware.exe", "$env:ProgramFiles\AMD\CNext\CNext\AMDSoftware.exe")) {
        if (Test-Path -LiteralPath $p) { return [pscustomobject]@{ Found = $true; Version = ''; Source = $p } }
    }
    foreach ($u in $script:UninstallEntries) {
        # Vain Adrenalin-ohjauspaneelin merkintä kelpaa. Pelkkä näyttöajuri tai chipset-ohjelmisto
        # ei riitä: muuten skripti luulisi ohjauspaneelin olevan asennettu, vaikka se puuttuu.
        if ($u.DisplayName -match '(?i)Display Driver|Chipset|Ryzen|Radeon\(TM\) Graphics') { continue }
        if ($u.DisplayName -match '(?i)Adrenalin|^AMD Software(:|\s|$)|^Radeon Software') {
            return [pscustomobject]@{ Found = $true; Version = $u.DisplayVersion; Source = $u.DisplayName }
        }
    }
    return [pscustomobject]@{ Found = $false; Version = ''; Source = '' }
}
function Install-WingetApp {
    param([string]$Winget, [string]$Id, [string]$FriendlyName)
    Write-Log ("      Asennetaan {0} (winget id {1})..." -f $FriendlyName, $Id) -Color DarkGray
    try {
        $wOut = @(& $Winget install --id $Id --exact --source winget --silent --accept-package-agreements --accept-source-agreements --disable-interactivity 2>&1 | ForEach-Object { ([string]$_) -replace '[\x00-\x1F]', ' ' })
        $code = $LASTEXITCODE
    } catch {
        $wOut = @($_.Exception.Message)
        $code = -1
    }
    foreach ($l in @($wOut | Where-Object { $_.Trim() } | Select-Object -Last 3)) {
        Write-Log ("      winget: {0}" -f $l.Trim()) -Color DarkGray
    }
    Write-Log ("      winget-paluukoodi: {0}" -f $code) -Color DarkGray
}

if ($SkipApps) {
    Write-Log '   Ohitettu (-SkipApps).' -Color DarkGray
} else {
    $winget = Get-WingetPath
    if (-not $winget) {
        Write-Log '   [HUOM] winget ei löytynyt (App Installer). Asenna se Microsoft Storesta.' -Color Yellow
        Write-Log '   MSI Afterburner käsin: https://www.msi.com/Landing/afterburner/graphics-cards' -Color DarkGray
    }

    # --- MSI Afterburner ---
    if (Test-AfterburnerInstalled) {
        Write-Log '   [OK - VALMIS] MSI Afterburner on jo asennettu.' -Color DarkGray
    } elseif ($AuditOnly) {
        Write-Log '   [ASENNETTAISIIN] MSI Afterburner (winget: Guru3D.Afterburner)' -Color Green
    } elseif ($winget) {
        Write-Log '   Asennetaan MSI Afterburner (winget: Guru3D.Afterburner)...' -Color Cyan
        Install-WingetApp -Winget $winget -Id 'Guru3D.Afterburner' -FriendlyName 'MSI Afterburner'
        $script:UninstallEntries = @(Get-UninstallEntries)
        if (Test-AfterburnerInstalled) {
            $script:Changed++
            Write-Log '   [PÄIVITETTY] MSI Afterburner asennettu.' -Color Green
        } else {
            $script:Failed++
            Write-Log '   [EI ONNISTU] MSI Afterburnerin asennus ei vahvistunut. Kokeile käsin: winget install --id Guru3D.Afterburner --exact' -Color Yellow
        }
    }

    # --- RTSS (RivaTuner Statistics Server): Afterburnerin FPS-/lämpötila-OSD ---
    if (Test-RtssInstalled) {
        Write-Log '   [OK - VALMIS] RivaTuner Statistics Server (RTSS) on jo asennettu.' -Color DarkGray
    } elseif ($AuditOnly) {
        Write-Log '   [ASENNETTAISIIN] RivaTuner Statistics Server (winget: Guru3D.RTSS)' -Color Green
    } elseif ($winget) {
        Write-Log '   Asennetaan RTSS (Afterburnerin OSD:tä varten, winget: Guru3D.RTSS)...' -Color Cyan
        Install-WingetApp -Winget $winget -Id 'Guru3D.RTSS' -FriendlyName 'RTSS'
        $script:UninstallEntries = @(Get-UninstallEntries)
        if (Test-RtssInstalled) {
            $script:Changed++
            Write-Log '   [PÄIVITETTY] RTSS asennettu.' -Color Green
        } else {
            $script:Failed++
            Write-Log '   [EI ONNISTU] RTSS:n asennus ei vahvistunut. Afterburner toimii ilman sitä, mutta OSD vaatii RTSS:n.' -Color Yellow
        }
    }

    # --- AMD Software: Adrenalin Edition (Radeon-ohjauspaneeli) ---
    $amd = Get-AmdSoftwareInfo
    if ($amd.Found) {
        Write-Log ("   [OK - VALMIS] AMD Software: Adrenalin Edition on jo asennettu{0}." -f $(if ($amd.Version) { " (versio $($amd.Version))" } else { '' })) -Color DarkGray
    } elseif (-not $script:HasAmdIgpu) {
        Write-Log '   AMD:n integroitua grafiikkaa ei tunnistettu - AMD Software ohitettu.' -Color DarkGray
    } elseif ($AuditOnly) {
        Write-Log '   [ASENNETTAISIIN] AMD Software: Adrenalin Edition (AMD Auto-Detect and Install -työkalu)' -Color Green
    } else {
        Write-Log '   AMD Software: Adrenalin Edition puuttuu. Haetaan AMD:n virallinen Auto-Detect and Install -työkalu...' -Color Cyan
        $amdUrl = $null
        try {
            [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
            $amdPage = (Invoke-WebRequest -Uri 'https://www.amd.com/en/support/download/drivers.html' -UseBasicParsing -TimeoutSec 40 -ErrorAction Stop).Content
            $m = [regex]::Match([string]$amdPage, 'https://drivers\.amd\.com/drivers/installer/[0-9.]+/[A-Za-z0-9_./-]*amd-software-adrenalin-edition[^"''\s<>]*\.exe')
            if ($m.Success) { $amdUrl = $m.Value }
        } catch { }
        if (-not $amdUrl) {
            # Varalinkki tarkistettu 30.12.2026. Jos AMD on vaihtanut version, yllä oleva haku
            # löytää uuden; tämä on vain varavaihtoehto.
            $amdUrl = 'https://drivers.amd.com/drivers/installer/26.20/whql/amd-software-adrenalin-edition-26.12.1-minimalsetup-261214_web.exe'
        }
        if ($amdUrl -notmatch '^https://drivers\.amd\.com/drivers/installer/[A-Za-z0-9_./-]+\.exe$') {
            $amdUrl = $null
        }
        if (-not $amdUrl) {
            $script:Failed++
            Write-Log '   [EI ONNISTU] AMD:n latauslinkkiä ei saatu selvitettyä. Avaa sivusto ja asenna Auto-Detect-työkalulla.' -Color Yellow
            try { Start-Process 'https://www.amd.com/en/support/download/drivers.html' } catch { }
        } else {
            $dlDir = Join-Path $script:RootDir 'Downloads'
            New-Item -Path $dlDir -ItemType Directory -Force | Out-Null
            $amdExe = Join-Path $dlDir 'AMD-Software-Adrenalin-AutoDetect.exe'
            try {
                Write-Log "   Ladataan: $amdUrl" -Color DarkGray
                Invoke-WebRequest -Uri $amdUrl -OutFile $amdExe -UseBasicParsing -TimeoutSec 300 -ErrorAction Stop
                $amdSize = (Get-Item -LiteralPath $amdExe -ErrorAction Stop).Length
                if ($amdSize -lt 500KB -or -not (Test-PeFile -Path $amdExe)) {
                    throw 'ladattu tiedosto ei ole kelvollinen asennusohjelma'
                }
                # Allekirjoituksen tarkistus: varmistaa, että tiedosto on AMD:n allekirjoittama.
                $amdSig = Get-AuthenticodeSignature -FilePath $amdExe -ErrorAction Stop
                $amdSigner = ''
                if ($amdSig.SignerCertificate) { $amdSigner = [string]$amdSig.SignerCertificate.Subject }
                if ($amdSig.Status -ne 'Valid' -or $amdSigner -notmatch 'AMD|Advanced Micro Devices') {
                    throw ("ladatun tiedoston allekirjoitus ei täsmää AMD:hen (tila: {0})" -f $amdSig.Status)
                }
                Write-Log ("   Ladattu {0:N1} MB (AMD:n allekirjoitus vahvistettu). Käynnistetään AMD:n asennusohjelma..." -f ($amdSize / 1MB)) -Color Cyan
                Write-Log '   Noudata ikkunan ohjeita. Auto-Detect asentaa Radeon-ajurin ja Adrenalin-ohjauspaneelin.' -Color DarkGray
                Write-Log '   HUOM: HP:n koneessa AMD:n yleisajuri toimii yleensä; jos asennus herjaa OEM-rajoituksesta, asenna HP:n oma AMD-ajuri hp.com-sivustolta.' -Color DarkGray
                $amdProc = Start-Process -FilePath $amdExe -PassThru -Wait
                Start-Sleep -Seconds 2
                $script:UninstallEntries = @(Get-UninstallEntries)
                $amdAfter = Get-AmdSoftwareInfo
                if ($amdAfter.Found) {
                    $script:Changed++
                    Write-Log '   [PÄIVITETTY] AMD Software: Adrenalin Edition asennettu.' -Color Green
                } else {
                    $script:Failed++
                    Write-Log ("   [EI ONNISTU] Asennusohjelma sulkeutui (koodi {0}), mutta Adrenalinia ei vielä löytynyt." -f $amdProc.ExitCode) -Color Yellow
                    Write-Log '          Jos asennus jatkuu yhä tai pyysi uudelleenkäynnistystä, käynnistä kone ja tarkista Start-valikosta.' -Color DarkGray
                    Write-Log '          Jos asennus ei onnistu, asenna HP:n oma AMD-ajuri: https://support.hp.com (tai Windows Update).' -Color DarkGray
                }
            } catch {
                $script:Failed++
                Write-Log ("   [EI ONNISTU] AMD Softwaren automaattinen asennus: {0}" -f $_.Exception.Message) -Color Yellow
                Write-Log '   Asenna käsin: https://www.amd.com/en/support/download/drivers.html -> "Auto-Detect and Install".' -Color DarkGray
                try { Start-Process 'https://www.amd.com/en/support/download/drivers.html' } catch { }
            }
        }
    }
}

# 14b. Defenderin poikkeus pelikansiolle (valinnainen, EI poista Defenderiä)
if ($DefenderExclusion) {
    Write-Section '14b. DEFENDERIN POIKKEUS PELIKANSIOLLE'
    $dep = $DefenderExclusion.Trim()
    if ($dep -notmatch '^[A-Za-z]:\\' -and $dep -notmatch '^\\\\') {
        Write-Log ("   [OHITETTU ] '$dep' ei ole absoluuttinen polku (esim. D:\Games).") -Color Yellow
    } elseif ($AuditOnly) {
        Write-Log ("   [TULISI   ] Add-MpPreference -ExclusionPath '{0}'" -f $dep) -Color DarkGray
    } else {
        try {
            Add-MpPreference -ExclusionPath $dep -ErrorAction Stop
            $script:DefenderExclusionAdded = $dep
            $script:Changed++
            Write-Log ("   [PÄIVITETTY] Poikkeus lisätty: {0}. Defender on edelleen päällä ja valvoo kaikkea muuta." -f $dep) -Color Green
        } catch {
            $script:Failed++
            Write-Log ("   [EI ONNISTU] Poikkeuksen lisäys: {0}" -f $_.Exception.Message) -Color Red
        }
    }
}

# ==========================================================================================
# 15.  YHTEENVETO, PALAUTUSSKRIPTI JA OHJEET
# ==========================================================================================
Write-Section '15. YHTEENVETO JA PALAUTUS'

Write-Log ("   Muutoksia tehty          : {0}" -f $script:Changed) -Color White
Write-Log ("   Epäonnistuneita          : {0}" -f $script:Failed) -Color White
Write-Log ("   Asetuksia ei tuettu      : {0}" -f $script:Unsupported) -Color White
Write-Log ("   Varmuuskopioituja avaimia: {0}" -f $script:Backups.Count) -Color White
Write-Log ("   Palveluita pois          : {0} | Ajastettuja tehtäviä pois: {1} | Sovelluksia pois: {2}" -f `
    $script:ServicesDisabled.Count, $script:TasksDisabled.Count, $script:RemovedApps.Count) -Color White
Write-Log ("   Salaisuuspolut estetty   : {0}" -f $script:SecretBlocks) -Color DarkGray

if (-not $AuditOnly -and $script:Backup) {
    $restorePath = Join-Path $script:Backup 'RESTORE.ps1'
    Set-Content -LiteralPath $restorePath -Value (Build-RestoreScript) -Encoding UTF8
    Set-Content -LiteralPath (Join-Path $script:Backup 'changes.log') -Value ($script:Log.ToArray()) -Encoding UTF8
    if ($script:RemovedApps.Count -gt 0) {
        Set-Content -LiteralPath (Join-Path $script:Backup 'removed-apps.txt') -Value ($script:RemovedApps.ToArray()) -Encoding UTF8
    }
    Write-Log ("   Palautusskripti : {0}" -f $restorePath) -Color Cyan
    Write-Log ("   Lokit ja varmuuskopiot : {0}" -f $script:Backup) -Color Cyan
}

Write-Host ''
Write-Host '  ####################################################################################' -ForegroundColor Green
if ($AuditOnly) {
    Write-Host '  #  TARKISTUS VALMIS - MITÄÄN EI MUUTETTU. Aja ilman -AuditOnly-lipua tehdäksesi muutokset.  #' -ForegroundColor Green
} elseif ($script:Failed -gt 0) {
    Write-Host ("  #  VALMIS, MUTTA {0} KOHTAA EPÄONNISTUI - LUE YHTEENVETO JA KÄYNNISTÄ KONE UUDELLEEN.   #" -f $script:Failed) -ForegroundColor Yellow
} else {
    Write-Host '  #  OPTIMOINTI VALMIS - KÄYNNISTÄ KONE UUDELLEEN.                                          #' -ForegroundColor Green
}
Write-Host '  ####################################################################################' -ForegroundColor Green
Write-Host ''
Write-Host '  JATKOTOIMENPITEET (käsin, 2 minuuttia):' -ForegroundColor Cyan
Write-Host '   1. Käynnistä kone uudelleen (HAGS, VBS, Fullscreen Optimizations, verkkokorttiasetukset ja Fast Startup tarvitsevat sen).' -ForegroundColor Gray
Write-Host '   2. Pelaa verkkovirralla ja aseta OMEN Gaming Hubista suorituskykytila (Performance) pelien ajaksi.' -ForegroundColor Gray
Write-Host '   3. MSI Afterburner: avaa kerran. Säädä OSD RTSS:llä. ÄLÄ flashaa VBIOS:ää. Alivoltitus (Ctrl+F) vain käsin ja omalla vastuulla.' -ForegroundColor Gray
Write-Host '   4. AMD Software (Adrenalin): tarkista että ajuri asentui; Vari-Bright pois päältä jos kuva tummenee akulla.' -ForegroundColor Gray
Write-Host '   5. 8 GB RAM: lisää toinen 8 GB DDR5 SO-DIMM -> 16 GB dual-channel. Se on tämän koneen suurin yksittäinen parannus.' -ForegroundColor Gray
Write-Host '   6. Päivitä NVIDIA-ajuri (NVIDIA App / HP) ja BIOS (hp.com) erikseen. Älä aja muita "optimizer"-skriptejä.' -ForegroundColor Gray
Write-Host '   7. Mittaa ennen/jälkeen: CapFrameX tai Afterburner/RTSS (keskiarvo-FPS, 1 % low, lämmöt).' -ForegroundColor Gray
Write-Host ''
Write-Host '  MITÄ EI TEHTY (tarkoituksella):' -ForegroundColor Cyan
Write-Host '   - SystemResponsiveness = 0: EI. Arvo 0 rajautuu Windowsissa 20:een; käytössä turvallinen 10.' -ForegroundColor Gray
Write-Host '   - Defender, palomuuri, UAC, Windows Update, BitLocker: EI kosketa.' -ForegroundColor Gray
Write-Host '   - Sivutiedosto ja muistin pakkaus: EI poisteta (8 GB RAM tarvitsee ne).' -ForegroundColor Gray
Write-Host '   - VBS / muistin eheys (Core Isolation) sammutettiin oletuksena: TURVALLISUUS HEIKKENEE. -KeepVbs säilyttää.' -ForegroundColor Yellow
Write-Host '   - Credential Guard, Kernel Shadow Stack, bcdedit (HPET/dynamictick/hypervisorlaunchtype), MPO, DNS, audiodg-boost: EI kosketa.' -ForegroundColor Gray
Write-Host '   - GPU-ylikellotus, kellolukitus, tehoraja, VBIOS, TdrDelay: EI (kannettavan VBIOS/HP hallitsee; Afterburner käsin).' -ForegroundColor Gray
Write-Host '   - BIOS-alivoltus ja RAM:n lisäys: käsin (ei skriptattavissa).' -ForegroundColor Gray
Write-Host '   - OneDrive poistettiin, mutta sen henkilökohtaisia tiedostoja ei poistettu. Poistetut sovellukset eivät palaudu RESTORE.ps1:llä.' -ForegroundColor Gray
Write-Host ''
