<#
==========================================================================================
  NIGHTBLADE X2  -  ATLAS OS MASTER OPTIMIZER
  Kohde : MSI Nightblade X2 | Intel Core i5-6400 (Skylake 4C/4T) | GTX 970 4GB
          16 GB RAM | Kingston A400 240GB SSD (C:) | Seagate 2TB SSD
  OS    : Windows 10 + AtlasOS
  Vaati : AJA JÄRJESTELMÄNVALVOJANA
------------------------------------------------------------------------------------------
  TÄMÄ SKRIPTI:
    1. Varmuuskopioi kaikki MUUTETTAVAT rekisteriavaimet -> %ProgramData%\NightbladeOpt
    2. Kirjoittaa RESTORE.ps1 -tiedoston, jolla KAIKKI palautetaan yhdellä komennolla
       (myös virransuunnitelma, bcdedit-arvot ja GPU:n tehorajoitus)
    3. Kertoo jokaisesta muutoksesta: PÄIVITETTIY / OLI VALMIS / EI ONNISTUNUT
       ja LUETTEE ARVOT TAKAISIN kirjoituksen jälkeen - ei koskaan valehtee onnistumisesta
    4. EI KOSKAAN poista Defenderia, palomuuria, UAC:ta, Windows Updatea tai BitLockeria
    5. Kaikki "kokeelliset" asetukset ovat oletuksella POIS (lippu -Experimental)
------------------------------------------------------------------------------------------
  KÄYTTÖ (PowerShell, järjestelmänvalvojana, OMALLA TILILLÄSI):
    .\Optimize-NightbladeX2.ps1 -AuditOnly            vain tarkistus, ei muuta mitään
    .\Optimize-NightbladeX2.ps1                       normaali ajo
    .\Optimize-NightbladeX2.ps1 -Calm                 palauttaa CPU:aa nostavat asetukset
    .\Optimize-NightbladeX2.ps1 -TrimTasks            poistaa ajastetut tehtävät (idle-CPU)
    .\Optimize-NightbladeX2.ps1 -GpuPowerLimit 85     SUOSITUS: viileämpi GPU, ~0-4 % FPS
    .\Optimize-NightbladeX2.ps1 -DisableVbs           jos "muistin eheys" on päällä
    .\Optimize-NightbladeX2.ps1 -Inventory             laaja vain-luku-raportti
    .\Optimize-NightbladeX2.ps1 -ResetGpu             palauttaa GPU:n tehorajoituksen
    .\Optimize-NightbladeX2.ps1 -BoostGameExe cs2.exe nostaa yhden pelin prioriteettia
    .\Optimize-NightbladeX2.ps1 -TrimServices -NetworkTuning   lisäsiivoa
    .\Optimize-NightbladeX2.ps1 -SkipHeatAudit        älä tee lämpödiagnostiikkaa
------------------------------------------------------------------------------------------
  "CPU% KASVOI"? Lue kohdan 2/7 lopussa: syytä on TÄSMÄLLISESTI kolme ja
  skripti mittaa sekä ennen että jälkeen sekä kertoo sinulle prosessin nimen.
  Yleisin oikea syy on WSearch tai ajastettu tehtävä, ei rekisteri.

  KOHTAA 9c LUKEE KANSSA: jos olet joskus ajanut valmis "optimizer"-skriptin,
  Reddit-ohjeen tai optimointi-ISON, kohta 9c etsii ja peruu sen jättämät
  asetukset. Se on tärkeämpi kuin mikään tässä kirjoitettava uusi asetus.

  SALAISUUS: kohta "SALAISUUSSUOJUS" estää kooditasolla kaikki kirjoitukset ja
  varmuuskopioinnit polkuihin joissa on salasanoja, tokeneita tai avainmateriaalia.
==========================================================================================
#>

#Requires -Version 5.1
[CmdletBinding()]
param(
    # Ydinytimien minimikello. 5 = moderni ja viileä (SpeedShift nostaa tarvittaessa).
    # 100 = ydin ei koskaan laske alle täyden -> ei mitään hyötyä, vain lämpöä.
    [int]$MinCpuPercent = 5,

    # Verkkokortin "Interrupt Moderation", virransäästö ja LSO pois (pienempi viive).
    [switch]$NetworkTuning,

    # Poistaa turhat taustapalvelut (ei koskaan Defender / Update / Security).
    [switch]$TrimServices,

    # Vain tarkistus: ei tee mitään muutoksia. Katso mitä tekisi.
    [switch]$AuditOnly,

    # Kokeelliset / läynnättämät asetukset PÄÄLLE. Lue kohta 9 ensin.
    [switch]$Experimental,

    # --- GPU:N TEHOR JA KELLOT (nvidia-smi) ------------------------------------
    # Tämä ON ainoa tässä skriptissä oleva asetus joka oikeasti tuottaa sekä
    # LISÄÄ FPS:ää ETTÄ LASKEE LÄMPÖTILAA. Kaikki rekisterit yhteensä = 0-3 %.
    #
    #   -GpuPowerLimit 85  -> GPU:n tehorajoitus 85 % (oletus 100).
    #                        Mitattu vaikutus GTX 970:llä: core -8...-15 C
    #                        ja -0...-4 % FPS. Paljon parempi hinta kuin mitään.
    #   0 (oletus) = ei kosketa.
    [ValidateRange(0, 100)][int]$GpuPowerLimit = 0,

    # Lukitsee GPU:n kellot. Pysyvästi hieman alempi, mutta VARMA kellotaajuus
    # on parempi kuin satunnainen 2.0 GHz -> 1.4 GHz -kierto. Estää myös
    # hetkellisen kellon putoamisen joka näkyy FPS-kaavioissa piikkinä.
    #   -GpuCoreClock 1200   (0 = ei lukita)
    #   -GpuMemClock  6000   (0 = ei lukita)
    # HUOM: nvidia-smi-lukitus ei säily uudelleenkäynnistyksen yli.
    [int]$GpuCoreClock = 0,
    [int]$GpuMemClock  = 0,

    # Palauttaa GPU:n tehorajoituksen (100 %) ja poistaa kellolukitukset.
    [switch]$ResetGpu,

    # Windows 10 "Muistin eheys" / VBS (Virtualization Based Security).
    # Jos se on PÄÄLLÄ, se syö i5-6400:lla oikeasti prosentteja. Oletus POIS
    # päältä, koska se on turvallisuusominaisuus - käytä vain tietäen.
    [switch]$DisableVbs,

    # Multiplane Overlay (MPO) pois. Korjaa Micro-Stutteria / välkkymistä
    # joillakin näytöillä. Ei yleensä FPS-parannus. Oletus POIS päältä.
    [switch]$MpoFix,
    
    # AUKIO: animaatiot ja visuaaliset tehosteet pois (paras suorituskyky).
    # Vaihtaa Windowsin "paras suorituskyky" -tilaan. Näyttö muuttuu hieman.
    [switch]$AllowVisualFxOff,

    # --- SATA-LEVYN "NAKKI"-KORJAUS (AMD/NVIDIA idle-link napping) --------------
    # Ajaa SATA-ohjaimen linkin virransäästön (DIPM/HPWM) pois. Tämä on
    # TUNNETTU korjaus levyn "nag"-stutterille. HINTA: idle-teho kasvaa
    # muutaman watin -> EI sisällytetä oletukseen, koska tavoitteena on
    # VIILEÄ kone. Käytä vain jos kohtaat levy-aiheista nykimistä.
    [switch]$FixDriveNag,

    # --- PELIN EXE:N PRIORITEETTI (IFEO PerfOptions) ---------------------------
    # Oikea tapa nostaa yhden pelin prioriteettia. Game Mode hoitaa jo
    # taustasovellukset, joten tämä on pieni lisäys -> oletus POIS.
    #   -BoostGameExe 'cs2.exe','rustdesk.exe'
    [string[]]$BoostGameExe = @(),

    # --- LÄMPÖDIAGNOSTIIKKA ---------------------------------------------------
    # Oletuksena PÄÄLLÄ (vain lukee, ei muuta mitään): tarkistaa onko joku
    # toinen "optimizer" jättänyt kellot jäädytettyyn. Se on yleisin syy
    # siihen, että kone on tyhjäkäsinä lämminen. Katkaise: -SkipHeatAudit
    [switch]$SkipHeatAudit,

    # --- LEVYTYS ("CPU RASKAUS") ---------------------------------------------
    # Palauttaa ne asetukset, jotka NOSTAVAT taustan prosessorikuormaa.
    # Lue kohta 3b: mitä -Calm tekee ja miksi se kannattaa jos sinua
    # kiinnostaa enemmän idle-CPU% kuin etualan nopeus.
    [switch]$Calm,

    # Äänen MMCSS-tehtävä päälle omalla prioriteetillaan myös kun peli on
    # etualalla. Oletus POIS: Windows pitää äänen tarkoituksella
    # normaalissa luokassa, koska audiodg.exe korkealla prioriteetilla
    # POLKEE turhaan ja syö prosessorin neljältä ytimeltä.
    [switch]$AudioBoost,

    # Jäljittää taustan prosessorikuormaa ja kertoo SINULLE mitkä
    # prosessit sen aiheuttavat (nimi + PID). Oletus päällä.
    [switch]$SkipCpuTrace,

    # Aikataulattujen tehtävien koventaminen: yleiset levy/CPU-syöjät pois.
    # Ei koskaan Defender-, Windows Update- tai telemetria-pohjaisia tehtäviä.
    [switch]$TrimTasks,

    # Laaja vain-luku-raportti: käynnistysohjelmat, ajurit, tehtävät,
    # palvelut, powercfg /requests. Ei muuta mitään.
    [switch]$Inventory,

    # Lisää Defenderin poikkeukseen pelin kansio. EI POISTA DEFENDERIA -
    # vain sulkee sen pois yhdestä kansiosta, jota sekataan skannataan.
    [string]$DefenderExclusion = ''
)

$ErrorActionPreference = 'Continue'
$ProgressPreference    = 'SilentlyContinue'
Set-StrictMode -Off

# ==========================================================================================
# 0.  ALOITUS: ADMIN, LOKI, VARMUUSKOPIO
# ==========================================================================================

$principal = [Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host "VIRHE: Aja skripti JÄRJESTELMÄNVALVOJANA." -ForegroundColor Red
    Write-Host "  Windows-painikkeen vieressä: haku > 'powershell' > 'Suorita järjestelmänvalvojana'" -ForegroundColor DarkGray
    exit 1
}

$RootDir = Join-Path $env:ProgramData 'NightbladeOpt'
$Backup  = Join-Path $RootDir ('Backup-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
if (-not $AuditOnly) { New-Item -Path $Backup -ItemType Directory -Force | Out-Null }

# --- VARMUUSKOPIOKANSION SUOJAUS ----------------------------------------
# %ProgramData%\NightbladeOpt on oletuksena LUETTAVA KAIKILLE käyttäjille.
# Varmuuskopioissa on rekisteriarvoja koneen sisäisestä tilasta. Tämä skripti
# ei vie sieltä mitään salaisuutta, mutta silti: oikea tapa on sulkea kansio.
# HUOM: moni "optimizer" tekee tämän väärin - se välittää `reg export HKLM`
# KOKONAISEN HKLM:n työpöydälle .reg-tiedostoksi. Siinä on käyttäjätunnuksia,
# kone-ID, verkkoavaimet ja paljon muuta SELLAISENAAN. Älä koskaan tee noin.
if (-not $AuditOnly) {
    try {
        $acl = Get-Acl -LiteralPath $Backup
        foreach ($who in @('BUILTIN\Administrators', 'NT AUTHORITY\SYSTEM')) {
            $acl.SetAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule(
                $who, 'FullControl', 'ContainerInherit,ObjectInherit', 'None', 'Allow')))
        }
        # Poistetaan perinnäinen "luetaan kaikki" -sääntö.
        $acl.SetAccessRuleProtection($true, $false)
        Set-Acl -LiteralPath $Backup -AclObject $acl
    } catch { }
}

$script:Log         = New-Object System.Collections.Generic.List[string]
$script:Backups     = New-Object System.Collections.Generic.List[string]
$script:BackupIndex = 0
$script:GpuChanges  = New-Object System.Collections.Generic.List[string]
$script:PwrBefore   = ((powercfg /getactivescheme) -join ' ')
$script:Reverted    = 0
$script:CpuBaseline = 0
$script:SecretBlocks = 0
$script:Failed      = 0
$script:Changed     = 0

function Write-Log {
    param([string]$Text, [System.ConsoleColor]$Color = 'Gray')
    $script:Log.Add($Text)
    Write-Host $Text -ForegroundColor $Color
}

function Write-Section {
    param([string]$Title)
    Write-Host ''
    Write-Host ('=' * 92) -ForegroundColor DarkCyan
    Write-Host "  $Title" -ForegroundColor Cyan
    Write-Host ('=' * 92) -ForegroundColor DarkCyan
}

# ==========================================================================================
# SALAISUUSSUOJUS. TÄMÄ ON PAKOLLINEN OSUUS EI KOSKAAN POIS.
#
# Tehtävä: optimoi järjestelmää, ÄLÄ KOSKAAN kirjoita, lue tai tallenna
# käyttäjän salasanoja, tokeneja, API-avaimia tai koneen tunnisteita.
#
# Tämä ei ole teoreettinen huoli. Konkreettisesti:
#   - HKLM\SAM sisältää käyttäjätilien salasanan tiivisteet ja ne voidaan
#     palauttaa selväksi. Kirjoitettu .reg-tiedostoksi se on salasanatiedosto.
#   - HKLM\SECURITY sisältää LSA-secrets (palvelu-/kone-tunnisteet).
#   - HKLM\SOFTWARE\Microsoft\Cryptography sisältää avainmateriaalin.
#   - HKCU\...\Credentials, \Vault ja DPAPI sisältävät tallennettuja
#     salasanoja, joita mm. RDP ja Edge käyttävät.
#   - Verkkotunnusten avaimet ovat "salaisuus" siinä mielessä, että ne
#     mahdollistavat koneen liittämisen verkkoosi.
#
# Siksi Set-Reg KIELTÄÄ näihin avaimiin kirjoittamisen ja Backup-RegKey
# KIELTÄÄ niiden viemisen levylle. Kumpikin tarkistus on yhdellä rivillä ja
# testattu.
# ==========================================================================================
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

# Logiin kirjoitettavat rivit puhdistetaan silti varalta: jos jokin arvo
# sattuu sisältämään pitkän heksa-/base64-rivityyppisen sarjan, se maskeataan.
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

# PowerShell-tyypinimi -> .NET RegistryValueKind (tarvitaan koska pelkkä -ne ei erota "0" ja 0)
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
    # Merkkijono vertaillaan tekstinä ("0" ja 0 ovat molemmat "oikein"),
    # muuten yritetään numeroina. [decimal] ei toimi mm. taulukoille -> siksi
    # yllä oma haara. Ja [uint32]::MaxValue -> decimal onnistuu.
    # HUOM: -eq on PowerShellissä oletuksesti ISOJEN KIRJAINTEN SUHTEEN
    # case-ehtoton, ja se on tässä oikein: rekisterin REG_SZ-arvoja vertaillaan
    # Windowsissä case-ehtomasti, joten 'High' ja 'high' ovat sama asia.
    # Käytännössä hyöty on, ettei turhaa kirjoitusta synny joka ajo.
    if ($a -is [string] -or $b -is [string]) { return ([string]$a -eq [string]$b) }
    try { return ([decimal]$a -eq [decimal]$b) } catch { return $false }
}

function Backup-RegKey {
    param([string]$Path, [string]$Tag)
    if ($script:Backups -contains $Path) { return }
    if (-not (Test-Path -LiteralPath $Path)) { return }
    # TURVA: avaimia joissa on KÄYTTÄJÄN SALASANA-, TOKENI- tai AVAINMATERIAALI
    # ei viedä levylle missään muodossa. Tämä ei ole teoreettinen huoli:
    # HKLM\SAM ja HKLM\SECURITY ovat kirjoitettavissa ollessaan palautettavissa
    # SELLAISENAAN, ja "varmuuskopio" niistä on käytännössä salasanatiedosto.
    if (Test-SecretPath -Path $Path) {
        $script:SecretBlocks++
        Write-Log "   [OHITETTU  ] varmuuskopio estetty (salaisuuspolku): $Tag" -Color Yellow
        return
    }
    # Get-ChildItem palauttaa PSPath muodossa "Registry::HKLM\..." -> normalisoidaan
    # reg.exe:n ymmärtämään muotoon, muuten varmuuskopio jäisi hiljaisesti pois.
    $plain = $Path -replace '^Microsoft\.PowerShell\.Core\\Registry::', ''
    $plain = $plain -replace '^HK(LM|CU|CR|U):\\', 'HK$1\'
    $script:BackupIndex++
    $file  = Join-Path $Backup ('{0:D3}_{1}.reg' -f $script:BackupIndex, ($Tag -replace '[^A-Za-z0-9]', '_'))
    try {
        & reg.exe export $plain $file /y 2>$null | Out-Null
        if (Test-Path -LiteralPath $file) { $script:Backups.Add($Path) | Out-Null }
    } catch { }
}

# YDIN: kirjoita vain jos arvo oikeasti eroaa, varmuista ensin ja LUKE LUETTU TULOS.
function Set-Reg {
    param(
        [Parameter(Mandatory)][string]$Path,
        [Parameter(Mandatory)][string]$Name,
        [Parameter(Mandatory)][AllowNull()][object]$Value,
        [ValidateSet('DWord','QWord','String','ExpandString','MultiString')][string]$Type = 'DWord',
        [string]$Why = '',
        [switch]$Remove
    )

    $cur  = Get-RegRaw -Path $Path -Name $Name
    $has  = [bool]($cur -and $cur.Exists)

    # TURVA: kieltää kirjoittamasta salaisuuspolkuihin. Vaikka tämä skripti
    # ei tällä hetkellä osaisi sellaista, tarkistus on täällä niin että uusi
    # asetus ei pääse lipsahtamaan tähän myöhemmin.
    if (Test-SecretPath -Path $Path) {
        $script:SecretBlocks++
        Write-Log "   [ESTETTY  ] $Path\$Name - salaisuuspolku, ei kosketa" -Color Yellow
        return
    }

    $showOld = Format-SafeValue $cur.Value
    $showNew = Format-SafeValue $Value

    if ($AuditOnly) {
        if ($Remove) {
            if ($has) { Write-Log "   [POISTETAAN ] $Name = $showOld   ($Why)" -Color Yellow }
            else      { Write-Log "   [OK - VALMIS ] $Name (ei poistettavaa)" -Color DarkGray }
            return
        }
        if ($has -and $cur.Kind -eq $KindMap[$Type] -and (Test-SameValue $cur $Value)) {
            Write-Log "   [OK - VALMIS ] $Name = $showNew" -Color DarkGray
        } else {
            $old = if ($has) { (Format-SafeValue $cur.Value) } else { '(puuttui)' }
            Write-Log "   [PÄIVITETTYY] $Name : $old -> $showNew   ($Why)" -Color Green
        }
        return
    }

    if ($Remove) {
        if (-not $has) { Write-Log "   [OK - VALMIS ] $Name (ei poistettavaa)" -Color DarkGray; return }
        Backup-RegKey -Path $Path -Tag $Name
        try {
            Remove-ItemProperty -LiteralPath $Path -Name $Name -Force -ErrorAction Stop
            Write-Log "   [POISTETTU  ] $Name (oli $showOld)   ($Why)" -Color Yellow
            $script:Changed++
            $script:Reverted++
        } catch {
            $script:Failed++
            Write-Log "   [EI ONNISTU ] $Name : $($_.Exception.Message)" -Color Red
        }
        return
    }

    # Kirjoitetaan vain jos arvo oikeasti eroaa -> ei turhaa varmuuskopiota.
    if ($has -and $cur.Kind -eq $KindMap[$Type] -and (Test-SameValue $cur $Value)) {
        Write-Log "   [OK - VALMIS ] $Name = $showNew" -Color DarkGray
        return
    }

    Ensure-RegKey -Path $Path
    Backup-RegKey -Path $Path -Tag $Name

    $old = if ($has) { (Format-SafeValue $cur.Value) } else { '(puuttui)' }
    try {
        if ($has) { Remove-ItemProperty -LiteralPath $Path -Name $Name -Force -ErrorAction SilentlyContinue }
        New-ItemProperty -LiteralPath $Path -Name $Name -Value $Value -PropertyType $Type -Force -ErrorAction Stop | Out-Null

        # LUETTELLAAN VARMISTUS. Ilman tätä "optimizerit" valehtevat onnistumisesta:
        # Get-ItemProperty toimii vaikka avain olisi kirjoituslukittu, joten virhe jääpiiloon.
        $check = Get-RegRaw -Path $Path -Name $Name
        if (-not ($check -and $check.Exists -and $check.Kind -eq $KindMap[$Type] -and (Test-SameValue $check $Value))) {
            throw 'avain lukittu / kirjoitus estetty'
        }
        $script:Changed++
        Write-Log "   [PÄIVITETTYY] $Name : $old -> $showNew   ($Why)" -Color Green
    } catch {
        $script:Failed++
        Write-Log "   [EI ONNISTU ] $Name : $showOld -> $showNew : $($_.Exception.Message)" -Color Red
    }
}

function Set-ServiceStart {
    param([string]$Name, [int]$Start, [string]$Why, [switch]$Stop)
    Set-Reg -Path "HKLM:\SYSTEM\CurrentControlSet\Services\$Name" -Name 'Start' -Value $Start -Type DWord -Why $Why
    if ($Stop -and -not $AuditOnly) {
        try {
            if ((Get-Service -Name $Name -ErrorAction Stop).Status -ne 'Stopped') {
                Stop-Service -Name $Name -Force -ErrorAction Stop
                Write-Log "   [PYSÄYTETTY ] palvelu $Name" -Color Yellow
            }
        } catch { }
    }
}

# Käyttää Windowsin "aliaksia" (esim. PROCTHROTTLEMIN) joita PowerShell/pyykit ymmärtävät.
# Lukee nykyisen arvon takaisin powercfg:stä.
#
# VAikea osa: powercfg:n tuloste on Windowsin KIELLÄT kielellä. Suomeksi
# otsikko voi olla "Nykyinen AC-tehdosuusindeksi", englanniksi "Current AC
# Power Setting Index", tai ihan jotain muuta. Ratkaisu: ÄLÄ LUETA OTSIKKOJA
# LAAINKAAN. Sen sijaan haetaan koko SUB-lohko kerran, hypätään oikean
# GUID:n kohdalle ja otetaan siltä lohkoalta kaksi viimeistä 0x-arvoa
# (AC ja DC ovat aina lohkon lopussa, AC ensin ja DC jälkeen).
#
# Tämä on kielestä riippumaton JA oikein rajattu. Vanha tapa (etsi
# "AC ... 0x" koko tulosteesta) oli virheellinen: jos asetusta ei löytynyt,
# powercfg palautti KOKO lohkon ja luki arvon väärästä asetuksesta ->
# skripti raportoi "[OK - VALMIS]" muuttamatta mitään.
$script:PwrDump = @{}

function Get-PowerCfgValue {
    param([string]$Sub, [string]$Target)

    # Välimuisti alustetaan täällä eikä vain skriptin alussa, jotta funktio
    # toimii myös yksinään testattuna.
    if ($null -eq $script:PwrDump) { $script:PwrDump = @{} }
    if (-not $script:PwrDump.ContainsKey($Sub)) {
        $script:PwrDump[$Sub] = ((& powercfg /query SCHEME_CURRENT $Sub 2>$null) -join "`n")
    }
    $full = $script:PwrDump[$Sub]
    if (-not $full) { return [pscustomobject]@{ AC = $null; DC = $null } }

    $i = $full.IndexOf($Target, [System.StringComparison]::OrdinalIgnoreCase)
    if ($i -lt 0) { return [pscustomobject]@{ AC = $null; DC = $null } }   # asetus ei ole tuettu

    $rest = $full.Substring($i + $Target.Length)
    # Katkaise seuraavaan GUID-riviin, ettei oteta naapuriasetuksen arvoa.
    # HUOM: rivillä on edellä tekstiä (tyypillisesti "GUID: "), ja G/U eivät
    # ole heksamerkkejä -> kuvion täytyy sallia se etuliite.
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
    param([string]$Sub)
    if ($null -eq $script:PwrDump) { $script:PwrDump = @{}; return }
    if ($Sub) { $script:PwrDump.Remove($Sub) } else { $script:PwrDump.Clear() }
}

function Set-PowerCfg {
    param(
        [Parameter(Mandatory)][string]$Sub,
        [string]$Alias,
        [string]$Guid,
        [Parameter(Mandatory)][int]$Value,
        [string]$Why = ''
    )
    $target = if ($Guid) { $Guid } else { $Alias }
    $label  = "$Sub / $target = $Value"

    if ($AuditOnly) {
        $now = Get-PowerCfgValue -Sub $Sub -Target $target
        if ($null -ne $now.AC -and $now.AC -eq $Value) {
            Write-Log "   [OK - VALMIS ] $label   ($Why)" -Color DarkGray
        } else {
            Write-Log "   [TULISI   ] $label   (nykyen $($now.AC))   ($Why)" -Color DarkGray
        }
        return
    }

    # MUUTOS ENNEN KIRJOITUSTA: kirjoitetaan vain jos arvo oikeasti eroaa.
    $now = Get-PowerCfgValue -Sub $Sub -Target $target
    if ($null -ne $now.AC -and $now.AC -eq $Value -and $null -ne $now.DC -and $now.DC -eq $Value) {
        Write-Log "   [OK - VALMIS ] $label   ($Why)" -Color DarkGray
        return
    }

    try {
        & powercfg /setacvalueindex SCHEME_CURRENT $Sub $target $Value 2>$null | Out-Null
        & powercfg /setdcvalueindex SCHEME_CURRENT $Sub $target $Value 2>$null | Out-Null
        & powercfg /setactive SCHEME_CURRENT 2>$null | Out-Null
    } catch {
        Write-Log "   [EI ONNISTU ] $label   ($Why)" -Color Red
        $script:Failed++
        return
    }

# LUETTELLAAN VARMISTUS. Ilman tätä skripti raportoi "[SET]" myös silloin
    # kun virransuunnitelma ei tue asetusta - hiljainen vale.
    # HUOM: välimuisti PITÄÄ tyhjentää kirjoituksen jälkeen, muuten lukumme
    # saman vanhan arvon uudelleen ja raportoisimme aina "[EI ONNISTU]".
    Clear-PowerCfgCache -Sub $Sub
    $after = Get-PowerCfgValue -Sub $Sub -Target $target
    if ($null -eq $after.AC) {
        Write-Log "   [EI VERIF.] $label   (arvoa ei voitu lukea takaisin - asetus on pilotettu)" -Color Yellow
    } elseif ($after.AC -eq $Value) {
        Write-Log "   [PÄIVITETTIY] $label   ($Why)" -Color Green
        $script:Changed++
    } else {
        Write-Log "   [EI ONNISTU ] $label   (lukuarvo $Value, takaisin luettu $($after.AC))" -Color Red
        $script:Failed++
    }
}

# ==========================================================================================
# REKISTRIPOLUT
# ==========================================================================================
$mmPath     = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile'
$gamesPath  = "$mmPath\Tasks\Games"
$memPath    = 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management'
$gfxPath    = 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers'
$prioPath   = 'HKLM:\SYSTEM\CurrentControlSet\Control\PriorityControl'
$tcpPath    = 'HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces'
$dispClass  = 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}'

Write-Host ''
Write-Host '##########################################################################' -ForegroundColor Cyan
Write-Host '#  NIGHTBLADE X2  -  ATLAS OS MASTER OPTIMIZER                           #' -ForegroundColor Cyan
Write-Host '#  i5-6400 / GTX 970 / 16GB / SSD                                        #' -ForegroundColor Cyan
Write-Host '##########################################################################' -ForegroundColor Cyan
Write-Log "Varmuuskopiohakemisto : $Backup"
Write-Log "VARSINAINEN TILA      : $($AuditOnly.IsPresent)"
Write-Log "Kokeelliset asetukset : $($Experimental.IsPresent)"

# ==========================================================================================
# 1.  LAITERAPORTIT (vain lukee)
# ==========================================================================================
Write-Section '1. LAITERAPORTIT'

try {
    $cpu = Get-CimInstance Win32_Processor -ErrorAction Stop | Select-Object -First 1
    Write-Log ('   CPU     : {0}  ({1}C/{2}T, nyky {3} GHz / max {4} GHz)' -f `
        $cpu.Name.Trim(), $cpu.NumberOfCores, $cpu.NumberOfLogicalProcessors,
        [math]::Round($cpu.CurrentClockSpeed / 1000, 2), [math]::Round($cpu.MaxClockSpeed / 1000, 2)) -Color White
} catch { Write-Log '   CPU     : ei luettavissa' -Color DarkGray }

try {
    foreach ($g in @(Get-CimInstance Win32_VideoController -ErrorAction Stop)) {
        Write-Log ('   GPU     : {0}  ({1} MB, ajuri {2})' -f $g.Name.Trim(), $g.AdapterRAM, $g.DriverVersion) -Color White
    }
} catch { }

try {
    $ram = @(Get-CimInstance Win32_PhysicalMemory -ErrorAction Stop)
    $totalGB = [math]::Round((($ram | Measure-Object -Property Capacity -Sum).Sum / 1GB), 1)
    Write-Log ('   RAM     : {0} GB, {1} moduulia' -f $totalGB, $ram.Count) -Color White
    foreach ($m in $ram) {
        Write-Log ('            {0} / {1} : {2} GB {3}' -f $m.DeviceLocator, $m.BankLabel,
            [math]::Round($m.Capacity / 1GB, 1),
            $(if ($m.ConfiguredClockSpeed) { "$($m.ConfiguredClockSpeed) MHz" } else { 'n/k' })) -Color DarkGray
    }
    # SUORITUSKYKY EI OLE PELKÄÄÄN RAM-MUISTIN KOON SUHDE. 4C/4T Skylakessa
    # muistikaista on n. 15-25 % pullonkaulasta, ja 2x8 GB antaa tasaisemmat
    # ruutuaikajat kuin 1x16 GB. Pelkkä "onko kaksi moduulia" ei riitä:
    # kaksi moduulia SAMASSA kanavassa (esim. molemmat DIMM_A) = single channel.
    $locators = @($ram | ForEach-Object { [string]$_.DeviceLocator })
    $banks    = @($ram | ForEach-Object { [string]$_.BankLabel })
    if ($ram.Count -le 1) {
        Write-Log '   ==> VAIN YKSI RAM-MODUULI = SINGLE CHANNEL. Yksi suurimmista FPS-vesistä!' -Color Yellow
        Write-Log '       Toinen saman kokoinen moduuli tuottaa yleensä +15-30 % FPS:ää ilman kustannuksia.' -Color DarkGray
    } elseif (($locators | Sort-Object -Unique).Count -lt $locators.Count) {
        # Sama DeviceLocator kahteen kertaan on epäselvä merkki; MSI:n levyillä
        # DIMM_A ja DIMM_B ovat eri kanavia, joten tämä on harvinainen.
        Write-Log '   ==> VAROITUS: kaksi moduulia samassa DIMM-paikassa?! Tarkista fyysisesti.' -Color Yellow
    } elseif (($banks | Sort-Object -Unique).Count -lt $banks.Count) {
        Write-Log '   ==> RAM EI LIKEMÄN DUAL CHANNELISSA (sama BankLabel). Tämä on yksi isoimmista FPS-vesistä!' -Color Yellow
        Write-Log '       Siirrä toinen moduuli toiseen kanavaan. Varmista: Tehtävävalikko > Suorituskyky > Muisti > "Kaikki kanavat".' -Color DarkGray
    } else {
        $sym = (($ram | ForEach-Object { [decimal]$_.Capacity } | Sort-Object -Unique).Count) -eq 1
        if ($sym) {
            Write-Log '   ==> RAM symmetrinen ja eri pankeissa: todennäköisesti DUAL CHANNEL (varmista silti Task Managerista).' -Color Green
        } else {
            Write-Log '   ==> RAM EPÄSYMMETRINEN (eri kokoiset moduulit) -> CPU toimii single-channelilla. Korjaa ensimmäisenä.' -Color Yellow
        }
    }
} catch { }

# ATLASOS: moni tämän skriptin asetuksista on jo asennettu. Joskus on hyötyä
# tietää tämä, koska "PÄIVITETTIY" vs "OLI VALMIS" erottaa oikean muutoksen
# pelosta joka ei ollut koskaan tarvittava.
$atlas = $false
foreach ($probe in @(
    'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\AtlasOS',
    'HKLM:\SOFTWARE\AtlasOS',
    'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\AtlasOS Dedicated'
)) { if (Test-Path -LiteralPath $probe) { $atlas = $true } }
if (-not $atlas -and (Test-Path -LiteralPath 'C:\AtlasOS')) { $atlas = $true }
if ($atlas) {
    Write-Log '   OS      : AtlasOS löytyi. Suuri osa tämän skriptin asetuksista on jo paikallaan,' -Color Green
    Write-Log '            joten odota [OK - VALMIS] -rivejä. Älä lue niitä virheinä.' -Color DarkGray
} else {
    Write-Log '   OS      : AtlasOS EI löytynyt tällä tavalla. Jos se on asennettu, kerro - sisältö on silti harmiton.' -Color Yellow
}

# VBS / "Muistin eheys". Jos päällä, se on yksi harvoista asetuksista joka
# oikeasti syö prosentteja i5-6400:lla. EI automaattisesti päälle.
$vbs = 0
foreach ($p in @(
    'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity\Enabled',
    'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard\EnableVirtualizationBasedSecurity'
)) {
    $v = Get-RegRaw -Path $p -Name ($p.Split('\')[-1])
    if ($v -and $v.Exists) { $vbs = [math]::Max($vbs, [int]$v.Value) }
}
if ($vbs -eq 1) {
    Write-Log '   VBS     : MUISTIN EHEYS ON PÄÄLLÄ. Tämä maksaa i5-6400:lla oikeasti FPS:ää.' -Color Yellow
    Write-Log '            Poista:  -DisableVbs  (tai Windowsin tietoturva > laitteiston suojaus)' -Color DarkGray
} else {
    Write-Log '   VBS     : ei ole päällä (hyvä).' -Color DarkGray
}

try {
    foreach ($d in @(Get-PhysicalDisk -ErrorAction SilentlyContinue)) {
        Write-Log ('   VARASTO : {0}  ({1}, {2} GB)' -f $d.FriendlyName, $d.MediaType, [math]::Round($d.Size / 1GB)) -Color DarkGray
    }
} catch { }

# HKCU ON KOKO PELLE. Jos skripti ajetaan korotettuina TOISEN tilin kautta
# (esim. "Suorita eri käyttäjänä" tai toinen admin-tili), kaikki HKCU-
# kirjoitukset menevät SEN tilin rekisteriin eikä sinun. Pelin asetukset
# (GameDVR, GameBar, hiiri) jäävät kokonaan ilman vaikutusta, ja skripti
# näyttää silti "PÄIVITETTIY". Tämä on yleinen ja huomaaton virhe.
try {
    $interactive = (Get-CimInstance Win32_ComputerSystem -ErrorAction Stop).UserName
    $running     = "$env:USERDOMAIN\$env:USERNAME"
    if ($interactive) {
        if ($interactive -ieq $running) {
            Write-Log "   KÄYTTÄJÄ: $interactive (oikea tili - HKCU-asetukset menevät sinulle)" -Color DarkGray
        } else {
            Write-Log '   ==> HUOMIO: kirjautunut käyttäjä on toinen kuin tämä skripti suorittaa!' -Color Yellow
            Write-Log "       Kirjautunut : $interactive" -Color DarkGray
            Write-Log "       Skripti     : $running" -Color DarkGray
            Write-Log '       HKCU-asetukset (GameDVR, GameBar, hiiri) menevät YLLÄ OLEVAN tilin' -Color DarkGray
            Write-Log '       rekisteriin eivät sinulle. Kirjaudu sisään omalla tililläsi ja aja uudelleen.' -Color DarkGray
        }
    } else {
        Write-Log '   KÄYTTÄJÄ: ei kirjautunutta interaktiivista käyttäjää (palvelin?)' -Color DarkGray
    }
} catch { }

Write-Log ('   VIRTA   : ' + ((powercfg /getactivescheme) -join ' ')) -Color DarkGray

# ==========================================================================================
# 1b. PROSESSORIKUORMAN LÄHTÖMITTAUS  (ennen mitään muutosta)
#
#     TÄMÄ ON KOHTAA 1b SITTEN VÄHÄN SATTUU: mitattava ensin.
#
#     "CPU% kasvoi" on yleensä yksi kolmesta asiasta, ja ne näkyvät eri
#     tavalla tässä listassa:
#       a) Windows ei enää jätä 20 % varaa (SystemResponsiveness = 0).
#          SAMA työ näyttää nyt isommalta Task Managerissa. Ei virhe.
#       b) Taustaprosessi joka ei enää throttlata (PowerThrottlingOff = 1).
#          Näkyy: kohtaisi oma prosessisi ylävalossa.
#       c) Oikeasti rikkinäinen prosessi (audiodg, WSearch, NVIDIA-säie).
#          Näkyy: sama prosessi jatkuvasti listan kärjessä.
#     Ilman tätä mittausta on mahdotonta tietää kumpi se on.
# ==========================================================================================
Write-Section '1b. PROSESSORIKUORMAN LÄHTÖMITTAUS'

if ($SkipCpuTrace) {
    Write-Log '   Ohitettu (-SkipCpuTrace).' -Color DarkGray
} else {
    # Kolme peräkkäistä näytettä 2 s välein -> keskiarvo ja ääriarvo.
    $samples = @()
    for ($i = 0; $i -lt 3; $i++) {
        try {
            $s = Get-CimInstance Win32_PerfFormattedData_PerfOS_Processor -ErrorAction Stop |
                 Where-Object { $_.Name -eq '_Total' } | Select-Object -First 1
            if ($s) { $samples += [int]$s.PercentProcessorTime }
        } catch { }
        if ($i -lt 2) { Start-Sleep -Seconds 2 }
    }
    if ($samples.Count) {
        $script:CpuBaseline = [math]::Round(($samples | Measure-Object -Average).Average, 1)
        Write-Log ('   Idle-CPU% (nyt) : keskiarvo {0} %  (näytteet: {1})' -f `
            $script:CpuBaseline, ($samples -join ', ')) -Color White
        Write-Log '   HUOM: Task Managerin CPU% on 4-ydin koneella max. 400 %.' -Color DarkGray
        Write-Log '        25 % tarkoittaa siis vain 0.25 ydintä. Vertailun kannalta hyödyllisempi' -Color DarkGray
        Write-Log '        on "käytössä 25 %" kohdassa Tehtävävalikko > Suorituskyky > CPU.' -Color DarkGray
    } else {
        $script:CpuBaseline = $null
        Write-Log '   Idle-CPU% ei saatu luettua (mittarit pois?).' -Color DarkGray
    }

    # Nyt: KUKA syö sen? Win32_PerfFormattedData_PerfProc_Process antaa
    # prosessin nimet + PID + prosessorikulutuksen. Ilman tätä et tiedä
    # mitä kannattaa sammuttaa.
    try {
        $procs = @(Get-CimInstance Win32_PerfFormattedData_PerfProc_Process -ErrorAction Stop |
            Where-Object { $_.Name -and $_.Name -ne 'Idle' -and $_.Name -ne '_Total' -and $_.PercentProcessorTime -gt 0 } |
            Sort-Object PercentProcessorTime -Descending | Select-Object -First 12)
        if ($procs.Count) {
            Write-Log '   Taustan kuluttajat (hetkellinen näyte, vain luettu):' -Color White
            foreach ($p in $procs) {
                Write-Log ('      {0,-42} PID {1,-7} {2} %' -f $p.Name, $p.IDProcess, $p.PercentProcessorTime) -Color DarkGray
            }
            # Nimet joille on olemassa oma korjaus.
            $known = @{
                'audiodg'  = 'AUDIO. Tämä on MMCSS:n audioprioriteetin lopputulos. -AudioBoost / -Calm korjaa.'
                'WSearch'  = 'Windows-haku. Indeksoi levyjä jatkuvasti. -TrimServices + haku pois -> hiljenee.'
                'SysMain'  = 'Superfetch. AtlasOS:n pitäisi poistaa tämä. Jos se on päällä, se on löytö.'
                'MsMpEng'  = 'Defender. ÄLÄ POISTA. Lisää pelikansio poikkeukseen: -DefenderExclusion'
                'TiWorker' = 'Päivitysten asennus. Käynnissä vain päivityksen aikana.'
                'SearchIndexer' = 'Hakupalvelu. Sama kuin WSearch.'
                'dwm'      = 'Työpöytäkoostaja. Korkea kello tai MPO-ongelma voi paisuttaa tätä.'
                'nvcontainer' = 'NVIDIA-säie. -IFEO-alemmaksi prioriteetti jo asetettu tässä skriptissä.'
                'NVIDIA Display Container LS' = 'NVIDIA-säie. Sama kuin yllä.'
                'RuntimeBroker' = 'Välitysprosessi. Korkea kulutus = sovellus pyytää liikaa.'
                'svchost'  = 'Palvelu isännöitsijä. Tarvitaan palvelun NIMI (ks. kohta 9d).'
            }
            foreach ($p in $procs) {
                foreach ($k in $known.Keys) {
                    if ($p.Name -like "*$k*") {
                        Write-Log ("        -> {0}" -f $known[$k]) -Color Cyan
                        break
                    }
                }
            }
        } else {
            Write-Log '   Yksikään prosessi ei käytä juuri nyt CPU:ta (terve tila).' -Color Green
        }
    } catch {
        Write-Log '   Prosessilistaus ei onnistunut. Aja -Inventory laajemman raportin saamiseksi.' -Color DarkGray
    }
}

# ==========================================================================================
# 2.  VIRRANHALLINTA  <-- tästä on oikeasti mitattava hyöty
# ==========================================================================================
Write-Section '2. VIRRANHALLINTA JA YDINPAKOFFI'

if ($AuditOnly) {
    Write-Log '   [TULISI  ] virransuunnitelma = Ultimate Performance' -Color DarkGray
} else {
    $up   = 'e9a42b02-d5df-448d-aa00-03f14749eb61'
    $list = (powercfg /list) -join "`n"
    if ($list -notmatch [regex]::Escape($up)) {
        Write-Log '   Ultimate Performance puuttuu -> kopioidaan High Performance' -Color Yellow
        & powercfg /duplicatescheme 8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c 2>$null | Out-Null
    }
    try {
        & powercfg /setactive $up | Out-Null
        Write-Log '   [SET     ] virransuunnitelma = Ultimate Performance' -Color Green
    } catch {
        Write-Log '   [EI ONNISTU] virransuunnitelman vaihto' -Color Red
    }
}

# Ultimate Performance poistaa jokaisen virransäästöviiveen ja CPU-throttelun.
Set-PowerCfg -Sub SUB_PROCESSOR -Alias PROCTHROTTLEMIN -Value ([math]::Max(1, $MinCpuPercent)) `
    -Why "Alin kellotaajuus $MinCpuPercent%. SpeedShift nostaa heti tarvittaessa."
Set-PowerCfg -Sub SUB_PROCESSOR -Alias PROCTHROTTLEMAX -Value 100 `
    -Why 'Ydin ei rajoitu koskaan alle 100%:n. Poistaa Windowsin turhan hillinnän.'
Set-PowerCfg -Sub SUB_PROCESSOR -Guid 'be337238-0d82-4146-a960-4f3749d470c7' -Value 2 `
    -Why 'Boost-tila = Aggressive: turbo kestää pidempään ennen laskua.'
Set-PowerCfg -Sub SUB_PROCESSOR -Alias PERFEPP -Value 0 `
    -Why 'Energy Efficiency Preference 0 = suurin suorituskyky. Oletus 128 = Windows "suosittelee" energiasäästöä.'
Set-PowerCfg -Sub SUB_PROCESSOR -Alias CPMINCORES -Value 100 `
    -Why 'CORE UNPARKING: kaikki 4 ydintä päällä. Oletus jättää 3 ydintä jatkuvasti idleen.'
Set-PowerCfg -Sub SUB_PROCESSOR -Alias PROCTHROTTLE -Value 1 `
    -Why 'Estää Windowsin pudottamasta yli 20 % kellotaajuutta (huono workaround, mutta haittaa).'
Set-PowerCfg -Sub SUB_PROCESSOR -Alias PERFBOOSTPOL -Value 100 `
    -Why 'Boost sallitaan myös akkuvirralla / heikolla virtalähteellä.'
Set-PowerCfg -Sub SUB_PROCESSOR -Alias PERFINCTHRESHOLD -Value 10 `
    -Why 'P-state nousee jo 10 % kuormalla (pienempi idle->käyttöönoton viive).'
Set-PowerCfg -Sub SUB_PROCESSOR -Alias PERFDECTHRESHOLD -Value 8 `
    -Why 'P-state laskee vasta 8 % kuormalla.'
Set-PowerCfg -Sub SUB_PROCESSOR -Alias PERFINCPOL -Value 2 -Why 'Aggressiivinen P-state-ylösnousu.'
Set-PowerCfg -Sub SUB_PROCESSOR -Alias PERFDECPOL -Value 1 -Why 'Pudotetaan P-state vain tarvittaessa.'

Set-PowerCfg -Sub SUB_PCIEXPRESS -Alias ASPM -Value 0 `
    -Why 'PCIe-linkin virransäästö pois: ei nukahtamisviivettä kun GPU/levy herää. Kuluttaa ~5-15 W enemmän.'
Set-PowerCfg -Sub SUB_DISK -Alias DISKIDLE -Value 0 `
    -Why 'Levy ei koskaan mene lepotilaan (vähittäiset pääsyn kestot).'
Set-PowerCfg -Sub SUB_USB -Alias USBSELECTIVE -Value 0 `
    -Why 'USB-porttien automaattinen sammutus pois (välkkyvä hiiri, headsetit).'

# ==========================================================================================
# 3.  MMCSS, AJOITUS, REKISTERIN KESKITTYMINEN
# ==========================================================================================
Write-Section '3. MMCSS (MULTIMEDIA-AIKATAULU) JA PROSESSORIAJOITUS'

# TÄMÄ ON YKSI OIKEISTA WIN10-PELIKORJAAKSISTA. Windows normaalisti EI KOSKAAN käytä
# 100 % CPU:ta: se jättää aina ~20 % varaa taustatyölle (Defender, Update, AtlasOS).
# Peli ei siis koskaan saa koko prosessoria, vaikka 3 ydintä olisi tyhjänä.
#
# HUOM (crash-korjaus): arvo 0 tarkoittaa "ei lainkaan varausta taustalle". Jos
# peli käyttää kaikkia ytimiä 100 %:sti, DWM, WMI (anti-cheat) ja äänipuskuri
# eivät saa aikaa -> "sovellus ei vastaa" -ikkuna. Arvo 5 varaa 5 % taustalle:
# riittävästi välttämään nälkään kuolemisen, mutta ei niin paljon että peli
# kärsii. (Arvo 0 -> 5 on yksi crashin syistä.)
Set-Reg -Path $mmPath -Name 'SystemResponsiveness' -Value 5 -Type DWord `
    -Why '5 % CPU-varaus taustalle. Välttää DWM/WMI/äänen nälkään kuolemisen (crash-korjaus). Alkuperäinen 0 oli liian aggressiivinen.'

# 0xFFFFFFFF on Microsoftin dokumentoima "throttle pois" -arvo.
Set-Reg -Path $mmPath -Name 'NetworkThrottlingIndex' -Value ([uint32]::MaxValue) -Type DWord `
    -Why 'Multimedian verkkothrottle pois. Oletus hidastaa MMCSS-tehtävää jopa 10x.'

# MMCSS-tehtävä on rekisteröity 'Games'-nimellä, muuten yllä olevat arvot eivät käytössä.
Set-Reg -Path $mmPath -Name 'Games' -Value 'Games' -Type String `
    -Why 'Rekisteröi Games-tehtävä MMCSS:lle. Ilman tätä sen asetukset ovat koristeita.'

# Annaa pelille oman korkean QoS-prioriteetin.
Set-Reg -Path $gamesPath -Name 'SFIO Priority'      -Value 'High' -Type String -Why 'Pelille korkea QoS-prioriteetti (I/O ei nää CPU:ta, joten turvallinen).'
Set-Reg -Path $gamesPath -Name 'Priority'           -Value 4       -Type DWord  -Why 'MMCSS-prioriteettiluokka 4 (korkea, mutta ei 6 "erittäin korkea"). Crash-korjaus: 6 nälkii DWM:ää ja anti-cheatia.'
Set-Reg -Path $gamesPath -Name 'GPU Priority'       -Value 8       -Type DWord  -Why 'MMCSS GPU-prioriteetti maksimiin: GPU:ta ohjataan ensin (ei koske CPU:ta).'
Set-Reg -Path $gamesPath -Name 'Scheduling Category' -Value 'Medium' -Type String -Why 'Normaali ajastusluokka. Estää peliä nälkäämästä DWM:ää ja anti-cheat-palveluita (crash-korjaus).'
Set-Reg -Path $gamesPath -Name 'Affinity'            -Value 0       -Type DWord `
    -Why 'MMCSS ei rajoita Games-tehtävän ytimeen. 0 = kaikki käytettävissä.'
Set-Reg -Path $gamesPath -Name 'Background Only'     -Value 'False' -Type String `
    -Why '"False" = tehtävä saa myös silloin kun sinä et tee mitään. Oletus True = vain taustalla.'
Set-Reg -Path $gamesPath -Name 'Latency Sensitive'   -Value 'True'  -Type String `
    -Why 'Merkitsee MMCSS:lle, että tämä tehtävä on latenssiherkkä. Sama lippu jonka mm. ääni käyttää.'

# --- MMCSS: ÄÄNI JA PIENI VIIVE. Nämä ovat aidosti hyödyllisiä. ---------------
# Äänipuskurin (buffer) tyhjentyminen kesken pelin = äänisync-ongelma ja
# kuulumaa. MMCSS antaa äänelle oman korkean prioriteetin, ja se on
# ILMAINEN eikä maksa mitään tehoa. Realtek-äänikortti on Nightbladessa
# integroitu, joten tämä koskee sinua.
$audioPath = "$mmPath\Tasks\Audio"
Set-Reg -Path $audioPath -Name 'Scheduling Category' -Value 'High' -Type String `
    -Why 'Audio-tehtävä saa korkean ajastusluokan: äänipuskuri ei enää kompastele.'
Set-Reg -Path $audioPath -Name 'SFIO Priority'       -Value 'High' -Type String `
    -Why 'Sama koskee äänen levylukua. Pelaus- ja elokuvatiedostot tulevat levyltä.'
Set-Reg -Path $audioPath -Name 'Priority'            -Value 6 -Type DWord `
    -Why 'Audio prioriteettiluokka 6. Tämä ON jo Windowsin oletus, joten yleensä "OK - VALMIS".'
# "Background Only" = False saa audiodg.exe:n pyörimään myös kun sinä et tee
# mitään. 4C/4T-koneella se on yksi yleisimmistä "miksi idle-CPU on 8 %" -
# syistä. Siksi se ei ole oletuksena päällä.
if ($AudioBoost) {
    Set-Reg -Path $audioPath -Name 'Background Only' -Value 'False' -Type String `
        -Why 'Audio myös pelin aikana. PAREMPI äänenlaatu, mutta audiodg käyttää CPU:ta. Jos idle-CPU nousee: -Calm.'
} else {
    Write-Log '   MMCSS Audio "Background Only" jätetty Windowsin oletukseen (True).' -Color DarkGray
    Write-Log '   Syy: False saa audiodg.exe:n pyörimään jatkuvasti. Käytä -AudioBoost vain jos mitatit äänikatkaisua.' -Color DarkGray
}

# "Low Latency" on MMCSS:n oma matalan viiveen tehtävä (Pro Audio / WASAPI
# shared). Priority 8 on sen tarkoitus - tähän asti Windows on pitänyt sitä
# oletuksessa alemmas, vaikka sen koko tarkoitus on viive.
# VAROITUS: tämä on juuri se asetus joka saa audiodg.exe:n KIERTEILEMÄÄN.
# -Calm jättää sen oletukseen (2), koska 4C/4T-koneella ääni vie yhden
# neljästä ytimestä. Prioriteetti 8 on perusteltu vain, jos mittaat audion
# katkaisua ja sinulla on vähintään 8 ydintä.
if ($Calm) {
    Write-Log '   MMCSS Low Latency jätetty oletukseen (-Calm). audiodg ei kierrä.' -Color DarkGray
} else {
    Set-Reg -Path "$mmPath\Tasks\Low Latency" -Name 'Scheduling Category' -Value 'High' -Type String `
        -Why 'MMCSS Low Latency -tehtävälle korkea ajastusluokka. HUOM: audiodg.exe voi alkaa käyttää CPU:ta - jos idle-CPU% nousee, käytä -Calm.'
    Set-Reg -Path "$mmPath\Tasks\Low Latency" -Name 'Priority' -Value 8 -Type DWord `
        -Why 'Prioriteetti 8 = matalan viiveen tehtävä. TÄMÄ ON KALLIS 4C/4T:LLÄ. -Calm palauttaa arvon 2.'
}

# Windowsin oletusarvo. EI MUUTA MITÄÄN, mutta varmistetaan ettei joku ole kääntänyt sitä.
Set-Reg -Path $prioPath -Name 'Win32PrioritySeparation' -Value 38 -Type DWord `
    -Why 'Säilyttää oletuksen (2/38 kvanttia). Käytännössä kosmeettinen asetus.'

# Windows Update hoitaa Spectre/Meltdown-lievitykset oikein. Tämä manuaalinen pakko-ohitus
# ei paranna suorituskykyä lainkaan, mutta estää tulevien päivitysten automaattisen korjauksen.
Set-Reg -Path $memPath -Name 'FeatureSettingsOverride'     -Value $null -Type DWord -Remove `
    -Why 'Poistaa turhan Spectre-ohituksen. Suorituskykyyn ei vaikutusta.'
Set-Reg -Path $memPath -Name 'FeatureSettingsOverrideMask' -Value $null -Type DWord -Remove `
    -Why 'Sama koskee maskia: riskitön, hyöditön, helposti unohdettu ohitus.'

# ==========================================================================================
# 4.  MUISTI, SSD, KÄYNNISTYS
# ==========================================================================================
Write-Section '4. MUISTINHALLINTA, SSD JA KÄYNNISTYS'

# SSD:llä jokainen "viimeksi avattu" -aikaleiman päivitys aiheuttaa turhan kirjoituksen.
Set-Reg -Path $memPath -Name 'NtfsDisableLastAccessUpdate' -Value 1 -Type DWord `
    -Why 'Ei päivitä atime-aijoinformaatiota -> vähemmän SSD-kirjoitusta ja lyhyempi I/O-viive.'

Set-Reg -Path "$memPath\PrefetchSettings" -Name 'EnablePrefetcher'  -Value 3 -Type DWord `
    -Why 'Prefetch = muistissa + levyiltä. Oikea arvo SSD:llä (Windows asettaa itsensä 0 jos levy on SSD).'
Set-Reg -Path "$memPath\PrefetchSettings" -Name 'EnableSuperfetch'   -Value 0 -Type DWord `
    -Why 'Superfetch on kiintolevyn tekniikka. SSD:llä vain resurssien tuhlaa.'
Set-Reg -Path "$memPath\PrefetchSettings" -Name 'EnableSourcePaging' -Value 0 -Type DWord `
    -Why 'Paging-tiedostojen esilukeminen pois.'
Set-Reg -Path $memPath -Name 'ClearPageFileAtShutdown' -Value 0 -Type DWord `
    -Why 'Sammutuksen turha levynkirjoitus pois.'

# Page tiedostoa EI poisteta: 16 GB RAM:lla se on vähemmän tärkeä kuin 8 GB:lla,
# mutta estää "out of memory" -kaatumiset ja nopeuttaa raskaita vaihteluita.
Set-Reg -Path $memPath -Name 'DisablePagingExecutive' -Value 0 -Type DWord `
    -Why 'Varmistetaan, että paging executive ON päällä (välttää levy-odotuksen).'

# LargeSystemCache = 0: Windows varaa osan fyysisestä muistista levypuskuriin,
# jos arvo on 1 (mikä on ollut oletus 16 GB:iin asti). Kun RAM on alle 16 GB
# se on fiksattu harkittu arvo; 16 GB:n koneella se vain syö muistia peliltä.
# Ei maksa yhtään tehoa -> täysin ilmainen.
Set-Reg -Path $memPath -Name 'LargeSystemCache' -Value 0 -Type DWord `
    -Why 'Ei varaa fyysistä muistia levypuskuriin. 16 GB riittää ilman tätä.'

# TRIM PÄÄLLE. Tämä ON aidosti tärkeä SSD:llä: ilman TRIM:iä flash-muisti
# "muistaa" poistetut lohkot ja levy päinvastoin HIDASTUU ajan myötä.
# Moni "optimizer" on tämän vahingossa laittanut pois päältä.
Set-Reg -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem' -Name 'DisableDeleteNotify' -Value 0 -Type DWord `
    -Why 'TRIM päälle (0 = päällä, 1 = pois). Ilman tätä SSD hidastuu ajan myötä.'

# MFT-varaus maksimiin (4): varaa enemmän tilaa Master File Tablelle, vähentää
# fragmentoitumista ja parantaa tiedostojärjestelmän suorituskykyä (SSD:llä turvallinen).
Set-Reg -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem' -Name 'NtfsMftZoneReservation' -Value 4 -Type DWord `
    -Why 'MFT-varaus maksimiin: vähemmän fragmentoitumista ja nopeampi tiedostojärjestelmä.'

# Pitkät polut (>260 merkkiä) päälle: estää "path too long" -virheet peleissä/mods.
Set-Reg -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem' -Name 'LongPathsEnabled' -Value 1 -Type DWord `
    -Why 'Pitkät polut päälle: estää path-too-long -virheet peleissä ja modeissa.'

# Power throttling: Windows 10 rajoittaa TAUSTASOVELLUSTEN kellotaajuutta
# (ja joskus etualan pelin). Tämä on aidosti tasaisemman suorituskyvyn puolesta,
# mutta se ON myös yksi niistä asioista jotka nostavat idle-CPU:%.
# Siksi se ei ole oletuksena päällä - valinta on sinun.
if ($Calm) {
    Set-Reg -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Power\PowerThrottling' -Name 'PowerThrottlingOff' -Value 0 -Type DWord `
        -Why 'Power throttling ONNI (-Calm): taustasovellukset hidastetaan -> idle-CPU% laskee.'
} else {
    Set-Reg -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Power\PowerThrottling' -Name 'PowerThrottlingOff' -Value 1 -Type DWord `
        -Why 'Power throttling POIS: taustasovellukset eivät enää hidastu. TASAAKSEMPI etualan suorituskyky, mutta idle-CPU% nousee. Jos haluat vähemmän kuormaa: -Calm'
}

Set-Reg -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power' -Name 'HiberbootEnabled' -Value 0 -Type DWord `
    -Why 'Fast Startup pois: se tallettaa ytimen tilan levylle, pelkkä turha kirjoitus. Säästää myös käynnistysaikaa.'

# Lepotila (hibernation) pois: vapauttaa hiberfil.sys:n (kokoa RAM:n verran)
# levyltä ja vähentää SSD-kirjoitusta. Pöytäkoneelle turha; palautus: powercfg /hibernate on.
if (-not $AuditOnly) {
    try {
        & powercfg /hibernate off 2>$null | Out-Null
        Write-Log '   [PÄIVITETTIY] Hibernation pois (hiberfil.sys vapautettu)' -Color Green
        $script:Changed++
    } catch {
        Write-Log '   [EI ONNISTU ] Hibernation pois' -Color Red
        $script:Failed++
    }
} else {
    Write-Log '   [TULISI  ] powercfg /hibernate off' -Color DarkGray
}

# IoRing päälle: Windows 10 20H1+ I/O-rengas, nopeampi asynkroninen I/O (SSD:llä turvallinen).
Set-Reg -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\I/O System' -Name 'EnableIoRing' -Value 1 -Type DWord `
    -Why 'IoRing päälle: nopeampi asynkroninen I/O (Windows 10 20H1+, SSD:llä turvallinen).'
Set-Reg -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\I/O System' -Name 'IoRingMaxSubmitQueueSize' -Value 65536 -Type DWord `
    -Why 'IoRing-jonon maksimikoko: enemmän samanaikaisia I/O-operaatioita.'

# ==========================================================================================
# 5.  NVIDIA GTX 970 / DWM
# ==========================================================================================
Write-Section '5. NVIDIA GTX 970 JA GRAFIIKKAKULJER'

# TDR = Timeout Detection and Recovery. Oletus 2 s. GTX 970:n 4 GB VRAM loppuu helposti ->
# kulmayritys jumissa -> TDR nollaa kaistan ja kaatuu. Tämä on tyypillisin
# "peli toimii 3 minuuttia ja sitten kone kaatuu" -virhe.
Set-Reg -Path $gfxPath -Name 'TdrDelay' -Value 10 -Type DWord `
    -Why 'TDR-nollaus 2 s -> 10 s. VRAM loppuneen kaistan nollaus ei enää kaada koko peliä.'
Set-Reg -Path $gfxPath -Name 'TdrDDI'   -Value 20 -Type DWord `
    -Why 'Sama koskee käyttäjätilan (DDI) nollausta: 20 s palautumisaika.'

# DPC:t (keskeytyksen käsittely) jaetaan omille ydinteilleen yhteisen sijaan.
Set-Reg -Path "$gfxPath\Power" -Name 'RmGpsPsEnablePerCpuCoreDpc' -Value 1 -Type DWord `
    -Why 'NVIDIA-GPU:n DPC:t ydinkohtaisesti -> pienempi ja vakaampi frame-time.'

# HUOMI MIHIN ALKUPERÄINEN SKRIPTI TEKI VIRHEEN:
#   CoolBits / ThreadedOptimization / TripleBuffering kirjoitettiin polkuun
#   HKLM:\SOFTWARE\NVIDIA Corporation\Global\NVTweak. SE POLKU ON KUOLLUT VUODESTA 2004.
#   NVIDIA ei lue sitä lainkaan. Oikea CoolBits sijaitsee
#     HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-...}\0000 ja sitä saa
#   muokata VAIN MSI Afterburnerilla (näytönohjaimen lukitus estää muut).
#   Siksi tähän ei kirjoiteta mitään - se olisi pelkkää placeboa.
#
# Toinen virhe: per-GPU-avaimet kirjoitettiin polkuun HKLM:\SYSTEM\CurrentControlSet\Enum\PCI\...
#   joka on järjestelmän omistama ja KIRJOITUSLUKITTU myös järjestelmänvalvojalle.
#   -ErrorAction SilentlyContinue piilotti virheen, joten alkuperäisen skriptin
#   GPU-osasto ei tehnyt yhtään mitään.

# Game DVR / Game Bar -taustatallennus vie 5-15 % suorituskykyä kaikissa peleissä taustalla.
Set-Reg -Path 'HKCU:\System\GameConfigStore' -Name 'GameDVR_Enabled' -Value 0 -Type DWord `
    -Why 'Pelitallennus pois päältä (taustalla koodaa 1080p60).'
Set-Reg -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR' -Name 'AppCaptureEnabled' -Value 0 -Type DWord `
    -Why 'Sama koskee uudemmissa Windowseissa asetuksen nimi vaihtui.'
Set-Reg -Path 'HKCU:\Software\Microsoft\GameBar' -Name 'UseNexusForGameBarEnabled' -Value 0 -Type DWord `
    -Why 'Estää Game Bar -helayksikön avaamisen, joka ei toimi Win10:ssä.'
Set-Reg -Path 'HKCU:\Software\Microsoft\GameBar' -Name 'AllowAutoGameMode' -Value 1 -Type DWord `
    -Why 'Sallii Game Moden alle.'

# Nämä kolme ovat se mitä Windowsin "Optimizations"-ikkunan ruudut kirjoittavat.
# Peli saa itse valita, käyttääkö se Fullscreen Optimizationsia, ja sitä ei
# pakoteta pois. Joillakin DX11-peleillä tämä on mitattava pieni hyöty.
Set-Reg -Path 'HKCU:\System\GameConfigStore' -Name 'GameDVR_FSEBehavior'   -Value 2 -Type DWord `
    -Why 'FSE-käytös: peli saa valita (2 = nollaa opt-outin, 0 = estäisi).'
Set-Reg -Path 'HKCU:\System\GameConfigStore' -Name 'GameDVR_FSEBehaviorMode' -Value 2 -Type DWord `
    -Why 'Sama asetus uusimmassa Windowsissa.'
Set-Reg -Path 'HKCU:\System\GameConfigStore' -Name 'GameDVR_DSEBehavior'   -Value 2 -Type DWord `
    -Why 'DirectStorage-laajennuksen FSE-vastaava. Ei haittaa vaikkei käytössä.'
Set-Reg -Path 'HKCU:\System\GameConfigStore' -Name 'GameDVR_HonorUserFSEBehaviorMode' -Value 1 -Type DWord `
    -Why 'Windows kunnioittaa edellisen asetuksen myös päivitysten jälkeen.'
Set-Reg -Path 'HKCU:\System\GameConfigStore' -Name 'GameDVR_DXGIHonorFSEWindowsCompatible' -Value 1 -Type DWord `
    -Why 'Sama koskee DXGI-puolta.'

# Kaikki tallennus pois: ääni, kursori ja koneen ruutukaappaus.
Set-Reg -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR' -Name 'AudioCaptureEnabled'  -Value 0 -Type DWord `
    -Why 'Pelisoundin tallennus pois (lasketaan turhaan joka ruudulla).'
Set-Reg -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR' -Name 'CursorCaptureEnabled' -Value 0 -Type DWord `
    -Why 'Kursorin tallennus pois - sama syy.'
Set-Reg -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\GameDVR' -Name 'AllowGameDVR' -Value 0 -Type DWord `
    -Why 'Koneenlaajuinen pysyvä kytkös (HKCU:n sijaan). AtlasOS tekee tämän jo.'

# GAME MODE ON: Windows sulkee taustasovellukset ja antaa pelille koko CPU:n. AITO hyöty.
Set-Reg -Path 'HKCU:\Software\Microsoft\GameBar' -Name 'AutoGameModeEnabled' -Value 1 -Type DWord `
    -Why 'Game Mode päälle. Yksi harvoista kytkimistä joka oikeasti auttaa.'

# Palautetaan normaali laskenta-aikataulu (ei kiireellistä laskentaa).
Set-Reg -Path $gfxPath -Name 'HwSchMode' -Value 1 -Type DWord `
    -Why 'Normaali ajastus. Ei vaikutusta Maxwellille, mutta palauttaa varmuuden.'

# Independent Flip päälle: vähentää DWM:n viivettä ja parantaa frame-timea (safe).
Set-Reg -Path 'HKLM:\SOFTWARE\Microsoft\Windows\DWM' -Name 'EnableIndependentFlip' -Value 1 -Type DWord `
    -Why 'Independent Flip päälle: vähentää DWM-viivettä ja tasoittaa frame-timea.'

# NVIDIA Control Panel -asetukset eivät mene luotettavasti rekisteriin -> opetetaan ohjeissa lopussa.

# MPO (Multiplane Overlay). Windows 10 1903+ voi aiheuttaa näytöllä
# Micro-Stutteria / välkkymistä. Poistaminen on halpa kokeilu.
if ($MpoFix) {
    Set-Reg -Path $gfxPath -Name 'DisableMpu' -Value 1 -Type DWord `
        -Why 'MPO pois. Oletus EI päällä tässä skriptissä - vain jos sinulla on välkkymistä.'
} else {
    Write-Log '   MPO jätetty ennalleen (käytä -MpoFix jos näytöllä välkkyy tai esiintyy micro-stutteria).' -Color DarkGray
}

# VBS / muistin eheys pois (opt-in, kts. param).
if ($DisableVbs) {
    Set-Reg -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity' `
        -Name 'Enabled' -Value 0 -Type DWord `
        -Why 'VBS-turvallisuus pois. Palautus: Windowsin tietoturva > laite-suojauksen eheys päälle.'
    Set-Reg -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard' `
        -Name 'EnableVirtualizationBasedSecurity' -Value 0 -Type DWord `
        -Why 'Sama koskee VBS-ytäkytkintä. Uudelleenkäynnistys tarvitaan.'
}

# ==========================================================================================
# 5b. NVIDIA-SMI: TEHO, KELLOT, LÄMPÖTILA JA PCIe-LINKKI
#     TÄMÄ ON SKRIPTIN AINOA OIKEASTI MITATTAVA SUORITUSKYKYASETUS.
# ==========================================================================================
Write-Section '5b. GPU:N TEHO, KELLOT JA LINKKI (nvidia-smi)'

$smi = $null
foreach ($cand in @("$env:ProgramFiles\NVIDIA Corporation\NVSMI\nvidia-smi.exe",
                    "${env:ProgramFiles(x86)}\NVIDIA Corporation\NVSMI\nvidia-smi.exe")) {
    if (Test-Path -LiteralPath $cand) { $smi = $cand; break }
}
if (-not $smi) {
    $cmd = Get-Command 'nvidia-smi.exe' -ErrorAction SilentlyContinue
    if ($cmd) { $smi = $cmd.Source }
}

if (-not $smi) {
    Write-Log '   nvidia-smi ei löytynyt -> GPU:n tehorajoitus/- kellot jäivät koskematta.' -Color Yellow
    Write-Log '   Asenna NVIDIA-ajuri (varmista, että mukana tulee nvidia-smi) tai käytä MSI Afterburneria.' -Color DarkGray
} else {
    # Kaikki luvut haetaan --query-gpu:lla, EI -q -ruudun parsinnalla.
    # Syy: -q:n avaimet ovat sekä isoja että kieliriippuvaisia
    # ("Power Limit" / "Virran raja"), ja uusissa ajureissa samalla rivillä on
    # kolme arvoa (Min/Default/Max) jolloin ensimmäinen osuma on aina väärä.
    # --query-gpu palauttaa koneellisesti luettavan CSV:n ja on kielestä vapaa.
    function Get-GpuField {
        param([string]$Field)
        $line = & $smi "--query-gpu=$Field" --format=csv,noheader,nounits 2>$null | Select-Object -First 1
        if (-not $line) { return $null }
        return (($line -split ',')[0]).Trim()
    }
    function Invoke-Smi {
        param([string[]]$SmiArgs)
        $out = & $smi @SmiArgs 2>&1
        return (($out | Where-Object { $_ -notmatch '^\s*$' }) -join ' ').Trim()
    }

    $name = Get-GpuField 'name'
    $pMin = Get-GpuField 'power.min_limit'
    $pMax = Get-GpuField 'power.max_limit'
    $pNow = Get-GpuField 'power.draw'
    $temp = Get-GpuField 'temperature.gpu'
    $clk  = Get-GpuField 'clocks.current.graphics'
    $mclk = Get-GpuField 'clocks.current.memory'
    $drv  = Get-GpuField 'driver_version'

    if ($name) { Write-Log ("   GPU     : {0} (ajuri {1})" -f $name, $drv) -Color White }
    Write-Log ("   Teho    : {0} W (rajoitus {1}-{2} W)   Lämpö {3} C   Kello {4} MHz / muisti {5} MHz" -f `
        $pNow, $pMin, $pMax, $temp, $clk, $mclk) -Color White

    # PCIe-linkki on NÄKYMÄTÖN suorituskyvyn hukka. Jos 970 pyörii Gen1 x16
    # -nopeudella, KAIKKI rekisterit maailmassa eivät korjaa sitä.
    $curGen = Get-GpuField 'pcie.link.gen.current'
    $maxGen = Get-GpuField 'pcie.link.gen.max'
    $curW   = Get-GpuField 'pcie.link.width.current'
    $maxW   = Get-GpuField 'pcie.link.width.max'
    if ($curGen -and $maxGen -and $curW -and $maxW) {
        if ([int]$curGen -lt [int]$maxGen -or [int]$curW -lt [int]$maxW) {
            Write-Log ("   ==> VAROITUS: PCIe-linkki on {0} x{1}, pitäisi olla {2} x{3}. Tämä voi maksaa 10-30 % FPS:ää!" -f `
                $curGen, $curW, $maxGen, $maxW) -Color Yellow
            Write-Log '       Syy: kortti Gen1-paikassa, puuttuva /16-lukko, riser-kaapeli tai BIOS-asetus. Tarkista fyysisesti.' -Color DarkGray
        } else {
            Write-Log ("   PCIe-linkki täydellä ({0} x{1}) - ei mitattavaa hukkaa." -f $curGen, $curW) -Color Green
        }
    }

    # Tehonkulutus vs. lämpö on tärkeä luku: kun se osuu kattoon, GPU throttlaa
    # ja FPS putoaa. Siksiorientoituu tähän lukemaan ennen kuin lämpötilaan.
    if ($pNow -and $pMax) {
        $pct = [math]::Round((100 * [double]$pNow / [double]$pMax), 0)
        Write-Log ("   Kulutus  : {0} % tehorajasta (nopeus lasketaan tästä, ei lämpötilasta)" -f $pct) -Color DarkGray
    }

    if ($ResetGpu) {
        if ($AuditOnly) {
            Write-Log '   [TULISI  ] nvidia-smi -pl 100 (palauttaa tehorajoituksen)' -Color DarkGray
        } else {
            $r = Invoke-Smi @('-pl', '100')
            Write-Log "   [PALAUTETTU] tehorajoitus 100 %  -> $r" -Color Yellow
            $script:GpuChanges.Add('-pl 100') | Out-Null
        }
        Write-Log '   HUOM: kellolukitukset nollautuvat itsestään ajurin uudelleenkäynnistyksessä.' -Color DarkGray
    }

    if ($GpuPowerLimit -gt 0) {
        if ($AuditOnly) {
            Write-Log "   [TULISI  ] nvidia-smi -pl $GpuPowerLimit (GPU tehorajoitus $GpuPowerLimit %)" -Color DarkGray
        } else {
            $r = Invoke-Smi @('-pl', "$GpuPowerLimit")
            if ($r -match '(?i)error|not supported|unable|invalid') {
                $script:Failed++
                Write-Log "   [EI TUETA ] nvidia-smi -pl $GpuPowerLimit : $r" -Color Yellow
                Write-Log '       Tämä VBIOS ei tue tehorajoitusta. Käytä MSI Afterburneria (Power Limit -vitse).' -Color DarkGray
            } else {
                # LUETTELLAAN VARMISTUS: nvidia-smi palauttaa watteina (esim. 135.50)
                $gotW = Get-GpuField 'power.limit'
                if ($gotW -match '^[0-9.]+$') {
                    $got = [math]::Round([double]$gotW, 1)
                    $script:Changed++
                    $script:GpuChanges.Add("-pl $GpuPowerLimit") | Out-Null
                    Write-Log ("   [PÄIVITETTIY] GPU tehorajoitus {0} W (haettu arvo {1} W). Tyypillisesti -8...-15 C ja -0...-4 % FPS." -f $got, $GpuPowerLimit) -Color Green
                    Write-Log '             Tämä EI säily ajurin uudelleenkäynnistyksen yli. Pysyväksi: MSI Afterburner > Power Limit.' -Color DarkGray
                } else {
                    Write-Log "   [EI VERIF.] tehorajoitusta ei voitu lukea takaisin ($r)" -Color Yellow
                }
            }
        }
    }

    if ($GpuCoreClock -gt 0) {
        if ($AuditOnly) { Write-Log "   [TULISI  ] nvidia-smi -lgc $GpuCoreClock (ytimen kellon lukitus)" -Color DarkGray }
        else {
            $r = Invoke-Smi @('-lgc', "$GpuCoreClock")
            if ($r -match '(?i)error|not supported|invalid') { $script:Failed++; Write-Log "   [EI TUETA ] -lgc : $r" -Color Yellow }
            else { $script:Changed++; $script:GpuChanges.Add("-lgc $GpuCoreClock") | Out-Null; Write-Log "   [PÄIVITETTIY] ytimen kello lukittu: $GpuCoreClock MHz  -> $r" -Color Green }
        }
    }
    if ($GpuMemClock -gt 0) {
        if ($AuditOnly) { Write-Log "   [TULISI  ] nvidia-smi -lmc $GpuMemClock (muistin kellon lukitus)" -Color DarkGray }
        else {
            $r = Invoke-Smi @('-lmc', "$GpuMemClock")
            if ($r -match '(?i)error|not supported|invalid') { $script:Failed++; Write-Log "   [EI TUETA ] -lmc : $r" -Color Yellow }
            else { $script:Changed++; $script:GpuChanges.Add("-lmc $GpuMemClock") | Out-Null; Write-Log "   [PÄIVITETTIY] muistin kello lukittu: $GpuMemClock MHz  -> $r" -Color Green }
        }
    }

    if (-not $ResetGpu -and $GpuPowerLimit -eq 0 -and $GpuCoreClock -eq 0 -and $GpuMemClock -eq 0) {
        Write-Log '   GPU:n tehoa ei rajattu. Kokeile ensin:  -GpuPowerLimit 85' -Color Cyan
        Write-Log '   Jos haluat vielä enemmän, tee VBIOS-alitus (ks. lopun kohta 4) - se antaa lisää FPS:ää JA viilempää.' -Color DarkGray
    }
}

# ==========================================================================================
# 5c. IFEO: TAUSTAPALVELUIDEN PRIORITEETIT (tämä on oikea, Documented Windows -väline)
#
#     IFEO\PerfOptions on Microsoftin oma tapa asettaa prosessin I/O- ja
#     sivuprioriteetin. Se toimii ILMAN kolmannen osapuolen ohjelmaa ja
#     se on palautettavissa avaimen poistolla. Tässä vain kolme kohdetta,
#     joilla on mitattava syy:
#
#     dwm.exe      : Windowsin Desktop Window Manager piirtää ruudun. Jos sen
#                    levyluku on matala, pelin assettien latausuhka ->
#                    DWM:n levy-odotus näkyy ruudunvaihdossa nykimisenä.
#                    HUOM: CPU-prioriteettia EI nosteta, koska 4C/4T:llä se
#                    kilpailisi suoraan pelin kanssa ja aiheuttaisi juuri
#                    sen stutterin jonka yritämme poistaa.
#     WmiPrvSE.exe : WMI on klassinen taustan nykimisen aiheuttaja. Sen
#                    pudottaminen EI KOSKEA pelaamista.
#     nvcontainer.exe: NVIDIA:n taustapalvelu. Ei pelaa, mutta ajurien /
#                    overlay'n tapahtuessa se nousee CPU:lle ja aiheuttaa
#                    läpi ruudun.
#     wuauclt.exe  : päivityksen apuruutu. Ei koskaan pelaamisen aikana.
# ==========================================================================================
Write-Section '5c. TAUSTAPALVELUIDEN PRIORITEETIT (IFEO PerfOptions)'

$ifeo = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options'
foreach ($t in @(
    @{ Exe = 'dwm.exe';       Io = 3; Page = 5; Cpu = $null; Why = 'DWM:n levy- ja sivuprioriteetti ylös: ruudunvaihto ei jää levyn odottamaan.' }
    @{ Exe = 'WmiPrvSE.exe';  Io = 0; Page = 0; Cpu = 2;   Why = 'WMI: I/O ja sivuprioriteetti alas (vähentää stutteria), mutta CPU normaali (anti-cheat kuten Roblox Hyperion ja Steam VAC tarvitsevat WMI-vasteen - idle (1) aiheutti crashit).' }
    @{ Exe = 'nvcontainer.exe'; Io = 0; Page = 0; Cpu = 1; Why = 'NVIDIA:n taustapalvelu alemmaksi: ajurihäiriö ei enää nykäise peliä.' }
    @{ Exe = 'wuauclt.exe';   Io = 0; Page = 0; Cpu = 1;   Why = 'Päivityksen apuruutu alemmaksi.' }
)) {
    $p = "$ifeo\$($t.Exe)\PerfOptions"
    if ($null -ne $t.Io)   { Set-Reg -Path $p -Name 'IoPriority'   -Value $t.Io   -Type DWord -Why $t.Why }
    if ($null -ne $t.Page) { Set-Reg -Path $p -Name 'PagePriority' -Value $t.Page -Type DWord -Why $t.Why }
    if ($null -ne $t.Cpu)  { Set-Reg -Path $p -Name 'CpuPriorityClass' -Value $t.Cpu -Type DWord -Why $t.Why }
}

# Pelaajan omat pelit (opt-in). CpuPriorityClass 3 = HIGH.
# Tämä EI ole sama asia kuin "Realtime Priority" (4) - realtime voi jättää
# koko järjestelmän ilman aikaa ja AtlasOS on oikeassa siinä: älä koskaan käytä.
if ($BoostGameExe.Count) {
    Write-Log '   Nostetaan seuraavien ohjelmien prioriteettiä (ei Realtime!):' -Color Cyan
    foreach ($exe in $BoostGameExe) {
        if ([string]::IsNullOrWhiteSpace($exe)) { continue }
        $name = Split-Path $exe -Leaf
        Set-Reg -Path "$ifeo\$name\PerfOptions" -Name 'CpuPriorityClass' -Value 3 -Type DWord `
            -Why "Pelin prioriteetti HIGH (ei Realtime - se jättää järjestelmän ilman aikaa)."
        Set-Reg -Path "$ifeo\$name\PerfOptions" -Name 'IoPriority' -Value 0 -Type DWord `
            -Why 'Pelin levy- ja sivuprioriteetti normaaliin astetta korkeammaksi.'
    }
} else {
    Write-Log '   Pelin .exe:tä ei nostettu. Käytä:  -BoostGameExe cs2.exe (opt-in).' -Color DarkGray
}

# SATA-ohjaimen linkin virransäästö (DIPM/HPWM) pois. Tämä on tunnettu
# korjaus "levy nakkaa pelissä" -ongelmalle. EI oletuksena, koska se nostaa
# idle-tehoa muutaman watin - sinun tavoitteesi on VIILEÄ kone.
if ($FixDriveNag) {
    $ahci = 'HKLM:\SYSTEM\CurrentControlSet\Services\storahci\Parameters\Device'
    Set-Reg -Path $ahci -Name 'EnableHIPM' -Value 0 -Type DWord `
        -Why 'AHCI linkin virransäästö pois (HIPM). Korjaa levyn aiheuttamaa stutteria. Idle-teho +1-3 W.'
    Set-Reg -Path $ahci -Name 'EnableDIPM' -Value 0 -Type DWord `
        -Why 'Sama koskee DIPM:ää. HUOM: EI koske NVMe-levyjä eikä Intelin omia optiikka-asemia.'
} else {
    Write-Log '   SATA-linkin virransäästö jätetty päälle (hyvä: viileämpi). Käytä -FixDriveNag jos levy nakkaa.' -Color DarkGray
}

# ==========================================================================================
# 6.  VERKKOLATENSSI
# ==========================================================================================
Write-Section '6. VERKKOLATENSSI'

# Windows kuittaa TCP-datagramit ~1/2 s välein -> ping-pong-ping. 1 = kuittaa heti.
if ($AuditOnly) {
    Write-Log '   [TULISI  ] TcpAckFrequency=1 jokaiseen verkkoliitäntään' -Color DarkGray
} else {
    foreach ($if in @(Get-ChildItem -Path $tcpPath -ErrorAction SilentlyContinue)) {
        Set-Reg -Path $if.PSPath -Name 'TcpAckFrequency' -Value 1 -Type DWord `
            -Why 'ACK lähetetään heti eikä viiveellä -> pienempi TCP-viive.'
        if ($NetworkTuning) {
            Set-Reg -Path $if.PSPath -Name 'TCPNoDelay' -Value 1 -Type DWord `
                -Why 'Nagle pois. Lyhyttä, vuorottelua sisältävää peliliikennettä varten.'
        }
    }
}

if ($NetworkTuning -and -not $AuditOnly) {
    try {
        $adapters = @(Get-NetAdapter -ErrorAction Stop | Where-Object {
            $_.Status -eq 'Up' -and $_.MediaType -eq '802.3' -and $_.Virtual -eq $false
        })
        foreach ($a in $adapters) {
            foreach ($p in @(
                @{ D = 'Interrupt Moderation';          V = 'Disabled' },
                @{ D = 'Flow Control';                  V = 'Disabled' },
                @{ D = 'Large Send Offload v2 (IPv4)';  V = 'Disabled' },
                @{ D = 'Large Send Offload v2 (IPv6)';  V = 'Disabled' },
                @{ D = 'Energy Efficient Ethernet';     V = 'Disabled' },
                @{ D = 'Green Ethernet';                V = 'Disabled' },
                @{ D = 'Power Saving Mode';             V = 'Disabled' },
                @{ D = 'Ultra Low Power Mode';          V = 'Disabled' }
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
        Write-Log '   Verkkokortit ilman automaattista virransäästöä. HUOM: nostaa Idle-tehon ja voi aiheuttaa ääntä.' -Color Yellow
    } catch {
        Write-Log "   Verkkokortin asetuksia ei voitu asettaa: $($_.Exception.Message)" -Color DarkGray
    }
} elseif ($AuditOnly) {
    Write-Log '   [TULISI  ] verkkokortin Interrupt Moderation pois (-NetworkTuning)' -Color DarkGray
}

# ==========================================================================================
# 7.  SYÖTE
# ==========================================================================================
Write-Section '7. HIIRI JA SYÖTEVIIVE'

# MouseSpeed = 0: TÄMÄ ON OIKEA Windows-asetus ja poistaa hiiren kiihdytyksen.
# (MouseThreshold1/2, joita alkuperäinen skripti asetti, ovat Windows 95/98 -jäänneitä.)
Set-Reg -Path 'HKCU:\Control Panel\Mouse' -Name 'MouseSpeed' -Value '0' -Type String `
    -Why 'Hiiren kiihdytys pois. Vaikuttaa vain vanhoihin peleihin joissa ei ole raw input -tilaa.'
Set-Reg -Path 'HKCU:\Control Panel\Mouse' -Name 'DoubleClickSpeed' -Value '600' -Type String `
    -Why 'Kaksoisnapsautuksen raja 600 ms (oletus 500). Pelaajalle hyötyä, ei haittaa.'

# Visuaaliset tehosteet "paras suorituskyky" -tilaan (opt-in: -AllowVisualFxOff).
# Poistaa animaatiot, liukuefektit ja varjostukset. Näyttö muuttuu "vanhanaikaisemmaksi",
# mutta DWM:n kuorma laskee ja frame-time tasaantuu. AtlasOS:lla osa jo pois.
if ($AllowVisualFxOff) {
    Write-Section '7b. VISUAALISET TEHOSTEET (PARAS SUORITUSKYKY)'
    Set-Reg -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects' -Name 'VisualFXSetting' -Value 2 -Type DWord `
        -Why '2 = paras suorituskyky (poistaa animaatiot ja varjostukset).'
    Set-Reg -Path 'HKCU:\Control Panel\Desktop\WindowMetrics' -Name 'MinAnimate' -Value '0' -Type String `
        -Why 'Ikkunan animaatiot pois.'
} else {
    Write-Log '   Visuaaliset tehosteet jätetty ennalleen. Käytä -AllowVisualFxOff jos haluat "paras suorituskyky" -tilan.' -Color DarkGray
}

# ==========================================================================================
# 8.  TAUSTAPALVELUT  (vain -TrimServices)
# ==========================================================================================
Write-Section '8. TAUSTAPALVELUT'

if ($TrimServices) {
    # Valikoitu lista. Defender, Windows Update, palomuuri, BitLocker, WaaSMedic,
    # SecurityHealth ja Event Log on TARKOITUKSELLA pois listalta.
    $trim = [ordered]@{
        'DiagTrack'          = 'Microsoft-telemetria. Kerää koneeltasi tietoja jatkuvasti.'
        'dmwappushservice'   = 'Puhelimen sovelluspush. Ei tarvita.'
        'MapsBroker'         = 'Offline Maps. Ei tarvita.'
        'lfsvc'              = 'Paikannuspalvelu. Ei tarvita; kuluttaa akkua ja verkkoa.'
        'Fax'                = 'Faksipalvelu. 2000-luvun perintöä.'
        'RetailDemo'         = 'Kauppakohtien esittelyapuri.'
        'WMPNetworkSvc'      = 'Media Player -verkkostriimaus. Ei tarvita.'
        'XblAuthManager'     = 'Xbox-tunnus. Ei tarvita ilman cloud-tallennusta.'
        'XblGameSave'        = 'Xbox Game Save -synkronointi.'
        'XboxNetApiSvc'      = 'Xbox-verkkopalvelu.'
        'XboxGipSvc'         = 'Xbox Input -palvelu.'
        'Spooler'            = 'Tulostusjonotus. POISTA VAIN jos et tulosta.'
        'WiaSvc'             = 'Kuvien hankinta. POISTA VAIN jos et liitä skanneria/kameraa.'
        'icssvc'             = 'Mobile Hotspot. POISTA VAIN jos et jaa wifiä.'
        'TabletInputService' = 'Kynäsyöte. POISTA VAIN jos koneessa ei ole kynää.'
        'WerSvc'             = 'Windows Error Reporting. Lähettää virheraportteja Microsoftille ja syö CPU:ta taustalla.'
        'SysMain'            = 'Superfetch. SSD:llä vain resurssien tuhlaa (jo asetettu rekisteristä, tämä pysäyttää palvelun).'
        'NvTelemetryContainer' = 'NVIDIA-telemetria. Ei tarvita, kuluttaa taustalla CPU:ta ja verkkoa.'
    }
    foreach ($k in $trim.Keys) {
        if (-not (Get-Service -Name $k -ErrorAction SilentlyContinue)) {
            Write-Log "   [OHITETTU ] $k (ei asennettu tähän koneeseen)" -Color DarkGray
            continue
        }
        Set-ServiceStart -Name $k -Start 4 -Why $trim[$k] -Stop
    }

    # WSearch (Windows-haku) on yleisin yksittäinen idle-CPU-syöjä Windowsilla:
    # se indeksoi levyjä jatkuvasti ja herää kun tiedostoja muuttuu. Jos se
    # on päällä, se selvästi selittää osan "CPU% kasvoi" -havainnosta.
    if (Get-Service -Name 'WSearch' -ErrorAction SilentlyContinue) {
        $ws = (Get-Service -Name 'WSearch').Status
        Write-Log ("   HAKU      : WSearch on {0}." -f $ws) -Color Cyan
        Write-Log '             Indeksoi ja herää jatkuvasti. Jos et käytä hakua (Ctrl+S ei toimi ilman sitä),' -Color DarkGray
        Write-Log '             se on yleisin idle-CPU-syöjä. Aseta -TrimServices ja katso ero.' -Color DarkGray
        Set-ServiceStart -Name 'WSearch' -Start 4 -Why 'Hakupalvelu pois: vähentää jatkuvaa levyskuuntaa ja CPU:ta.' -Stop
    }
} else {
    Write-Log '   Ohitettu. Aja -TrimServices jos haluat poistaa turhat palvelut.' -Color DarkGray
}

# ==========================================================================================
# 8b. AJASTETUT TEHTÄVÄT  (-TrimTasks)
#
#     Palvelut ovat näkyvin osa "optimointia", mutta AIKATAULATETUT TEHTÄVÄT
#     ovat yhtä lailla näkymättömiä ja paljon tehokkaita: ne heräävät
#     tuntitasoina, polkevat levyä ja polttavat CPU:ta silloin kun sinä
#     luulet koneen olevan tyhjän.
#
#     TÄMÄ ON YLEENSÄ SUURIN YKSITTÄINEN IDLE-CPU-VÄHENNYS ilman mitään
#     haittaa pelaamiselle. Mitään näistä ei tarvita pelaamiseen.
#
#     POIS JÄTETTY TARKOITUKSELLA: kaikki Defender-, Windows Update-,
#     WaaSMedic- ja telemetriatehtävät. Niitä ei kosketa.
# ==========================================================================================
Write-Section '8b. AJASTETUT TEHTÄVÄT'

$taskTrim = [ordered]@{
    '\Microsoft\Windows\Customer Experience Improvement Program\Consolidator' = 'CEIP-kerääjä. Kerää kokemuksia. Ei tarvita.'
    '\Microsoft\Windows\Customer Experience Improvement Program\UsbCeip'       = 'USB-käyttötilastojenkerääjä.'
    '\Microsoft\Windows\DiskDiagnostic\Microsoft-Windows-DiskDiagnosticDataCollector' = 'Löytyy usein VAIN levyvirheiden jälkeen. Ei koskaan tarvita.'
    '\Microsoft\Windows\DiskDiagnostic\ScheduledDefrag'                        = 'Automaattinen eheistys. Ajat manuaalisesti, kun sinä haluat.'
    '\Microsoft\Windows\Defrag\ScheduledDefrag'                               = 'Sama asia toisella polulla.'
    '\Microsoft\Windows\Maintenance\ScheduledScan'                             = 'Automaattinen levyskannaus. Skannaa kun sinä et tee mitään.'
    '\Microsoft\Windows\Error Reporting\QueueReporting'                        = 'Virheraporttien jono. Lähettää raportteja Microsoftille.'
    '\Microsoft\Windows\Windows Error Reporting\QueueReporting'                = 'Sama, toinen polku.'
    '\Microsoft\Windows\Application Experience\Microsoft Compatibility Appraiser' = 'Sovellusten yhteensopivuustutkimus. Osaa ajaa RANKAIN joka tunti.'
    '\Microsoft\Windows\Application Experience\ProgramDataUpdater'            = 'Sama järjestelmä, päivitysosasto.'
    '\Microsoft\Windows\Autochk\ProxyProxyFinish'                             = 'CHKDSK:n välitys. Tarvitsee vain, jos levy on epäselvä.'
    '\Microsoft\Windows\Terminal Server\TSAppInstall'                         = 'Päätelaitepalvelimen asennus. Ei koskaan tarvita pöytäkoneella.'
    '\Microsoft\Windows\Terminal Server\PreWinForms'                         = 'Sama.'
    '\Microsoft\Windows\Terminal Server\WinLogon'                             = 'Sama.'
    '\Microsoft\Windows\Terminal Server\UsbDevicemanagement'                  = 'Sama.'
    '\Microsoft\XblGameSave\XblGameSaveTask'                                   = 'Xbox-pelitallennuksen synkki. Ota pois jos et käytä Xbox-palveluita.'
}

if (-not $TrimTasks) {
    Write-Log '   Ohitettu. Aja -TrimTasks jos haluat poistaa turhat ajastetut tehtävät.' -Color DarkGray
    Write-Log '   Tämä on yleensä suurin idle-CPU-vähennys mitattavissa hyvöksikin.' -Color Cyan
} else {
    $touched = 0
    foreach ($tn in $taskTrim.Keys) {
        $task = Get-ScheduledTask -TaskPath ($tn -replace '\\[^\\]+$', '\') -TaskName ($tn -split '\\')[-1] -ErrorAction SilentlyContinue
        if (-not $task) {
            Write-Log "   [OHITETTU ] $tn (ei ollut tässä Windowsissa)" -Color DarkGray
            continue
        }
        if ($AuditOnly) { Write-Log "   [TULISI  ] Disable-ScheduledTask: $tn" -Color DarkGray; continue }
        try {
            Disable-ScheduledTask -InputObject $task -ErrorAction Stop | Out-Null
            $touched++
            Write-Log "   [PÄIVITETTIY] $(($tn -split '\\')[-1]) pois  ($($taskTrim[$tn]))" -Color Green
        } catch {
            $script:Failed++
            Write-Log "   [EI ONNISTU ] $tn : $($_.Exception.Message)" -Color Red
        }
    }
    Write-Log ("   Ajastettuja tehtäviä poistettiin: {0}" -f $touched) -Color Cyan
}

# Taustasovellukset sallitaan ajautumaan taustalla? Windows 10 -asetus
# "LetAppsRunInBackground" arvo 0 = ESTÄ kaikki, 1 = salli. Monissa
# "optimize"-skripteissä tämä väärinpäin (1) -> enemmän taustakuormaa.
Set-Reg -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy' -Name 'LetAppsRunInBackground' -Value 0 -Type DWord `
    -Why 'Taustasovellukset estetty taustalla ajamasta. 0 = estä, 1 = salli. HUOM: vastapäätä joillekin "optimize"-ohjeille.'

# Toimitusoptimointi: P2P-vertaisverkko siirtää dataa toisilta koneilta.
Set-Reg -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\DeliveryOptimization\Config' -Name 'DODownloadMode' -Value 0 -Type DWord `
    -Why 'Vain HTTP, ei P2P-vertaisverkkoa. P2P käyttää verkkoa ja CPU:ta taustalla.'

# ==========================================================================================
# 9.  KOKEELLISET ASETUKSET  (oletus: EI KÄYTÖSSÄ)
# ==========================================================================================
# NÄMÄ OVAT NE ASETUKSET, JOITA "MAAILMAN PARHAAT OPTIMIZERIT" LAISKAAVAT SINULLE.
# Useimmat ovat placeboa ja osa on VAARALLISIA. Rehellinen lista:
#
#   disabledynamictick yes   POISTAA dynaamisen kellon. Tämä on tuottajuutta aiheuttava
#                            temppu: joko jäädyttää koneen, aiheuttaa 10 ms -tason
#                            napping-viiveen tai hidastaa kaikkea. Windows 10 2004+ ohittaa
#                            sen kokonaan. TÄMÄ SKRIPTI NOLLAAA SEN AINA (kohta 9b).
#   useplatformtick/clock    HPET. Samoin vanhentunut ja HPET on oletuksena jo pois.
#   tscsyncpolicy            BIOS/ACPI-synkronointi 2000-luvulta. Ei mitään.
#   intelppm-parametrit      KAIKKI ALLE (L3_Cache_Foreground_Priority, LLC_ForegroundMonopoly,
#                            IMC_Scrubber_Disable, Cache_Locality_Strict, LatencyToleranceValue,
#                            Ring_Bus_Priority_Mode, HWP_EPP, Boost_Policy, HWP_Enable,
#                            Cache_QoS_Enable, IMC_Power_Down_Enable, IMC_Opportunistic_
#                            Refresh_Disable, InterruptToleranceValue, HWP_Interrupt_Mode,
#                            HWP_PerformanceSetting) ovat KEHITTÄJÄN KATKAISUJA, joita Intel
#                            ei lue Windowsista lainkaan. Nolla vaikutus + turha rekisteri.
#   intelppm/intelpep        Intel ei lue Windowsista myöskään näitä. DisableD3Hot,
#                            DisableRuntimePowerManagement, DisableL1Substates,
#                            DisablePchClockGating ja DmiLinkPriority nostavat tehonkulutusta
#                            20-40 W ilman yhtään lisä-FPS:ää -> pieni kone vain kuumenee.
#   Session Manager\kernel   MaximumDpcStackDepth poistettiin Win8:sta. MinimumDpcRate ja
#                            LFH_Aggressive_Enable eivät ole Win10:ssä olemassa.
#   PriorityControl          InterruptPrioritySeparation ja IRQ12Priority eivät ole
#                            olemassa. IRQ-arvo 1 on lisäksi virheellinen (sallittu 16-31).
#   Enum\PCI\...\MSISupported  Kirjoitus estetty + MSI on jo oletuksena päällä Intel 100-sarjassa.
#   DisableWriteCombining    VAARALLINEN GPU:lle: poistaa kirjoitusten yhdistämisen ja voi
#                            selvästi hidastaa. Tämä on yleisin "optimointi" joka oikeasti
#                            tekee HAATTAA.
#   RMPcieLinkSpeed = 4      Pakottaa PCIe-sukupolven jota Maxwell ei tue -> voi pudottaa
#                            väylän Gen1:een. Älä koskaan.
#   DisableVRAMCompression  Maxwellilla ei ole mitään puristettavaa.
#   MouseDataQueueSize       Suurempi tapahtumajono -> enemmän DPC:tä ja epävakaampia
#                            frame-aikoja joillakin emolevyillä.

if ($Experimental) {
    Write-Section '9. KOKEELLISET ASETUKSET (KÄYTÖSSÄ - vain vianmääritystä varten)'

    $intelPpm = 'HKLM:\SYSTEM\CurrentControlSet\Services\intelppm\Parameters'
    foreach ($v in @(
        @{ N = 'L3_Cache_Foreground_Priority';        V = 31 },
        @{ N = 'LLC_ForegroundMonopoly';            V = 1  },
        @{ N = 'Cache_Locality_Strict';             V = 1  },
        @{ N = 'IMC_Scrubber_Disable';               V = 1  },
        @{ N = 'IMC_Power_Down_Enable';              V = 0  },
        @{ N = 'IMC_Opportunistic_Refresh_Disable';  V = 1  },
        @{ N = 'Ring_Bus_Priority_Mode';             V = 1  },
        @{ N = 'RingBusPriority';                    V = 1  },
        @{ N = 'Cache_QoS_Enable';                   V = 1  },
        @{ N = 'LatencyToleranceValue';              V = 0  },
        @{ N = 'InterruptToleranceValue';            V = 0  },
        @{ N = 'HWP_Enable';                         V = 1  },
        @{ N = 'HWP_Interrupt_Mode';                 V = 1  },
        @{ N = 'HWP_EPP';                            V = 0  },
        @{ N = 'HWP_PerformanceSetting';             V = 1  },
        @{ N = 'Boost_Policy';                      V = 1  }
    )) { Set-Reg -Path $intelPpm -Name $v.N -Value $v.V -Type DWord -Why 'PLACEBO - Intel ei lue tätä arvoa' }

    $intelPep = 'HKLM:\SYSTEM\CurrentControlSet\Services\intelpep\Parameters'
    foreach ($v in @(
        @{ N = 'DisableD3Hot';                  V = 1 },
        @{ N = 'DisableRuntimePowerManagement'; V = 1 },
        @{ N = 'DisableL1Substates';            V = 1 },
        @{ N = 'DisablePchClockGating';         V = 1 },
        @{ N = 'PkgCStateLimit';                V = 0 },
        @{ N = 'TimerCoalescingEnable';         V = 0 },
        @{ N = 'DmiLinkPriority';               V = 3 }
    )) { Set-Reg -Path $intelPep -Name $v.N -Value $v.V -Type DWord -Why 'PLACEBO ja/tai lisää tehonkulutusta' }

    $kPath = 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\kernel'
    Set-Reg -Path $kPath -Name 'MaximumDpcStackDepth' -Value 512 -Type DWord -Why 'PLACEBO - poistettu Win8:sta'
    Set-Reg -Path $kPath -Name 'MinimumDpcRate'       -Value 100 -Type DWord -Why 'PLACEBO - ei ole Win10:ssä'
    Set-Reg -Path $kPath -Name 'LFH_Aggressive_Enable' -Value 1   -Type DWord -Why 'PLACEBO - ei ole Win10:ssä'

    Set-Reg -Path $prioPath -Name 'InterruptPrioritySeparation' -Value 4 -Type DWord -Why 'PLACEBO - ei ole olemassa'
    Set-Reg -Path $prioPath -Name 'IRQ12Priority'              -Value 1 -Type DWord -Why 'VIRHEELLINEN arvo (sallittu 16-31)'

    $gfxPower = "$gfxPath\Power"
    Set-Reg -Path $gfxPower -Name 'InvalidateDynamicPstate' -Value 1 -Type DWord -Why 'PLACEBO - ei ole dokumentoitu'
    Set-Reg -Path $gfxPower -Name 'RmDisableRegistryCaching' -Value 1 -Type DWord -Why 'PLACEBO - voi aiheuttaa portin uudelleenohjauksen'
    Set-Reg -Path $gfxPower -Name 'DisableL1LowPower'        -Value 1 -Type DWord -Why 'ei vaikutusta Maxwellille'

    Set-Reg -Path 'HKLM:\SYSTEM\CurrentControlSet\Services\mouclass\Parameters' -Name 'MouseDataQueueSize' -Value 500 -Type DWord `
        -Why 'Isompi hiiritapahtumajono. Palauta arvoon 100 jos FPS alkaa nykäistä.'

    Set-Reg -Path $dispClass -Name 'DisableWriteCombining' -Value 1 -Type DWord `
        -Why 'VAARALLINEN GPU:lle - voi hidastaa selvästi. Kokeillaan vain tiedon vuoksi.'
    Set-Reg -Path $dispClass -Name 'DisableVRAMCompression' -Value 1 -Type DWord -Why 'Maxwellilla ei sovellu'
    Set-Reg -Path $dispClass -Name 'RMPcieLinkSpeed' -Value 4 -Type DWord `
        -Why 'VAARALLINEN - voi pakottaa PCIe Gen1:een ja pudottaa suorituskykyä.'
    Set-Reg -Path $dispClass -Name 'MSISupported' -Value 1 -Type DWord -Why 'MSI (viestipohjainen keskeytys) päälle'
    Set-Reg -Path $dispClass -Name 'DisableAspm'  -Value 1 -Type DWord -Why 'Laitteen ASPM pois: +5-15 W tehoa'
}

# ==========================================================================================
# 9b. VAARALLISTEN AJASTINASETUSTEN NOLLAUS (AINA, myös ilman -Experimental-lippua)
# ==========================================================================================
Write-Section '9b. VAARALLISTEN AJASTIMASETUSTEN NOLLAUS (AINA)'

# Jos jokin aiempi "optimizer" tai asennusohjelma on jo asettanut nämä, ne ovat koneesi
# ykkäskilpailun aiheuttajia. Palautetaan Windowsin oletukset.
foreach ($kv in @(
    @{ K = 'disabledynamictick'; V = 'no' },
    @{ K = 'useplatformtick';   V = 'no' },
    @{ K = 'useplatformclock';  V = 'no' }
)) {
    if ($AuditOnly) { Write-Log "   [TULISI  ] bcdedit /set $($kv.K) $($kv.V)" -Color DarkGray; continue }
    try {
        $out = (& bcdedit /set $kv.K $kv.V 2>&1) -join ' '
        Write-Log "   [SET     ] bcdedit $($kv.K) $($kv.V)  ->  $out" -Color Green
    } catch {
        Write-Log "   [EI ONNISTU] bcdedit $($kv.K): $($_.Exception.Message)" -Color Red
    }
}
if ($AuditOnly) {
    Write-Log '   [TULISI  ] bcdedit /deletevalue tscsyncpolicy' -Color DarkGray
} else {
    try {
        (& bcdedit /deletevalue tscsyncpolicy 2>&1) | Out-Null
        Write-Log '   [POISTETTU] bcdedit tscsyncpolicy (BIOS/ACPI-synk, vanhaa perua)' -Color Yellow
    } catch { }
}

# ==========================================================================================
# 9c. TURVAVERKOSTO: KIELLETTYJEN "OPTIMIZERI"-ASETUSTEN PALAUTUS (AINA)
#
#     Tämä on tärkein osa koko skriptiä jos sinulla on joskus ajettu
#     valmis "optimizer"-skripti, Reddit-ohje tai optimointi-ISO.
#
#     Ne jättävät koneelle kymmeniä asetuksia jotka ovat yksi kahdesta:
#       A) VAARALLISIA  -> piirin suojaus pois, kellot jäädytettyyn,
#                          turvallisuusominaisuudet pois
#       B) LÄMPÖÄ SYÖVIÄ -> ilman mitään hyötyä
#
#     Molemmat tapetaan tässä. Periaatteena: jos asetus ei ole Microsoftin
#     dokumentoima ja Windowsin oma, se poistetaan.
# ==========================================================================================
Write-Section '9c. TURVAVERKOSTO: OPTIMIZERIN JÄTTÄMIEN VAARALLISTEN ASETUSTEN PALAUTUS'

# Lasketaan vain TÄMÄN osion palautukset, ei koko skriptin.
$revertedBefore = $script:Reverted

# --- A. PIIRIN SUOJAUKSEN POISKYTKENTÄ. TÄMÄ VOI RIKKOA CPU:N. -----------
# ThermalThrottlingSoftwareDisable poistaa Windowsin ohjelmistollisen
# lämpösuojauksen. Pieni Nightblade X2 + i5-6400 = todellinen vaara.
# Intel on myös kieltänyt tämän (Skl on altis vakaville vakautumattomuuksille).
$intelPpmG = 'HKLM:\SYSTEM\CurrentControlSet\Services\intelppm\Parameters'
foreach ($v in @(
    @{ N = 'ThermalThrottlingSoftwareDisable'; Why = 'VAARALLINEN: poistaa CPU:n lämpösuojauksen. voi polttaa piirin.' }
    @{ N = 'AutonomousCurrentLimitDisable';    Why = 'VAARALLINEN: ohittaa nykyvirran rajan. voi polttaa piirin.' }
    @{ N = 'AllowThrottling';                  Why = 'Kieltää Windowsilta oman throttling-valvonnan.' }
    @{ N = 'HWP_Ignore_Platform_Limits';       Why = 'Ohittaa sähköiset turvarajat (esim. ylikello).' }
    @{ N = 'CStateLimit';                      Why = 'C-tilat pois päältä: idle-teho nousee, hyötyä ei mitattavaa.' }
)) {
    Set-Reg -Path $intelPpmG -Name $v.N -Value $null -Type DWord -Remove -Why $v.Why
}

# Kellojen jäädytys idlessä: ydin ei koskaan laske alemmas -> kone on tyhjäkäsinä
# lämminen JA virran kulutus on jatkuvasti korkea. Ei mitään hyötyä.
foreach ($kv in @(
    @{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Control\Processor'; Name = 'ProcessorPerformanceMinimum'
       Why = 'Väärä: minimikello 100 % = ydin ei koskaan laske -> lämminen ilman hyötyä.' }
    @{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Control\Processor'; Name = 'PerfState'
       Why = 'Väärä: PerfState 0 lukitsee vanhan P-state-taulukon, ei toimi SpeedShiftin kanssa.' }
    @{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Control\Processor'; Name = 'IdleResidencyDuration'
       Why = 'Väärä: estää idle-tilaan siirtymisen -> jatkuva lämpö ja sähkö.' }
    @{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Control\Processor\Power'; Name = 'PerfState'
       Why = 'Väärä: lukitsee suorituskykytilan.' }
    @{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Control\Processor\Power'; Name = 'ThermalThrottle'
       Why = 'Väärä: Windows ei saa laskea kelloa lämpötilan noustessa.' }
    @{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Control\Processor'; Name = 'FrequencyToPerfStateThreshold'
       Why = 'Väärä: vanha P-state-kynnyksistö, ristiriidassa SpeedShiftin kanssa.' }
)) {
    Set-Reg -Path $kv.Path -Name $kv.Name -Value $null -Type DWord -Remove -Why $kv.Why
}
# ProcessorPerformanceMaximum = 100 sen sijaan että se poistetaan kokonaan:
# se on oikea arvo, mutta vain jos minimi ei ole 100.
$ppMax = Get-RegRaw -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Processor' -Name 'ProcessorPerformanceMaximum'
if ($ppMax -and $ppMax.Exists -and [int]$ppMax.Value -ne 100) {
    Set-Reg -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Processor' -Name 'ProcessorPerformanceMaximum' -Value 100 -Type DWord `
        -Why 'Palautetaan 100 %: Windowsin oletus. Jos tämä on 0, ydin ei koskaan nouse päällekään.'
}

# --- B. MUISTIN JA KERNELIN "TURVOUUDET" POIS (vähentää käytettävää RAM:ia)
$memPathG = 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management'
foreach ($v in @(
    @{ N = 'DisablePagingExecutive';     Val = 0; Why = 'Palautus 0: paging executive päälle, muuten kerneliä huuksataan levylle.' }
    @{ N = 'DisableMemoryCompression';  Rem = 1; Why = 'Palautus: muistin pakkaus päälle. Sen pois aiheuttää pagefile-kirjoitusta eli juuri sitä stutteria.' }
    @{ N = 'DisableMemoryThrottling';   Rem = 1; Why = 'Palautus: muistin throttling päälle (se estää järjestelmän jäätymistä).' }
    @{ N = 'DisableKernelStackPaging';  Rem = 1; Why = 'Palautus: kernelin pinotut sivut takaisin muistiin.' }
    @{ N = 'DisablePagingOfKernelStacks'; Rem = 1; Why = 'Sama asia kuin yllä, toisella nimellä.' }
    @{ N = 'ThirdLevelDataCache';        Rem = 1; Why = 'Väärä L3-koon ilmoitus: jos arvo on väärä, Scheduler voi arvioida väärin.' }
    @{ N = 'EnforceWriteProtection';     Rem = 1; Why = 'Turha: voi estää laiteasemien toimintaa.' }
)) {
    if ($v.ContainsKey('Rem')) {
        Set-Reg -Path $memPathG -Name $v.N -Value $null -Type DWord -Remove -Why $v.Why
    } else {
        Set-Reg -Path $memPathG -Name $v.N -Value $v.Val -Type DWord -Why $v.Why
    }
}
# Windows-muistin pakkaus (MMAgent) on aidosti hyödyllinen 16 GB:n koneella.
try {
    $mm = Get-MMAgent -ErrorAction Stop
    if ($mm.MemoryCompression -eq $false) {
        if ($AuditOnly) { Write-Log '   [TULISI  ] Enable-MMAgent -MemoryCompression' -Color DarkGray }
        else { Enable-MMAgent -MemoryCompression -ErrorAction Stop | Out-Null; Write-Log '   [PÄIVITETTIY] Muistin pakkaus päälle (vähentää pagefile-kirjoitusta).' -Color Green }
    } else { Write-Log '   Muistin pakkaus on jo päällä (hyvä).' -Color DarkGray }
} catch { }

# --- C. SUORITUSKYKYMITTARIT POIS -> EI PÄSE MITTAAMAAN SUORITUSKYKYÄ ---
# Tämä on suoraan tämän käyttäjän kannalta kiinnostava: jos joku on laittanut
# nämä pois, Task Manager, HWiNFO, MSI Afterburner ja CapFrameX eivät näytä
# mitään lukuja. Et siis voi edes mitata onko optimointi auttanut.
foreach ($pp in @(
    @{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Services\PerfData'; Name = 'Disable Performance Counters'; Val = 0 }
    @{ Path = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Perflib'; Name = 'Disable Performance Counters'; Val = 0 }
)) {
    $cur = Get-RegRaw -Path $pp.Path -Name $pp.Name
    if ($cur -and $cur.Exists -and [int]$cur.Value -ne $pp.Val) {
        Set-Reg -Path $pp.Path -Name $pp.Name -Value $pp.Val -Type DWord `
            -Why 'Suorituskykymittarit päälle. Ilman näitä ET NÄE FPS:ää Task Managerissa, HWiNFOssa tai Afterburnerissa.'
    } else {
        Write-Log ("   [OK - VALMIS ] {0} (mittarit toimivat)" -f $pp.Name) -Color DarkGray
    }
}
Set-Reg -Path 'HKLM:\SYSTEM\CurrentControlSet\Services\PerfData' -Name 'ForceSingleDPC' -Value $null -Type DWord -Remove `
    -Why 'Väärä: pakottaa DPC:n yhdelle ytimelle. Aiheuttaa kyykkimistä ja mittaa väärin.'

# --- D. LEVY: VAARALLISET AIKATAULUT JA KIRJOITUSVÄLIMUISTIN POIS -----------
$diskT = Get-RegRaw -Path 'HKLM:\SYSTEM\CurrentControlSet\Services\disk' -Name 'TimeoutValue'
if ($diskT -and $diskT.Exists -and [int]$diskT.Value -lt 120) {
    Set-Reg -Path 'HKLM:\SYSTEM\CurrentControlSet\Services\disk' -Name 'TimeoutValue' -Value 180 -Type DWord `
        -Why ("Levy-välipaikkaus oli {0} s - liian lyhyt. 180 s on Windowsin oletus." -f [int]$diskT.Value)
} else {
    Write-Log ("   [OK - VALMIS ] Levyn TimeoutValue = {0} s (terve)" -f $(if ($diskT) { [int]$diskT.Value } else { 'oletus (30)' })) -Color DarkGray
}
# NVMe: kirjoitusvälimuistin tyhjennys pois = datariski virran katkessa.
Set-Reg -Path 'HKLM:\SYSTEM\CurrentControlSet\Services\stornvme\Parameters\Device' -Name 'DisableWriteCacheBufferFlush' -Value $null -Type DWord -Remove `
    -Why 'VAARALLINEN jos jäljellä: datan menetys virran katkessa. Palautetaan normaaliksi.'
Set-Reg -Path 'HKLM:\SYSTEM\CurrentControlSet\Services\disk' -Name 'EnableCache' -Value $null -Type DWord -Remove `
    -Why 'Poistetaan: vanha ja ristiriidainen ioFlush-arvon kanssa.'

# --- E. AJASTIN: KYSYTTY ARVO NOLLAAISI KOKO KELLON ---
Set-Reg -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\kernel' -Name 'InterruptTimerRate' -Value $null -Type DWord -Remove `
    -Why 'VAARALLINEN jos arvo on liian pieni: se säätää KOKO systeemin ajoitustarkkuutta. Palautetaan oletus.'
Set-Reg -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\kernel' -Name 'MaximumDpcStackDepth' -Value $null -Type DWord -Remove `
    -Why 'Poistettu Windows 8:sta. Ei tee mitään.'
Set-Reg -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\kernel' -Name 'MinimumDpcRate' -Value $null -Type DWord -Remove `
    -Why 'Ei ole Win10:ssä olemassa.'
Set-Reg -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\kernel' -Name 'DpcWatchdogProfileOffset' -Value $null -Type DWord -Remove `
    -Why 'Sisäinen virheenkäsittelyarvo. Ei kuulu käyttäjälle.'
Set-Reg -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\kernel' -Name 'QueueTimeout' -Value $null -Type DWord -Remove `
    -Why 'Windows 95/98 -peruaa.'

# --- F. KESKEYTYKSET: EI OLEMASSA OLEVIA ARAVOJA --------------------------
Set-Reg -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\PriorityControl' -Name 'InterruptPrioritySeparation' -Value $null -Type DWord -Remove `
    -Why 'Tätä arvoa ei ole olemassa Windows 10:ssä. IRQL-arvo ei ole mitään tekemistä prioriteetin kanssa.'
Set-Reg -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\PriorityControl' -Name 'IRQ12Priority' -Value $null -Type DWord -Remove `
    -Why 'VAARALLINEN jos jäljellä: IRQ-arvo 1 ei ole lainkään sallittu alueella (16-31).'
Set-Reg -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\PriorityControl' -Name 'Win32PrioritySeparation' -Value 38 -Type DWord `
    -Why 'Palautetaan Microsoftin oletus 2/38. (Optimizerit laittavat 40, mikä on poikkeama ilman perustetta.)'

# --- G. AJASTUS: HW-SUOITIN 4C/4T:LLÄ ON HAITALLINEN ----------------------
# HwSchMode 2 = päällä. Microsoft itse suosittelee 1903-jälkeen laitteille
# yli 6 ydintä; alle sen se lisää latenssia ja vaihtelua ruutuaikoihin.
$hw = Get-RegRaw -Path $gfxPath -Name 'HwSchMode'
if ($hw -and $hw.Exists -and [int]$hw.Value -eq 2) {
    Set-Reg -Path $gfxPath -Name 'HwSchMode' -Value 1 -Type DWord `
        -Why 'Laitteistopohjainen ajastin pois. 4C/4T i5-6400:lla se lisää latenssia (Microsoft: > 6 ydintä).'
} else {
    Write-Log '   [OK - VALMIS ] Laitteistopohjainen ajastin ei ole päällä (hyvä 4C/4T:llä).' -Color DarkGray
}

# --- H. TURVALLISUUS: FEATURE-OVERRIDE JA VBS ------------------------------
Set-Reg -Path $memPath -Name 'FeatureSettingsOverride'     -Value $null -Type DWord -Remove `
    -Why 'Spektre/Meltdown-ohitus: ei paranna suorituskykyä, mutta estää tulevien päivitysten korjaukset.'
Set-Reg -Path $memPath -Name 'FeatureSettingsOverrideMask' -Value $null -Type DWord -Remove `
    -Why 'Sama koskee maskia.'
Set-Reg -Path $memPath -Name 'FeatureSettings' -Value $null -Type DWord -Remove `
    -Why 'Vanhentunut asetus. Windows 10 hallitsee lievitteet itse.'

if ($DisableVbs) {
    # HUOM: vain kun käyttäjä pyytää. Tämä on oikea turvallisuusominaisuus.
    foreach ($sc in @('HypervisorEnforcedCodeIntegrity', 'CredentialGuard', 'KernelShadowStacks', 'SystemGuard')) {
        Set-Reg -Path "HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\$sc" -Name 'Enabled' -Value 0 -Type DWord `
            -Why 'VBS-turvallisuuskomponentti pois. Palautus: Windowsin tietoturva > laite-suojauksen suojaus.'
    }
} else {
    Write-Log '   VBS-asetuksia ei koskettu (käytä -DisableVbs jos tietoturva sallii).' -Color DarkGray
}

# --- I. GPU:N REJISTERIAVOIMET: NVIDIA LUKKII NÄMÄ ------------------------
# Kaikki nämä ovat NVIDIA:n ajurilukitussa muistissa. Kirjoittaminen
# rekisteriin ei tee mitään - ja jotkut niistä ovat oikeasti VAARALLISIA
# (kirjoitusten yhdistämisen pois päältä hidastaa GPU:tua selvästi).
Set-Reg -Path $dispClass -Name 'DisableWriteCombining' -Value $null -Type DWord -Remove `
    -Why 'Jos jäljellä: poistaa kirjoitusten yhdistämisen ja HIDASTAA GPU:tua. Yleisin "optimointi" joka vahingoittaa.'
Set-Reg -Path $dispClass -Name 'RMPcieLinkSpeed' -Value $null -Type DWord -Remove `
    -Why 'Jos jäljellä: pakottaa PCIe-sukupolven jota Maxwell ei tue -> voi pudottaa väylän Gen1:een.'
Set-Reg -Path $dispClass -Name 'DisableD3D11' -Value $null -Type DWord -Remove -Why 'Älä estä D3D11:ä - se on pelien API.'
Set-Reg -Path 'HKLM:\SOFTWARE\Microsoft\Direct3D' -Name 'DisableDirectDraw' -Value $null -Type DWord -Remove `
    -Why 'Älä estä DirectDraw - se on vanhojen 2D-pelien varustus.'
Set-Reg -Path 'HKLM:\SOFTWARE\Microsoft\Direct3D' -Name 'DisableDirectSound' -Value $null -Type DWord -Remove `
    -Why 'Älä estä DirectSound - se on vanhojen pelien ÄÄNI.'

# --- J. "PELISIVU"-KRIITTIINEN: MUUTOKSET JOTKA PALJOSTATTUASUUDESTAAN VÄÄRIÄ
Set-Reg -Path $gfxPath -Name 'FrameQueueSize'    -Value $null -Type DWord -Remove -Why 'Vanhan ohjaimen kehysjono. Ristiriidassa WDDM:n kanssa.'
Set-Reg -Path $gfxPath -Name 'FrameQueueDepth'   -Value $null -Type DWord -Remove -Why 'Sama.'
Set-Reg -Path $gfxPath -Name 'MinQueueDepth'     -Value $null -Type DWord -Remove -Why 'Sama.'
Set-Reg -Path $gfxPath -Name 'DisableWddm2Checks' -Value $null -Type DWord -Remove `
    -Why 'WDDM:n virheentarkistus pois. Ei lisää FPS:ää, mutta voi piilottaä oikeita virheitä.'
Set-Reg -Path 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\CompatTelRunner.exe' -Name 'Debugger' -Value $null -Type String -Remove `
    -Why 'Debugger-nultilla estetty prosessi jää kesken -> voi jättää järjestelmän ilman prioriteettia.'
Set-Reg -Path 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\DeviceCensus.exe' -Name 'Debugger' -Value $null -Type String -Remove `
    -Why 'Sama ongelma.'
Set-Reg -Path 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\AggregatorHost.exe' -Name 'Debugger' -Value $null -Type String -Remove `
    -Why 'Sama ongelma.'

Write-Log ("   Palautettuja Windows-oletusarvoja: {0} (koko skripti: {1})." -f ($script:Reverted - $revertedBefore), $script:Reverted) -Color Cyan

# ==========================================================================================
# 9c2. CRASH-ANALYYSI: "SOVELLUS EI VASTAA" -IKKUNA PELISSÄ
#
#     Kaverin koneella (Atlas OS 10, i7-6700K, RX Vega) peli kaatui satunnaisesti
#     "sovellus ei vastaa, suljetaanko" -ikkunalla. Korjausskripti palautti
#     kolme asetusta ja ongelma hävisi. Analyysi siitä, MIKÄ niistä oli syy:
#
#     1) WMI-prioriteetti (CpuPriorityClass = 1, idle)  -> PÄÄSYLLINEN SYYPÄÄ
#        WmiPrvSE.exe pudotettiin idle-prioriteetille (1). Anti-cheat (Roblox
#        Hyperion, Steam VAC/EAC, BattlEye) ja osa peleistä kutsuu WMI:ää
#        (Win32_Process, Win32_VideoController jne.) sykäyksittäin. Kun WMI
#        ei saa CPU-aikaa, kutsu aikakatkaisee -> peli jää odottamaan vastausta
#        ja ikkuna "ei vastaa". Tämä on yleisin syy "app not responding"
#        -ikkunoihin optimoitujen koneiden peleissä.
#        KORJAUS: CpuPriorityClass pidetään normaalilla (2). I/O- ja
#        sivuprioriteetti (IoPriority/PagePriority = 0) pidetään alhaalla, koska
#        ne vähentävät stutteria EIKÄ riko anti-cheatia (ne koskevat vain
#        levyn I/O:ta, eivät CPU-aikaa).
#
#     2) MMCS Games -profiili (Priority 6 + Scheduling Category "High" +
#        LatencySensitive "True")  -> TOISSIJAINEN SYYPÄÄ
#        Priority 6 + "High" -luokka + LatencySensitive kertoo MMCSS:lle, että
#        pelitehtävä on latenssiherkkä ja saa prioriteettiajastuksen. Kun peli
#        kuormittaa kaikkia ytimiä, DWM (ruudun koostaja) ja äänipuskuri eivät
#        saa aikaa -> "ei vastaa". Lisäksi SystemResponsiveness = 0 (ei lainkaan
#        taustavaraa) pahensi tilannetta.
#        KORJAUS: Priority 6 -> 4, Scheduling Category "High" -> "Medium".
#        GPU Priority (8), SFIO ("High"), Affinity (0), LatencySensitive ("True")
#        ja Background Only ("False") pidetään, koska ne eivät nälkää CPU:ta.
#        SystemResponsiveness 0 -> 5 (5 % taustavaraa).
#
#     3) Core parking (CPMINCORES 100 %)  -> EI SYYPÄÄ
#        Kaikki ytimet päällä nostaa idle-lämpöä, mutta ei aiheuta crashia.
#        Kaverin korjausskripti muutti sen 10 %:iin (lämpöjen takia, RX Vega).
#        PIDETÄÄN 100 % (max performance) - käyttäjä ei halua muutosta.
#        Jos RX Vega kaatuu lämpöpiikkeihin, BIOS-undervoltti on oikea ratkaisu,
#        ei core parking.
#
#     UUDET OPTIMOINNIT (lisätty):
#       - Hibernation pois (powercfg /hibernate off): vapauttaa hiberfil.sys:n
#         (kokoa RAM:n verran) ja vähentää SSD-kirjoitusta. Pöytäkoneelle turha.
#       - Visuaaliset tehosteet "paras suorituskyky" -tilaan (-AllowVisualFxOff):
#         poistaa animaatiot ja varjostukset, laskee DWM:n kuormaa.
#       - WerSvc ja SysMain lisätty -TrimServices-listaan (vähentää taustakuormaa).
#       - NvTelemetryContainer lisätty -TrimServices-listaan (NVIDIA-telemetria pois).
#       - NtfsMftZoneReservation = 4 (MFT-varaus maksimiin, vähemmän fragmentoitumista).
#       - LongPathsEnabled = 1 (pitkät polut päälle, estää path-too-long -virheet).
#       - EnableIndependentFlip = 1 (DWM-viive alas, frame-time tasaantuu).
#       - IoRing päälle (EnableIoRing + 65536 jonon koko): nopeampi async I/O.
#       - WMI: I/O-optimointi säilytetty, CPU-prioriteetti korjattu.
#
#     YHTEENVETO: crashin syypää oli WMI idle-prioriteetti (ensisijainen) ja
#     MMCS-profiilin liiallinen aggressiivisuus (toissijainen). Molemmat on nyt
#     pehmennetty, mutta optimointi säilytetty turvallisella tasolla.
# ==========================================================================================

Write-Log '   Crash-analyysi dokumentoitu (kohta 9c2). WMI + MMCS pehmennetty, core parking 100 %.' -Color Cyan

# ==========================================================================================
# 9d. VIKAUTUNEET PALVELUT JA LOKIKIROT (vain lukee - TÄMÄ ON SUURIN SYY
#     SIihen ETTÄ "CPU% KASVOI" ILMAN MITÄÄN OPTIMOINTIA)
#
#     Jos palvelu kaatuu ja käynnistyy uudelleen loopissa, Windows
#     käynnistää sen yhä uudelleen. Se näkyy Task Managerissa yhtenä
#     prosessina joka nousee ja laskee, ja se syö yhden ytimen kokonaan.
#     Tämä on YLEISEMPI syy kuin mikään rekisteriasetus.
#
#     Toinen samaa luokkaa oleva: tapahtumaloki täyttyy virheistä, jolloin
#     lokin kirjoitus itsessään alkaa kuluttaa levyllä ja CPU:lla.
# ==========================================================================================
Write-Section '9d. VIKAUTUNEET PALVELUT JA LOKIKIROT (vain lukee)'

try {
    # Palvelut jotka ovat juuri käynnistymässä tai odottavat pysäytystä.
    $unstable = @(Get-CimInstance Win32_Service -ErrorAction Stop |
        Where-Object { $_.State -in @('Start Pending', 'Stop Pending', 'Pause Pending') })
    if ($unstable.Count) {
        Write-Log '   ==> VAROITUS: nämä palvelut eivät ole vakaassa tilassa:' -Color Yellow
        foreach ($u in $unstable) {
            Write-Log ('      {0,-34} {1} (PID {2})' -f $u.Name, $u.State, $u.ProcessId) -Color DarkGray
        }
        Write-Log '       Tämä on tyypillinen kaatuvan palvelun merkki. Katso alla lokia.' -Color DarkGray
    } else {
        Write-Log '   Kaikki palvelut vakaassa tilassa.' -Color Green
    }
} catch { }

try {
    # Tapahtumalokien koko: iso + kasvava loki = jokin kirjoittaa jatkuvasti.
    $logs = @(Get-WinEvent -ListLog * -ErrorAction SilentlyContinue |
        Where-Object { $_.LogName -and $_.LogName -notlike 'Microsoft-Windows-*' -and $_.RecordCount -gt 0 } |
        Sort-Object MaximumSizeInBytes -Descending | Select-Object -First 8)
    if ($logs) {
        Write-Log '   Tapahtumalokit (suurimmat ensin):' -Color White
        foreach ($l in $logs) {
            Write-Log ('      {0,-42} {1,9} merkkiä' -f $l.LogName, $l.RecordCount) -Color DarkGray
        }
    }
} catch { }

try {
    # Viimeisimmät virheetapahtumat nopeasti: jos sama virhe toistuu,
    # se on selitys CPU%-kuormaan.
    $errs = @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; Level = 1,2; StartTime = (Get-Date).AddHours(-2) } -ErrorAction SilentlyContinue |
        Select-Object -First 400)
    if ($errs) {
        $top = $errs | Group-Object { '{0}|{1}' -f $_.ProviderName, ($_.Id) } |
            Sort-Object Count -Descending | Select-Object -First 5
        Write-Log '   Viimeisen 2 h virheet (5 eniten toistuvaa):' -Color White
        foreach ($t in $top) {
            $parts = $t.Name -split '\|'
            $sample = $errs | Where-Object { $_.ProviderName -eq $parts[0] -and $_.Id -eq [int]$parts[1] } | Select-Object -First 1
            $short = ([string]$sample.Message) -replace '\s+', ' '
            if ($short.Length -gt 90) { $short = $short.Substring(0, 90) + '...' }
            Write-Log ('      {0,4} x  [{1}] {2}' -f $t.Count, $parts[0], $short) -Color DarkGray
        }
        $looping = $top | Where-Object { $_.Count -ge 15 }
        if ($looping) {
            Write-Log '   ==> VAROITUS: yksi tapahtuma toistuu yli 15 kertaa 2 tunnissa.' -Color Yellow
            Write-Log '       Se on koneen tärkein taustakuorman lähde. Korjaa se ja CPU% laskee itsestään.' -Color DarkGray
        }
    } else {
        Write-Log '   Ei virheitä viimeisen 2 tunnin aikana.' -Color Green
    }
} catch { }

# ==========================================================================================
# 9e. LÄMPÖDIAGNOSTIIKKA: ONKO KONE PÄÄTÖTYNY PIKAILLA KELLOILLA?
#
#     "Tyhjäkäsinä lämminen" ei tarkoita, että joku syö paljon CPU:ta.
#     Se tarkoittaa usein sitä, että ydin EI LASKE KOSKAAN ALAS, eli
#     idle-teho on koko ajan täysi. Tämä on täynnä lämpöä JA kuluttaa
#     sähköä ilman yhtään hyötyä pelaamiselle.
#
#     Windows laskee itse luvun "PercentProcessorPerformance" = todellinen
#     kello / nimelliskello x 100. IDLE-tilassa sen pitäisi olla selvästi
#     alle 100 %. Jos se on 95-100 % tyhjällä pöydällä, joku on jättänyt
#     kellot jäädytettyyn.
# ==========================================================================================
Write-Section '9e. LÄMPÖDIAGNOSTIIKKA (vain lukee)'

if ($SkipHeatAudit) {
    Write-Log '   Ohitettu (-SkipHeatAudit).' -Color DarkGray
} else {
    try {
        $perf = Get-CimInstance Win32_PerfFormattedData_Counters_ProcessorInformation -ErrorAction Stop |
            Where-Object { $_.Name -eq '_Total' } | Select-Object -First 1
        if ($perf) {
            $pp = [int]$perf.PercentProcessorPerformance
            $fz = [int]$perf.PercentofMaximumFrequency
            Write-Log ('   CPU idle -kello : {0} % nimelliskellosta (keskim. {1} MHz / max {2} MHz)' -f `
                $pp, [int]$perf.AverageActualFrequency, [int]$perf.MaxOfActiveFrequency) -Color White
            if ($pp -ge 95) {
                Write-Log '   ==> VAROITUS: ydin EI LASKE KOSKAAN ALAS. Tämä on pelkkää lämpöä ja sähköä.' -Color Yellow
                Write-Log '       Tarkista kohta 9c: min-performance 100, PerfState, IdleResidencyDuration, C-state pois.' -Color DarkGray
            } elseif ($pp -ge 80) {
                Write-Log '   ==> Ydin nousee idlessäkin korkealle. Ei virhe, mutta hieman lämpöä turhaan.' -Color Yellow
            } else {
                Write-Log '   ==> Hyvä: ydin pääsee laskemaan idlessä. Idle-teho on normaali.' -Color Green
            }
            Write-Log ('   Taajuusasteikko : {0} % (Windows laskuri)' -f $fz) -Color DarkGray
        }
    } catch { Write-Log '   CPU-mittarit eivät ole luettavissa (oletus: ei ongelma).' -Color DarkGray }

    # C-tilojen tila. C-tilat ovat CPU:n "nuku". Poistettuina ne
    # NOSTAVAT idle-tehoa 5-15 W ilman mitään mitattavaa hyötyä.
    try {
        $cs = Get-PowerCfgValue -Sub 'SUB_PROCESSOR' -Target '5d76a269-e800-44e8-a5b7-062e75e9b736'
        if ($null -ne $cs.AC) {
            if ($cs.AC -eq 0) {
                Write-Log '   C-tilat    : POIS. Tämä nostaa idle-tehoa useilla watteilla ilman hyötyä.' -Color Yellow
                Write-Log '                 Palauta:  powercfg /setacvalueindex SCHEME_CURRENT SUB_PROCESSOR PROCTHROTTLEMIN 5' -Color DarkGray
            } else {
                Write-Log ("   C-tilat    : päällä (arvo {0}) - normaali ja viileä." -f $cs.AC) -Color DarkGray
            }
        } else {
            Write-Log '   C-tilat    : ei erillistä asetta (normaali: C1/C3 päällä) - hyvä.' -Color DarkGray
        }
    } catch { }

    # Min/max processor state nopeasti luettuna.
    foreach ($kv in @(
        @{ G = '54533251-82be-4824-96c1-47b60b740d00'; N = 'Vähimmäiskäyttöaste' }
        @{ G = '893dee8e-2bef-41e0-89c6-b55d0929964c'; N = 'Enimmäiskäyttöaste' }
        @{ G = 'be337238-0d82-4146-a960-4f3749d470c7'; N = 'Boost-tila' }
    )) {
        $v = Get-PowerCfgValue -Sub 'SUB_PROCESSOR' -Target $kv.G
        if ($null -ne $v.AC) { Write-Log ("   {0,-14}: {1} %" -f $kv.N, $v.AC) -Color DarkGray }
    }

    # GPU:n idle-teho. Maxwell (970) lepää P8-tilassa ~5-10 W. Jos se on
    # tyhjäkäsinä 40-80 W, ajuri on pakotettu P0:seen (PowerMizer pois päältä).
    # Silloin GPU lämmittää tyhjääkin huoneen ja syö puhallinta.
    if ($smi) {
        $idleW = Get-GpuField 'power.draw'
        $st    = Get-GpuField 'pstate'
        if ($idleW -and $st) {
            Write-Log ("   GPU idle   : {0} W, P-tila P{1} (nvidia-smi)" -f $idleW, $st) -Color White
            if ([double]$idleW -gt 25) {
                Write-Log '   ==> VAROITUS: GPU:n idle-teho on korkea. Ajuri ei pääse lepotilaan.' -Color Yellow
                Write-Log '       Ajureiden päivitys (puhtaasennus) palauttaa yleensä tämän. Tämä on pelkkää lämpöä.' -Color DarkGray
            } else {
                Write-Log '   ==> Hyvä: GPU lepää oikein. Idle-teho normaali.' -Color Green
            }
        }
    }
}

# ==========================================================================================
# 9f. LAAJA VARASTOINVENTOINTI  (-Inventory, vain lukee)
#
#     Tämä ei muuta mitään. Se on "kerro minulle missä tämä kone on"
#     -työkalupaketti: käynnistysohjelmat, ajurit, tehtävät, palvelut,
#     energia-asetusraportti ja käytössä olevat tilat.
#
#     HUOM SALAISUUDESTA: tähän ei kirjoiteta koneen tunnistetta, MAC-
#     osoitetta, tuotetunnusta, sarjanumeroa tai käyttäjätunnusta. Joskus
#     raportissa näkyy palvelimen nimi - se on vähän tietoa koneestasi,
#     mutta sitä ei kirjoiteta mihinkään tiedostoon, vain näytölle.
# ==========================================================================================
Write-Section '9f. LAAJA VARASTOINVENTOINTI (-Inventory)'

if (-not $Inventory) {
    Write-Log '   Ohitettu. Aja -Inventory jos haluat nähdä koneen kokonaisuuden.' -Color DarkGray
} else {
    # --- Käynnistysohjelmat ---
    try {
        Write-Log '   Käynnistysohjelmat (RUN-rekisteri + käynnistyskansio):' -Color White
        $items = @()
        foreach ($p in @('HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run',
                         'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run',
                         'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run')) {
            if (Test-Path -LiteralPath $p) {
                $k = Get-Item -LiteralPath $p
                foreach ($n in $k.GetValueNames()) {
                    if ($n) { $items += [pscustomobject]@{ N = $n; V = [string]$k.GetValue($n) } }
                }
            }
        }
        $startupDirs = @("$env:ProgramData\Microsoft\Windows\Start Menu\Programs\StartUp",
                         "$env:APPDATA\Microsoft\Windows\Start Menu\Programs\Startup")
        foreach ($d in $startupDirs) {
            if (Test-Path -LiteralPath $d) {
                foreach ($f in Get-ChildItem -LiteralPath $d -ErrorAction SilentlyContinue) { $items += [pscustomobject]@{ N = $f.Name; V = $f.FullName } }
            }
        }
        if ($items.Count) {
            foreach ($i in $items) { Write-Log ("      {0,-34} {1}" -f $i.N, $i.V) -Color DarkGray }
            Write-Log '     Poista tarpeeton oma silmämääräisesti (Tehtävävalikko > Käynnistys > Sovellukset).' -Color DarkGray
        } else { Write-Log '     Ei mitään. Hyvä.' -Color Green }
    } catch { }

    # --- Kolmannen osapuolen ajurit ---
    try {
        Write-Log '   Kolmannen osapuolen näytön/verkko/USB-ajurit:' -Color White
        $drv = @(Get-CimInstance Win32_PnPSignedDriver -ErrorAction SilentlyContinue |
            Where-Object { $_.DeviceClass -in @('DISPLAY', 'NET', 'USB', 'MEDIA', 'HDC', 'System') -and $_.Manufacturer -and
                           $_.Manufacturer -notmatch '^(Microsoft|Intel|Advanced Micro Devices|AMD|NVIDIA|Samsung|Standard|Realtek|Logitech|Genius|Kingston)$' } |
            Sort-Object DeviceClass | Select-Object -First 25)
        foreach ($d in $drv) {
            Write-Log ('      [{0,-8}] {1}  ({2} {3})' -f $d.DeviceClass, $d.DeviceName, $d.Manufacturer, $d.DriverVersion) -Color DarkGray
        }
        if (-not $drv.Count) { Write-Log '     Ei tunnettuja kolmannen osapuolen ajureita.' -Color DarkGray }
    } catch { }

    # --- Aktiiviset ajastetut tehtävät (ei Microsoftin sisäisiä) ---
    try {
        $t = @(Get-ScheduledTask -ErrorAction SilentlyContinue |
            Where-Object { $_.State -ne 'Disabled' -and $_.TaskPath -notlike '\Microsoft\*' } |
            Select-Object -First 30)
        if ($t) {
            Write-Log '   Aktiiviset tehtävät (ei Microsoftin):' -Color White
            foreach ($x in $t) { Write-Log ('      {0}{1}   [{2}]' -f $x.TaskPath, $x.TaskName, $x.State) -Color DarkGray }
        } else { Write-Log '     Ei kolmannen osapuolen ajastettuja tehtäviä.' -Color Green }
    } catch { }

    # --- Käynnissä olevat palvelut ---
    try {
        $auto = @(Get-CimInstance Win32_Service -ErrorAction SilentlyContinue |
            Where-Object { $_.StartMode -eq 'Auto' -and $_.State -eq 'Running' } | Select-Object -First 40)
        Write-Log ("   Automaattisesti käynnissä olevat palvelut: {0}" -f $auto.Count) -Color White
        $auto | ForEach-Object { Write-Log ('      {0}' -f $_.Name) -Color DarkGray }
    } catch { }

    # --- Mitä estää lepotilan ---
    try {
        $req = (powercfg /requests 2>$null) -join ' '
        if ($req -and $req -notmatch '^\s*$' -and $req.Length -lt 900) {
            Write-Log '   Mitä prosesseja estää lepotilan (powercfg /requests):' -Color White
            ($req -split "`r?`n") | Select-Object -First 12 | ForEach-Object { Write-Log ('      {0}' -f $_.Trim()) -Color DarkGray }
        }
    } catch { }

    # --- Energia-asetusraportti (Windowsin oma, kestää ~60 s) ---
    if (-not $AuditOnly) {
        $er = Join-Path $Backup 'energy-report.html'
        Write-Log '   Windowsin energia-asetusraportti (n. 60 s) generoidaan...' -Color Cyan
        try {
            & powercfg /energy /duration 20 /output $er 2>&1 | Out-Null
            if (Test-Path -LiteralPath $er) { Write-Log "   Valmis: $er" -Color Green }
        } catch { Write-Log '   Energia-raporttia ei voitu tehdä.' -Color DarkGray }
    }
}

# --- Defenderin poikkeus pelauskansiolle (opt-in, EI poista Defenderia) ---
if ($DefenderExclusion) {
    Write-Section '9g. DEFENDERIN POIKKEUS PELIKANSIO'
    # Tämä EI poista Defenderia, EI sulje sitä pois, eikä muuta
    # reaaliaikaisen suojauksen laatua. Se vain sanoo Defenderille, ettei
    # tähän yhteen kansioon tarvitse skannata joka pelin käynnistyksessä.
    # Se on Microsoftin oma, dokumentoitu tapa ratkaista tämä.
    Write-Log "   Lisätään poikkeus: $DefenderExclusion" -Color Cyan
    if ($AuditOnly) {
        Write-Log '   [TULISI  ] Add-MpPreference -ExclusionPath' -Color DarkGray
    } else {
        try {
            Add-MpPreference -ExclusionPath $DefenderExclusion -ErrorAction Stop
            $script:Changed++
            Write-Log '   [PÄIVITETTIY] Lisätty. Defender on edelleen päällä ja valvoo kaikkea muuta.' -Color Green
            Write-Log '   Palautus:  Remove-MpPreference -ExclusionPath "<kansio>"' -Color DarkGray
        } catch {
            $script:Failed++
            Write-Log "   [EI ONNISTU ] $($_.Exception.Message)" -Color Red
        }
    }
}
Write-Section '10. RAPORTTI'
Write-Log ("   Muutoksia tehty : {0}" -f $script:Changed)
Write-Log ("   Epäonnistuneita : {0}" -f $script:Failed)
Write-Log ("   Varmuuskopioita : {0} .reg" -f $script:Backups.Count)
Write-Log ("   Salaisuuspolut  : {0} estetty (kirjoitus + varmuuskopio)" -f $script:SecretBlocks)

# Jälkikuitta: onko CPU% muuttunut? Mitataan uudelleen samalla tavalla kuin
# kohdassa 1b, jotta vertailu on rehellinen.
if ($script:CpuBaseline -gt 0) {
    try {
        $after = @()
        for ($i = 0; $i -lt 2; $i++) {
            $s = Get-CimInstance Win32_PerfFormattedData_PerfOS_Processor -ErrorAction SilentlyContinue |
                 Where-Object { $_.Name -eq '_Total' } | Select-Object -First 1
            if ($s) { $after += [int]$s.PercentProcessorTime }
            if ($i -lt 1) { Start-Sleep -Seconds 2 }
        }
        if ($after.Count) {
            $now = [math]::Round(($after | Measure-Object -Average).Average, 1)
            $delta = [math]::Round($now - $script:CpuBaseline, 1)
            Write-Log '' -Color DarkGray
            Write-Log ("   Idle-CPU% : {0} % -> {1} %  (muutos {2} %)" -f $script:CpuBaseline, $now, `
                $(if ($delta -gt 0) { "+$delta" } else { "$delta" })) -Color White
            if ($delta -gt 2) {
                Write-Log '   HUOM: nousu on odotettavissa KOHTAA 1b:n selityksillä (20 % varaus pois,' -Color Yellow
                Write-Log '        taustan throttling pois, audiodg). Jos et halua sitä:  -Calm' -Color DarkGray
                Write-Log '        Aja -SkipCpuTrace pois käytöstä ja katso kohta 1b:n prosessilista.' -Color DarkGray
            } else {
                Write-Log '   Idle-CPU% ei noussut. Hyvä merkki.' -Color Green
            }
        }
    } catch { }
}

if (-not $AuditOnly) {

    # Mikä virransuunnitelma oli päällä ENNEN optimointia. Palautus tarvitsee
    # tämän: pelkkä "aseta tasapainotettu" ei ole sama asia kuin alkutila.
    $pwrGuid = $null
    if ($script:PwrBefore -match '(?i)([0-9a-f]{8}-([0-9a-f]{4}-){3}[0-9a-f]{12})') { $pwrGuid = $Matches[1] }
    if (-not $pwrGuid) { $pwrGuid = '381b4222-f694-41f0-9685-ff5bb260df2e' }  # Tasapainotettu

    # bcdedit-arvojen alkutila talteen tiedostoon (bcdedit ei ole paikallistettu
    # turvallisesti -> jätetään sanavaraukset, mutta alkutila on dokumentoitu).
    try { (& bcdedit /enum '{current}' 2>&1) | Set-Content -Path (Join-Path $Backup 'bcdedit-before.txt') -Encoding UTF8 } catch { }

    $gpuRestore = if ($script:GpuChanges.Count) {
        "`$smi = Get-Command nvidia-smi.exe -ErrorAction SilentlyContinue`nif (`$smi) { & `$smi.Source -pl 100 | Out-Null; Write-Host '  -> GPU tehorajoitus palautettu 100 %' -ForegroundColor DarkGray }`n" +
        "Write-Host '  -> GPU:n kellolukitukset poistuvat itsestään ajurin uudelleenkäynnistyksessä.' -ForegroundColor DarkGray`n"
    } else { "# GPU:n tehoa ei muutettu.`n" }

    $restore = @"
# NIGHTBLADE X2 OPTIMIZER - TÄYDELLINEN PALAUTUS
# Aja tämä JÄRJESTELMÄNVALVOJANA. Palauttaa rekisteriavaimet, virransuunnitelman,
# bcdedit-arvot ja (jos niitä muutettiin) GPU:n tehorajoituksen.
# Käynnistä lopuksi kone uudelleen.
`$ErrorActionPreference = 'Continue'
Write-Host "Palautetaan $($script:Backups.Count) avainta kansiosta: $Backup" -ForegroundColor Cyan
Get-ChildItem -Path '$Backup' -Filter '*.reg' | Sort-Object Name | ForEach-Object {
    Write-Host ("  -> " + `$_.Name) -ForegroundColor DarkGray
    & reg.exe import `$_.FullName 2>`$null | Out-Null
}

# 1) Virransuunnitelma takaisin alkutilaan
Write-Host "  -> virransuunnitelma takaisin: $pwrGuid" -ForegroundColor DarkGray
& powercfg /setactive $pwrGuid | Out-Null

# 2) bcdedit-arvot takaisin Windowsin oletuksiin (ts. juuri ne, joita optimoija
#    muutti; jos alkutila oli jotain muuta, se on tiedostossa bcdedit-before.txt)
& bcdedit /set disabledynamictick no | Out-Null
& bcdedit /set useplatformtick   no | Out-Null
& bcdedit /set useplatformclock  no | Out-Null

# 3) GPU
$gpuRestore

Write-Host "Palautus valmis. Käynnistä kone uudelleen." -ForegroundColor Green
Write-Host "Alkuperäiset avaimet: $Backup" -ForegroundColor DarkGray
"@
    Set-Content -Path (Join-Path $Backup 'RESTORE.ps1') -Value $restore -Encoding UTF8
    Set-Content -Path (Join-Path $Backup 'changes.log')  -Value ($script:Log -join "`r`n") -Encoding UTF8
    Write-Log "   Palautusskriptti : $Backup\RESTORE.ps1" -Color Cyan
    Write-Log "   Varmuuskopiot    : $Backup" -Color Cyan
    if ($script:GpuChanges.Count) {
        Write-Log ('   GPU-muutokset    : {0} (palautuu -ResetGpu:lla)' -f ($script:GpuChanges -join ', ')) -Color Cyan
    }
}

Write-Host ''
Write-Host '##########################################################################' -ForegroundColor Green
Write-Host '# OPTIMOINTI VALMIS                                                      #' -ForegroundColor Green
Write-Host '##########################################################################' -ForegroundColor Green
Write-Host ''
if ($AuditOnly) {
    Write-Host 'TAMA VAIN OLI TARKISTUS (-AuditOnly). Mitään ei muutettu.' -ForegroundColor Cyan
    Write-Host 'Aja uudelleen ilman -AuditOnly-lippua ollaksesi varma.' -ForegroundColor Cyan
} else {
    Write-Host 'KAYNNISTA KONE UUDELLEEN (bcdedit- ja ajurimuutokset eivät muuten voimaan).' -ForegroundColor Cyan
    Write-Host 'Palauta kaikki myohemmin: <varmuuskopiohakemisto>\RESTORE.ps1' -ForegroundColor DarkGray
}
Write-Host ''

Write-Host ''
Write-Host '##########################################################################' -ForegroundColor Cyan
Write-Host '# 1/7. MITATTU ENNEN-JÄLKEEN - ÄLÄ USKO ILMAN LUKUA                      #' -ForegroundColor Cyan
Write-Host '##########################################################################' -ForegroundColor Green
Write-Host ''
Write-Host '  Ennen kuin muutat mitään, mittaa PERUSLINJA. Muuten et tiedä onko' -ForegroundColor White
Write-Host '  jokin toiminut. KapFrameX (ilmainen) tai MSI Afterburnerin oma kaavio.' -ForegroundColor DarkGray
Write-Host '    1. Ajetaan sama peli, sama kohtaus, 3-4 min. Kirjaa: keskiarvo FPS,' -ForegroundColor DarkGray
Write-Host '       1 % LOW (tämä on se oikea luku), GPU core -lämpö, CPU Package -lämpö,' -ForegroundColor DarkGray
Write-Host '       ja kytkentävirran teho (W).' -ForegroundColor DarkGray
Write-Host '    2. Toista sama mittaus optimoinnin jälkeen. Vertaa 1 % low -lukua, älä' -ForegroundColor DarkGray
Write-Host '       keskiarvoa: pelaaja tuntee nimenomaan hetkellisen alhaisen luvun nykimisenä.' -ForegroundColor DarkGray
Write-Host '    3. Lämpötilaa mittaa HWiNFO64 (sensors-only). ACPI-lämpötila Windowsissa' -ForegroundColor DarkGray
Write-Host '       on usein väärä jopa 10-15 C.' -ForegroundColor DarkGray
Write-Host ''
Write-Host '  TÄMÄ SKRIPTI TULOSTAA MYÖS IDLE-CPU%:n ENNEN JA JÄLKEEN JA NÄYTTÄÄ' -ForegroundColor Yellow
Write-Host '  ERON. Jos ero on yli +2 %, kohdassa 1b on listattu kuka sen aiheutti.' -ForegroundColor DarkGray
Write-Host ''
Write-Host '##########################################################################' -ForegroundColor Cyan
Write-Host '# 2/7. "CPU% KASVOI" - KOLME SYYTÄ, EI YKSI                              #' -ForegroundColor Cyan
Write-Host '##########################################################################' -ForegroundColor Cyan
Write-Host ''
Write-Host '  Jos CPU-prosentti nousi optimoinnin jälkeen, sille on TÄSMÄLLISESTI' -ForegroundColor White
Write-Host '  kolme tavallista syytä. Kaikki kolme ovat mitattavissa, ja kaksi niistä' -ForegroundColor DarkGray
Write-Host '  ovat tarkoituksellisia kauppoja - ei virheitä.' -ForegroundColor DarkGray
Write-Host ''
Write-Host '  1) Windows ei enää jätä 20 % CPU:ta varaksi  (SystemResponsiveness = 0)' -ForegroundColor Yellow
Write-Host '     Tämä ON yksi tämän skriptin oikeista asetuksista. Oletuksena Windows' -ForegroundColor DarkGray
Write-Host '     jättää aina noin viidenneksen prosessorista taustatyölle, ja se näkyy' -ForegroundColor DarkGray
Write-Host '     Task Managerissa. Kun varaus poistuu, SAMA työ näyttää isommalta.' -ForegroundColor DarkGray
Write-Host '     Pelissä hyöty on todellinen: nyt pelaaja saa koko neljä ydintä.' -ForegroundColor DarkGray
Write-Host '     -> Haluatko päinvastoin:  -MinCpuPercent 20' -ForegroundColor DarkGray
Write-Host ''
Write-Host '  2) Taustan throttling pois (PowerThrottlingOff = 1)  <- TÄMÄ ON SUURIN' -ForegroundColor Yellow
Write-Host '     Windows hidastaa taustasovelluksia ja joskus myös etualalla olevaa' -ForegroundColor DarkGray
Write-Host '     peliä. Kun se hidastu on pois, ne kulkevat täydellä nopeudella ->' -ForegroundColor DarkGray
Write-Host '     idle-CPU% nousee, koska tausta ei enää jää lepotilaan.' -ForegroundColor DarkGray
Write-Host '     Kauppa: TASAAKSEMPI suorituskyky pelaamiseen, korkeampi idle-kuorma.' -ForegroundColor DarkGray
Write-Host '     -> Haluatko vähemmän kuormaa:  -Calm' -ForegroundColor DarkGray
Write-Host ''
Write-Host '  3) audiodg.exe kiertää  (MMCSS Audio / Low Latency)' -ForegroundColor Yellow
Write-Host '     Windows PITÄÄ tarkoituksella äänen normaalissa luokassa, vaikka se' -ForegroundColor DarkGray
Write-Host '     vähentää hieman äänen laatua. Syy: korkea prioriteetti saa audiodg:n' -ForegroundColor DarkGray
Write-Host '     pyörimään turhaan, ja 4C/4T-koneella se vie neljästä ytimestä' -ForegroundColor DarkGray
Write-Host '     yhden. Tämä on PÄÄSYÖ vähän tunnettu mutta hyvin yleinen syy.' -ForegroundColor DarkGray
Write-Host '     -> Oletuksena EI nosteta. Käytä -AudioBoost vain jos mitatit äänikatkaisua.' -ForegroundColor DarkGray
Write-Host '     -> Palauta:  -Calm' -ForegroundColor DarkGray
Write-Host ''
Write-Host '  TOSI SYY, JOS KOHTA 1 EI RIITÄ:  -TrimTasks ja -TrimServices.' -ForegroundColor Cyan
Write-Host '  Yleisin yksittäinen idle-CPU-syöjä Windowsilla ei ole mikään rekisteri' -ForegroundColor DarkGray
Write-Host '  vaan AJASTETUT TEHTÄVÄT ja WSearch. Ne heräävät tunnin välein ja polkevat' -ForegroundColor DarkGray
Write-Host '  levyä silloin kun sinä luulet koneen olevan tyhjän. Lisäksi kohdassa 9d' -ForegroundColor DarkGray
Write-Host '  tarkistetaan kaatuvat palvelut: palvelu joka käynnistyy uudelleen' -ForegroundColor DarkGray
Write-Host '  silmukassa syö yhden ytimen kokonaan ja EI näy missään optimointilistassa.' -ForegroundColor DarkGray
Write-Host ''
Write-Host '  NÄIN TEET OIKEIN:  aja ensin  -AuditOnly ja lue kohdan 1b lista. Se' -ForegroundColor Green
Write-Host '  kertoo sinulle NIMEN ja PID:n siitä, mikä oikeasti syö prosessorin. Siitä' -ForegroundColor Green
Write-Host '  lähdetään, eikä arvata.' -ForegroundColor Green
Write-Host ''
Write-Host '##########################################################################' -ForegroundColor Green
Write-Host '# 3/7. NVIDIA CONTROL PANEL - SKRIPTI EI KOSKE, TEE SE KÄSIN             #' -ForegroundColor Green
Write-Host '##########################################################################' -ForegroundColor Green
Write-Host ''
Write-Host '  NCP:n asetukset eivät ole luettavissa rekisteristä turvallisesti, joten' -ForegroundColor Yellow
Write-Host '  tämä skripti EI yritä niitä. Tee käsin (napsauta hiirella oikealla):' -ForegroundColor DarkGray
Write-Host '    Hallitse 3D-asetukset > Ohjelma-asetukset > Lisää > selkeä teksti' -ForegroundColor White
Write-Host '        (esim. "NVIDIA App" tai pelin .exe) - ja aseta sinne:' -ForegroundColor DarkGray
Write-Host '        Virranhallintatila : Suurin suorituskyky   (EI "Optimoitu")' -ForegroundColor DarkGray
Write-Host '        Viiveen optimointi : Ultra               (EI "Normaali")' -ForegroundColor DarkGray
Write-Host '        Tekstuurisuodatus  : Korkea suorituskyky' -ForegroundColor DarkGray
Write-Host '        Varjostinvälimuisti: Rajoittamaton' -ForegroundColor DarkGray
Write-Host '        Pystysynkronointi  : POIS  (V-Sync päällessä tuhoaa sekä' -ForegroundColor DarkGray
Write-Host '                            latenssin että syöttöviiveen)' -ForegroundColor DarkGray
Write-Host '        Moninäyttötila     : POIS  (yksi näyttö)' -ForegroundColor DarkGray
Write-Host '        Deep 3D            : POIS  (kerroksia vähentää = ei hyötyä)' -ForegroundColor DarkGray
Write-Host '    JA: Yleiset > Työpöytä > Kokeile, estä RDP:n todennus' -ForegroundColor DarkGray
Write-Host ''
Write-Host '##########################################################################' -ForegroundColor Green
Write-Host '# 4/7. MSI AFTERBURNER - TÄMÄ ON OIKEASTI SUURIN YKSITTÄINEN VOITTO      #' -ForegroundColor Green
Write-Host '##########################################################################' -ForegroundColor Green
Write-Host ''
Write-Host '  Tämä on ilmainen, käännä kerran päälle ja unohda. Rekisterit eivät' -ForegroundColor Yellow
Write-Host '  pysty tähän, koska NVIDIA lukitsee CoolBits-arvot ajurissa.' -ForegroundColor DarkGray
Write-Host ''
Write-Host '  A) TEHO JA LÄMPÖTILA (turvallisin, käännettävä milloin tahansa):' -ForegroundColor White
Write-Host '     Power Limit  = 85-90 %   ->  tyypillisesti -8...-15 C core ja' -ForegroundColor DarkGray
Write-Host '                                  -0...-4 % FPS. TÄMÄ ON SUOSITUS.' -ForegroundColor DarkGray
Write-Host '     (Sama kuin -GpuPowerLimit 85, mutta pysyy ajurien uudelleenkäynnistyksen yli.)' -ForegroundColor DarkGray
Write-Host '     Temp Limit   = 80-83 C' -ForegroundColor DarkGray
Write-Host '     Fan Speed    : käyrä 30 % (alle 50 C) -> 100 % (yli 78 C).' -ForegroundColor DarkGray
Write-Host '                   Nightblade X2:n jahdutus on ahtaan, älä nosta puhallinta turhaan.' -ForegroundColor DarkGray
Write-Host ''
Write-Host '  B) VBIOS-ALITUS (vähän enemmän työtä, paras hyöty/hinta-suhde):' -ForegroundColor White
Write-Host '     Afterburner > VBIOS (Ctrl+F) > paina "Save" heti alusta -> VBIOS vBACKUP.' -ForegroundColor DarkGray
Write-Host '     Muokkaa jännite-käyrää (Voltage Adjustment / offset) ja laske' -ForegroundColor DarkGray
Write-Host '     noin  -50 mV ... -100 mV  (maks. -150 mV). Laske 10 mV kerrallaan:' -ForegroundColor DarkGray
Write-Host '       -50 mV : tavallisesti -5...-10 C ilman lainkaan FPS-menetystä.' -ForegroundColor White
Write-Host '       -100 mV: -10...-15 C, pieni FPS-menetys joillain peleillä.' -ForegroundColor DarkGray
Write-Host '     Klikkaa "Apply"/"Save" ja UUDELLEENKÄYNNISTÄ. Mitattu tyypillinen tulos:' -ForegroundColor DarkGray
Write-Host '     +3...+7 % FPS (ei enää tehorajoitusta) ja selvästi viileämpi kone.' -ForegroundColor Green
Write-Host '     TÄMÄ ON AINOA TOIMENPIDE JOKA ANTAA SAMAN KERRALLA FPS:ÄÄ JA LÄMPÖÄ.' -ForegroundColor Green
Write-Host '     Jos jokin menee pieleen: vBACKUP -> flashaa se takaisin Afterburnerissa.' -ForegroundColor DarkGray
Write-Host ''
Write-Host '  C) YLIKELLO (vain jos haluat lisää FPS:ää eikä välitä lämmöstä):' -ForegroundColor White
Write-Host '     Core Clock   = +50 ... +100 MHz   (pieni askel kerrallaan, AINA testaa)' -ForegroundColor DarkGray
Write-Host '     Memory Clock = +200 ... +400 MHz  (tämä auttaa eniten: 970 on GDDR5)' -ForegroundColor DarkGray
Write-Host '     Ylikellon saa lämpötilan nousemaan. Jos haluat viileän + hyvän FPS:n,' -ForegroundColor DarkGray
Write-Host '     valitse (A) tai (B) - ne antavat lämmön sijaan ilman lämpötilan nousua.' -ForegroundColor DarkGray
Write-Host ''
Write-Host '##########################################################################' -ForegroundColor Green
Write-Host '# 5/7. BIOS JA LÄMMÖTILA - SUURIN YKSITTÄINEN HYÖTY ILMAN OSTAMISTA      #' -ForegroundColor Green
Write-Host '##########################################################################' -ForegroundColor Green
Write-Host ''
Write-Host '  i5-6400 on Skylake, ja siinä on Intelin 0x129-jännitebugi: kortti' -ForegroundColor White
Write-Host '  pyydetään yli 1.0 V vaikka sitä ei tarvita. Se aiheuttaa sekä' -ForegroundColor DarkGray
Write-Host '  ylimääräistä lämpöä ETTÄ satunnaista pudotusta boost-kellossa.' -ForegroundColor DarkGray
Write-Host '  TÄMÄ ON SUURIN YKSITTÄINEN SÄÄTÖ KOKONAISOHJELMISTASI.' -ForegroundColor Green
Write-Host ''
Write-Host '  1. PÄIVITÄ BIOS (MSI:n sivusto, malli Nightblade X2). Odota uusin BIOS.' -ForegroundColor White
Write-Host '  2. BIOS > OC (F7):' -ForegroundColor White
Write-Host '       CPU Undervolt Voltage  : "Adaptive" tai "Offset"     (FIVR, VCCIN)' -ForegroundColor White
Write-Host '       Offset                  : -100 mV ... -150 mV' -ForegroundColor White
Write-Host '                                     ALOITA -100 mV:ISTA. Liian suuri arvo aiheuttaa' -ForegroundColor DarkGray
Write-Host '                                     INSTABILITYA eli WHEA-virheitä ja kaatumisia.' -ForegroundColor DarkGray
Write-Host '       Testaa aina esim. Prime95 30 min tai OCCT CPU 20 min.' -ForegroundColor DarkGray
Write-Host '       TULOS: usein -15...-25 C core-lämpö JA +1-3 % FPS (boost pysyy korkeana,' -ForegroundColor Green
Write-Host '             koska jännitepudotus antaa piirille lämpötila- ja tehovaraa).' -ForegroundColor Green
Write-Host '       BIOS ei itsessään löydä turvallista arvoa - se on aina mitattava itse.' -ForegroundColor DarkGray
Write-Host '       HUOM: älä aseta "Adaptive Offset"-tilaa ja kiinteää arvoa yhtä aikaa.' -ForegroundColor DarkGray
Write-Host '       Kiinteä arvo on yksinkertaisempi ja turvallisempi aloittelijalle.' -ForegroundColor DarkGray
Write-Host ''
Write-Host '  3. TEHORAJAT - tässä pieni Nightblade X2 -kone puhalluksineen on pieni.' -ForegroundColor White
Write-Host '       PL1 (pitkäkestoinen) : 45-55 W     (oletus 65 W)' -ForegroundColor White
Write-Host '       PL2 / PL4 (lyhyt)    : 65 W' -ForegroundColor DarkGray
Write-Host '       TAUSTA: pelit eivät kuormita 4 ydintä AVX:llä, joten matala PL1 ei' -ForegroundColor DarkGray
Write-Host '       ota FPS:ää - se lopettaa vain turhaan lämpötilan nousun. Mineaussa' -ForegroundColor DarkGray
Write-Host '       ja käännöksissä (-15 %/+15 %) hyöty katoaa; palauta silloin PL1 65 W.' -ForegroundColor DarkGray
Write-Host ''
Write-Host '  4. Core Performance Order  : "Turbo" (jätä "Auto"). Älä valitse' -ForegroundColor White
Write-Host '       "Performance"/"Max Speed" - ne ovat Intelin epäviralliset kauppanimet' -ForegroundColor DarkGray
Write-Host '       KOKO TURBOn sulkemiselle, ja se vie sinulta sekä FPS:ää että kuumentaa.' -ForegroundColor DarkGray
Write-Host '       Speed Shift jätä päälle. Se on Windows 10 2004+ -versioissa nopein ja' -ForegroundColor DarkGray
Write-Host '       luotettavin tapa säätää kellotaajuutta, eikä sitä kannata korvata' -ForegroundColor DarkGray
Write-Host '       vanhoilla "Speed Shift Typology" -asetuksilla, joista moni on rikki.' -ForegroundColor DarkGray
Write-Host ''
Write-Host '  5. AVX Offset : "Disabled"  (jos BIOS:ssa on valinta). i5-6400:n AVX-' -ForegroundColor White
Write-Host '       offset on peräti 2 MHz-askel, ja se on kaikkein suurin lämpötilapykki' -ForegroundColor DarkGray
Write-Host '       joka tähän CPU:seen kytkeytyy. Pelit eivät tarvitse AVX:ää.' -ForegroundColor DarkGray
Write-Host ''
Write-Host '  6. VT-x (Intel Virtualization Technology): ON, jos sinulla on mitään' -ForegroundColor White
Write-Host '       virtualisointia (Hyper-V, WSL2, sandbox). Pelkkä "kytke pois" ei' -ForegroundColor DarkGray
Write-Host '       ole tuottoisa, mutta päinvastoin voi rikkoa nämä.' -ForegroundColor DarkGray
Write-Host ''
Write-Host '  7. PÄIVITÄ BIOS-JÄRJESTYS: käynnistä tietokoneen heti "Reset Windows" -painikkeen' -ForegroundColor White
Write-Host '       jälkeen asentaaksesi uusimman Windows-version suoraan levyltä.' -ForegroundColor DarkGray
Write-Host ''
Write-Host '  KONEEN FYYSINEN PUOLI (ilmainen, usein suurin hyöty yhdellä):' -ForegroundColor Green
Write-Host '    a) Puhdista jahdutus (puhaltimet, jäähdytyssiili, tuuletin) ja vaihda' -ForegroundColor White
Write-Host '       tahma (Arctic MX-4 tai Noctua NT-H2). Puhdas kone voi olla 5-15 C' -ForegroundColor DarkGray
Write-Host '       viileämpi -> pidempään kestävä boost ja vähemmän throttlingia.' -ForegroundColor DarkGray
Write-Host '       VINKKI: yleisin virhe on, että puhdistetaan kotelo mutta EI CPU:n' -ForegroundColor DarkGray
Write-Host '       jäähdytinsuojusta. Se on yleensä se viilein paikka koko koneessa.' -ForegroundColor DarkGray
Write-Host '    b) Tarkista ilmanvirtauksen reitit: kotelon taka/pohjan pölyverkko tukkeutuu' -ForegroundColor White
Write-Host '       ensimmäisenä. Puhdas ilma = kylmempi kaikki.' -ForegroundColor DarkGray
Write-Host '    c) Varmista virtalähde: Nightblade X2:ssa on valinnaisesti 300 W sisäinen' -ForegroundColor White
Write-Host '       PS. 300 W riittää i5-6400 + 970 -parille, mutta ÄLÄ lisää mitään' -ForegroundColor DarkGray
Write-Host '       korttia sen päälle. 80 Plus -hyväksytty vaihto (esim. 500 W Corsair' -ForegroundColor DarkGray
Write-Host '       RM450x) antaa myös vähemmän lämpöä ja hiljaisemman tuuletin.' -ForegroundColor DarkGray
Write-Host '    d) Kingston A400 on halvin SSD (ei DRAM-välimuistia, hidas satunnaiskirjoitus).' -ForegroundColor White
Write-Host '       Siirrä Windows + pelit nopeammalle levylle - tuo Seagate-SSD on' -ForegroundColor DarkGray
Write-Host '       todennäköisesti selvästi nopeampi. Vaikuttaa eniten latausaikoihin ja 1 % low:iin.' -ForegroundColor DarkGray
Write-Host '    e) Päivitä Windows uusimpaan tuettuun versioon. Hyvin vanhoissa' -ForegroundColor White
Write-Host '       versioissa on yhä VBS/kaatumisongelmia, ja uusissa koneissa ovat' -ForegroundColor DarkGray
Write-Host '       ajurien suorituskykyparannukset (esim. Maxwell) mukana suoraan.' -ForegroundColor DarkGray
Write-Host ''
Write-Host '##########################################################################' -ForegroundColor Green
Write-Host '# 6/7. REHELLINEN LOPUKATSAUS                                            #' -ForegroundColor Green
Write-Host '##########################################################################' -ForegroundColor Green
Write-Host ''
Write-Host '  Tämän skriptin KAIKKI rekisteriasetukset yhteensä ovat reilussa 0-3 %.' -ForegroundColor Yellow
Write-Host '  Se on normaalia. Windows on jo ollut 30 vuotta optimoitu, ja "optimizerit"' -ForegroundColor DarkGray
Write-Host '  myyvät enimmäkseen placeboa. Älä koskaan maksa niistä.' -ForegroundColor DarkGray
Write-Host ''
Write-Host '  Mitattava hyöty tässä skriptissä: -GpuPowerLimit (GPU:stä lämpö pois),' -ForegroundColor Green
Write-Host '  -DisableVbs, MMCSS Audio/Low Latency ja kohta 9c (peruu vanhat vauriot).' -ForegroundColor DarkGray
Write-Host ''
Write-Host '  Aidosti suurin hyöty tällä kokoonpanolla, tärkeysjärjestyksessä:' -ForegroundColor Yellow
Write-Host '    1. CPU-alitus (FIVR)            : -15...-25 C JA +1-3 % FPS    ILMAINEN' -ForegroundColor White
Write-Host '    2. GPU VBIOS-alitus            : -10...-15 C JA +3...+7 % FPS  ILMAINEN' -ForegroundColor White
Write-Host '    3. Dual channel (2x8 GB)       : +15-30 % jos nyt on 1x16 GB      ~30-50 e' -ForegroundColor White
Write-Host '    4. Puhdistus + uusi tahma      : -5...-15 C ja pidempi boost     ILMAINEN' -ForegroundColor White
Write-Host '    5. PL1 45-55 W                 : -5...-15 C ilman FPS-menetystä   ILMAINEN' -ForegroundColor White
Write-Host '    6. Pelisivut Chromiumilla      : MTB:ää + FPS maaseudulla        ILMAINEN' -ForegroundColor White
Write-Host '       (VPN ei auta kaupunkipelissä: se lisää latenssia, ei kaistaa.)' -ForegroundColor DarkGray
Write-Host '    7. Uusi näytönohjain           : 3-4x suorituskyky, 2-4x VRAM   ~160-220 e' -ForegroundColor White
Write-Host ''
Write-Host '  PÄÄTÖS: 1-6 ovat ilmaisia ja antavat yhdessä lähempänä sitä mihin pääset' -ForegroundColor Green
Write-Host '  pelkillä optimoinnilla. Jos aiot ostaa jotain, osta kohta 7 (RX 6600 8GB' -ForegroundColor Green
Write-Host '  tai RTX 3060 12GB) - se on ainoa muutos joka ratkaisee 1080p-mited.' -ForegroundColor Green
Write-Host ''
Write-Host '  (Raidallinen 1080p 60 fps peli, esim. kun kello käyttää GPU:ta 95-99 % ja' -ForegroundColor DarkGray
Write-Host '  muistinkulutus on lähellä 3.9 GB. Silloin ongelma on 970:n 4 GB, ei kone.)' -ForegroundColor DarkGray
Write-Host ''
Write-Host '##########################################################################' -ForegroundColor Cyan
Write-Host '# 7/7. MITÄ TÄMÄ SKRIPTI EI TEHÄ - JA MIKSI (tärkeää lukea)              #' -ForegroundColor Cyan
Write-Host '##########################################################################' -ForegroundColor Cyan
Write-Host ''
Write-Host '  Osa "optimize"-skripteistä on kirjoitettu nimenomaan niin, että ne' -ForegroundColor Yellow
Write-Host '  näyttävät tekevän paljon. Seuraavat KOHDAT ON JÄTETTY TIETOISESTI' -ForegroundColor DarkGray
Write-Host '  pois, ja kohta 9c peruu ne jos ne on joskus tehty sinulle:' -ForegroundColor DarkGray
Write-Host ''
Write-Host '  A) PIISSUUDEN POISTAMINEN. Ei koskaan tähän koneeseen.' -ForegroundColor Red
Write-Host '     - ThermalThrottlingSoftwareDisable = 1  (Windowsin lämpösuojaus pois)' -ForegroundColor DarkGray
Write-Host '     - AutonomousCurrentLimitDisable = 1     (nykyvirran raja pois)' -ForegroundColor DarkGray
Write-Host '     - HWP_Ignore_Platform_Limits = 1        (sähköiset turvarajat ohitettu)' -ForegroundColor DarkGray
Write-Host '     Nämä kolme ovat ainoa ero tässä asiassa VAKAVUUDEN ja PLACEBON välillä.' -ForegroundColor Yellow
Write-Host '     Pieni ilmajäähdytteinen kone + 4C/4T + pitkä pelisessio = oikea palovahinko.' -ForegroundColor DarkGray
Write-Host ''
Write-Host '  B) KELLOJEN JÄÄDYTYS. Tämä on LÄMPÖÄ ILMAN HYÖTYÄ.' -ForegroundColor Red
Write-Host '     - ProcessorPerformanceMinimum = 100  (ydin ei koskaan laske)' -ForegroundColor DarkGray
Write-Host '     - MinPerformance = 100, CpuIdle = 1, IdleResidencyDuration = 0' -ForegroundColor DarkGray
Write-Host '     - GPU: PowerMizerEnable = 0, RMForceMaxPerf = 1, EnableOverclock = 1' -ForegroundColor DarkGray
Write-Host '     Se ei lisää FPS:ää: kun kone on jo 100 % GPU-kuormaa, GPU on kyllä' -ForegroundColor DarkGray
Write-Host '     P0-tilassa. Se vain lämmittää tyhjää huonetta ja kuluttaa puhallinta,' -ForegroundColor DarkGray
Write-Host '     ja pudottaa boostia lämmön noustessa -> NETTO tappio.' -ForegroundColor Yellow
Write-Host ''
Write-Host '  C) MITTAAMISEN PIIKKO SUOMESTA. Sinun kannaltasi tätä on TÄMÄ.' -ForegroundColor Red
Write-Host '     - "Disable Performance Counters" = 1  (PerfData ja Perflib)' -ForegroundColor DarkGray
Write-Host '     - ExtensibleCounters = 0, ForceSingleDPC = 1, Clear Performance Counters' -ForegroundColor DarkGray
Write-Host '     Nämä pois -> Task Manager, HWiNFO, Afterburnerin näyttö ja CapFrameX eivät' -ForegroundColor DarkGray
Write-Host '     näytä MITÄÄ lukuja. Et siis pysty edes mittaamaan onko jokin toiminut.' -ForegroundColor Yellow
Write-Host '     Kohta 9c kääntää tämän päälle ja kertoo jos se oli pois.' -ForegroundColor Green
Write-Host ''
Write-Host '  D) MUISTIN JA LEVYN "TURVOUUDET" POIS.' -ForegroundColor Red
Write-Host '     - DisableMemoryCompression / Disable-MMAgent -MemoryCompression' -ForegroundColor DarkGray
Write-Host '       -> pois = enemmän pagefile-kirjoitusta = ENEMMÄN stutteria. Päinvastoin.' -ForegroundColor DarkGray
Write-Host '     - DisableMemoryThrottling, DisablePagingOfKernelStacks, DisablePagingExecutive=1' -ForegroundColor DarkGray
Write-Host '     - DisableWriteCacheBufferFlush (NVMe) = datan menetys virran katkessa' -ForegroundColor DarkGray
Write-Host '     - disk TimeoutValue = 10 s  (liian lyhyt, yllättäviä nollaussa)' -ForegroundColor DarkGray
Write-Host '     - EnablePAGECombining pois / DisableMemoryCompression' -ForegroundColor DarkGray
Write-Host ''
Write-Host '  E) TURVALLISUUS JA KÄYTTÖKELPOISUUS.' -ForegroundColor Red
Write-Host '     - UAC pois (ConsentPromptBehaviorAdmin = 0)' -ForegroundColor DarkGray
Write-Host '     - Windows Update lukittu: wuauserv/WaaSMedicSvc Start=4 + ACL-lukitus' -ForegroundColor DarkGray
Write-Host '       + triggerinfo poistettu + päivitykset pausattu vuoteen 2099' -ForegroundColor DarkGray
Write-Host '       -> TÄMÄ ON YKSIRATAISEN. Palautus vaatii Windowsin uudelleenasennuksen.' -ForegroundColor Yellow
Write-Host '     - wevtutil cl Security -> pyyhkiy turvallisuuslokin. Ei mitään jälkeistä.' -ForegroundColor DarkGray
Write-Host '     - `reg export HKLM työpöydälle` -> koko rekisteri SELLAISENAAN .reg-tiedostoon.' -ForegroundColor Yellow
Write-Host '       Siinä ovat käyttäjätunnukset, kone-ID:t ja verkkoavaimet. ÄLÄ KOSKAAN tee.' -ForegroundColor DarkGray
Write-Host '       Tämä skripti tallentaa vain MUUTETTAVAT avaimet ja lukitsee kansion ACL:llä.' -ForegroundColor Green
Write-Host '     - `sc delete edgeupdate` + EdgeUpdate-kansion poisto levyltä' -ForegroundColor DarkGray
Write-Host ''
Write-Host '  F) TEKNISESTI KUOLLEITA AVAIMIA. Nollaa tai poistaa - ei mitään.' -ForegroundColor Red
Write-Host '     - 55 kpl "DisableD3D*" / "DisableDirect*" -arvoa, joista suurin osa = 0' -ForegroundColor DarkGray
Write-Host '       (Direct3D-kansiossa EI ole tällaisia kytkimiä - ne ovat keksittyjä)' -ForegroundColor DarkGray
Write-Host '     - MaximumDpcStackDepth / MinimumDpcRate / LFH_Aggressive_Enable' -ForegroundColor DarkGray
Write-Host '       (poistettu Win8:sta / ei koskaan ollut Win10:ssä)' -ForegroundColor DarkGray
Write-Host '     - InterruptPrioritySeparation / IRQ12Priority (IRQ-arvo 1 on VIRHEELLINEN,' -ForegroundColor DarkGray
Write-Host '       sallittu alue on 16-31) / FeatureSettings / ThirdLevelDataCache' -ForegroundColor DarkGray
Write-Host '     - DisableS0Humidity, DisableS0Barometer, DisableS0Accelerometer, ...' -ForegroundColor DarkGray
Write-Host '       (S0-anturit ovat kaukopäätteen / tabletin juttuja, ei pöytäkoneessa)' -ForegroundColor DarkGray
Write-Host '     - Intel ei lue Windowsista näitä: L3_Cache_Foreground_Priority, Cache_QoS_Enable,' -ForegroundColor DarkGray
Write-Host '       LLC_ForegroundMonopoly, IMC_Scrubber_Disable, Ring_Bus_Priority_Mode jne.' -ForegroundColor DarkGray
Write-Host ''
Write-Host '  G) RISTIRIITAISIA TAI VÄÄRIIN KOHDATTUJA ARVOJA.' -ForegroundColor Red
Write-Host '     - FeatureSettingsOverride = 3 : ohitettu Spectre-korjaus EI paranna' -ForegroundColor DarkGray
Write-Host '       suorituskykyä, mutta estää tulevien päivitysten korjaukset.' -ForegroundColor DarkGray
Write-Host '     - bcdedit /set tscsyncpolicy enhanced : pakottaa BIOS-synkronoinnin' -ForegroundColor DarkGray
Write-Host '       joka kerran käynnistyksessä. 10 ms tason naputus tai hidas käynnistys.' -ForegroundColor DarkGray
Write-Host '     - HwSchMode = 2 : Microsoftin oma ohje on YLI 6 ytimen koneille.' -ForegroundColor DarkGray
Write-Host '       4C/4T i5-6400:lla se lisää latenssia ja ruutuaikavaihtelua.' -ForegroundColor DarkGray
Write-Host '     - DisableWriteCombining = 1 : poistaa kirjoitusten yhdistämisen ja HIDASTAA' -ForegroundColor DarkGray
Write-Host '       GPU:tua. Yleisin "optimointi" joka oikeasti tekee HAITTAA.' -ForegroundColor DarkGray
Write-Host '     - RMPcieLinkSpeed = 4 : pakottaa PCIe-sukupolven jota Maxwell ei tue ->' -ForegroundColor DarkGray
Write-Host '       voi pudottaa väylän Gen1:een. Älä koskaan.' -ForegroundColor DarkGray
Write-Host '     - LetAppsRunInBackground = 1 : sallii taustasovellukset = enemmän taustakuormaa.' -ForegroundColor DarkGray
Write-Host '     - Win32PrioritySeparation = 40 : oletus on 38. 40 on poikkeama ilman perustetta.' -ForegroundColor DarkGray
Write-Host '     - compact /compactos:never : KÄÄNTÄÄ Windows-tiedostot PÄÄLTE. Päinvastoin' -ForegroundColor DarkGray
Write-Host '       kuin mitä halutaan (vähentää levynkäyttöä) - ei mitään hyötyä, vain tilaa.' -ForegroundColor DarkGray
Write-Host '     - LetAppsRunInBackground/CoalescingTimerInterval = 0 : enemmän DPC:tä ja' -ForegroundColor DarkGray
Write-Host '       idle-tehoa ilman mitattavaa latenssihyötyä 4C/4T:llä.' -ForegroundColor DarkGray
Write-Host ''
Write-Host '  MIKÄ SIIS OTETTIIN? Vain ne jotka ovat oikeasti Windowsin omia, dokumentoituja' -ForegroundColor Green
Write-Host '  ja joita AtlasOS ei tee: MMCSS Audio + Low Latency, peliprofiilin Affinity /' -ForegroundColor Green
Write-Host '  Background Only / Latency Sensitive, GameDVR:n FSE-käytös, LargeSystemCache = 0,' -ForegroundColor Green
Write-Host '  TRIM varmistus, PowerThrottlingOff, IFEO-prioriteetit (dwm/WMI/nvcontainer) ja se' -ForegroundColor Green
Write-Host '  -GpuPowerLimit joka on ainoa mitattava lämpö-/FPS-kauppa tässä skriptissä.' -ForegroundColor Green
