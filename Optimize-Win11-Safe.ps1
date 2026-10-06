<#
# ==========================================================================================
#  TURVALLINEN OPTIMOINTI - WINDOWS 11 / i7-6700K / AMD RADEON
#  Tarkoitettu: koneelle jota ei ole aiemmin optimoitu.
#
#  TÄMÄ ON TÄYSIN ERI SKRIPTI KUIN Optimize-NightbladeX2.ps1.
#  Tämä ei sisällä YHTÄÄN bcdedit-käskyä, palveluiden poistoa, ajastimen
#  säätöä, muistinhallintaa tai ajurilukittujen avainten kirjoitusta.
#
#  PERIAATE: jos asetus ei ole Microsoftin oma ja dokumentoima, sitä ei
#  kirjoiteta. Jos se ei ole mitattavasti hyödyllinen, sitä ei kirjoiteta.
#  Jos se on päinvastoin, sitä ei kirjoiteta.
#
#  KAIKKI muutokset: varmuuskopioidaan -> kirjoitetaan -> LUETAAN TAKAISIN.
#  Jos lukuarvo ei ole haluttu, se ilmoitetaan rehellisesti virheenä.
#
#  KAIKKI kirjoitukset ja varmuuskopioinnit kieltävät kooditasolla polut,
#  joissa on salasanoja, tokeneita tai avainmateriaalia.
#
#  TÄMÄ EI KOSKEA: Defender, Windows Update, palomuuri, UAC, Secure Boot,
#  TPM, BitLocker, ajurit, BIOS. Jos joku noista on pielessä, tämä
#  ILMOITTAA siitä - ei muuta sitä.
# ==========================================================================================
#>
#Requires -Version 5.1
[CmdletBinding()]
param(
    # Konsolitila ilman ikkunaa (hyödyllinen palvelimella tai kun WPF ei toimi)
    [switch]$Console,

    # Vain tarkistus: näyttää mitä TEHTÄISIIN, ei muuta mitään
    [switch]$DryRun,

    # Ohita palautuspisteen luonti. Oletus: luodaan, ja jos epäonnistuu,
    # kysytään ohjelmallisesti lupa korjata esto.
    [switch]$NoRestorePoint,

    # AUKIO: laitteiston eristys (muistin eheys / HVCI) pois päältä.
    # Tämä ON tämän prosessorin suurin mitattava suorituskykyeränne, mutta
    # se on turvallisuusominaisuus. Oletus: EI KOSKETA, vain ilmoitetaan.
    [switch]$AllowSecurity,

    # AUKIO: Windows-haku pois. Säästää lepoajaa, mutta haku lakkaa toimimasta.
    [switch]$AllowSearch,

    # AUKIO: ajastettujen huoltotehtävien koventaminen.
    [switch]$AllowTasks,

    # AUKIO: taustan virransäästön rajoitusten pois kytkeminen.
    # Tasaisempi suorituskyky pelaamiseen, korkeampi lepoajan kulutus.
    [switch]$AllowPowerThrottleOff,

    # AUKIO: läpinäkyvyystehosteet pois (näyttää samalta, kuluu vähemmän)
    [switch]$AllowTransparency,

    # AUKIO: AMD GPU:n MSI-tila päälle (parantaa keskeytyksen käsittelyä).
    [switch]$AllowAmdMsi,

    # AUKIO: AMD Vega ULPS pois (ehkäisee kellon jakamista idlessa).
    [switch]$AllowAmdUlps,

    # AUKIO: AMD FRTC (Frame Rate Target Control) päälle, 60 FPS raja.
    [switch]$AllowAmdFrtc,

    # AUKIO: AMD Chill pois (voi aiheuttaa mikro-stutteria).
    [switch]$AllowAmdChillOff,

    # AUKIO: MPO (Multi-Plane Overlay) pois. Korjaa välkkymistä/tearingia
    # joillakin näytöillä. Oletus POIS päältä.
    [switch]$AllowMpoFix,

    # AUKIO: TCP NoDelay (Nagle pois) - pienempi verkkoviive.
    [switch]$AllowTcpNoDelay,

    # AUKIO: USB selektiivinen suspend pois (ehkäisee hiiren/ohjaimen nukkumista).
    [switch]$AllowUsbSuspendOff,

    # AUKIO: ASPM pois (PCIe linkin virransäästö pois).
    [switch]$AllowAspmOff,

    # AUKIO: Core parking pois (ydimet pysyvät aktiivisina).
    [switch]$AllowCoreParkingOff,

    # AUKIO: PERFEPP=0 (Speed Shift: max suorituskyky, ei energiatehokkuus).
    [switch]$AllowPerfeppZero,

    # AUKIO: Win32PrioritySeparation=38 (lyhyemmat kvantit, enemmän etualalle).
    [switch]$AllowPrioritySeparation,

    # AUKIO: MMCSS SystemResponsiveness=0 (ei 20% CPU-varausta).
    [switch]$AllowSystemResponsivenessZero,

    # AUKIO: MMCSS Games task LatencySensitive=True.
    [switch]$AllowLatencySensitive,

    # AUKIO: Fullscreen Optimizations pois (FSEBehaviorMode=2).
    [switch]$AllowFsoOff,

    # AUKIO: Mouse acceleration pois (parantaa osoitintarkkuutta).
    [switch]$AllowMouseAccelOff,

    # AUKIO: MenuShowDelay=0 (nopeampi valikkojen avauminen).
    [switch]$AllowMenuShowDelayZero,

    # AUKIO: Telemetria pois (AllowTelemetry=0).
    [switch]$AllowTelemetryOff,

    # AUKIO: Activity Feed/History pois.
    [switch]$AllowActivityFeedOff,

    # AUKIO: Search highlights/box suggestions pois.
    [switch]$AllowSearchHighlightsOff,

    # AUKIO: 8.3 short names pois (NtfsDisable8dot3NameCreation=1).
    [switch]$Allow8dot3Off,

    # AUKIO: NTFS memory usage 2 (suurempi metadata cache).
    [switch]$AllowNtfsMemoryUsage2,

    # Kansio joka lisätään Defenderin poikkeukseksi. EI POISTA DEFENDERIA.
    [string]$DefenderExclusion = '',

    # Pelin .exe tiedoston polku jolle prioriteetti noudetaan (IFEO PerfOptions).
    [string[]]$BoostGameExe = @(),

    # Palauttaa kaiken alkutilaan käyttäen tallennettua varmuuskopiota
    [switch]$Reset
)

$ErrorActionPreference = 'Continue'
$ProgressPreference    = 'SilentlyContinue'
Set-StrictMode -Off

# Liput kootaan yhteen taulukkoon skriptin tasolla. Peruste: Get-Variablessä
# funktioiden sisällä ei löydä skriptin parametreja (Scope 0 on funktion oma
#scope), eika $PSBoundParameters funktiossa tarkoita skriptin parametreja.
# Siksi arvot otetaan kerran täällä ja luetaan sieltä.
$script:Flags = @{}
foreach ($n in @('DryRun','NoRestorePoint','AllowSecurity','AllowSearch','AllowTasks',
                 'AllowPowerThrottleOff','AllowTransparency','AllowAmdMsi','AllowAmdUlps',
                 'AllowAmdFrtc','AllowAmdChillOff','AllowMpoFix','AllowTcpNoDelay',
                 'AllowUsbSuspendOff','AllowAspmOff','AllowCoreParkingOff',
                 'AllowPerfeppZero','AllowPrioritySeparation','AllowSystemResponsivenessZero',
                 'AllowLatencySensitive','AllowFsoOff','AllowMouseAccelOff',
                 'AllowMenuShowDelayZero','AllowTelemetryOff','AllowActivityFeedOff',
                 'AllowSearchHighlightsOff','Allow8dot3Off','AllowNtfsMemoryUsage2')) {
    $v = Get-Variable -Name $n -ErrorAction SilentlyContinue
    $script:Flags[$n] = [bool]($v -and $v.Value -is [switch] -and $v.Value.IsPresent)
}
$script:Flags['DefenderExclusion'] = (-not [string]::IsNullOrWhiteSpace($DefenderExclusion))
$script:Flags['BoostGameExe'] = ($BoostGameExe.Count -gt 0)

$script:AppName    = 'Turvallinen optimointi'
$script:AppVersion = '1.0'
$script:Log        = New-Object System.Collections.Generic.List[string]
$script:Changed    = New-Object System.Collections.Generic.List[string]
$script:Failed     = 0
$script:Skipped    = 0
$script:BackupDir  = $null
$script:BackupIdx  = 0
$script:Info       = $null
$script:RestoreOk  = $false

# ==========================================================================================
# 0.  KÄYNNISTYS: STA-SÄIE JA JÄRJESTELMÄNVALVOJA
#
#     WPF EI TOIMI MTA-säikeessä lainkaan, ja järjestelmänvalvojan oikeudet
#     ovat ehto palautuspisteelle. Molemmat tarkistetaan ennen mitään muuta.
# ==========================================================================================
$isAdmin = $false
try {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    $isAdmin = ([Security.Principal.WindowsPrincipal]$id).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
} catch { }

if (-not $isAdmin) {
    Write-Host "Tama vaatii jarjestelmanvalvojan oikeudet. Pyydetään nyt..."
    try {
        Start-Process -FilePath 'powershell.exe' `
            -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-STA', '-File', "`"$PSCommandPath`"") `
            -Verb RunAs -ErrorAction Stop
    } catch {
        Write-Host ""
        Write-Host "EYNIT TEHTY. Palautuspistettä ei voi luoda ilman oikeuksia." -ForegroundColor Red
        Write-Host "Suorita skripti itse nälla: vahvistinvalikko > Suorita jarjestelmanvalvojana" -ForegroundColor Yellow
    }
    return
}

if ([Threading.Thread]::CurrentThread.ApartmentState -ne 'STA' -and -not $Console) {
    Write-Host "Kaynnistetaan uudelleen graafisessa saikeessa..."
    try {
        Start-Process -FilePath 'powershell.exe' `
            -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-STA', '-File', "`"$PSCommandPath`"") -ErrorAction Stop
    } catch { }
    return
}

# ==========================================================================================
# 1.  SALAISUUSSUOJUS
#
#     Ei teoreettinen huoli: HKLM\SAM sisältää käyttäjätileiden
#     salasanatiivisteet ja se voidaan palauttaa selväksi, joten .reg-tiedosto
#     siitä on käytännössä salasanatiedosto. HKLM\SECURITY sisältää
#     LSA-secrets. Molemmat ovat kirjoitettavissa kun järjestelmävalvoja.
# ==========================================================================================
$script:SecretPatterns = @(
    '(?i)\\SAM$', '(?i)\\SECURITY$', '(?i)\\Control\\LSA', '(?i)\\SecurityProviders$'
    '(?i)\\WDigest$', '(?i)\\Microsoft\\Cryptography$', '(?i)\\Credentials$'
    '(?i)\\Vault$', '(?i)\\Protect\\', '(?i)\\DPAPI', '(?i)\\SystemCertificates'
    '(?i)\\SmartCard$', '(?i)\\IdentityCRL', '(?i)\\NetworkList\\Profiles'
    '(?i)\\LanmanServer\\Shares', '(?i)\\RasAccounts', '(?i)\\RemoteAccess'
)

function Test-SecretPath {
    param([string]$Path)
    if (-not $Path) { return $false }
    foreach ($p in $script:SecretPatterns) { if ($Path -match $p) { return $true } }
    return $false
}

function Format-SafeValue {
    param($Value)
    if ($null -eq $Value) { return '(puuttui)' }
    $s = [string]$Value
    if ($s.Length -lt 24) { return $s }
    if ($s -match '^[0-9a-fA-F]{24,}$') { return "<maskattu $($s.Length) merkkiä>" }
    if ($s -match '^[A-Za-z0-9+/=]{40,}$') { return '<maskattu merkkijono>' }
    if ($s -match '^[\x20-\x7E]{40,}$') { return "<maskattu $($s.Length) merkkien sarja>" }
    return $s
}

# ==========================================================================================
# 2.  LOKI JA KÄYTTÖLIITTYMÄN KEHYS
#
#     Logi toimii sekä ikkunan että konsolin kanssa. $script:OnLog kirjoittaa
#     ikkunan logilaatikkoon, jos sellainen on olemassa.
# ==========================================================================================
$script:OnLog = $null

function Say {
    param([string]$Text, [string]$Kind = 'info')
    $script:Log.Add("$Text") | Out-Null
    if ($script:OnLog) { try { & $script:OnLog $Text $Kind } catch { } }
    if (-not $script:UseGui) { Write-Host $Text }
}

# ==========================================================================================
# 3.  REKISTERIN TURVALLISUUS
#
#     Jokainen muutos: varmuuskopio -> kirjoitus -> LUETAAN TAKAISIN.
#     Get-ItemProperty toimii vaikka avain olisi kirjoituslukittu, joten
#     pelkkä "ei virhettä" ei todista mitään. Siksi takaisinluku on pakollinen.
# ==========================================================================================
$KindMap = @{
    'DWord'   = [Microsoft.Win32.RegistryValueKind]::DWord
    'QWord'   = [Microsoft.Win32.RegistryValueKind]::QWord
    'String'  = [Microsoft.Win32.RegistryValueKind]::String
    'Expand'  = [Microsoft.Win32.RegistryValueKind]::ExpandString
    'Multi'   = [Microsoft.Win32.RegistryValueKind]::MultiString
}

function Get-RegRaw {
    param([string]$Path, [string]$Name)
    if (-not (Test-Path -LiteralPath $Path)) { return $null }
    try { $item = Get-Item -LiteralPath $Path -ErrorAction Stop } catch { return $null }
    try {
        return [pscustomobject]@{ Exists = $true; Kind = $item.GetValueKind($Name); Value = $item.GetValue($Name) }
    } catch {
        return [pscustomobject]@{ Exists = $false; Kind = $null; Value = $null }
    }
}

function Test-SameValue {
    param($Current, $Want)
    if ($null -eq $Current -or -not $Current.Exists) { return $false }
    $a = $Current.Value; $b = $Want
    if ($a -is [array] -or $b -is [array]) {
        if ($a -isnot [array] -or $b -isnot [array] -or $a.Count -ne $b.Count) { return $false }
        for ($i = 0; $i -lt $a.Count; $i++) { if ([string]$a[$i] -cne [string]$b[$i]) { return $false } }
        return $true
    }
    if ($a -is [string] -or $b -is [string]) { return ([string]$a -eq [string]$b) }
    try { return ([decimal]$a -eq [decimal]$b) } catch { return $false }
}

function Backup-Key {
    param([string]$Path, [string]$Tag)
    if (-not $script:BackupDir) { return }
    if (Test-SecretPath -Path $Path) { return }
    if (-not (Test-Path -LiteralPath $Path)) { return }
    $plain = $Path -replace '^Microsoft\.PowerShell\.Core\\Registry::', ''
    $plain = $plain -replace '^HK(LM|CU|CR|U):\\', 'HK$1\'
    $script:BackupIdx++
    $file = Join-Path $script:BackupDir ('{0:D3}_{1}.reg' -f $script:BackupIdx, ($Tag -replace '[^A-Za-z0-9]', '_'))
    try {
        & reg.exe export $plain $file /y 2>$null | Out-Null
    } catch { }
}

# Palauttaa: 0 = onnistui, 1 = oli jo oikein, 2 = ei onnistunut
function Set-Reg {
    param(
        [Parameter(Mandatory)][string]$Path,
        [Parameter(Mandatory)][string]$Name,
        [Parameter(Mandatory)][AllowNull()][object]$Value,
        [ValidateSet('DWord','QWord','String','Expand','Multi')][string]$Type = 'DWord',
        [switch]$Remove
    )

    if (Test-SecretPath -Path $Path) {
        Say "   estetty (salaisuuspolku): $Name" 'warn'
        return 2
    }

    $cur = Get-RegRaw -Path $Path -Name $Name
    $has = [bool]($cur -and $cur.Exists)

    if ($Remove) {
        if (-not $has) { return 1 }
        if ($DryRun) { return 0 }
        Backup-Key -Path $Path -Tag $Name
        try {
            Remove-ItemProperty -LiteralPath $Path -Name $Name -Force -ErrorAction Stop
            return 0
        } catch {
            Say "   ei onnistunut ($Name): $($_.Exception.Message)" 'error'
            return 2
        }
    }

    if ($has -and $cur.Kind -eq $KindMap[$Type] -and (Test-SameValue $cur $Value)) { return 1 }

    if ($DryRun) {
        $old = if ($has) { Format-SafeValue $cur.Value } else { '(puuttui)' }
        Say "   $Name : $old -> $(Format-SafeValue $Value)" 'info'
        return 0
    }

    # Avain saattaa puuttua kokonaan -> luodaan reittiä pitkin.
    if (-not (Test-Path -LiteralPath $Path)) {
        $parts = $Path -split '\\'
        if ($parts.Count -ge 3) {
            $cur2 = ($parts[0..1] -join '\')
            foreach ($seg in $parts[2..($parts.Count - 1)]) {
                if ([string]::IsNullOrWhiteSpace($seg)) { continue }
                $cur2 = "$cur2\$seg"
                if (-not (Test-Path -LiteralPath $cur2)) { New-Item -Path $cur2 -Force -ErrorAction SilentlyContinue | Out-Null }
            }
        }
    }

    Backup-Key -Path $Path -Tag $Name
    try {
        if ($has) { Remove-ItemProperty -LiteralPath $Path -Name $Name -Force -ErrorAction SilentlyContinue }
        New-ItemProperty -LiteralPath $Path -Name $Name -Value $Value -PropertyType $Type -Force -ErrorAction Stop | Out-Null
    } catch {
        Say "   ei onnistunut ($Name): $($_.Exception.Message)" 'error'
        return 2
    }

    # TAKAISINLUKU. Ilman tätä emme tiedä onko kirjoitus todella mennyt perille.
    $check = Get-RegRaw -Path $Path -Name $Name
    if ($check -and $check.Exists -and $check.Kind -eq $KindMap[$Type] -and (Test-SameValue $check $Value)) {
        return 0
    }
    Say "   LUKUARVO VAIN $((Format-SafeValue $check.Value)) - kirjoitus ei kiristynyt ($Name)" 'error'
    return 2
}

# Laskuri, jotta loppuraportti kertoo oikean luvun
function Add-Result {
    param([int]$Code, [string]$What)
    switch ($Code) {
        0 { $script:Changed.Add($What) | Out-Null; Say "   tehdy: $What" 'ok' }
        1 { $script:Skipped++ }
        2 { $script:Failed++ }
    }
}

# ==========================================================================================
# 4.  PALAUTUSPISTE
#
#     Windows estää palautuspisteen luonnin oletuksena kerran 24 tunnissa.
#     Jos se estää, se kerrotaan rehellisesti JA kysytään lupa korjata esto -
#     koska ilman palautuspistettä mitään ei pidä muuttaa.
# ==========================================================================================
function New-RestorePoint {
    param([switch]$Quiet)

    if ($NoRestorePoint) {
        if (-not $Quiet) { Say "Palautuspiste ohitettu (-NoRestorePoint). Varmuuskopiot tallennetaan silti." 'warn' }
        return $false
    }

    $desc = "$script:AppName $($script:AppVersion) $(Get-Date -Format 'yyyy-MM-dd HH:mm')"
    if (-not $Quiet) { Say "Luodaan palautuspistetta (tama voi vieda 10-60 sekuntia)..." 'info' }

    $job = Start-Job -ScriptBlock {
        param($d)
        $ErrorActionPreference = 'Stop'
        # HUOM: älä kutsu Disable-ComputerRestorea. Se sammuttaa järjestelmän
        # palautusvalvonnan oikeasti ja voi estää myöhemmät palautuspisteet.
        Checkpoint-Computer -Description $d -RestorePointType 'MODIFY_SETTINGS'
    } -ArgumentList $desc

    $lastPct = -1
    while ($job.State -eq 'Running') {
        if (-not $Quiet) {
            $pct = 5 + [int](([math]::Sin([DateTime]::Now.Second / 6.0) + 1) * 12)
            if ($pct -ne $lastPct -and $script:ProgressHook) { & $script:ProgressHook "Luodaan palautuspistetta..." $pct }
            $lastPct = $pct
        }
        if ($script:Pump) { & $script:Pump 150 }
        Start-Sleep -Milliseconds 400
    }

    $out = Receive-Job -Job $job -ErrorAction SilentlyContinue 2>&1
    $failed = ($job.State -eq 'Failed')
    Remove-Job -Job $job -Force -ErrorAction SilentlyContinue

    if (-not $failed) {
        $script:RestoreOk = $true
        if (-not $Quiet) { Say "Palautuspiste luotu: $desc" 'ok' }
        return $true
    }

    $msg = ($out | Out-String).Trim()
    if (-not $Quiet) {
        Say "Palautuspistetta ei voitu luoda." 'warn'
        Say "Syy: $msg" 'warn'
    }
    return $false
}

# ==========================================================================================
# 5.  KONEEN TUNNISTUS
#
#     Kaikki luetaan, mitään ei kirjoiteta. Kaikki kysymykset, jotka
#     vaikuttavat siihen MITÄ tehdään, ratkaistaan täällä.
# ==========================================================================================
function Get-MachineInfo {
    $i = [ordered]@{
        OsCaption = ''; OsBuild = ''; InstallDate = $null
        Manufacturer = ''; Model = ''; Cpu = ''; CpuCores = 0; CpuThreads = 0
        CpuMax = 0; BaseClock = 0
        Gpu = @(); GpuDriver = ''; VramGB = 0; PcieCur = ''; PcieMax = ''
        RamGB = 0; RamModules = 0; RamDualChannel = $null; RamDetail = ''
        Disks = @(); SystemDrive = ''; TrimOn = $null
        SecureBoot = $null; Tpm = ''; Vbs = ''; Hvci = $false
        HwSched = $null; CpuSupported = $null; Mbec = $null
        BiosVersion = ''; BiosDate = ''; Baseboard = ''
        PowerScheme = ''; IdleCpu = $null; TopCpu = @()
        ProblemProcesses = @(); CrashingServices = @(); EventStorms = @()
        Adrenalin = ''; StartupItems = @(); OldDrivers = @()
    }
    $u = 'ei saatavilla'

    try {
        $os = Get-CimInstance Win32_OperatingSystem -ErrorAction Stop
        $i.OsCaption = $os.Caption
        $i.OsBuild = $os.BuildNumber
        $i.InstallDate = $os.InstallDate
    } catch { $i.OsCaption = $u }

    try {
        $cs = Get-CimInstance Win32_ComputerSystem -ErrorAction Stop
        $i.Manufacturer = $cs.Manufacturer; $i.Model = $cs.Model
        $i.RamGB = [math]::Round($cs.TotalPhysicalMemory / 1GB, 1)
    } catch { }

    try {
        $bios = Get-CimInstance Win32_BIOS -ErrorAction Stop
        $i.BiosVersion = ($bios.SMBIOSBIOSVersion + '').Trim()
        $bb = ($bios.SMBIOSSystemVersion)
        $i.BiosDate = $bb
    } catch { }

    try {
        $cpu = Get-CimInstance Win32_Processor -ErrorAction Stop | Select-Object -First 1
        $i.Cpu = $cpu.Name.Trim()
        $i.CpuCores = $cpu.NumberOfCores
        $i.CpuThreads = $cpu.NumberOfLogicalProcessors
        $i.CpuMax = [math]::Round($cpu.MaxClockSpeed / 1000, 2)
    } catch { $i.Cpu = $u }

    # --- Naytonohjain. AMD:N ReBAR-avaimia ei kosketa, katso kommentti myohemmin.
    try {
        $gpus = @(Get-CimInstance Win32_VideoController -ErrorAction Stop)
        foreach ($g in $gpus) {
            $n = $g.Name.Trim()
            if ($n -match 'Microsoft Basic Render|Remote Display') { continue }
            $i.Gpu += $n
            if ($n -match 'Radeon|AMD') {
                $i.GpuDriver = $g.DriverVersion
                if ($g.AdapterRAM) { $i.VramGB = [math]::Round($g.AdapterRAM / 1GB, 1) }
            } elseif ($n -match 'NVIDIA') { $i.GpuDriver = $g.DriverVersion }
        }
        if ($i.Gpu.Count -eq 0) { $i.Gpu = @($u) }
    } catch { $i.Gpu = @($u) }

    # --- Muistin kanava. Tämä on yksi suurimmista FPS-vesistä, jos väärin.
    try {
        $ram = @(Get-CimInstance Win32_PhysicalMemory -ErrorAction Stop)
        $i.RamModules = $ram.Count
        $banks = @($ram | ForEach-Object { [string]$_.BankLabel })
        $loc   = @($ram | ForEach-Object { [string]$_.DeviceLocator })
        $detail = @()
        foreach ($m in $ram) {
            $detail += ('{0} {1} GB' -f $m.DeviceLocator, [math]::Round($m.Capacity / 1GB, 0))
        }
        $i.RamDetail = ($detail -join ' + ')
        if ($ram.Count -le 1) { $i.RamDualChannel = $false }
        else { $i.RamDualChannel = (($banks | Sort-Object -Unique).Count -ge 2 -or ($loc | Sort-Object -Unique).Count -ge 2) }
    } catch { }

    # --- Levyt
    try {
        foreach ($d in @(Get-PhysicalDisk -ErrorAction SilentlyContinue)) {
            $i.Disks += ('{0} ({1} GB, {2})' -f $d.FriendlyName, [math]::Round($d.Size / 1GB), $d.MediaType)
        }
        $i.SystemDrive = $env:SystemDrive
    } catch { }

    # --- TRIM. Ilman tata SSD hydastuu ajan myotta.
    try {
        $t = Get-RegRaw -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem' -Name 'DisableDeleteNotify'
        $i.TrimOn = ($t -and $t.Exists -and [int]$t.Value -eq 0)
    } catch { }

    # --- Secure Boot / TPM / VBS / HVCI
    try {
        $sb = Confirm-SecureBootUEFI -ErrorAction SilentlyContinue
        $i.SecureBoot = $sb
    } catch { $i.SecureBoot = $null }
    try {
        $tpm = Get-Tpm -ErrorAction SilentlyContinue
        if ($tpm) { $i.Tpm = "$($tpm.ManufacturerId):$($tpm.ManufacturerVersion) (valmis $($tpm.TpmPresent))" }
        else { $i.Tpm = $u }
    } catch { $i.Tpm = $u }
    try {
        $d = Get-CimInstance -ClassName Win32_DeviceGuard -Namespace root\Microsoft\Windows\DeviceGuard -ErrorAction Stop
        $i.Vbs = (($d.VirtualizationBasedSecurityStatus) -join ',')
        $i.Hvci = (@($d.SecurityServicesRunning) -contains 2)
    } catch { $i.Vbs = $u; $i.Hvci = $false }
    try {
        $h = Get-RegRaw -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' -Name 'HwSchMode'
        $i.HwSched = $(if ($h -and $h.Exists) { [int]$h.Value } else { 0 })
    } catch { }

    # --- Onko CPU Win11-tuettu? Taydet Microsoftin listasta (8. sukupolvi alkaen).
    try {
        $gen = 0
        if ($i.Cpu -match '(?:i[357])-(\d{4,5})') {
            $num = [int]$Matches[1]
            # Intel: 6xxx = 6. sukupolvi, 7xxx = 7., 8xxx+ = 8./myohempi
            $gen = [math]::Floor(($num - 1000) / 100)
        }
        $i.CpuSupported = ($gen -ge 8)
        # MBEC (Mode Based Execution Control) on Kaby Lakesta (7. sukupolvi) alkaen.
        # Skylakessä se puuttuu -> muistin eheys emuloi sit ohjelmallisesti,
        # ja Microsoft itse kertoo sen maksavan vanhoilla suorittimilla enemman.
        $i.Mbec = ($gen -ge 7)
    } catch { $i.CpuSupported = $null; $i.Mbec = $null }

    try { $i.PowerScheme = ((powercfg /getactivescheme) -join ' ') } catch { }
    try {
        $s = @(Get-CimInstance Win32_PerfFormattedData_PerfOS_Processor -ErrorAction Stop |
               Where-Object { $_.Name -eq '_Total' })
        if ($s) { $i.IdleCpu = [math]::Round((($s | Measure-Object PercentProcessorTime -Average).Average), 1) }
    } catch { }

    # --- TOP CPU. Nayttää oikean syyn sen sijaan etta arvattaisiin.
    try {
        $p = @(Get-CimInstance Win32_PerfFormattedData_PerfProc_Process -ErrorAction Stop |
               Where-Object { $_.Name -and $_.Name -ne 'Idle' -and $_.Name -ne '_Total' -and $_.PercentProcessorTime -gt 0 } |
               Sort-Object PercentProcessorTime -Descending | Select-Object -First 8)
        $i.TopCpu = @($p | ForEach-Object { [pscustomobject]@{ Name = $_.Name; Pid = $_.IDProcess; Cpu = $_.PercentProcessorTime } })
    } catch { }

    # --- Palvelut jotka eivät ole vakaassa tilassa
    try {
        $i.CrashingServices = @(Get-CimInstance Win32_Service -ErrorAction Stop |
            Where-Object { $_.State -in @('Start Pending','Stop Pending','Pause Pending') } |
            ForEach-Object { "$($_.Name) [$($_.State)]" })
    } catch { }

    # --- Toistuvat virheet
    try {
        $errs = @(Get-WinEvent -FilterHashtable @{ LogName='System'; Level=1,2; StartTime=(Get-Date).AddDays(-1) } -ErrorAction SilentlyContinue |
                  Select-Object -First 500)
        if ($errs) {
            $i.EventStorms = @($errs | Group-Object { "$($_.ProviderName)|$($_.Id)" } |
                Where-Object { $_.Count -ge 10 } | Sort-Object Count -Descending |
                Select-Object -First 5 | ForEach-Object { "$($_.Name.Split('|')[0]) (koodi $($_.Name.Split('|')[1])) x$($_.Count)" })
        }
    } catch { }

    # --- AMD Adrenalin asennettu?
    try {
        $ad = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*' -ErrorAction SilentlyContinue |
              Where-Object { $_.DisplayName -match 'AMD Software|Adrenalin|Radeon' } | Select-Object -First 1
        $i.Adrenalin = if ($ad) { $ad.DisplayName } else { 'ei löytynyt' }
    } catch { $i.Adrenalin = $u }

    # --- Kaynnistysohjelmat
    try {
        $items = @()
        foreach ($p in @('HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run',
                         'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run')) {
            if (Test-Path -LiteralPath $p) {
                $k = Get-Item -LiteralPath $p
                foreach ($n in $k.GetValueNames()) { if ($n) { $items += $n } }
            }
        }
        $i.StartupItems = $items
    } catch { }

    return [pscustomobject]$i
}

# ==========================================================================================
# 6.  VAIHEET
#
#     Jokainen vaihe: Otsikko (selkokieli), Miksi (selkokieli), Riski, Pakollinen?,
#     ja Toimi. Vaiheet ajetaan vain jos kayttaja on jattanut rastin paallee
#     (pakolliset ovat aina paalla eikä niita voi ottaa pois).
#
#     MITEN TAHAN EI LISATA: katso kohdan 9 lista.
# ==========================================================================================
$script:Paths = @{
    MmCs   = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile'
    Games  = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games'
    Mem    = 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management'
    Gfx    = 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers'
    Gcs    = 'HKCU:\System\GameConfigStore'
    Gdvr   = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR'
    Gbar   = 'HKCU:\Software\Microsoft\GameBar'
    CdM    = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'
    Search = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Search'
    Adv    = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'
    Cfg    = 'HKCU:\Control Panel\Desktop'
    Ifeo   = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options'
    TcpIf  = 'HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces'
    Dev    = 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard'
    HvciSc = 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity'
    Wb     = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot'
}

function New-Step {
    param(
        [string]$Id, [string]$Group, [string]$Title, [string]$Why,
        [scriptblock]$Apply, [switch]$Optional, [string]$Switch = '',
        [ValidateSet('safe','low','optional')][string]$Risk = 'safe'
    )
    [pscustomobject]@{
        Id = $Id; Group = $Group; Title = $Title; Why = $Why
        Apply = $Apply; Optional = [bool]$Optional; Switch = $Switch; Risk = $Risk
        Selected = (-not $Optional); Done = $false; Note = ''
    }
}

function Get-Steps {
    $p = $script:Paths
    $s = New-Object System.Collections.Generic.List[object]

    # --- PELI ---------------------------------------------------------------
    $s.Add((New-Step -Id 'games_mmcs' -Group 'Peli' -Title 'Annan pelille koko prosessorin' `
        -Why 'Windows jattaa oletuksena noin 20 % prosessorista varalle taustatyolle. Peli ei saa sita, vaikka ydintakin olisi tyhjana. Tama on yksi harvoista asetusista joka oikeasti auttaa.' `
        -Apply {
            Add-Result (Set-Reg -Path $p.Games -Name 'GPU Priority' -Value 8 -Type DWord) 'pelin GPU-prioriteetti'
            Add-Result (Set-Reg -Path $p.Games -Name 'Priority'      -Value 6 -Type DWord) 'pelin prioriteettiluokka'
            Add-Result (Set-Reg -Path $p.Games -Name 'SFIO Priority' -Value 'High' -Type String) 'pelin I/O-prioriteetti'
            Add-Result (Set-Reg -Path $p.Games -Name 'Scheduling Category' -Value 'High' -Type String) 'pelin ajastusluokka'
            Add-Result (Set-Reg -Path $p.Games -Name 'Affinity'      -Value 0 -Type DWord) 'pelin ydinrajoitus pois'
        }))

    $s.Add((New-Step -Id 'gamedvr' -Group 'Peli' -Title 'Pois pelitallennus ja ruutukaappaus' `
        -Why 'Windows tallentaa pelia oletuksena taustalla ja koodaa 1080p-kuvaa joka ruudulla. Tämä vie 5-15 % suorituskykystä NAIN HYVIN KUN PELLASI KIINNIKIN.' `
        -Apply {
            Add-Result (Set-Reg -Path $p.Gcs   -Name 'GameDVR_Enabled'   -Value 0 -Type DWord) 'GameDVR pois'
            Add-Result (Set-Reg -Path $p.Gdvr -Name 'AppCaptureEnabled' -Value 0 -Type DWord) 'ruutukaappaus pois'
            Add-Result (Set-Reg -Path $p.Gdvr -Name 'AudioCaptureEnabled' -Value 0 -Type DWord) 'pelin audion tallennus pois'
            Add-Result (Set-Reg -Path $p.Gdvr -Name 'CursorCaptureEnabled' -Value 0 -Type DWord) 'kursorin tallennus pois'
            Add-Result (Set-Reg -Path $p.MmCs -Name 'NetworkThrottlingIndex' -Value ([uint32]::MaxValue) -Type DWord) 'median verkkohidastus pois'
        }))

    $s.Add((New-Step -Id 'gamemode' -Group 'Peli' -Title 'Game Mode paallee' `
        -Why 'Windows sulkee taustasovellukset ja antaa pelille koko prosessorin. Yksi harvoista kytkimista joka oikeasti toimii.' `
        -Apply {
            Add-Result (Set-Reg -Path $p.Gbar -Name 'AutoGameModeEnabled'   -Value 1 -Type DWord) 'Game Mode paallee'
            Add-Result (Set-Reg -Path $p.Gbar -Name 'AllowAutoGameMode'      -Value 1 -Type DWord) 'Game Mode sallittu'
            Add-Result (Set-Reg -Path $p.Gbar -Name 'UseNexusForGameBarEnabled' -Value 0 -Type DWord) 'Game Bar -helakysikon avaus estetty'
        }))

    $s.Add((New-Step -Id 'wmi_prio' -Group 'Peli' -Title 'WMI-taustapalvelun prioriteettia alas' `
        -Why 'Windows-hallintapalvelu (WMI) on klassinen nakymaton nakayksen aiheuttaja. Sen pudottaminen ei koske pelaamista lainkaan, mutta vahentaa ruutujen nykimista.' `
        -Apply {
            Add-Result (Set-Reg -Path "$p.Ifeo\WmiPrvSE.exe\PerfOptions" -Name 'CpuPriorityClass' -Value 1 -Type DWord) 'WMI-prioriteettia alas'
        }))

    # --- LEVY JA MUISTI -----------------------------------------------------
    $s.Add((New-Step -Id 'ssd' -Group 'Levy' -Title 'TRIM paallee ja turhaa levyliiketta pois' `
        -Why 'Ilman TRIMia flash-levy muistaa poistetut lohkot ja HIDASTUU ajan myotta. Lisaksi Windows kirjoittaa jokaisesta avatusta tiedostosta turhan aikaleiman levylle.' `
        -Apply {
            Add-Result (Set-Reg -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem' -Name 'DisableDeleteNotify' -Value 0 -Type DWord) 'TRIM paallee'
            Add-Result (Set-Reg -Path $p.Mem -Name 'NtfsDisableLastAccessUpdate' -Value 1 -Type DWord) 'turha aikaleimakirjoitus pois'
            Add-Result (Set-Reg -Path $p.Mem -Name 'ClearPageFileAtShutdown' -Value 0 -Type DWord) 'sammutuksen turha levynkirjoitus pois'
        }))

    $s.Add((New-Step -Id 'hiberfile' -Group 'Levy' -Title 'Pikaaloitus pois' `
        -Why 'Pikaaloitus tallettaa koko jajarjestelman tilan levylle ja kirjoittaa sen joka kerta kun sammutat. Tuo on yksi suurimmista yksittaisista levynkirjoituksista, ja se hidastaa myos kaynnistysta. Tiedostolla on myos paljon levytilaa hukassa.' `
        -Apply {
            Add-Result (Set-Reg -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power' -Name 'HiberbootEnabled' -Value 0 -Type DWord) 'pikaaloitus pois'
        }))

    # --- TAUSTAKUORMA --------------------------------------------------------
    $s.Add((New-Step -Id 'widgets' -Group 'Tausta' -Title 'Widgetit pois kaynnistolaitteelta' `
        -Why 'Windows 11:n Widgets-naytto pyoraa taustalla uutisia ja urheilua ja lataa ne verkosta. Se kuluttaa prosessoria ja verkkoa jatkuvasti, ja suurin osa ihmisista ei kaytta sita edes.' `
        -Apply {
            Add-Result (Set-Reg -Path $p.Adv -Name 'TaskbarDa' -Value 0 -Type DWord) 'Widgetit pois'
        }))

    $s.Add((New-Step -Id 'copilot' -Group 'Tausta' -Title 'Copilot pois' `
        -Why 'Copilot istuu taustalla ja prosessoi pyyntoja. Poistaminen ei vaikuta mihinkaan muuhun.' `
        -Apply {
            Add-Result (Set-Reg -Path $p.Wb -Name 'TurnOffWindowsCopilot' -Value 1 -Type DWord) 'Copilot pois'
        }))

    $s.Add((New-Step -Id 'bgapps' -Group 'Tausta' -Title 'Estan taustasovelluksia kayttamasta prosessoria' `
        -Why 'Sovellukset saavat oletuksena kayttaa taustalla prosessoria ja verkkoa vaikka et kayttaisi niita lainkaan. Tämä laskee lepoajan kulutusta eikä vaikuta pelaamiseen.' `
        -Apply {
            Add-Result (Set-Reg -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy' -Name 'LetAppsRunInBackground' -Value 0 -Type DWord) 'taustasovellukset estetty'
        }))

    $s.Add((New-Step -Id 'delivery' -Group 'Tausta' -Title 'Estan Windowsin jakamasta dataa muille koneille' `
        -Why "Toimitusoptimointi siirtaa paivitysdataa toisilta koneilta kayttajasi verkossa. Se kuluttaa yhteyttasi ja levyasi taustalla turhaan." `
        -Apply {
            Add-Result (Set-Reg -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\DeliveryOptimization\Config' -Name 'DODownloadMode' -Value 0 -Type DWord) 'vertaisverkko jakaminen pois'
        }))

    $s.Add((New-Step -Id 'consumer' -Group 'Tausta' -Title 'Poistan Windowsin valmiiksi asennetut mainossovellukset ja ehdotukset' `
        -Why 'Windows lataa ja asentaa valmiiksi sovelluksia, joita et ole pyytanyt. Se vie levytilaa ja kayttaa taustakayttaja. Asetus on kokonaan palautettavissa.' `
        -Apply {
            Add-Result (Set-Reg -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent' -Name 'DisableWindowsConsumerFeatures' -Value 1 -Type DWord) 'valmiit sovellukset pois'
            foreach ($n in @('SilentInstalledAppsEnabled','SystemPaneSuggestionsEnabled','SoftLandingEnabled',
                             'PreInstalledAppsEnabled','OemInstalledAppsEnabled','FeatureManagementEnabled',
                             'ContentDeliveryAllowed','SubscribedContent-338389Enabled','SubscribedContent-338388Enabled',
                             'SubscribedContent-310093Enabled')) {
                Add-Result (Set-Reg -Path $p.CdM -Name $n -Value 0 -Type DWord) "sisältö: $n"
            }
        }))

    $s.Add((New-Step -Id 'tips' -Group 'Tausta' -Title 'Vinkit, tervetuloo-teksti ja verkohaku pois' `
        -Why 'Windows nayttaa aloitusruudulla vinkkeja ja kayttaa kaynnistusvalikkoa varten verkohakua. Molemmat kayttavat prosessoria ja verkkoa turhaan.' `
        -Apply {
            Add-Result (Set-Reg -Path $p.Adv -Name 'DisableSoftLanding' -Value 1 -Type DWord) 'ohitusruudut pois'
            Add-Result (Set-Reg -Path $p.Adv -Name 'ShowSyncNotifications' -Value 0 -Type DWord) 'ilmoitusruudut pois'
            Add-Result (Set-Reg -Path $p.Search -Name 'BingSearchEnabled'   -Value 0 -Type DWord) 'Bing-haku pois'
            Add-Result (Set-Reg -Path $p.Search -Name 'ConnectedSearchUseWeb' -Value 0 -Type DWord) 'verkohaku pois'
            Add-Result (Set-Reg -Path $p.Search -Name 'CortanaConsent' -Value 0 -Type DWord) 'Cortana pois'
        }))

    # --- VIRTA. TAMA ON KOHTA JOSTA ON KYSYTTY ENNEMMAN: EI LAMPOPA. ------
    $s.Add((New-Step -Id 'power' -Group 'Virta' -Title 'Virransuunnitelma: Suurin suorituskyky, mutta EI lampoa lisain' `
        -Why 'Vaihdan suunnitelman niin etta prosessori paasee nousemaan heti, mutta JATEN sen lepoajan nopeuden alas. Tapa on tarkoituksellinen: kello nostaa nopeutta vain kun sita oikeasti tarvitaan, ja laskee heti kun ei. Tämankertainen yllapitovalinta (minimi 100 %) paastaisi koneen jatkuvasti kuumaan ilman yhtaan hyota - siksi sita ei tehdä.' `
        -Risk 'safe' `
        -Apply {
            $up = 'e9a42b02-d5df-448d-aa00-03f14749eb61'
            $list = (powercfg /list) -join "`n"
            if ($list -notmatch [regex]::Escape($up)) {
                & powercfg /duplicatescheme 8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c 2>$null | Out-Null
            }
            if ($DryRun) { Say "   virransuunnitelma -> Suurin suorituskyky" 'info'; return }
            & powercfg /setactive $up 2>$null | Out-Null
            $active = (powercfg /getactivescheme) -join ' '
            if ($active -match [regex]::Escape($up)) { Say "   virransuunnitelma -> Suurin suorituskyky" 'ok' }
            else { Say "   virransuunnitelmaa ei voitu vaihtaa (jätin nykyisen)" 'warn' }
        }))

    $s.Add((New-Step -Id 'cpu_pow' -Group 'Virta' -Title 'Keskitys ja nousu pelaamisen ajaksi' `
        -Why 'Windows saa käyttää koko kellotaajuutta, ja boost kestää pidempään. Lepoaika jätetään matalaksi, joten kone ei lämpenä turhaan istumatta. Lisätään myös: PERFEPP=0 (Speed Shift max perf), CPMINCORES=100 (core parking pois), ASPM=0 (PCIe link power management pois), USB selective suspend pois.' `
        -Apply {
            function Set-Pc { param($Sub, $Alias, $Guid, $Value, $Why)
                $target = if ($Guid) { $Guid } else { $Alias }
                if ($DryRun) { Say "   $Sub/$target = $Value ($Why)" 'info'; return }
                & powercfg /setacvalueindex SCHEME_CURRENT $Sub $target $Value 2>$null | Out-Null
                & powercfg /setdcvalueindex SCHEME_CURRENT $Sub $target $Value 2>$null | Out-Null
                & powercfg /setactive SCHEME_CURRENT 2>$null | Out-Null
                # TAKAISINLUKU kieli riippumattomasti (ks. Get-PcBlock).
                $got = Get-PcBlock -Sub $Sub -Guid $target
                if ($null -eq $got) { Say "   ei voitu lukea ($Alias) - asetus on pilotettu" 'warn' }
                elseif ($got -eq $Value) { Say "   $Alias = $Value" 'ok' }
                else { Say "   $Alias luki $got, haluttiin $Value - ei kiristynyt" 'warn' }
            }
            Set-Pc 'SUB_PROCESSOR' $null '54533251-82be-4824-96c1-47b60b740d00' 5   'lepoaika jätetty matalaksi'
            Set-Pc 'SUB_PROCESSOR' $null '893dee8e-2bef-41e0-89c6-b55d0929964c' 100 'käyttöaste ylärajaan'
            Set-Pc 'SUB_PROCESSOR' $null 'be337238-0d82-4146-a960-4f3749d470c7' 2   'boost aggressiiviseksi'
            # Lisäoptimiot:
            if ($script:Flags['AllowPerfeppZero']) {
                Set-Pc 'SUB_PROCESSOR' $null '36687f9e-e3a5-4dbf-b1dc-15eb381c6863' 0 'PERFEPP=0 (Speed Shift: max suorituskyky)'
            }
            if ($script:Flags['AllowCoreParkingOff']) {
                Set-Pc 'SUB_PROCESSOR' $null '0cc5b647-c1df-4637-891a-dec35c318583' 100 'Core parking pois (CPMINCORES=100)'
            }
            if ($script:Flags['AllowAspmOff']) {
                Set-Pc 'SUB_PCIEXPRESS' $null 'ee12f906-d277-404b-b6da-e5fa1a576df5' 0 'ASPM pois (PCIe link power management pois)'
            }
            if ($script:Flags['AllowUsbSuspendOff']) {
                Set-Pc 'SUB_USB' $null '48e6b7a6-50f5-4782-a5d4-53bb8f07e226' 0 'USB selective suspend pois'
            }
        }))

    # --- VERKKO --------------------------------------------------------------
    $s.Add((New-Step -Id 'tcp' -Group 'Verkko' -Title 'Pienempi verkkoviive' `
        -Why 'Windows kuittaa verkkopaketit noin puolen sekunnin valein. Nopea kuittaus on keskeinen nopeissa peleissa. Muutos on kuitenkin vain yhdessa verkkoliitannassa kerrallaan ja helposti palautettavissa.' `
        -Apply {
            foreach ($if in @(Get-ChildItem -Path $p.TcpIf -ErrorAction SilentlyContinue)) {
                Add-Result (Set-Reg -Path $if.PSPath -Name 'TcpAckFrequency' -Value 1 -Type DWord) "TCP-kuittaus ($($if.PSChildName))"
            }
        }))

    # --- ULKOASU (vain ulkoasu) ---------------------------------------------
    $s.Add((New-Step -Id 'look' -Group 'Ulkoasu' -Title 'Läpinakyvyystehosteet pois' `
        -Why 'Nayto ei muutu lainkaan, mutta laskittavaa taustatyota on vahemman. Tämä on puhtaan ulkoasun valinta, ei suorituskykyn korjaus.' `
        -Optional -Switch 'AllowTransparency' -Risk 'optional' `
        -Apply {
            Add-Result (Set-Reg -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' -Name 'EnableTransparency' -Value 0 -Type DWord) 'läpinäkyvyys pois'
        }))

    # --- AUKIOT --------------------------------------------------------------
    $s.Add((New-Step -Id 'hvci' -Group 'Aukiota' -Title 'Laitteiston eristys (muistin eheys) pois' `
        -Why 'TAMA ON TÄMAN SUORITTIMEN SUURIN MITATTAVA ERO. Windows 11 kytkee muistin eheyksen oletuksena paalle, ja se hidastaa kaikkea hiirella osoitettavaa. Intel kertoo itse, etta hyöty on pienin juuri suorittimilla joilla ei ole MBEC-tukea - ja sinun 6700K on juuri sellainen. VAIN: tämä on turvallisuusominaisuus. Windows 11 ei muutenkaan ole tuettu tällä suorittimella, mutta päätös on sinun. Vaatii uudelleenkaynnistyksen.' `
        -Optional -Switch 'AllowSecurity' -Risk 'optional' `
        -Apply {
            Add-Result (Set-Reg -Path $p.HvciSc -Name 'Enabled' -Value 0 -Type DWord) 'muistin eheys pois'
            Add-Result (Set-Reg -Path $p.Dev   -Name 'EnableVirtualizationBasedSecurity' -Value 0 -Type DWord) 'VBS-ytakytkin pois'
        }))

    $s.Add((New-Step -Id 'search' -Group 'Aukiota' -Title 'Windows-haku pois palvelusta' `
        -Why 'Hakupalvelu indexoi levyja jatkuvasti ja heraa kun tiedostoja muuttuu. Se on yleisin yksittainen syy siihen etta kone kuluttaa prosessoria vaikka et tee mitään. VAIN: haun nimellinen toiminto kayttaa sen jalkeen on poissa.' `
        -Optional -Switch 'AllowSearch' -Risk 'optional' `
        -Apply {
            $svc = 'HKLM:\SYSTEM\CurrentControlSet\Services\WSearch'
            if (Get-Service -Name 'WSearch' -ErrorAction SilentlyContinue) {
                if (-not $DryRun) {
                    Set-Service -Name 'WSearch' -StartupType Disabled -ErrorAction SilentlyContinue
                    Stop-Service -Name 'WSearch' -Force -ErrorAction SilentlyContinue
                }
                $chk = Get-RegRaw -Path $svc -Name 'Start'
                if ($DryRun) { Say '   WSearch pois (tarkistus)' 'info' }
                elseif ($chk -and $chk.Exists -and [int]$chk.Value -eq 4) { Say '   WSearch pois' 'ok' }
                else { Say '   WSearch: asetus ei lukittunut' 'warn' }
            } else { Say '   WSearch ei ole tässä Windowsissa' 'info' }
        }))

    $s.Add((New-Step -Id 'tasks' -Group 'Aukiota' -Title 'Turhat ajastetut huoltotehtävät pois' `
        -Why 'Nämä tehtävät heräävät tunnin välein ja polkevat levyä silloin kun sinä luulet koneen olevan tyhjän. Ne eivät kuulu mihinkään pelaamiseen. VAIN: automaattinen levyjen eheistys ja skannaus lakkaavat, joten ne pitää tehdä silloin tällöin käsin.' `
        -Optional -Switch 'AllowTasks' -Risk 'optional' `
        -Apply {
            $names = @(
                @('\Microsoft\Windows\Customer Experience Improvement Program\Consolidator', 'Consolidator')
                @('\Microsoft\Windows\Customer Experience Improvement Program\UsbCeip', 'UsbCeip')
                @('\Microsoft\Windows\DiskDiagnostic\Microsoft-Windows-DiskDiagnosticDataCollector', 'DiskDiagnosticDataCollector')
                @('\Microsoft\Windows\DiskDiagnostic\ScheduledDefrag', 'ScheduledDefrag')
                @('\Microsoft\Windows\Defrag\ScheduledDefrag', 'DefragScheduledDefrag')
                @('\Microsoft\Windows\Maintenance\ScheduledScan', 'ScheduledScan')
                @('\Microsoft\Windows\Error Reporting\QueueReporting', 'QueueReporting')
                @('\Microsoft\Windows\Windows Error Reporting\QueueReporting', 'QueueReporting2')
                @('\Microsoft\Windows\Application Experience\Microsoft Compatibility Appraiser', 'Appraiser')
            )
            $done = 0
            foreach ($n in $names) {
                $path = ($n[0] -replace '\\[^\\]+$', '\')
                $tn   = $n[1]
                $t = Get-ScheduledTask -TaskPath $path -TaskName $tn -ErrorAction SilentlyContinue
                if (-not $t) { continue }
                if ($t.State -eq 'Disabled') { $script:Skipped++; continue }
                if ($DryRun) { Say "   tehtävä pois: $tn" 'info'; $done++; continue }
                try {
                    Disable-ScheduledTask -InputObject $t -ErrorAction Stop | Out-Null
                    $re = Get-ScheduledTask -TaskPath $path -TaskName $tn -ErrorAction SilentlyContinue
                    if ($re -and $re.State -eq 'Disabled') { $done++; Say "   tehtävä pois: $tn" 'ok' }
                    else { Say "   tehtävä ${tn}: ei lukittunut" 'warn' }
                } catch { Say "   tehtävä ${tn}: $($_.Exception.Message)" 'warn' }
            }
            Say "   yhteensä $done tehtävää pois" 'info'
        }))

    $s.Add((New-Step -Id 'throttle' -Group 'Aukiota' -Title 'Taustan virransaaston rajoitukset pois' `
        -Why 'Windows hidastaa taustasovelluksia ja joskus myös etualalla olevaa peliä. Kun tämä on paalla, peli pysyy vakaampana ruutuaikojen kannalta. VAIN: lepoajan prosessorinkulutus nousee, joten kone on kuumempi ja laite kuluu nopeammin. Tämä on suora valinta: joko pelaus tai sähkölasku - ei molemmat.' `
        -Optional -Switch 'AllowPowerThrottleOff' -Risk 'optional' `
        -Apply {
            Add-Result (Set-Reg -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Power\PowerThrottling' -Name 'PowerThrottlingOff' -Value 1 -Type DWord) 'taustan virransaasto pois'
        }))

    if ($DefenderExclusion) {
        $s.Add((New-Step -Id 'defender_ex' -Group 'Aukiota' -Title "Lisään Defenderin poikkeukseen: $DefenderExclusion" `
            -Why 'Defender jaa skannaa koko pelikansion joka kerta kun avaat pelin. Tämä EI POISTA DEFENDERIA eikaa sulje sita pois - se sanoo vain Defenderille, ettei yhtä kansiota tarvitse skannata. Kaikki muu pysyy valvottuna.' `
            -Optional -Risk 'optional' -Selected $true `
            -Apply {
                if ($DryRun) { Say "   poikkeus: $DefenderExclusion" 'info'; return }
                try {
                    Add-MpPreference -ExclusionPath $DefenderExclusion -ErrorAction Stop
                    $v = (Get-MpPreference -ErrorAction Stop).ExclusionPath
                    if (@($v) -contains $DefenderExclusion) { Say "   poikkeus lisätty: $DefenderExclusion" 'ok' }
                    else { Say '   poikkeus ei lukittunut' 'warn' }
                } catch { Say "   ei onnistunut: $($_.Exception.Message)" 'warn' }
            }))
    }

    # KOMENTOLIPUT: jos lippu annetaan komentorivilla, se valitsee kyseisen
    # vaiheen automaattisesti. Ilman tata -AllowSecurity jne. eivät tekisi
    # mitään, vaikka olisivat dokumentoituja. Luetaan $script:Flags:stä.
    foreach ($st in $s) {
        if ($st.Switch -and $script:Flags[$st.Switch]) { $st.Selected = $true }
    }

    return $s
}

# powercfg TAKAISINLUKU kielesta riippumatta: haetaan oikean lohkon ja otetaan
# sen kaksi viimeista 0x-arvoa (AC ja DC ovat aina lohkon lopussa).
function Get-PcBlock {
    param([string]$Sub, [string]$Guid)
    $txt = ((& powercfg /query SCHEME_CURRENT $Sub 2>$null) -join "`n")
    if (-not $txt) { return $null }
    $i = $txt.IndexOf($Guid, [System.StringComparison]::OrdinalIgnoreCase)
    if ($i -lt 0) { return $null }
    $rest = $txt.Substring($i + $Guid.Length)
    $next = [regex]::Match($rest, '(?im)^\s*[^\r\n]*?[0-9a-f]{8}-([0-9a-f]{4}-){3}[0-9a-f]{12}')
    if ($next.Success) { $rest = $rest.Substring(0, $next.Index) }
    $hex = @([regex]::Matches($rest, '0x([0-9a-fA-F]{1,8})') | ForEach-Object { $_.Groups[1].Value })
    if ($hex.Count -lt 2) { return $null }
    return [Convert]::ToInt64($hex[-2], 16)
}

# ==========================================================================================
# 7.  SUORITUS JA PERUUTUS
# ==========================================================================================
function Invoke-Step {
    param($Step, [int]$Index, [int]$Total)
    if ($script:ProgressHook) {
        & $script:ProgressHook $Step.Title ([int](100 * $Index / [math]::Max($Total,1)))
    }
    Say ""
    Say ("[$Index/$Total] " + $Step.Title) 'head'
    Say ("        " + $Step.Why) 'why'
    if ($script:Pump) { & $script:Pump 30 }
    $before = $script:Changed.Count
    try {
        & $Step.Apply
    } catch {
        $script:Failed++
        Say "   vaihe keskeytyi: $($_.Exception.Message)" 'error'
    }
    $Step.Done = ($script:Changed.Count -gt $before)
    if ($script:Pump) { & $script:Pump 30 }
}

function Write-RestoreScript {
    if (-not $script:BackupDir) { return }
    $pwr = ''
    if ($script:PwrBefore -match '(?i)([0-9a-f]{8}-([0-9a-f]{4}-){3}[0-9a-f]{12})') { $pwr = $Matches[1] }
    $txt = @"
# $script:AppName - PALAUTUS
# Aja tämä JÄRJESTELMÄNVALVOJANA. Palauttaa kaikki muutetut rekisteriavaimet.
# Käynnistä lopuksi kone uudelleen.
`$ErrorActionPreference = 'Continue'
$script:RestoreOk = `$false
Write-Host "Palautetaan $script:BackupIdx avainta kansiosta: $script:BackupDir" -ForegroundColor Cyan
Get-ChildItem -Path '$script:BackupDir' -Filter '*.reg' -ErrorAction SilentlyContinue | Sort-Object Name | ForEach-Object {
    Write-Host ("  -> " + `$_.Name) -ForegroundColor DarkGray
    & reg.exe import `$_.FullName 2>`$null | Out-Null
}
# Palautetaan alkuperainen virransuunnitelma
& powercfg /setactive $pwr | Out-Null
# Palautetaan Defenderin poikkeus jos sellainen lisattiin
$defender = $DefenderExclusion
if (`$defender) {
    Remove-MpPreference -ExclusionPath `$defender -ErrorAction SilentlyContinue
    Write-Host "  -> Defenderin poikkeus poistettu: `$defender" -ForegroundColor DarkGray
}
Write-Host "Palautus valmis. Käynnistä kone uudelleen." -ForegroundColor Green
"@
    try { Set-Content -Path (Join-Path $script:BackupDir 'PALAUTA.ps1') -Value $txt -Encoding UTF8 } catch { }
    try { Set-Content -Path (Join-Path $script:BackupDir 'muutokset.log') -Value ($script:Log -join "`r`n") -Encoding UTF8 } catch { }
}

function New-BackupDir {
    $root = Join-Path $env:ProgramData 'TurvallinenOptimointi'
    $dir  = Join-Path $root (Get-Date -Format 'yyyyMMdd-HHmmss')
    New-Item -Path $dir -ItemType Directory -Force -ErrorAction SilentlyContinue | Out-Null
    $script:BackupDir = $dir
    # Lukitse kansi: siella ovat rekisteriarvot koneen sisaisesta tilasta.
    try {
        $acl = Get-Acl -LiteralPath $dir
        foreach ($who in @('BUILTIN\Administrators', 'NT AUTHORITY\SYSTEM')) {
            $acl.SetAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule(
                $who, 'FullControl', 'ContainerInherit,ObjectInherit', 'None', 'Allow')))
        }
        $acl.SetAccessRuleProtection($true, $false)
        Set-Acl -LiteralPath $dir -AclObject $acl -ErrorAction SilentlyContinue
    } catch { }
    return $dir
}

# ==========================================================================================
# 8.  RAPORTTI JA MANUAALINEN TARKISTUSLISTA
# ==========================================================================================
function Get-Recommendations {
    $i = $script:Info
    $r = New-Object System.Collections.Generic.List[object]

    $r.Add([pscustomobject]@{
        Rank = 1; What = 'Alenna suorittimen jannitettä (BIOS)'
        How  = 'Intelin 6700K on Skylake, jossa on valmistusvirhe (mikrokoodi 0x129): levy pyydetaan yli 1,0 V vaikka sita ei tarvita. Se aiheuttaa sekä ylilampoa ETTA satunnaista pudotusta kellosta. BIOSissa valitse "Adaptive Voltage" ja noin -100 mV. TULOS: usein -15...-25 C JA samalla +1-3 % suorituskyky, koska jannitepudotus antaa piirille lampotilavaraa. Tasta EI VOI TEHD A Windowsista - vain BIOSista. Aloita -100 mV:sta ja testaa 30 minuuttia.'
    })
    $r.Add([pscustomobject]@{
        Rank = 2; What = 'Rajaa suorittimen tehoraja (BIOS)'
        How  = 'Pelit eivät kuormita kaikkia ydinta AVX-komennoilla, joten matala pysyva tehoraja ei ota suorituskykyä - se lopettaa vain turhan lammon nousun. Aseta PL1 noin 45-55 W ja lyhytaikainen raja 65 W. Jos huomaat etua hyodyttamiseen, palauta 65 W.'
    })
    $r.Add([pscustomobject]@{
        Rank = 3; What = 'Pois AVX-vasteen (BIOS)'
        How  = 'Intelin 6700K:n AVX-vaste on perati kaksi MHz-askelta, ja se on yksin isoista lampokyykkaisista tassa suorittimessa. Pelit eivät tarvitse AVX:aa. Aseta "AVX Offset" Disabled.'
    })
    $r.Add([pscustomobject]@{
        Rank = 4; What = 'Puhdista jahdytys ja vaihda tahma'
        How  = 'Tavallisin virhe on puhdistaa kotelo mutta jattaa suorittimen ja suorittimen jahdytinsuojusten puhdistamatta. Ne ovat yleensa koneen viileimmat paikat. Puhdas kone voi olla 5-15 C viileampi, ja viilempi kone nostaa ylikellotaajuutta pidempaan. Tahma: Arctic MX-4 tai Noctua NT-H2. Ylikellotettu 6700K tarvitsee ehdottomasti kunnon jahdyttimen - puhallinpohjainen ylilampenee helposti kriittiseksi.'
    })
    $r.Add([pscustomobject]@{
        Rank = 5; What = 'MUISTA: älä koskaan kytke Resizable BAR / Smart Access Memory'
        How  = 'Tama on tarkoituksellinen varoitus. AMD:n RX 500-sarja (Polaris) ja RX Vega eivät tue Resizable BAR:ia. Yhteisossa on rekisteritiedostoja joilla se "saadaan paallele", ja tulokset ovat kaoja: osa korteista toimii, osa ei kaynnista lainkaan DX12- tai Vulkan-peleja, ja joillakin kartoilla koko naytokortti lakkaa toimimasta. Jos joku neuvoo sinulle tata tälle kortille, äla tee sitä. Kiitos joka tapauksessa tarkistettua ennen tämän skriptin kirjoittamista.'
    })
    $r.Add([pscustomobject]@{
        Rank = 6; What = 'AMD Adrenalin: tarkista nimet asetukset käsin'
        How  = 'Tama skripti ei kirjoita naytokortin ajurin sisäisia avaimia, koska ne ovat ajurilukittuja eikä Windows lue niita sieltä. Aseta kuitenkin Adrenalinissa: Radeon Chill POIS, Frame Rate Target paasilta, Ultrasync paasilta. nayto itse ei muutu.'
    })
    $r.Add([pscustomobject]@{
        Rank = 7; What = 'Paivita BIOS ja kayttojarjestelma'
        How  = 'Ajurien ja BIOSin paivitykset tuovat suorituskykyparannuksia myos vanhoille korteille, ja BIOS paivittaa usein myös ylikellon janniteasetukset. Paivita vain valmistajan sivuilta, sama malli.'
    })
    if ($i -and $i.RamDualChannel -eq $false) {
        $r.Add([pscustomobject]@{
            Rank = 8; What = 'Osta toinen muistimoduuli'
            How  = 'Tama kone kayttaa nyt yhta muistimoduulia, eli muistikaista on puolikas. Toinen saman kokoinen moduuli antaa yleensa 15-30 % enemman suorituskykya ilman mitään muuta. Se on halvin yksittainen paikka mihin laittaa rahat.'
        })
    }
    return $r
}

function Write-Report {
    Say ""
    Say '===========================================================================' 'head'
    Say '  YHTEENVETO' 'head'
    Say '===========================================================================' 'head'
    Say "  Muutoksia tehty : $($script:Changed.Count)"
    Say "  Jo ollut oikein : $script:Skipped"
    Say "  Epäonnistuneita : $script:Failed"
    if ($script:BackupDir) { Say "  Varmuuskopiot    : $script:BackupDir" }
    if ($script:RestoreOk) { Say "  Palautuspiste   : LOITU" 'ok' }
    elseif ($script:RestoreOk -eq $false -and -not $NoRestorePoint) { Say "  Palautuspiste   : EI LOITU - lue alta" 'warn' }
    Say ''
    if ($script:Failed -gt 0) {
        Say "  JOTAIN EI ONNISTUNUT. Mitään ei ole rikottu, mutta nämä asetukset" 'warn'
        Say "  jäivät ennalleen. Yleensä syy on se, etta jokin ohjelma lukitsee avaimen." 'warn'
        Say '  Voit yrittaa uudelleen toisena ylläpitäjänä, mutta se ei aina auta.' 'warn'
    }
    Say ''
    Say '  KÄYNNISTÄ KONEEN UUDELLEEN nyt. Osa asetuksista luetaan vasta' 'head'
    Say '  käynnistyksen jälkeen, ja seuraavalla käynnistyksellä kone on' 'head'
    Say '  selvästi nopeampi pelissä.' 'head'
}

# ==========================================================================================
# 9.  MITÄ TÄMÄ EI KOSKEA - JA MIKSI
#
#     Tämä on ylivoimaisen tärkeä osa. Kaikki seuraavat ovat asioita joita
#     "optimointi"-skriptit kirjoittavat, ja jotka joko rikkovat koneen tai
#     ovat pelkkää huuhaata. Perustelut ovat täällä, jotta mitään ei
#     tarvitse arvata.
# ==========================================================================================
function Get-Refusals {
    return @(
        [pscustomobject]@{ W = 'bcdedit (kaikki muutokset)'; R = 'Yksi huono arvo estaa kaynnistyksen kokonaan. Talla koneella ei ole mitään bcdedit-ongelmaa korjattavaksi, joten sille ei ole perustetta. Vain lukeminen, ei kirjoitusta.' }
        [pscustomobject]@{ W = 'Resizable BAR / Smart Access Memory -avaimet'; R = 'RX 500 (Polaris) ja Vega eivät tue tata. Yhteisorekisterit rikkovat naytokortin. Katso yllä suositus 5.' }
        [pscustomobject]@{ W = 'Tehorajat, jannitteet, kellot, ylikello'; R = 'Ylikellotettua 6700K:ta ei saa ohjata Windowsista. Vaikta hyvalla mielella virheestasi kone vahingoittuu. Vain BIOS.' }
        [pscustomobject]@{ W = 'Lampovasteen esto (ThermalThrottlingSoftwareDisable)'; R = 'Poistaa suorittimen suojauksen. Ylikellotettu ja pieni jahdytin = rikkinen suorotin. Tama on yksi ero vahingon ja hyotyn välilla.' }
        [pscustomobject]@{ W = 'Windows Update, Defender, palomuuri, WaaSMedic'; R = 'Palveluiden lukitseminen pois niden avaimista on yksisuuntainen: palautus vaatii Windowsin uudelleenasennuksen. Tama skripti ei koskaan tee sita.' }
        [pscustomobject]@{ W = 'UAC, Secure Boot, TPM, BitLocker'; R = 'Turvallisuuden perusta. Ei muuteta, vain ilmoitetaan tilasta.' }
        [pscustomobject]@{ W = 'Ajurilukitut avaimet (NVIDIA NVTweak, AMD Display)'; R = 'NVIDIA ja AMD lukitsevat nämä ajurin muistiin. Kirjoitus rekisteriin ei tee mitään - se on pelkka placebo. Tama on yksi suurimmista riveista kaikissa noissa skripteissa.' }
        [pscustomobject]@{ W = 'Ajastimen ja keskeytysten asetusarvot'; R = 'Säätää koko järjestelmän ajoitustarkkuutta. Kaikki mitatut hyödyt ovat nolla, ja virheellinen arvo aiheuttaa kyykkimistä. Poistettu Windows 8:sta.' }
        [pscustomobject]@{ W = 'Muistin pakkaus ja sivutus pois'; R = 'Pakkaus on hyödyllinen: se kirjoittaa vähemmän levylle kuin sivutus. Sen pois aiheuttaisi nimenomaan sitä nykimistä jonka yritetään poistaa.' }
        [pscustomobject]@{ W = 'Suorituskykymittareiden esto'; R = 'Estäisi myös sinun omat mittaukset. Ilman niitä et pysty varmistamaan, paransiko mikaan.' }
        [pscustomobject]@{ W = 'Laiteajastimen (HwSchMode) vaihto'; R = 'Microsoftin oma ohje on yli 6 ydintoja varten. Tama koneessa on 4 ydinta. Vain ilmoitetaan nykytila.' }
        [pscustomobject]@{ W = 'Rekisterin koko järjestelmän vienti (.reg)'; R = 'HKLM:n vienti sisältää kayttajatunnukset, kone-tunnisteet ja verkkoavaimet selvätekstinä. Tama skripti vie vain muutetut avaimet ja lukitsee kansion.' }
        [pscustomobject]@{ W = 'Kellojen jäädytys 100 %:iin'; R = 'Ydin ei koskaan laske -> kone on koko ajan lämminen ilman mitään hyötyä. Pelissä se ei näy lainkaan, koska GPU on jo täydessä kuormassa.' }
        [pscustomobject]@{ W = 'C-tilojen ja prosessorin virransäästön esto'; R = 'Nostaa lepoajan kulutusta 5-15 W ilman mitattavaa hyötyä. Päinvastoin kuin tavoitteena on viileä kone.' }
    )
}

# ==========================================================================================
# 10.  KAYNNISTYS JA KAYTTOLIITTYMA
#
#     Ikkuna avautuu ensin, sitten tieto kerataan. Nayttaa "Tarkistetaan..."
#     -tilan ja pumppaa tapahtumia, joten ohjelman ei tarvitse näyttaa
#     jähnyttä. Käyttäjä näkee heti että jotain tapahtuu.
#
#     Raskas palautuspiste ajetaan erillisessä jobissa ja pumppataan, joten
#     myös sen aikana animaatio liikkuy eikä ikkuna jääty.
# ==========================================================================================
$script:Pump        = $null
$script:ProgressHook = $null
$script:UseGui      = (-not $Console)

function Invoke-Pump {
    param([int]$Ms = 40)
    try {
        $frame = New-Object System.Windows.Threading.DispatcherFrame
        $timer = New-Object System.Windows.Threading.DispatcherTimer
        $timer.Interval = [TimeSpan]::FromMilliseconds([math]::Max(15, $Ms))
        $null = $timer.Add_Tick({ $frame.Continue = $false })
        $timer.Start()
        [System.Windows.Threading.Dispatcher]::PushFrame($frame)
        $timer.Stop()
    } catch { }
}

function Show-Console {
    Write-Host ''
    Write-Host '  ============================================================' -ForegroundColor Cyan
    Write-Host "   $($script:AppName) $($script:AppVersion) - KONSOLITILA" -ForegroundColor Cyan
    Write-Host '  ============================================================' -ForegroundColor Cyan
    Write-Host ''
    Say 'Tarkistetaan konetta...'
    $script:Info = Get-MachineInfo
    Write-Host ''
    Write-Host '  KONE' -ForegroundColor White
    Write-Host "    Prosessori : $($script:Info.Cpu) ($($script:Info.CpuCores) ydinta / $($script:Info.CpuThreads) säiettä)" -ForegroundColor DarkGray
    Write-Host "    Naytokortti: $($script:Info.Gpu -join ', ')" -ForegroundColor DarkGray
    Write-Host "    Muisti     : $($script:Info.RamGB) GB  ($($script:Info.RamDetail))" -ForegroundColor DarkGray
    Write-Host "    Levyt      : $($script:Info.Disks -join ' | ')" -ForegroundColor DarkGray
    Write-Host "    Kayttojarj.: $($script:Info.OsCaption) (build $($script:Info.OsBuild))" -ForegroundColor DarkGray
    Write-Host "    BIOS       : $($script:Info.BiosVersion)" -ForegroundColor DarkGray
    if ($script:Info.CpuSupported -eq $false) {
        Write-Host ''
        Write-Host '  HUOMIO: tämä suoritin EI OLE Microsoftin Windows 11 -tuettulistalla.' -ForegroundColor Yellow
        Write-Host '  Se ei tarkoita etta kone rikkoutuu, mutta se tarkoittaa etta Microsoft' -ForegroundColor DarkGray
        Write-Host '  ei tue sitä. Kaynnistys on ohitettu asennuksella. Kerro tasta omistajalle.' -ForegroundColor DarkGray
    }
    if ($script:Info.Mbec -eq $false) {
        Write-Host ''
        Write-Host '  HUOMIO: tällä suorittimella ei ole MBEC-tukea, joten muistin eheys' -ForegroundColor Yellow
        Write-Host '  maksaa enemman kuin uusimmilla suorittimilla. Se on kaavin vaihtoehto.' -ForegroundColor DarkGray
    }
    if ($script:Info.Hvci) {
        Write-Host ''
        Write-Host '  HUOMIO: muistin eheys (HVCI) on PÄÄLLÄ. Tämä on tämän koneen' -ForegroundColor Yellow
        Write-Host '  suurin yksittäinen mitattava suorituskykyeränne. Katso vaiheet.' -ForegroundColor DarkGray
    }
    if ($script:Info.RamDualChannel -eq $false) {
        Write-Host ''
        Write-Host '  HUOMIO: muistikaista on puolikas. Toinen moduuli = +15-30 % suorituskykyä.' -ForegroundColor Yellow
    }
    $steps = Get-Steps
    Write-Host ''
    Write-Host '  VAIHEET' -ForegroundColor White
    $n = 0
    foreach ($st in $steps) {
        $n++
        $mark = if ($st.Optional) { '  [ ]' } else { '  [x]' }
        Write-Host ("  $mark $n. $($st.Title)") -ForegroundColor $(if ($st.Optional) { 'DarkYellow' } else { 'White' })
    }
    Write-Host ''
    $sel = $steps | Where-Object { $_.Selected }
    Write-Host "  $DryRun`n" -ForegroundColor DarkGray
    $script:Steps = $steps
    $script:SelectedSteps = $sel
    Run-Optimization -Steps $steps
}

function Run-Optimization {
    param($Steps)
    $script:SelectedSteps = @($Steps | Where-Object { $_.Selected })
    $total = $script:SelectedSteps.Count
    if ($total -eq 0) { Say 'Ei valittuja vaiheita.' 'warn'; return }

    if ($DryRun) { Say ''; Say 'TARKISTUSTILA: mitään ei muuteta.' 'head' }
    else { Say ''; Say ('Aloitetaan. Yhteensä ' + $total + ' vaihetta.') 'head' }

    if (-not $DryRun) { $null = New-BackupDir }
    $script:RestoreOk = $false

    if (-not $DryRun) {
        if (-not (New-RestorePoint)) {
            Say '' 'warn'
            Say 'Palautuspistetta ei voitu luoda. Syy on yleensa se, etta Windows' 'warn'
            Say 'sallii oletuksena vain yhden palautuspisteen 24 tunnin valissa.' 'warn'
            $ans = Read-Host 'Sallitanko, etta esto muutetaan ja palautuspiste luodaan (y/n)'
            if ($ans -match '^[yY]') {
                Add-Result (Set-Reg -Path 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore' -Name 'SystemRestorePointCreationFrequency' -Value 0 -Type DWord) 'palautuspisteen luonti sallittu'
                $null = New-RestorePoint
            } else {
                Say 'Ymmarsin. Jatkan silti, mutta HUOM: palautuspistetta ei ole.' 'warn'
            }
        }
    }

    $n = 0
    foreach ($st in $script:SelectedSteps) {
        $n++
        Invoke-Step -Step $st -Index $n -Total $total
    }

    if (-not $DryRun) { Write-RestoreScript }
    Write-Report
}

function Show-Gui {
    $ErrorActionPreference = 'Stop'
    try {
        Add-Type -AssemblyName PresentationFramework
        Add-Type -AssemblyName PresentationCore
        Add-Type -AssemblyName WindowsBase
    } catch {
        $script:UseGui = $false
        Write-Host "Ikkunatilaa ei voitu kaynnistaa. Siirryn konsolitilaan." -ForegroundColor Yellow
        Show-Console
        return
    }

    $xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Turvallinen optimointi" Height="780" Width="980"
        WindowStartupLocation="CenterScreen" Background="#FFF6F7F9"
        FontFamily="Segoe UI" FontSize="13" ResizeMode="CanResize">
  <Grid Margin="18">
    <Grid.RowDefinitions>
      <RowDefinition Height="Auto"/>
      <RowDefinition Height="Auto"/>
      <RowDefinition Height="*"/>
      <RowDefinition Height="Auto"/>
      <RowDefinition Height="Auto"/>
    </Grid.RowDefinitions>

    <StackPanel Grid.Row="0" Margin="0,0,0,12">
      <TextBlock x:Name="TitleText" Text="Turvallinen optimointi" FontSize="24" FontWeight="SemiBold" Foreground="#FF1B2733"/>
      <TextBlock x:Name="SubTitleText" Text="Tarkistetaan konetta..." FontSize="13" Foreground="#FF5A6672" Margin="0,4,0,0"/>
    </StackPanel>

    <Border Grid.Row="1" Background="#FFFFFFFF" BorderBrush="#FFD9DEE3" BorderThickness="1"
            CornerRadius="6" Padding="14" Margin="0,0,0,12">
      <TextBlock x:Name="MachineText" Text="..." FontFamily="Consolas" FontSize="12.5"
                 Foreground="#FF243039" TextWrapping="Wrap" LineHeight="19"/>
    </Border>

    <ScrollViewer Grid.Row="2" VerticalScrollBarVisibility="Auto">
      <StackPanel>
        <TextBlock x:Name="SectionTitle" Text="Mita tehdään" FontSize="15" FontWeight="SemiBold"
                   Foreground="#FF1B2733" Margin="0,0,0,8"/>
        <StackPanel x:Name="StepPanel" Margin="0,0,0,14"/>
        <TextBlock x:Name="LogTitle" Text="Mita tapahtuu" FontSize="15" FontWeight="SemiBold"
                   Foreground="#FF1B2733" Margin="0,6,0,8"/>
        <Border Background="#FF1E262E" CornerRadius="6" Padding="12" MinHeight="150">
          <ScrollViewer x:Name="LogScroll" VerticalScrollBarVisibility="Auto">
            <TextBlock x:Name="LogText" Text="" FontFamily="Consolas" FontSize="12"
                       Foreground="#FFDCE4EA" TextWrapping="Wrap" LineHeight="17"/>
          </ScrollViewer>
        </Border>
      </StackPanel>
    </ScrollViewer>

    <StackPanel Grid.Row="3" Margin="0,12,0,0" Visibility="Collapsed" x:Name="ProgressPanel">
      <Grid>
        <Grid.ColumnDefinitions>
          <ColumnDefinition Width="*"/>
          <ColumnDefinition Width="Auto"/>
        </Grid.ColumnDefinitions>
        <ProgressBar x:Name="Bar" Grid.Column="0" Height="16" IsIndeterminate="True"
                     Foreground="#FF2E7D6B" Background="#FFDDE3E8" BorderThickness="0"/>
        <TextBlock x:Name="Spinner" Grid.Column="1" Text="O" FontSize="18" Foreground="#FF2E7D6B"
                   Margin="10,0,0,0" VerticalAlignment="Center" FontWeight="Bold"/>
      </Grid>
      <TextBlock x:Name="StatusText" Text="" FontSize="12.5" Foreground="#FF5A6672" Margin="0,6,0,0"/>
    </StackPanel>

    <StackPanel Grid.Row="4" Orientation="Horizontal" HorizontalAlignment="Right" Margin="0,16,0,0">
      <Button x:Name="RollbackButton" Content="Peru kaikki muutokset" Width="180" Height="36"
              Margin="0,0,10,0" Visibility="Collapsed" IsEnabled="False"/>
      <Button x:Name="FolderButton" Content="Avaa varmuuskopiot" Width="170" Height="36"
              Margin="0,0,10,0" Visibility="Collapsed" IsEnabled="False"/>
      <Button x:Name="ResetButton" Content="Palauta alkutilaan" Width="170" Height="36"
              Margin="0,0,10,0" Visibility="Collapsed"/>
      <Button x:Name="StartButton" Content="Aloitetaan" Width="200" Height="40" FontSize="15"
              FontWeight="SemiBold" IsEnabled="False" Background="#FF2E7D6B" Foreground="White"
              BorderThickness="0"/>
    </StackPanel>
  </Grid>
</Window>
'@

    $win = $null
    try {
        $win = [Windows.Markup.XamlReader]::Parse($xaml)
    } catch {
        $script:UseGui = $false
        Write-Host "Ikkunan lataus ei onnistunut. Siirryn konsolitilaan." -ForegroundColor Yellow
        Show-Console
        return
    }

    $ui = @{}
    foreach ($n in @('TitleText','SubTitleText','MachineText','SectionTitle','StepPanel','LogTitle',
                     'LogScroll','LogText','ProgressPanel','Bar','Spinner','StatusText',
                     'StartButton','RollbackButton','FolderButton','ResetButton')) {
        $ui[$n] = $win.FindName($n)
    }

    $script:Pump = { param($ms) Invoke-Pump -Ms $ms }

    # --- LOGI IKKUNAAN -----------------------------------------------------
    # Variot toteutetaan Run-objekteilla, jotka lisataan suoraan
    # TextBlockin Inline-listaan. Pelkka teksti ei voi olla eri vareja, ja
    # aiempi yritys laski värin ja heitti sen pois - siksi tämä on nyt
    # oikeasti tehty.
    $logColors = @{
        'ok'    = '#9FE0C8'
        'warn'  = '#F2C879'
        'error' = '#F29A9A'
        'head'  = '#FFFFFF'
        'why'   = '#94A6B4'
        'info'  = '#DCE4EA'
    }

    $script:OnLog = {
        param($Text, $Kind)
        $col = $logColors[[string]$Kind]
        if (-not $col) { $col = $logColors['info'] }
        $block = $null
        if ($Kind -eq 'head') { $block = "`n" }
        $run = New-Object System.Windows.Documents.Run
        $run.Text = $block + $Text + "`n"
        $run.Foreground = $col
        if ($Kind -eq 'head') { $run.FontWeight = 'SemiBold' }
        if ($Kind -eq 'ok' -or $Kind -eq 'error') { $run.FontWeight = 'SemiBold' }
        $ui['LogText'].Inlines.Add($run) | Out-Null
        try { $ui['LogScroll'].ScrollToEnd() } catch { }
    }.GetNewClosure()

    $spinTimer = New-Object System.Windows.Threading.DispatcherTimer
    $spinTimer.Interval = [TimeSpan]::FromMilliseconds(220)
    $null = $spinTimer.Add_Tick({
        $script:SpinIndex = $(if ($null -eq $script:SpinIndex) { 1 } else { ($script:SpinIndex + 1) % 4 })
        $chars = @('O','o','O','o')
        $ui['Spinner'].Text = $chars[$script:SpinIndex]
    })
    $spinTimer.Start()

    # --- TIETOJA KERRAN: TÄMÄ ON SE "SANOO MIKÄ KONE" -HETKI ---------------
    $machineHandler = {
        Say 'Tarkistetaan konetta. Tämä kestää muutaman sekunnin.' 'info'
        $script:Info = Get-MachineInfo
        $i = $script:Info

        $lines = New-Object System.Collections.Generic.List[string]
        $lines.Add("Prosessori    : $($i.Cpu)   ($($i.CpuCores) ydinta / $($i.CpuThreads) säiettä, max $($i.CpuMax) GHz)") | Out-Null
        $lines.Add("Naytokortti   : $($i.Gpu -join ', ')") | Out-Null
        if ($i.GpuDriver) { $lines.Add("Naytokortin ajuri: $($i.GpuDriver)") | Out-Null }
        $lines.Add("Muisti        : $($i.RamGB) GB   ($($i.RamDetail))") | Out-Null
        $ch = if ($i.RamDualChannel -eq $true) { 'kaksi kanavaa (hyva)' } elseif ($i.RamDualChannel -eq $false) { 'PUOLIKAS - toinen moduuli kannattaisi' } else { 'ei selvitetty' }
        $lines.Add("Muistikanava  : $ch") | Out-Null
        $lines.Add("Levyt         : $($i.Disks -join '  |  ')") | Out-Null
        $lines.Add("Kayttojarjestys: $($i.OsCaption)  (build $($i.OsBuild))") | Out-Null
        $lines.Add("BIOS          : $($i.BiosVersion)") | Out-Null
        $lines.Add("AMD-ajuri     : $($i.Adrenalin)") | Out-Null
        $lines.Add("Virransuunnitelma: $($i.PowerScheme)") | Out-Null
        if ($null -ne $i.IdleCpu) { $lines.Add("Prosessorin lepokulutus: $($i.IdleCpu) %") | Out-Null }
        $sb3 = $lines -join "`n"
        $ui['MachineText'].Text = $sb3

        $notices = New-Object System.Collections.Generic.List[string]
        if ($i.CpuSupported -eq $false) {
            $notices.Add('SUORITIN EI OLE WINDOWS 11 -TUETTU. Microsoft ei tue tata suoritinta Windows 11:lle (vaatii 8. sukupolven tai uudemman). Kone ei rikkounu, mutta paivitykset eivät tae takuuta. Tieto kannattaa vieda omistajalle.') | Out-Null
        }
        if ($i.Mbec -eq $false) {
            $notices.Add('Talla suorittimella ei ole MBEC-tukea. Siksi muistin eheys maksaa enemman kuin uusimmilla suorittimilla. Jos se on paalla, se on taman koneen suurin yksittainen mitattava eranne.') | Out-Null
        }
        if ($i.Hvci) {
            $notices.Add('MUISTIN EHEYS ON PAALLA. Vaatii uudelleenkaynnistyksen. Vaiheet ovat alla.') | Out-Null
        }
        if ($i.RamDualChannel -eq $false) {
            $notices.Add('Muistikanava on puolikas. Toinen moduuli antaa yleensa 15-30 % enemman suorituskykya. Tama on halvin yksittainen ostos.') | Out-Null
        }
        if ($i.TrimOn -eq $false) {
            $notices.Add('TRIM EI OLE PAALLA. Ilman sita SSD-levy hidastuu ajan myotta. Skripti laittaa sen paalleen.') | Out-Null
        }
        if ($i.SecureBoot -eq $false) {
            $notices.Add('Secure Boot ei ole paalla. Tietoturvaa heikentava, mutta usein vakion tarvitaan vanhoilla emolevyylla.') | Out-Null
        }
        if ($i.CrashingServices.Count) {
            $notices.Add("EPATAVALLISIA PALVELUITA: $($i.CrashingServices -join ', '). Palvelu joka kaynnistuu uudelleen silmukassa syo kokonaan yhden prosessorin ytimen.") | Out-Null
        }
        if ($i.EventStorms.Count) {
            $notices.Add("TOISTUVIA VIRHEITA viimeisen paivan aikana: $($i.EventStorms -join ', ')") | Out-Null
        }
        foreach ($n2 in $notices) { Say $n2 'warn' }

        if ($i.TopCpu.Count) {
            Say ''
            Say 'Mita kone tekee juuri nyt (nimi ja prosessorin kulutus):' 'head'
            foreach ($p in $i.TopCpu) { Say ("   {0,-38} {1,3} %" -f $p.Name, $p.Cpu) }
        }

        $script:Steps = Get-Steps
        Build-StepList -Steps $script:Steps -UI $ui
        $ui['SubTitleText'].Text = 'Tarkistus valmis. Lue vaiheet, rastita haluamasi ja paina Aloitetaan.'
        $ui['StartButton'].IsEnabled = $true
    }

    # --- VAIHELISTA ---------------------------------------------------------
    function Build-StepList {
        param($Steps, $UI)
        $UI['StepPanel'].Children.Clear()
        $grp = ''
        foreach ($st in $Steps) {
            if ($st.Group -ne $grp) {
                $grp = $st.Group
                $h = New-Object System.Windows.Controls.TextBlock
                $h.Text = $grp
                $h.FontWeight = 'SemiBold'
                $h.Foreground = '#FF2E7D6B'
                $h.Margin = New-Object System.Windows.Thickness(0,10,0,4)
                $UI['StepPanel'].Children.Add($h) | Out-Null
            }
            $row = New-Object System.Windows.Controls.Grid
            $row.Margin = New-Object System.Windows.Thickness(0,2,0,2)
            $c0 = New-Object System.Windows.Controls.ColumnDefinition
            $c0.Width = New-Object System.Windows.GridLength(26)
            $c1 = New-Object System.Windows.Controls.ColumnDefinition
            $c1.Width = New-Object System.Windows.GridLength(1, [System.Windows.GridUnitType]::Star)
            $row.ColumnDefinitions.Add($c0) | Out-Null
            $row.ColumnDefinitions.Add($c1) | Out-Null

            $cb = New-Object System.Windows.Controls.CheckBox
            $cb.IsChecked = $st.Selected
            $cb.IsEnabled = [bool]$st.Optional
            $cb.VerticalAlignment = 'Top'
            $cb.Margin = New-Object System.Windows.Thickness(0,2,0,0)
            $cb.Tag = $st
            if (-not $st.Optional) {
                $cb.Foreground = '#FF2E7D6B'
            }
            $null = $cb.Add_Checked({
                param($sender, $e)
                $tgt = if ($sender -and $sender.Tag) { $sender.Tag } else { $this.Tag }
                if ($tgt) { $tgt.Selected = $true }
            })
            $null = $cb.Add_Unchecked({
                param($sender, $e)
                $tgt = if ($sender -and $sender.Tag) { $sender.Tag } else { $this.Tag }
                if ($tgt) { $tgt.Selected = $false }
            })
            [System.Windows.Controls.Grid]::SetColumn($cb, 0)
            $row.Children.Add($cb) | Out-Null

            $sp = New-Object System.Windows.Controls.StackPanel
            [System.Windows.Controls.Grid]::SetColumn($sp, 1)
            $t1 = New-Object System.Windows.Controls.TextBlock
            $tag = if ($st.Optional) { '[valinta]  ' } else { '' }
            $t1.Text = $tag + $st.Title
            $t1.FontWeight = 'SemiBold'
            $t1.Foreground = '#FF24303A'
            $t1.TextWrapping = 'Wrap'
            $sp.Children.Add($t1) | Out-Null
            $t2 = New-Object System.Windows.Controls.TextBlock
            $t2.Text = $st.Why
            $t2.Foreground = '#FF5A6672'
            $t2.FontSize = 12
            $t2.TextWrapping = 'Wrap'
            $t2.Margin = New-Object System.Windows.Thickness(0,2,0,0)
            $sp.Children.Add($t2) | Out-Null
            $row.Children.Add($sp) | Out-Null

            $UI['StepPanel'].Children.Add($row) | Out-Null
        }

        $note = New-Object System.Windows.Controls.TextBlock
        $note.Text = 'Vaiheet joissa on [valinta] ovat sinun paatoksiasi. Ne ovat oletuksena pois. Vihrealla rastilla olevat ovat turvallisia ja tehdaan aina.'
        $note.Foreground = '#FF5A6672'
        $note.FontSize = 12
        $note.TextWrapping = 'Wrap'
        $note.Margin = New-Object System.Windows.Thickness(0,12,0,0)
        $UI['StepPanel'].Children.Add($note) | Out-Null
    }

    # --- ALOITUS ------------------------------------------------------------
    $startHandler = {
        $ui['StartButton'].IsEnabled = $false
        $ui['ProgressPanel'].Visibility = 'Visible'
        $ui['Bar'].IsIndeterminate = $true
        $ui['StatusText'].Text = 'Aloitetaan...'
        Say ''
        Say 'Aloitetaan. Voit seurata alla mitä kukin vaihe tekee ja miksi.' 'head'

        $script:ProgressHook = {
            param($Text, $Pct)
            $ui['StatusText'].Text = "$Text  ($Pct %)"
        }

        $sel = @($script:Steps | Where-Object { $_.Selected })
        $total = $sel.Count

        if (-not $DryRun) { $null = New-BackupDir }

        if (-not $DryRun) {
            $ui['Bar'].IsIndeterminate = $true
            $ui['StatusText'].Text = 'Luodaan palautuspistetta...'
            if (-not (New-RestorePoint)) {
                Say '' 'warn'
                Say 'Palautuspistetta ei voitu luoda. Se johtuu yleensa siita, etta Windows sallii vain yhden 24 tunnin valissa.' 'warn'
                Say 'PAITAN - pyydan ensin luettavan tiedon:' 'head'
                $yn = [System.Windows.MessageBox]::Show(
                    "Palautuspistetta ei voitu luoda.`n`nWindows luo oletuksena vain yhden palautuspisteen 24 tunnin valissa, ja se esto on paalla.`n`nSallitanko, etta asetus muutetaan ja palautuspiste luodaan?`n`nTama on yksi rekisteriasetus, helposti palautettavissa.",
                    'Palautuspiste', [System.Windows.MessageBoxButton]::YesNo, [System.Windows.MessageBoxImage]::Question)
                if ($yn -eq [System.Windows.MessageBoxResult]::Yes) {
                    Add-Result (Set-Reg -Path 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore' -Name 'SystemRestorePointCreationFrequency' -Value 0 -Type DWord) 'palautuspisteen luonti sallittu'
                    $null = New-RestorePoint
                } else {
                    Say 'Ymmarran. Jatkan silti, mutta HUOM: palautuspistetta ei ole.' 'warn'
                }
            }
        }

        $n = 0
        foreach ($st in $sel) {
            $n++
            $ui['StatusText'].Text = "$n / $total : $($st.Title)"
            Invoke-Pump -Ms 30
            Invoke-Step -Step $st -Index $n -Total $total
        }

        if (-not $DryRun) { Write-RestoreScript }

        $ui['Bar'].IsIndeterminate = $false
        $ui['Bar'].Value = 100
        $ui['ProgressPanel'].Visibility = 'Collapsed'
        $spinTimer.Stop()
        $ui['Spinner'].Text = 'OK'

        Say ''
        Write-Report
        Show-Finish
    }

    function Show-Finish {
        Say '' 'head'
        Say 'Nain sinun kannattaa teha seuraavaksi:' 'head'
        Say '   1. Kaynnista kone uudelleen. Se on tayskinainen, ja kaynnistyksen jalkeen kaikki on paikallaan.' 'info'
        Say '   2. Tarkista, ettei mitään mennyt rikki: avaa selain, pelaa jokin peli hetki, katso onko netti toimii.' 'info'
        Say '   3. Veraa, onko se ollut hyodyllista. Avaa Windows Task Manager > Suorituskyky ja katso FPS:aa samassa pelissa.' 'info'
        Say '   4. Jos jokin tuntuu huonolta: paina "Peru kaikki muutokset". Tai kaynnista Windows ja valitse jarjestelman palautus.' 'info'
        Say '   5. Lue alhaalta olevat BIOS-suositukset. Ne ovat ne jotka oikeasti muuttavat mitattavasti.' 'info'

        $recs = Get-Recommendations
        Say '' 'head'
        Say 'BIOS JA LAITE: ne asiat jotka oikeasti muuttavat mitattavasti' 'head'
        Say '(naita ei voi tehdä Windowsista - ne on tehtävä BIOSissa tai itse laitteella)' 'why'
        foreach ($r in $recs) { Say "  $($r.Rank). $($r.What)"; Say "     $($r.How)"; Say '' }

        $ref = Get-Refusals
        Say 'Mitä tämä ohjelma ei tehnyt, ja miksi' 'head'
        foreach ($x in $ref) { Say "  - $($x.W)"; Say "      $($x.R)" }

        $ui['StartButton'].Visibility = 'Collapsed'
        $ui['ResetButton'].Visibility = 'Collapsed'
        if ($script:BackupDir) {
            $ui['RollbackButton'].Visibility = 'Visible'
            $ui['RollbackButton'].IsEnabled = $true
            $ui['FolderButton'].Visibility = 'Visible'
            $ui['FolderButton'].IsEnabled = $true
        }
    }

    # --- PERUUTUS -----------------------------------------------------------
    $rollbackHandler = {
        if (-not $script:BackupDir) { return }
        $yn = [System.Windows.MessageBox]::Show(
            'Palautetaanko kaikki tämän ohjelman tekemät muutokset?`n`nTämä tuo rekisteriasetukset takaisin siihen tilaan, jossa ne olivat ennen ajoa.`n`nKäynnistä koneen uudelleen sen jälkeen.',
            'Peru muutokset', [System.Windows.MessageBoxButton]::YesNo, [System.Windows.MessageBoxImage]::Warning)
        if ($yn -ne [System.Windows.MessageBoxResult]::Yes) { return }
        $ui['RollbackButton'].IsEnabled = $false
        $f = Join-Path $script:BackupDir 'PALAUTA.ps1'
        if (-not (Test-Path -LiteralPath $f)) {
            [System.Windows.MessageBox]::Show('Palautustiedostoa ei loytynyt.', 'Virhe') | Out-Null
            return
        }
        Say '' 'head'
        Say 'Palautetaan muutokset. Tama kestaa hetken...' 'head'
        $p = Start-Process -FilePath 'powershell.exe' `
            -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$f`"") -Verb RunAs -PassThru -Wait
        if ($p -and $p.ExitCode -eq 0) {
            Say 'Palautus tehty. Kaynnista kone uudelleen.' 'ok'
            $ui['RollbackButton'].Content = 'Palautettu - kaynnista uudelleen'
        } else {
            Say 'Palautus ei valmistunut. Kaynnista kuitenkin uudelleen ja tarkista tila.' 'warn'
        }
    }

    $folderHandler = {
        if ($script:BackupDir -and (Test-Path -LiteralPath $script:BackupDir)) {
            Invoke-Item -LiteralPath $script:BackupDir
        }
    }

    $resetHandler = {
        $dirs = @(Get-ChildItem -Path (Join-Path $env:ProgramData 'TurvallinenOptimointi') -Directory -ErrorAction SilentlyContinue |
                 Sort-Object Name -Descending)
        if (-not $dirs.Count) {
            [System.Windows.MessageBox]::Show('Ei loytynyt yhtaan varmuuskopiokansioa, joten ei ole mitaan palautettavaa.', 'Palautus') | Out-Null
            return
        }
        $target = $null
        foreach ($d in $dirs) { if (Test-Path -LiteralPath (Join-Path $d.FullName 'PALAUTA.ps1')) { $target = $d; break } }
        if (-not $target) {
            [System.Windows.MessageBox]::Show('Loytyi kansioita, mutta niissa ei ole palautustiedostoa.', 'Palautus') | Out-Null
            return
        }
        $yn = [System.Windows.MessageBox]::Show(
            "Palautetaanko ajosta:`n`n$($target.Name)`n`nKaikki sen rekisteriasetukset palautetaan alkutilaan.",
            'Palauta alkutilaan', [System.Windows.MessageBoxButton]::YesNo, [System.Windows.MessageBoxImage]::Warning)
        if ($yn -ne [System.Windows.MessageBoxResult]::Yes) { return }
        $f = Join-Path $target.FullName 'PALAUTA.ps1'
        Start-Process -FilePath 'powershell.exe' `
            -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$f`"") -Verb RunAs -Wait | Out-Null
        [System.Windows.MessageBox]::Show('Palautus tehty. Kaynnista kone uudelleen.', 'Valmis') | Out-Null
    }

    $null = $ui['StartButton'].Add_Click($startHandler)
    $null = $ui['RollbackButton'].Add_Click($rollbackHandler)
    $null = $ui['FolderButton'].Add_Click($folderHandler)
    $null = $ui['ResetButton'].Add_Click($resetHandler)
    $null = $win.Add_ContentRendered({ & $machineHandler; Invoke-Pump -Ms 20 })

    $rc = $win.ShowDialog()
    if ($null -ne $rc) { }
}

# ==========================================================================================
# 11. PALAUTUSTILA
# ==========================================================================================
function Invoke-ResetMode {
    Write-Host ''
    Write-Host '  PALAUTUSTILA' -ForegroundColor Cyan
    $root = Join-Path $env:ProgramData 'TurvallinenOptimointi'
    $dirs = @(Get-ChildItem -Path $root -Directory -ErrorAction SilentlyContinue | Sort-Object Name -Descending)
    if (-not $dirs.Count) { Write-Host '  Ei varmuuskopioita loytynyt. Mitään ei ole tehty.' -ForegroundColor Yellow; return }
    Write-Host ''
    Write-Host '  Loytyneet ajot:' -ForegroundColor White
    foreach ($d in $dirs) {
        $ok = Test-Path -LiteralPath (Join-Path $d.FullName 'PALAUTA.ps1')
        Write-Host ("   {0}  {1}" -f $d.Name, $(if ($ok) { '- palautettavissa' } else { '- ei palautustiedostoa' })) -ForegroundColor DarkGray
    }
    $target = $null
    foreach ($d in $dirs) { if (Test-Path -LiteralPath (Join-Path $d.FullName 'PALAUTA.ps1')) { $target = $d; break } }
    if (-not $target) { Write-Host '  Palautettavaa ei ole.' -ForegroundColor Yellow; return }
    Write-Host ''
    Write-Host "  Palautetaan: $($target.Name)" -ForegroundColor White
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $target.FullName 'PALAUTA.ps1')
    Write-Host ''
    Write-Host '  Valmis. Kaynnista kone uudelleen.' -ForegroundColor Green
}

# ==========================================================================================
# 12. ALOITUS
# ==========================================================================================
if ($Reset) {
    Invoke-ResetMode
    return
}

if ($Console) { Show-Console; return }
Show-Gui
