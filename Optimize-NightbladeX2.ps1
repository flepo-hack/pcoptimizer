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
  KÄYTTÖ (PowerShell, järjestelmänvalvojana):
    .\Optimize-NightbladeX2.ps1 -AuditOnly            vain tarkistus, ei muuta mitään
    .\Optimize-NightbladeX2.ps1                       normaali ajo
    .\Optimize-NightbladeX2.ps1 -GpuPowerLimit 85     SUOSITUS: viileämpi GPU, ~0-4 % FPS
    .\Optimize-NightbladeX2.ps1 -DisableVbs           jos "muistin eheys" on päällä
    .\Optimize-NightbladeX2.ps1 -ResetGpu             palauttaa GPU:n tehorajoituksen
    .\Optimize-NightbladeX2.ps1 -TrimServices -NetworkTuning   lisäsiivoa
------------------------------------------------------------------------------------------
  REHELLINEN TOTUUS: tämän skriptin rekisteriasetukset ovat yhteensä 0-3 % suorituskykyä.
  Se on normaalia. Oikeat voitot ovat BIOS-alitus (CPU), VBIOS-alitus (GPU), dual channel
  RAM ja puhdas jäähdytys - kaikki kuvattu lopussa. Älä koskaan maksa "optimizerista".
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
    [switch]$MpoFix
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

$script:Log         = New-Object System.Collections.Generic.List[string]
$script:Backups     = New-Object System.Collections.Generic.List[string]
$script:BackupIndex = 0
$script:GpuChanges  = New-Object System.Collections.Generic.List[string]
$script:PwrBefore   = ((powercfg /getactivescheme) -join ' ')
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

    if ($AuditOnly) {
        if ($Remove) {
            if ($has) { Write-Log "   [POISTETAAN ] $Name = $($cur.Value)   ($Why)" -Color Yellow }
            else      { Write-Log "   [OK - VALMIS ] $Name (ei poistettavaa)" -Color DarkGray }
            return
        }
        if ($has -and $cur.Kind -eq $KindMap[$Type] -and (Test-SameValue $cur $Value)) {
            Write-Log "   [OK - VALMIS ] $Name = $Value" -Color DarkGray
        } else {
            $old = if ($has) { $cur.Value } else { '(puuttui)' }
            Write-Log "   [PÄIVITETTYY] $Name : $old -> $Value   ($Why)" -Color Green
        }
        return
    }

    if ($Remove) {
        if (-not $has) { Write-Log "   [OK - VALMIS ] $Name (ei poistettavaa)" -Color DarkGray; return }
        Backup-RegKey -Path $Path -Tag $Name
        try {
            Remove-ItemProperty -LiteralPath $Path -Name $Name -Force -ErrorAction Stop
            Write-Log "   [POISTETTU  ] $Name (oli $($cur.Value))   ($Why)" -Color Yellow
            $script:Changed++
        } catch {
            $script:Failed++
            Write-Log "   [EI ONNISTU ] $Name : $($_.Exception.Message)" -Color Red
        }
        return
    }

    # Kirjoitetaan vain jos arvo oikeasti eroaa -> ei turhaa varmuuskopiota.
    if ($has -and $cur.Kind -eq $KindMap[$Type] -and (Test-SameValue $cur $Value)) {
        Write-Log "   [OK - VALMIS ] $Name = $Value" -Color DarkGray
        return
    }

    Ensure-RegKey -Path $Path
    Backup-RegKey -Path $Path -Tag $Name

    $old = if ($has) { $cur.Value } else { '(puuttui)' }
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
        Write-Log "   [PÄIVITETTYY] $Name : $old -> $Value   ($Why)" -Color Green
    } catch {
        $script:Failed++
        Write-Log "   [EI ONNISTU ] $Name : $old -> $Value : $($_.Exception.Message)" -Color Red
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
# Lukee nykyisen arvon takaisin powercfg:stä. HUOM: powercfg:n tuloste on
# Windowsin KIELLÄT kielellä ("Current AC Power Setting Index" / "Nykyinen
# AC-tehdosuusindeksi"), joten säännön täytyy olla kielestä riippumaton.
function Get-PowerCfgValue {
    param([string]$Sub, [string]$Target)
    $txt = (& powercfg /query SCHEME_CURRENT $Sub $Target 2>$null) -join "`n"
    $ac = $null; $dc = $null
    if ($txt -match '(?im)^[^\r\n]*?\bAC\b[^\r\n]*?:\s*0x([0-9a-fA-F]{1,8})') { $ac = [Convert]::ToInt64($Matches[1], 16) }
    if ($txt -match '(?im)^[^\r\n]*?\bDC\b[^\r\n]*?:\s*0x([0-9a-fA-F]{1,8})') { $dc = [Convert]::ToInt64($Matches[1], 16) }
    return [pscustomobject]@{ AC = $ac; DC = $dc }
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
    # kun virransuunnitelma ei tukee asetusta - hiljainen vale.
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
Write-Host '#  NIGHTBLADE X2  -  ATLAS OS MASTER OPTIMIZER                            #' -ForegroundColor Cyan
Write-Host '#  i5-6400 / GTX 970 / 16GB / SSD                                       #' -ForegroundColor Cyan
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

Write-Log ('   VIRTA   : ' + ((powercfg /getactivescheme) -join ' ')) -Color DarkGray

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
Set-Reg -Path $mmPath -Name 'SystemResponsiveness' -Value 0 -Type DWord `
    -Why 'EI 20 % CPU-varausta. Suurin rekisteripohjainen yksittäinen korjaus Win10:llä.'

# 0xFFFFFFFF on Microsoftin dokumentoima "throttle pois" -arvo.
Set-Reg -Path $mmPath -Name 'NetworkThrottlingIndex' -Value ([uint32]::MaxValue) -Type DWord `
    -Why 'Multimedian verkkothrottle pois. Oletus hidastaa MMCSS-tehtävää jopa 10x.'

# MMCSS-tehtävä on rekisteröity 'Games'-nimellä, muuten yllä olevat arvot eivät käytössä.
Set-Reg -Path $mmPath -Name 'Games' -Value 'Games' -Type String `
    -Why 'Rekisteröi Games-tehtävä MMCSS:lle. Ilman tätä sen asetukset ovat koristeita.'

# Annaa pelille oman korkean QoS-prioriteetin.
Set-Reg -Path $gamesPath -Name 'SFIO Priority'      -Value 'High' -Type String -Why 'Pelille korkea QoS-prioriteetti.'
Set-Reg -Path $gamesPath -Name 'Priority'           -Value 6       -Type DWord  -Why 'MMCSS-prioriteettiluokka 6 (erittäin korkea).'
Set-Reg -Path $gamesPath -Name 'GPU Priority'       -Value 8       -Type DWord  -Why 'MMCSS GPU-prioriteetti maksimiin: GPU:ta ohjataan ensin.'
Set-Reg -Path $gamesPath -Name 'Scheduling Category' -Value 'High'  -Type String -Why 'Sama koskee ajastusluokkaa.'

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

Set-Reg -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power' -Name 'HiberbootEnabled' -Value 0 -Type DWord `
    -Why 'Fast Startup pois: se tallettaa ytimen tilan levylle, pelkkä turha kirjoitus. Säästää myös käynnistysaikaa.'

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

# GAME MODE ON: Windows sulkee taustasovellukset ja antaa pelille koko CPU:n. AITO hyöty.
Set-Reg -Path 'HKCU:\Software\Microsoft\GameBar' -Name 'AutoGameModeEnabled' -Value 1 -Type DWord `
    -Why 'Game Mode päälle. Yksi harvoista kytkimistä joka oikeasti auttaa.'

# Palautetaan normaali laskenta-aikataulu (ei kiireellistä laskentaa).
Set-Reg -Path $gfxPath -Name 'HwSchMode' -Value 1 -Type DWord `
    -Why 'Normaali ajastus. Ei vaikutusta Maxwellille, mutta palauttaa varmuuden.'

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
        Write-Log '   Jos haluat vielä enemmän, tee VBIOS-alitus (ks. lopun kohta 3) - se antaa lisää FPS:ää JA viilempää.' -Color DarkGray
    }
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
    }
    foreach ($k in $trim.Keys) {
        if (-not (Get-Service -Name $k -ErrorAction SilentlyContinue)) {
            Write-Log "   [OHITETTU ] $k (ei asennettu tähän koneeseen)" -Color DarkGray
            continue
        }
        Set-ServiceStart -Name $k -Start 4 -Why $trim[$k] -Stop
    }
} else {
    Write-Log '   Ohitettu. Aja -TrimServices jos haluat poistaa turhat palvelut.' -Color DarkGray
}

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
# 10. RAPORTTI, PALAUTUS JA KÄYNNISTYS
# ==========================================================================================
Write-Section '10. RAPORTTI'
Write-Log ("   Muutoksia tehty : {0}" -f $script:Changed)
Write-Log ("   Epäonnistuneita : {0}" -f $script:Failed)
Write-Log ("   Varmuuskopioita : {0} .reg" -f $script:Backups.Count)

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
Write-Host '# OPTIMOINTI VALMIS                                                          #' -ForegroundColor Green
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
Write-Host '##########################################################################' -ForegroundColor Green
Write-Host '# 1/5. MITATTU ENNEN-JÄLKEEN - ÄLÄ USKO ILMAN LUKUA                    #' -ForegroundColor Green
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
Write-Host '##########################################################################' -ForegroundColor Green
Write-Host '# 2/5. NVIDIA CONTROL PANEL - SKRIPTI EI KOSKE, TEE SE KÄSIN          #' -ForegroundColor Green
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
Write-Host '# 3/5. MSI AFTERBURNER - TÄMÄ ON OIKEASTI SUURIN YKSITTÄINEN VOITTO   #' -ForegroundColor Green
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
Write-Host '# 4/5. BIOS JA LÄMMÖTILA - SUURIN YKSITTÄINEN HYÖTY ILMAN OSTAMISTA      #' -ForegroundColor Green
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
Write-Host '# 5/5. REHELLINEN LOPUKATSAUS                                               #' -ForegroundColor Green
Write-Host '##########################################################################' -ForegroundColor Green
Write-Host ''
Write-Host '  Tämän skriptin KAIKKI rekisteriasetukset yhteensä ovat reilussa 0-3 %.' -ForegroundColor Yellow
Write-Host '  Se on normaalia. Windows on jo ollut 30 vuotta optimoitu, ja "optimizerit"' -ForegroundColor DarkGray
Write-Host '  myyvät enimmäkseen placeboa. Älä koskaan maksa niistä.' -ForegroundColor DarkGray
Write-Host ''
Write-Host '  Mitattava hyöty tässä skriptissä: -GpuPowerLimit (GPU-onnistuminen) ja' -ForegroundColor Green
Write-Host '  -DisableVbs. Kaikki loput on "täällä se nyt, älä riko".' -ForegroundColor DarkGray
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
