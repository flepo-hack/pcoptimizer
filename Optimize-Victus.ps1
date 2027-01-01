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
    -SkipApps             älä asenna Bravea, MSI Afterburneria, RTSS:ää tai AMD Adrenalinia äläkä lataa Ohmania
    -SkipDebloat          älä poista esiasennettuja turhaohjelmia
    -KeepServices         älä poista palveluita (WSearch, SysMain, telemetria...)
    -KeepTasks            älä poista ajastettuja taustatehtäviä
    -KeepVbs              jätä VBS / muistin eheys (Core Isolation) päälle (oletus: pois)
    -KeepOneDrive         älä poista OneDrivea (oletus: poistetaan)
    -DisableHibernate     hibernaatio pois (vapauttaa hiberfil.sys-tiedoston tilan, Fast Startup on jo pois)
    -DefenderExclusion 'D:\Games'   yksi pelikansio Defenderin skannauksen ulkopuolelle (Defender jää päälle)
    -BoostGameExe 'cs2.exe'         yhden pelin prioriteetti High (ei Realtime)
    -MaxProcesses 80                prosessimäärän tavoite (oletus 80); skripti ei tapa käyttäjän ohjelmia
    -NoRestorePoint       älä yritä luoda Windowsin palautuspistettä

  MITÄ SKRIPTI TEKEE (oletuksena):
    1.  Varmuuskopioi muutettavat rekisteriavaimeen ja tekee RESTORE.ps1-palautusskriptin.
    2.  Luo oman virransuunnitelman "HP Victus Ultimate". Modern Standby -koneissa (HP
        Victus) se tehdään Balanced-pohjasta, jotta Windows 11:n tehotila (Power mode)
        toimii; muilla koneilla High Performance -pohjasta. AC = peli/suorituskyky:
        minimi 5 % (lepo-ytimet laskevat kelloja ja C-tiloihin -> kone viilenee, boost
        lähtee heti kuormasta), max 100 %, boost Aggressive, boost-politiikka 100 %,
        EPP 25 %, core parking pois (100 %; ytimiä ei parkkeerata, joten herätysviive ei
        aiheuta nykimistä), PCIe ASPM pois; akku = viileä ja säästeliäs (minimi 5 %,
        core parking 10 %). Best performance -tehotilan (overlay) AC-arvot
        asetetaan samoiksi, koska overlay muuten ylikirjoittaisi esim. EPP:n. Asettaa
        AC:lla tehotilaksi "Best performance". Jos suunnitelman luonti ei onnistu,
        asetukset tehdään nykyiseen suunnitelmaan (PowerSchemes-varmuuskopio palauttaa).
    2b. NPU (AMD Ryzen AI): tarkistaa NPU-laitteen (PCI\VEN_1022&DEV_1502) tilan,
        ottaa sen käyttöön jos se on poistettu käytöstä ja asettaa xrt-smi-työkalulla
        NPU:n performance-tilaan (AC). Jos ajuria ei ole, kertoo mistä se asennetaan.
    2c. RTX 5050 (NVIDIA): HAGS päälle, ikkunallisten pelien optimoinnit (flip-malli)
        päälle, Fullscreen Optimizations pois, -BoostGameExe täydellä polulla: peli
        käyttää RTX 5050:aa (GpuPreference=2) ja CPU-prioriteetti High. Ei ylikellotusta.
    3.  MMCSS-ajoitus: SystemResponsiveness = 10 (EI 0:aa), NetworkThrottlingIndex pois,
        Games-tehtävälle korkea prioriteetti, Win32PrioritySeparation = 38 (Programs).
    4.  Game Mode päälle, Game DVR / taustatallennus pois, Fullscreen Optimizations pois
        (koko kone), HAGS päälle (HwSchMode=2), ikkunallisten pelien optimoinnit päälle.
        VBS / muistin eheys (Core Isolation) pois oletuksena: TURVALLISUUS HEIKKENEE,
        vaatii uudelleenkäynnistyksen (-KeepVbs säilyttää).
    5.  Power Throttling PÄÄLLE (PowerThrottlingOff=0): taustalla olevat selaimet ja
        sovellukset ajetaan EcoQoS-tilassa, jotta peli saa koneen. Selainten tausta-ajo
        suljetaan; TRIM varmistetaan päälle; muistin pakkaus ja sivutiedosto kuntoon.
    6.  Verkko: TCP ACK / Nagle ja TCP-heuristiikka pois, TCP-autotuning normal, verkkokorttien
        virransäästö (EEE, Green Ethernet, packet coalescing, Wi-Fi: Selective Suspend,
        U-APSD, Device Sleep on Disconnect) ja keskeytysten moderointi pois, RSS päälle.
        Wi-Fi:n virransäästö pois myös akulla (max suorituskyky aina). DNS:ään ei kosketa.
        Hiiren "Enhance pointer precision" pois (MouseSpeed/Threshold1/Threshold2 = 0).
    7.  Mainokset, ehdotukset, telemetria, Widgets/Copilot/Spotlight-politiikat, OneSettings-
        ja virheraportointihaut, syötteen/puheen keruu, Start-valikon suositukset, käynnistysviive
        ja NTFS-luontiaika pois. Taustasovelluksista estetään VAIN turhat (Bing-uutiset/-sää,
        Get Help, Feedback Hub, Solitaire, Your Phone, Copilot, Widgets, AI Hub, vanha Xbox-
        sovellus, HP:n mainossovellukset...): globaali taustakytkin palautetaan sallivaksi,
        vanha kaikki estävä politiikka poistetaan ja estolistan sovellukset estetään
        sovelluskohtaisilla Disabled/DisabledByUser-arvoilla (ei politiikkaa, jotta
        Asetusten Taustasovellusten käyttöoikeudet pysyvät näkyvissä). Käyttäjän pyynnöstä
        taustalta estetään myös Xbox/Game Pass -osat, Kuvat, Kamera, Muistio, Laskin,
        Turvallisuus, Shell, Start, Haku, kehykset, koodekit, Quick Assist, työ-Teams ja
        HP:n OMEN Gaming Hub, HP Hotkey, System Event Utility ja HP PC Hardware Diagnostics
        (vain tausta-ajo; sovellus toimii etualalla). Store ja App Installer saavat toimia
        taustalla. Privacy & security -general-kytkimet (kieliluettelo yms.) pois ja
        Suorituskykyasetukset (system.cpl): paras suorituskyky -visuaalitehoste + läpinäkyvyys
        pois. Selainten tausta-ajo, startup boost ja verkkosivujen esilataus pois.
        Esteettömyyspikakuvakkeet (Sticky/Filter/Toggle Keys) pois, jotta Shift 5x, oikea Shift
        tai Num Lock eivät avaa ponnahdusikkunaa pelin päälle. Lisäksi: Chat-kuvake pois
        politiikalla, hakukorostukset pois, laite-metatietojen automaattinen sovellusasennus
        pois ja näytön virkistystaajuus asetetaan suurimpaan tuettuun (144 Hz) kiinteäksi
        Win32-kutsulla ja tarkistetaan raportissa.
    8.  Esiasennetut turhaohjelmat pois (McAfee/Norton-kokeilut, HP-mainosohjelmat ja
        HP AI Experience Center, some/uutiset/pelit, AI Hub, M365 Companions, PC Manager,
        Copilot-lisäosat, puhelin/Cross Device -tausta, Widgets-paketit) ja OneDrive
        poistetaan oletuksena (-KeepOneDrive säilyttää; henkilökohtaiset tiedostot säilyvät;
        puhelinintegrointi ei toimi ilman Cross Device -pakettia, asennettavissa Storesta;
        Widgets ja Win+W eivät toimi ilman Widgets-paketteja, Store voi palauttaa ne).
        OMEN Gaming Hub, HP:n pikanäppäimet, HP PC Hardware Diagnostics, Xbox Game Pass
        -osat, Store ja Windowsin perusohjelmat JÄÄVÄT.
    9.  Turhat palvelut ja ajastetut tehtävät pois: 79 tavallista palvelua (mm. telemetria,
        laiteinventaario, paikallinen AI-säntä, anturit, verkkolöytö/UPnP, vertaisverkko,
        WWAN/mobiilidata, yrityspalvelut, WebClient, MSDTC, WinRM) ja 7 per-user-palvelumallia
        (CDP/OneSync/Contact/UserData/BcastDVR/Messaging) sekä 43 taustatehtävää (mm.
        OneSettings, FeatureConfig, SQM, NVIDIA NvTm, Settings Sync, Family Safety, puhemallit).
        Defender, palomuuri, Windows Update, BitLocker, Event Log ja SSD:n TRIM-tehtävä
        (ScheduledDefrag) JÄÄVÄT PÄÄLLE.
    10. Asentaa Brave-selaimen vain, jos sitä ei ole (winget Brave.Brave tai virallinen,
        allekirjoituksella varmistettu asennusohjelma), MSI Afterburnerin (+ RTSS:n
        FPS-näyttöä varten) wingetillä ja AMD Software: Adrenalin Editionin (AMD:n
        hallintapaneeli) AMD:n virallisella Auto-Detect-asennusohjelmalla, jos niitä ei
        vielä ole. Lataa lisäksi Ohman-tuuletinohjauksen (GitHub P4R1H/ohman, SHA-256
        vahvistettu) käyttäjän kansioon; sitä ei käynnistetä automaattisesti.
    11. Tarkistaa lopussa, tekeekö CPU boostia (lyhyt 2 säikeen kuormitus + Windowsin
        suorituskykymittari), tulostaa prosessimäärän ja vertaa sitä prosessitavoitteeseen
        (oletus enintään 80; -MaxProcesses) sekä kokoaa epäonnistuneet kohdat
        yhteenvedoksi. Loki kirjoitetaan tiedostoon jo ajon aikana. 8 GB RAM:lla
        svchost-palvelut ryhmitetään harvempiin prosesseihin (SvcHostSplitThresholdInKB)
        ja NTFS:n 8.3-lyhytnimet pois.
    12. Turvaverkko: korjaa aiempien "optimizer"-skriptien jättämiä haitallisia asetuksia
        (SystemResponsiveness 0/20, rikottu TRIM, poistettu muistin pakkaus, disabloitu
        HAGS, disabloitu pagefile, poistettu kirjoitusvälimuistin tyhjennys, AMD:n
        C-tilat, tms.).

  MITÄ SKRIPTI EI TEE (tarkoituksella):
    - EI aseta SystemResponsiveness = 0. Microsoftin mukaan arvot < 10 rajataan 20:een,
      joten 0 ei edes toimi; arvo 10 antaa MMCSS:lle enemmän aikaa ja jättää taustalle 10 %.
    - EI poista Defenderiä, palomuuria, UAC:ta, Windows Updatea eikä BitLockeria.
      Ei estä Windowsin päivityksiä eikä ajureiden päivitystä.
    - EI poista sivutiedostoa (pagefile) eikä muistin pakkausta: 8 GB RAM tarvitsee ne.
    - VBS / muistin eheys (Core Isolation) sammutetaan oletuksena, koska käyttäjä pyysi sitä.
      TURVALLISUUS HEIKKENEE; -KeepVbs jättää sen päälle. Credential Guardiin, Kernel Shadow
      Stackiin eikä bcdedit-hypervisorasetuksiin kosketa.
    - EI ylikellota GPU:ta, CPU:ta eikä NPU:ta, ei lukitse kelloja eikä pakota tehorajaa
      (kannettavan VBIOS ja HP:n firmware hallitsevat niitä; Afterburnerilla voi säätää GPU:ta
      käsin omalla vastuulla). NPU:n xrt-smi performance -tila on tuettu tapa.
    - Taustasovelluksista estetään estolistan sovellukset (kohta 10i): globaali "Let apps run
      in the background" -kytkin on päällä eikä kaikkia Store-sovelluksia estetä. Estettävät
      ovat bloat-/mainossovelluksia (esim. Bing-uutiset ja -sää, Get Help, Feedback Hub,
      Solitaire, Your Phone/Cross Device, Copilot, Widgets, AI Hub, vanha Xbox-sovellus,
      HP:n mainossovellukset). Lisäksi taustalta estetään Xbox/Game Pass -osat,
      Kuvat, Kamera, Muistio, Laskin, Turvallisuus, Shell, Start, Haku, kehykset, koodekit,
      Quick Assist, työ-Teams sekä OMEN Gaming Hub, HP Hotkey, System Event Utility ja
      HP PC Hardware Diagnostics. Estot koskevat vain tausta-ajoa: sovellukset käynnistyvät
      ja toimivat etualalla normaalisti. Store ja App Installer saavat toimia taustalla.
      Aiemman version kaikki taustasovellukset estänyt asetus (GlobalUserDisabled=1,
      LetAppsRunInBackground=2, BackgroundAppGlobalToggle=0) puretaan tässä ajossa:
      globaalit arvot palautetaan salliviksi ja politiikka poistetaan (sitä ei aseteta,
      jotta Asetusten Taustasovellusten käyttöoikeudet pysyvät näkyvissä). Muiden kuin
      estolistan sovellusten Disabled/DisabledByUser-arvot nollataan vain, jos tällainen
      vanha tila havaitaan, joten käyttäjän omat valinnat säilyvät jatkossa. Selainten
      tausta-ajon estävät niiden omat politiikat (kohta 10g).
      Käynnistys-sovellukset (Asetukset > Sovellukset > Käynnistys) käydään läpi käsin:
      skripti ei sammuta kaikkia, koska listalla on myös ajureita, HP:n pikanäppäimiä ja
      oma fan-control-sovellus.
    - Suorituskykyasetukset (paras suorituskyky, system.cpl) poistavat käyttöliittymäanimaatiot ja
      varjot: käyttöliittymä on nopeampi, mutta teksti voi näyttää karheammalta, kunnes "Sileät
      näytön reunat" palautetaan Suorituskykyasetuksista. Palautuu RESTORE.ps1:llä.
    - SvcHost-palveluiden ryhmitys (8 GB RAM) vähentää prosesseja ja hieman muistin
      kulutusta, mutta heikentää palveluiden virhe-eristystä. Palautuu RESTORE.ps1:llä.
    - AC-virralla boost on aina käytettävissä (Aggressive, boost-politiikka 100 %, EPP 25 %,
      max 100 %, ei taajuuskattoa), mutta kaikkia ytimiä ei pakoteta korkealle kellotaajuudelle:
      minimiteho on 5 %, joten lepo-ytimet laskevat kelloja ja menevät C-tiloihin (kone
      viilenee). Core parking on AC:lla pois (100 %): ytimiä ei parkkeerata, joten niiden
      herättäminen ei aiheuta mikronykimistä; akulla parking -minimi on 10 %. EPP 25 %
      (ei 0 %) pitää suorituskyvyn etusijalla mutta välttää EPP 0 %:n korkeamman idle-
      kulutuksen. Akulla minimi 5 %, boost Efficient Aggressive, boost-politiikka 60 %,
      EPP 50 %.
    - Paikallinen AI-säntä (WSAIFabricSvc) on pois: Copilot-, Recall-, Click to Do- ym.
      paikalliset AI-toiminnot eivät toimi; ei vaikuta peleihin eikä selaimen Copilotiin.
      HP:n telemetriapalvelut (Touchpoint/Insights Analytics) ovat pois, mutta OMEN Gaming Hubin
      HSA-palveluihin (tuuletin, tehotilat) ei kosketa.
    - Widgets-paketit poistetaan: Widgets ja Win+W eivät toimi; Store tai Windows Update voi
      palauttaa ne. Esteettömyyspikakuvakkeet (Sticky/Filter/Toggle Keys) eivät avaa
      ponnahdusikkunaa pelin päälle (oletusarvot ilman pikakuvakebittiä; jos ominaisuus oli
      päällä, sekin sammuu; takaisin Asetuksista tai RESTORE.ps1:llä).
    - Yhteensopivuusarviointi on pois (Microsoft Compatibility Appraiser -tehtävä ja
      InventorySvc): Windows Update ei tee täyttä ohjelmisto-/ajuriyhteensopivuuden
      ennakkoarviota ennen ominaisuuspäivitystä, ja uusien versiotarjousten arviointi voi
      viivästyä. Pidä NVIDIA- ja AMD-ajurit ajan tasalla ennen isoja Windows-versiopäivityksiä.
    - Puhelinintegrointi (Phone Link / Cross Device) poistetaan taustaprosessina; puhelintoiminnot
      eivät toimi, kunnes Cross Device -paketti asennetaan takaisin Storesta.
    - DsmSvc (Device Setup Manager) jää päälle: Microsoft varoittaa, että sen poisto voi
      estää laiteohjelmien/ajurien asentamisen. Laite-metatietojen ja kumppanisovellusten
      automaattinen asennus on jo estetty politiikalla.
    - Näyttö: skripti asettaa suurimman tuetun virkistystaajuuden kiinteäksi (Victus 15:
      144 Hz) Win32 ChangeDisplaySettingsEx -kutsulla samalla resoluutiolla. Dynaamista
      virkistystaajuutta (DRR) ei kytketä erikseen, koska Windows 11:ssä ei ole tuettua
      julkista APIa tai registry-avainta sille. Kiinteä 144 Hz on oikea tapa; jos
      Asetuksissa näkyy Dynaaminen virkistystaajuus -kytkin, pidä se pois päältä.
    - EI koske bcdedit-ajastimiin (HPET/dynamictick/useplatformclock), ei disabloi MPO:ta,
      ei muuta DNS:ää eikä nosta audiodg.exe:n MMCSS-prioriteettia.
    - Ei käytä yleisiä "one-click"-kikkoja, jotka ovat placeboa tai rikkovat toimintoja:
      MSI-tila, TdrDelay, 0,5 ms:n globaali timer resolution, IPv6/Teredo pois, ilmoitusten
      esto, Defenderin/Windows Updaten/BitLockerin poisto, Store-sovellusten automaattisten
      päivitysten esto, näppäimistön/verkon virransäästön pakottaminen akulla.
    - EI aseta rekisteriin kuolleita "GPU-teho" -avaimia (TdrDelay, MSI-tila, NVTweak...).
    - EI poista käyttäjän henkilökohtaisia tiedostoja (OneDrive-kansio ja tiedostot säilyvät).
    - EI tee BIOS-alivoltusta (FIVR/Curve Optimizer) eikä lisää RAM:ia: ne tehdään käsin.
    - BIOS: ei yritä säätää XMP/EXPO-profiileja eikä muistin taajuutta. HP Victus BIOSissa niitä ei
      ole; muisti käy JEDEC-profiililla (DDR5-5600). Ei pakota BIOSin tuuletinasetuksia eikä asenna
      ydinajureja. Ohman on erillinen kolmannen osapuolen sovellus, joka ladataan käyttäjän
      kansioon eikä käynnistetä automaattisesti. MSI Afterburnerin tuuletinohjaus koskee vain
      GPU:ta, ei HP:n CPU-/järjestelmätuuletinta.
    - Ei automaattista Windows- tai ajuripäivitystä eikä BIOS-päivitystä.
    - EI tapa käyttäjän prosesseja eikä ohjelmia prosessitavoitteen vuoksi. Prosessitavoite
      (oletus enintään 80) on raportointi- ja muistutusraja: skripti poistaa vain turhat
      palvelut, taustasovellukset ja -tehtävät. Jos määrä on yli tavoitteen, se varoittaa ja
      neuvoo käymään käynnistyskohteet läpi ja sulkemaan taustasovellukset.
    - Ei vaihda oletusselainta eikä muita oletusohjelmia. Brave asennetaan vain, jos sitä ei
      ole; MSI Afterburner, RTSS, AMD Software: Adrenalin Edition ja Ohman vain, jos ne
      puuttuvat.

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
    [ValidateRange(1, 1000)][int]$MaxProcesses = 80,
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
    if ($script:LogFile) {
        try { [System.IO.File]::AppendAllText($script:LogFile, $Text + "`r`n", [System.Text.Encoding]::UTF8) } catch { }
    }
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
    if ($Value -is [array]) {
        $cnt = @($Value).Count
        if ($cnt -gt 6) { return ("<{0} kohdetta>" -f $cnt) }
        return ((@($Value) | ForEach-Object { [string]$_ }) -join '; ')
    }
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
        if (Test-Path -LiteralPath $file) {
            $script:Backups.Add($Path) | Out-Null
            $script:BackupFiles.Add([pscustomobject]@{ File = [System.IO.Path]::GetFileName($file); Path = $plain }) | Out-Null
        }
    } catch { }
}

# Ydin: kirjoita vain jos arvo oikeasti eroaa. Varmuuskopioi ensin, kirjoita, LUKE TAKAISIN.
function Add-ValueRestore {
    # Kirjaa arvon, jota ei ole tarkoitus varmuuskopioida koko avaimen .reg-viennillä
    # (esim. HKLM\SYSTEM\CurrentControlSet\Control\SvcHostSplitThresholdInKB, jonka
    # avain on aivan liian laaja: sisältää mm. Lsa- ja SecurityProviders-avaimet).
    # RESTORE.ps1 palauttaa arvon suoraan (kohta 2b): vanha arvo takaisin tai uusi pois.
    param([string]$Path, [string]$Name, [bool]$Existed, $Value, [string]$Type = 'DWord')
    foreach ($vr in $script:ValueRestore) {
        if ($vr.Path -eq $Path -and $vr.Name -eq $Name) { return }
    }
    $script:ValueRestore.Add([pscustomobject]@{ Path = $Path; Name = $Name; Existed = $Existed; Value = $Value; Type = $Type }) | Out-Null
}
function Set-Reg {
    param(
        [Parameter(Mandatory)][string]$Path,
        [Parameter(Mandatory)][string]$Name,
        [AllowNull()][object]$Value = $null,
        [ValidateSet('DWord','QWord','String','ExpandString','MultiString')][string]$Type = 'DWord',
        [string]$Why = '',
        [switch]$Remove,
        [switch]$BackupValueOnly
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
        if ($BackupValueOnly) {
            Add-ValueRestore -Path $Path -Name $Name -Existed $true -Value $cur.Value -Type $Type
        } else {
            Backup-RegKey -Path $Path -Tag $Name
        }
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
    if ($BackupValueOnly) {
        Add-ValueRestore -Path $Path -Name $Name -Existed $has -Value $(if ($has) { $cur.Value } else { $null }) -Type $Type
    } else {
        Backup-RegKey -Path $Path -Tag $Name
    }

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

# Per-user-palveluiden malli (esim. CDPUserSvc, OneSyncSvc). Näitä EI näy services.msc:ssä;
# Microsoftin dokumentoima tapa on asettaa mallin Start = 4 rekisteriin. Windows luo
# palvelun kirjautumisessa, mutta jättää sen pysäytetyksi ja estetyksi. Palautus .reg:stä.
function Set-UserServiceTemplate {
    param([string]$Name, [int]$Start = 4, [string]$Why = '')
    $key = "HKLM:\SYSTEM\CurrentControlSet\Services\$Name"
    $cur = Get-RegRaw -Path $key -Name 'Start'
    if (-not ($cur -and $cur.Exists) -and -not (Test-Path -LiteralPath $key)) {
        Write-Log "   [OHITETTU ] käyttäjäpalvelumalli $Name (ei asennettu tähän Windowsiin)" -Color DarkGray
        return
    }
    $oldStart = if ($cur -and $cur.Exists) { [int]$cur.Value } else { $null }
    if ($AuditOnly) {
        if ($oldStart -eq $Start) { Write-Log "   [OK - VALMIS] käyttäjäpalvelu $Name (Start=$Start)   ($Why)" -Color DarkGray }
        else { Write-Log "   [PÄIVITETTÄISIIN] käyttäjäpalvelu ${Name}: Start $oldStart -> $Start   ($Why)" -Color Green }
        return
    }
    if ($oldStart -ne $Start) {
        Set-Reg -Path $key -Name 'Start' -Value $Start -Type DWord -Why $Why
        if (-not $script:ServicesDisabled.ContainsKey($Name)) {
            $script:ServicesDisabled[$Name] = [pscustomobject]@{ OldStart = $oldStart; WasRunning = $false }
        }
    }
}

# --- Windows Graphics -asetukset (DirectXUserGlobalSettings, GpuPreference) ------------------
# Windows 11 tallentaa "Optimizations for windowed games" -kytkimen ja pelien GPU-valinnat
# avain-arvo -pareina (esim. "AutoHDREnable=0;SwapEffectUpgradeEnable=1;"). Tämä yhdistää
# yhden parin ja säilyttää muut ennallaan.
function Merge-KeyValueString {
    param([string]$Current, [Parameter(Mandatory)][string]$Key, [Parameter(Mandatory)][string]$Value)
    $pairs = New-Object System.Collections.Generic.List[string]
    $found = $false
    if ($Current) {
        foreach ($part in ($Current -split ';')) {
            if ($part.Trim().Length -eq 0) { continue }
            $kv = $part -split '=', 2
            if ($kv.Count -eq 2 -and $kv[0].Trim() -eq $Key) {
                $pairs.Add("$Key=$Value") | Out-Null
                $found = $true
            } else {
                $pairs.Add($part.Trim()) | Out-Null
            }
        }
    }
    if (-not $found) { $pairs.Add("$Key=$Value") | Out-Null }
    $result = ($pairs -join ';')
    if ($result.Length -gt 0) { $result += ';' }
    return $result
}

function Set-DxPreferencePair {
    param(
        [Parameter(Mandatory)][string]$Name,
        [Parameter(Mandatory)][string]$Key,
        [Parameter(Mandatory)][string]$Value,
        [string]$Why = ''
    )
    $dxPath = 'HKCU:\Software\Microsoft\DirectX\UserGpuPreferences'
    $cur = Get-RegRaw -Path $dxPath -Name $Name
    $oldStr = if ($cur -and $cur.Exists) { [string]$cur.Value } else { '' }
    $newStr = Merge-KeyValueString -Current $oldStr -Key $Key -Value $Value
    if ($cur -and $cur.Exists -and $cur.Kind -eq [Microsoft.Win32.RegistryValueKind]::String -and $oldStr -eq $newStr) {
        Write-Log ("   [OK - VALMIS] {0}: {1}={2}" -f $Name, $Key, $Value) -Color DarkGray
        return
    }
    Set-Reg -Path $dxPath -Name $Name -Value $newStr -Type String -Why $Why
}

# --- VIRRANHALLINTA: luku ja kirjoitus rekisterin kautta -------------------------------------
# powercfg:n oma tuloste on kielletty ja piilottaa piilotetut asetukset (PERFBOOSTMODE, PERFEPP,
# PERFBOOSTPOL, CPMINCORES). Arvot luetaan siksi suoraan rekisteristä:
#   HKLM\SYSTEM\CurrentControlSet\Control\Power\User\PowerSchemes\<suunnitelma>\<alaryhmä>\<asetus>
#   -> ACSettingIndex / DCSettingIndex. Jos arvoa ei ole käyttäjän avaimessa, Windows käyttää
#   PowerSettings\...\DefaultPowerSchemeValues\<suunnitelma> -oletusta.
function Get-PowerCfgValue {
    param([Parameter(Mandatory)][string]$Scheme, [Parameter(Mandatory)][string]$Sub, [Parameter(Mandatory)][string]$Setting)
    $uKey = "$($script:PowerSchemesReg)\$Scheme\$Sub\$Setting"
    $acRaw = Get-RegRaw -Path $uKey -Name 'ACSettingIndex'
    $dcRaw = Get-RegRaw -Path $uKey -Name 'DCSettingIndex'
    if (-not ($acRaw -and $acRaw.Exists) -or -not ($dcRaw -and $dcRaw.Exists)) {
        $dKey = "$($script:PowerDefReg)\$Sub\$Setting\DefaultPowerSchemeValues\$Scheme"
        if (-not ($acRaw -and $acRaw.Exists)) { $acRaw = Get-RegRaw -Path $dKey -Name 'ACSettingIndex' }
        if (-not ($dcRaw -and $dcRaw.Exists)) { $dcRaw = Get-RegRaw -Path $dKey -Name 'DCSettingIndex' }
    }
    $acVal = $null
    $dcVal = $null
    if ($acRaw -and $acRaw.Exists) { $acVal = [int64][int]$acRaw.Value }
    if ($dcRaw -and $dcRaw.Exists) { $dcVal = [int64][int]$dcRaw.Value }
    return [pscustomobject]@{ AC = $acVal; DC = $dcVal }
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
        Write-Log (("   [TULISI   ] {0}: AC={1}, DC={2}   ({3})" -f $Label, $AC, $DC, $Why)) -Color DarkGray
        return
    }

    $now = Get-PowerCfgValue -Scheme $Scheme -Sub $Sub -Setting $Setting
    if ($null -ne $now.AC -and $now.AC -eq $AC -and $null -ne $now.DC -and $now.DC -eq $DC) {
        Write-Log (("   [OK - VALMIS] {0}: AC={1}, DC={2}" -f $Label, $AC, $DC)) -Color DarkGray
        return
    }
    $oldAcTxt = if ($null -ne $now.AC) { [string]$now.AC } else { '?' }
    $oldDcTxt = if ($null -ne $now.DC) { [string]$now.DC } else { '?' }

    & powercfg /setacvalueindex $Scheme $Sub $Setting $AC 2>$null | Out-Null
    $ecA = $LASTEXITCODE
    & powercfg /setdcvalueindex $Scheme $Sub $Setting $DC 2>$null | Out-Null
    $ecD = $LASTEXITCODE

    $after = Get-PowerCfgValue -Scheme $Scheme -Sub $Sub -Setting $Setting
    $newAcTxt = if ($null -ne $after.AC) { [string]$after.AC } else { '?' }
    $newDcTxt = if ($null -ne $after.DC) { [string]$after.DC } else { '?' }
    if ($after.AC -eq $AC -and $after.DC -eq $DC) {
        $script:Changed++
        Write-Log (("   [PÄIVITETTY] {0}: AC {1}->{2}, DC {3}->{4}   ({5})" -f $Label, $oldAcTxt, $AC, $oldDcTxt, $DC, $Why)) -Color Green
    } elseif ($ecA -ne 0 -and $ecD -ne 0 -and $null -eq $after.AC -and $null -eq $after.DC) {
        $script:Unsupported++
        Write-Log (("   [EI TUETA ] {0} (asetus ei ole tässä suunnitelmassa)" -f $Label)) -Color Yellow
    } else {
        $script:Failed++
        Write-Log (("   [EI ONNISTU] {0}: pyydetty AC={1}/DC={2}, luettu AC={3}/DC={4} (powercfg 0x{5:X}/0x{6:X})" -f $Label, $AC, $DC, $newAcTxt, $newDcTxt, $ecA, $ecD)) -Color Red
    }
}

# Best performance -tehotilan (overlay) AC-arvon kirjoitus. Overlay on oma piilotettu
# "suunnitelmansa" (GUID), jonka arvot ohittavat perussuunnitelman, jos ne on asetettu.
# Palautus: 1 = oli jo oikein, 2 = muutettiin ja varmistettiin, 0 = ei onnistunut.
function Set-PowerOverlayAcValue {
    param(
        [Parameter(Mandatory)][string]$Overlay,
        [Parameter(Mandatory)][string]$Sub,
        [Parameter(Mandatory)][string]$Setting,
        [Parameter(Mandatory)][int]$Value
    )
    $now = Get-PowerCfgValue -Scheme $Overlay -Sub $Sub -Setting $Setting
    if ($null -ne $now.AC -and $now.AC -eq $Value) { return 1 }
    # Microsoftin dokumentoima tapa: overlay-scheme-alias OVERLAY_SCHEME_MAX. Kokeillaan
    # ensin aliasia, sitten suoraa GUIDia; tulos varmistetaan aina rekisteristä.
    & powercfg /setacvalueindex 'OVERLAY_SCHEME_MAX' $Sub $Setting $Value 2>$null | Out-Null
    $after = Get-PowerCfgValue -Scheme $Overlay -Sub $Sub -Setting $Setting
    if ($null -ne $after.AC -and $after.AC -eq $Value) { return 2 }
    # Varakirjoitus suoralla overlay-GUIDilla (sama overlay).
    & powercfg /setacvalueindex $Overlay $Sub $Setting $Value 2>$null | Out-Null
    if ($LASTEXITCODE -eq 0) {
        $after = Get-PowerCfgValue -Scheme $Overlay -Sub $Sub -Setting $Setting
        if ($null -ne $after.AC -and $after.AC -eq $Value) { return 2 }
    }
    return 0
}

function Test-ModernStandby {
    $lines = @()
    try {
        $rawOut = @(& powercfg /a 2>$null)
        foreach ($rl in $rawOut) { $lines += @(([string]$rl) -split "`r?`n") }
    } catch { $lines = @() }
    # powercfg /a tulostaa kaksi kappaletta: ensin KÄYTETTÄVISSÄ olevat lepotilat, sitten
    # EI KÄYTETTÄVISSÄ olevat. Otsikot ovat paikallistettuja (suomeksi/englanniksi), joten
    # luetaan rakenne: tyhjä rivi erottaa kappaleet. S0 Low Power Idle on Modern Standby
    # vain, jos se on ENSIMMÄISESSÄ kappaleessa. (S3-koneilla S0 näkyy usein toisessa
    # kappaleessa syy-rivin kanssa - sitä ei saa laskea Modern Standbyksi.)
    $blocks = New-Object System.Collections.Generic.List[object]
    $cur = New-Object System.Collections.Generic.List[string]
    foreach ($l in $lines) {
        $ln = [string]$l
        if ($ln.Trim().Length -eq 0) {
            if ($cur.Count -gt 0) { $blocks.Add($cur.ToArray()); $cur.Clear() }
        } else { $cur.Add($ln) }
    }
    if ($cur.Count -gt 0) { $blocks.Add($cur.ToArray()) }
    if ($blocks.Count -ge 1) {
        foreach ($bl in $blocks[0]) {
            if ($bl -match '(?i)S0\s+Low\s+Power\s+Idle') { return $true }
        }
        return $false
    }
    # powercfg /a ei antanut tulosta: varmistus rekisteristä.
    $cs = Get-RegRaw -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Power' -Name 'CsEnabled'
    if ($cs -and $cs.Exists -and [int]$cs.Value -eq 1) { return $true }
    return $false
}

function Test-OnAc {
    # Palauttaa $true, jos kone on verkkovirralla (AC). Ensisijainen lähde on root\WMI:n
    # BatteryStatus.PowerOnline (tarkka: kertoo suoraan onko laturi kiinni). Varalla
    # Win32_Battery.BatteryStatus: 1 = purkaa, 4 = matala, 5 = kriittinen -> akulla;
    # 2 = AC, 3 = täynnä, 6-11 = lataa -> AC. Jos tietoja ei saada, oletus on AC.
    try {
        $wmiBat = @(Get-CimInstance -Namespace 'root/WMI' -ClassName 'BatteryStatus' -ErrorAction Stop)
        if ($wmiBat.Count -gt 0) {
            return (@($wmiBat | Where-Object { $_.PowerOnline }).Count -gt 0)
        }
    } catch { }
    try {
        $bats = @(Get-CimInstance -ClassName 'Win32_Battery' -ErrorAction Stop)
        if ($bats.Count -gt 0) {
            $discharging = @($bats | Where-Object { $_.BatteryStatus -in @(1, 4, 5) }).Count
            return ($discharging -eq 0)
        }
    } catch { }
    return $true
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

# --- NÄYTÖN VIRKISTYSTAATUUS (Win32 ChangeDisplaySettingsEx) --------------------------------
# EnumDisplaySettings/ChangeDisplaySettingsEx eivät vaadi kolmannen osapuolen työkaluja eikä
# rekisterin käsin kirjoittamista. Tyyppi ladataan kerran (Add-Type); Windows PowerShell 5.1
# ja PowerShell 7 tukevat molemmat.
function Initialize-DisplayModeApi {
    if ('VictusOpt.DisplayMode' -as [type]) { return $true }
    try {
        Add-Type -ErrorAction Stop -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
namespace VictusOpt {
    public static class DisplayMode {
        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
        public struct DEVMODE {
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string dmDeviceName;
            public short dmSpecVersion;
            public short dmDriverVersion;
            public short dmSize;
            public short dmDriverExtra;
            public int dmFields;
            public int dmPositionX;
            public int dmPositionY;
            public int dmDisplayOrientation;
            public int dmDisplayFixedOutput;
            public short dmColor;
            public short dmDuplex;
            public short dmYResolution;
            public short dmTTOption;
            public short dmCollate;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string dmFormName;
            public short dmLogPixels;
            public int dmBitsPerPel;
            public int dmPelsWidth;
            public int dmPelsHeight;
            public int dmDisplayFlags;
            public int dmDisplayFrequency;
            public int dmICMMethod;
            public int dmICMIntent;
            public int dmMediaType;
            public int dmDitherType;
            public int dmReserved1;
            public int dmReserved2;
            public int dmPanningWidth;
            public int dmPanningHeight;
        }
        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
        public struct DISPLAY_DEVICE {
            public int cb;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string DeviceName;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)] public string DeviceString;
            public int StateFlags;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)] public string DeviceID;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)] public string DeviceKey;
        }
        [DllImport("user32.dll", CharSet = CharSet.Unicode, EntryPoint = "EnumDisplaySettingsW")]
        private static extern bool EnumDisplaySettingsW(string deviceName, int modeNum, ref DEVMODE devMode);
        [DllImport("user32.dll", CharSet = CharSet.Unicode, EntryPoint = "ChangeDisplaySettingsExW")]
        private static extern int ChangeDisplaySettingsExW(string deviceName, ref DEVMODE devMode, IntPtr hwnd, int flags, IntPtr lParam);
        [DllImport("user32.dll", CharSet = CharSet.Unicode, EntryPoint = "ChangeDisplaySettingsExW")]
        private static extern int CommitDisplaySettingsW(string deviceName, IntPtr devMode, IntPtr hwnd, int flags, IntPtr lParam);
        [DllImport("user32.dll", CharSet = CharSet.Unicode, EntryPoint = "EnumDisplayDevicesW")]
        private static extern bool EnumDisplayDevicesW(string device, uint devNum, ref DISPLAY_DEVICE dispDev, uint flags);

        private const int ENUM_CURRENT_SETTINGS = -1;
        private const int DM_BITSPERPEL = 0x00040000;
        private const int DM_PELSWIDTH = 0x00080000;
        private const int DM_PELSHEIGHT = 0x00100000;
        private const int DM_DISPLAYFREQUENCY = 0x00400000;
        private const int DM_DISPLAYORIENTATION = 0x00000080;
        private const int DM_DISPLAYFIXEDOUTPUT = 0x20000000;
        private const int CDS_UPDATEREGISTRY = 0x00000001;
        private const int CDS_TEST = 0x00000002;
        private const int DISPLAY_DEVICE_ACTIVE = 0x00000001;
        private const int DISPLAY_DEVICE_MIRRORING_DRIVER = 0x00000008;

        private static DEVMODE NewDevMode() {
            DEVMODE dm = new DEVMODE();
            dm.dmSize = (short)Marshal.SizeOf(typeof(DEVMODE));
            dm.dmDeviceName = "";
            dm.dmFormName = "";
            return dm;
        }
        public static string[] GetActiveAdapters() {
            List<string> names = new List<string>();
            for (uint i = 0; i < 16; i++) {
                DISPLAY_DEVICE dd = new DISPLAY_DEVICE();
                dd.cb = Marshal.SizeOf(typeof(DISPLAY_DEVICE));
                dd.DeviceName = "";
                dd.DeviceString = "";
                dd.DeviceID = "";
                dd.DeviceKey = "";
                if (!EnumDisplayDevicesW(null, i, ref dd, 0)) { break; }
                if ((dd.StateFlags & DISPLAY_DEVICE_ACTIVE) == 0) { continue; }
                if ((dd.StateFlags & DISPLAY_DEVICE_MIRRORING_DRIVER) != 0) { continue; }
                if (!string.IsNullOrEmpty(dd.DeviceName) && !names.Contains(dd.DeviceName)) { names.Add(dd.DeviceName); }
            }
            if (names.Count == 0) { names.Add("\\\\.\\DISPLAY1"); }
            return names.ToArray();
        }
        public static int GetCurrent(string device, out int width, out int height, out int hz) {
            width = 0;
            height = 0;
            hz = 0;
            DEVMODE dm = NewDevMode();
            if (!EnumDisplaySettingsW(device, ENUM_CURRENT_SETTINGS, ref dm)) { return -1; }
            width = dm.dmPelsWidth;
            height = dm.dmPelsHeight;
            hz = dm.dmDisplayFrequency;
            return 0;
        }
        public static int GetMaxRate(string device, out int maxHz) {
            maxHz = 0;
            DEVMODE cur = NewDevMode();
            if (!EnumDisplaySettingsW(device, ENUM_CURRENT_SETTINGS, ref cur)) { return -1; }
            for (int i = 0; i < 4096; i++) {
                DEVMODE m = NewDevMode();
                if (!EnumDisplaySettingsW(device, i, ref m)) { break; }
                if (m.dmPelsWidth != cur.dmPelsWidth || m.dmPelsHeight != cur.dmPelsHeight || m.dmBitsPerPel != cur.dmBitsPerPel) { continue; }
                if ((m.dmDisplayFlags & 2) != 0) { continue; }
                if (m.dmDisplayFrequency > maxHz) { maxHz = m.dmDisplayFrequency; }
            }
            return 0;
        }
        public static int SetRate(string device, int hz, out int currentHz) {
            currentHz = 0;
            DEVMODE cur = NewDevMode();
            if (!EnumDisplaySettingsW(device, ENUM_CURRENT_SETTINGS, ref cur)) { return -1; }
            if (hz > 0) {
                DEVMODE set = cur;
                set.dmDisplayFrequency = hz;
                set.dmFields = DM_BITSPERPEL | DM_PELSWIDTH | DM_PELSHEIGHT | DM_DISPLAYFREQUENCY | DM_DISPLAYORIENTATION;
                if (set.dmDisplayFixedOutput != 0) { set.dmFields |= DM_DISPLAYFIXEDOUTPUT; }
                int test = ChangeDisplaySettingsExW(device, ref set, IntPtr.Zero, CDS_TEST, IntPtr.Zero);
                if (test != 0) { return test; }
                int rc = ChangeDisplaySettingsExW(device, ref set, IntPtr.Zero, CDS_UPDATEREGISTRY, IntPtr.Zero);
                if (rc != 0) { return rc; }
                CommitDisplaySettingsW(null, IntPtr.Zero, IntPtr.Zero, 0, IntPtr.Zero);
            }
            DEVMODE now = NewDevMode();
            if (EnumDisplaySettingsW(device, ENUM_CURRENT_SETTINGS, ref now)) { currentHz = now.dmDisplayFrequency; }
            return 0;
        }
    }
}
'@
        return $true
    } catch {
        return $false
    }
}

# Valitsee näytön tavoitevirkistystaajuuden: suurin tuettu taajuus, mutta ei koskaan
# nykyistä pienempi (jos ajuri ei luettele nykyistä tilaa, nykyinen säilyy).
function Get-DisplayMaxRateTarget {
    param([int]$CurrentHz = 0, [int[]]$Rates = @())
    $best = 0
    foreach ($r in @($Rates)) {
        $n = 0
        try { $n = [int]$r } catch { continue }
        if ($n -gt $best) { $best = $n }
    }
    if ($best -lt $CurrentHz) { $best = $CurrentHz }
    return $best
}

# Asettaa jokaisen aktiivisen näytön suurimpaan tuettuun virkistystaajuuteen SAMALLA
# resoluutiolla ja värisyvyydellä. Tila testataan ensin (CDS_TEST), joten tuettamaton
# tila ei riko näyttöä. Palauttaa objektin: Supported, Changed, Displays, Errors.
function Set-DisplayMaxRefreshRate {
    param([switch]$WhatIfOnly)
    $res = [pscustomobject]@{ Supported = $false; Changed = 0; Displays = @(); Errors = @() }
    if (-not (Initialize-DisplayModeApi)) {
        return [pscustomobject]@{ Supported = $false; Changed = 0; Displays = @(); Errors = @('näyttö-API:n alustus epäonnistui') }
    }
    $devices = @()
    try { $devices = @([VictusOpt.DisplayMode]::GetActiveAdapters()) } catch { $devices = @() }
    if ($devices.Count -eq 0) { return $res }
    $res.Supported = $true
    $displays = New-Object System.Collections.Generic.List[object]
    $errors = New-Object System.Collections.Generic.List[string]
    $dry = [bool]($AuditOnly -or $WhatIfOnly)
    foreach ($dev in $devices) {
        $w = 0; $h = 0; $cur = 0; $max = 0
        try {
            $rc0 = [VictusOpt.DisplayMode]::GetCurrent($dev, [ref]$w, [ref]$h, [ref]$cur)
            if ($rc0 -ne 0 -or $cur -le 0) { $errors.Add("$dev (nykyistä tilaa ei saatu luettua)") | Out-Null; continue }
            [void][VictusOpt.DisplayMode]::GetMaxRate($dev, [ref]$max)
            $target = Get-DisplayMaxRateTarget -CurrentHz $cur -Rates @($max)
        } catch {
            $errors.Add("$dev ($($_.Exception.Message))") | Out-Null
            continue
        }
        $label = "$dev ${w}x${h}"
        if ($dry) {
            if ($target -gt $cur) {
                $res.Changed++
                Write-Log ("   [PÄIVITETTÄISIIN] Näyttö {0}: virkistystaajuus {1} -> {2} Hz (suurin tuettu tällä resoluutiolla)" -f $label, $cur, $target) -Color Green
            } else {
                Write-Log ("   [OK - VALMIS] Näyttö {0}: {1} Hz (suurin tuettu tällä resoluutiolla)" -f $label, $cur) -Color DarkGray
            }
            $displays.Add([pscustomobject]@{ Device = $dev; Width = $w; Height = $h; OldHz = $cur; MaxHz = $max; NewHz = $cur }) | Out-Null
            continue
        }
        if ($target -le $cur) {
            Write-Log ("   [OK - VALMIS] Näyttö {0}: {1} Hz (suurin tuettu tällä resoluutiolla)" -f $label, $cur) -Color DarkGray
            $displays.Add([pscustomobject]@{ Device = $dev; Width = $w; Height = $h; OldHz = $cur; MaxHz = $max; NewHz = $cur }) | Out-Null
            continue
        }
        $now = 0
        $rc = -1
        try { $rc = [VictusOpt.DisplayMode]::SetRate($dev, $target, [ref]$now) } catch { $rc = -1 }
        if ($rc -eq 0 -and $now -eq $target) {
            $script:DisplayModeChanges.Add([pscustomobject]@{ Device = $dev; Width = $w; Height = $h; OldHz = $cur; NewHz = $now; MaxHz = $max }) | Out-Null
            $script:Changed++
            $res.Changed++
            Write-Log ("   [PÄIVITETTY] Näyttö {0}: virkistystaajuus {1} -> {2} Hz kiinteäksi. Jos Asetukset > Näyttö > Lisäasetukset näyttää Dynaaminen virkistystaajuus (DRR) -kytkimen, pidä se pois päältä." -f $label, $cur, $now) -Color Green
            $script:ManualNotes.Add(("Tarkista, ettei Dynaaminen virkistystaajuus (DRR) ole päällä: Asetukset > Näyttö > Lisäasetukset. Näyttö asetettiin {0} Hz:iin ({1})." -f $now, $label)) | Out-Null
        } else {
            $errors.Add("$label ($rc, nyt $now Hz)") | Out-Null
            Write-Log ("   [HUOM] Näytön {0} virkistystaajuuden asetus {1} -> {2} Hz ei onnistunut (koodi {3}, nyt {4} Hz). Valitse Asetukset > Näyttö > Lisäasetukset > Virkistystaajuus." -f $label, $cur, $target, $rc, $now) -Color Yellow
            $script:ManualNotes.Add(("Tarkista näytön virkistystaajuus käsin: {0}, nyt {1} Hz, tavoite {2} Hz. Asetukset > Näyttö > Lisäasetukset." -f $label, $now, $target)) | Out-Null
        }
        $displays.Add([pscustomobject]@{ Device = $dev; Width = $w; Height = $h; OldHz = $cur; MaxHz = $max; NewHz = $now }) | Out-Null
    }
    $res.Displays = $displays.ToArray()
    $res.Errors = $errors.ToArray()
    return $res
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
        'PowerSaveMode', '*PowerSaveMode', 'ULPMode', '*ULPMode',
        '*SelectiveSuspend', 'SelectiveSuspend', '*uAPSD', 'UAPSD', '*DeviceSleepOnDisconnect', 'DeviceSleepOnDisconnect'
    )
    if ($offKeywords -contains $kw) { return 0 }
    if ($kw -eq '*RSS' -or $kw -eq 'RSS') { return 1 }
    if ($dn -match '(?i)energy.?efficient|\bEEE\b|green ethernet|gigabit lite|power saving|ultra low power|virransääst|energiatehokas|interrupt moderation|keskeytyksen moderointi|packet coalescing|pakettien yhdist|selective suspend|u-apsd|uapsd|wmm power save|sleep on disconnect|valikoiva keskeytys') { return 0 }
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
    $r.Add('# 1) Rekisterin varmuuskopiot takaisin: ylätason avaimet ENSIN, tarkemmat aliavaimet')
    $r.Add('#    viimeiseksi. Näin yläavaimen myöhemmin otettu tilannekuva ei peitä tarkempaa')
    $r.Add('#    aliavainvarmuuskopiota, vaikka aliavainta olisi jo muutettu ennen yläavaimen vientiä.')
    $r.Add('$bk = ''' + ($script:Backup -replace "'", "''") + '''')
    $r.Add('if (Test-Path -LiteralPath $bk) {')
    $orderedBk = @($script:BackupFiles | Sort-Object @{ Expression = { ([regex]::Matches([string]$_.Path, '\\')).Count }; Ascending = $true }, @{ Expression = { [string]$_.File }; Ascending = $true })
    foreach ($bf in $orderedBk) {
        $bfEsc = ([string]$bf.File -replace "'", "''")
        $r.Add('    & reg.exe import (Join-Path $bk ''' + $bfEsc + ''') 2>$null | Out-Null')
    }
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

    if ($script:ValueRestore.Count -gt 0) {
        $r.Add('')
        $r.Add('# 2b) Arvot, joiden varmuuskopio tehtiin arvotasolla (ei koko avainta)')
        foreach ($vr in $script:ValueRestore) {
            $vPEsc = ([string]$vr.Path -replace "'", "''")
            $vNEsc = ([string]$vr.Name -replace "'", "''")
            if ($vr.Existed) {
                $vType = [string]$vr.Type
                if ($vType -in @('DWord', 'QWord')) {
                    $vLit = [string]([int64]$vr.Value)
                } else {
                    $vLit = "'" + ([string]$vr.Value -replace "'", "''") + "'"
                }
                $r.Add('Remove-ItemProperty -LiteralPath ''' + $vPEsc + ''' -Name ''' + $vNEsc + ''' -Force -ErrorAction SilentlyContinue')
                $r.Add('New-ItemProperty -LiteralPath ''' + $vPEsc + ''' -Name ''' + $vNEsc + ''' -Value ' + $vLit + ' -PropertyType ''' + $vType + ''' -Force -ErrorAction SilentlyContinue | Out-Null')
            } else {
                $r.Add('Remove-ItemProperty -LiteralPath ''' + $vPEsc + ''' -Name ''' + $vNEsc + ''' -Force -ErrorAction SilentlyContinue')
            }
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
    if ($script:NpuModeChanged -or $script:NpuDevicesEnabled.Count -gt 0) {
        $r.Add('')
        $r.Add('# 5e) NPU takaisin oletustilaan')
        $r.Add('$xrt = Join-Path $env:SystemRoot ''System32\AMD\xrt-smi.exe''')
        $r.Add('if (Test-Path -LiteralPath $xrt) { & $xrt configure --pmode default 2>$null | Out-Null }')
        foreach ($npuId in $script:NpuDevicesEnabled) {
            $npuEsc = ([string]$npuId -replace "'", "''")
            $r.Add('try { Disable-PnpDevice -InstanceId ''' + $npuEsc + ''' -Confirm:$false -ErrorAction SilentlyContinue | Out-Null } catch { }')
        }
    }
    if ($script:OverlayValueRestore.Count -gt 0) {
        $r.Add('')
        $r.Add('# 5f) Best performance -overlayn AC-arvot takaisin (uudet arvot pois, muutetut ennalleen)')
        foreach ($ovr in $script:OverlayValueRestore) {
            $ovEsc = ([string]$ovr.Key -replace "'", "''")
            if ($ovr.Existed) {
                $r.Add('Remove-ItemProperty -LiteralPath ''' + $ovEsc + ''' -Name ''ACSettingIndex'' -Force -ErrorAction SilentlyContinue')
                $r.Add('New-ItemProperty -LiteralPath ''' + $ovEsc + ''' -Name ''ACSettingIndex'' -Value ' + [string]([int64]$ovr.OldValue) + ' -PropertyType ''DWord'' -Force -ErrorAction SilentlyContinue | Out-Null')
            } else {
                $r.Add('Remove-ItemProperty -LiteralPath ''' + $ovEsc + ''' -Name ''ACSettingIndex'' -Force -ErrorAction SilentlyContinue')
            }
        }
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

    if ($script:DisplayModeChanges -and $script:DisplayModeChanges.Count -gt 0) {
        $r.Add('')
        $r.Add('# 5g) Näytön virkistystaajuus takaisin (Win32 ChangeDisplaySettingsEx)')
        $r.Add('try {')
        $r.Add('    $dispCode = @''')
        $dispCs = @'
using System;
using System.Runtime.InteropServices;
namespace VictusOptRestore {
    public static class Display {
        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
        public struct DEVMODE {
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string dmDeviceName;
            public short dmSpecVersion;
            public short dmDriverVersion;
            public short dmSize;
            public short dmDriverExtra;
            public int dmFields;
            public int dmPositionX;
            public int dmPositionY;
            public int dmDisplayOrientation;
            public int dmDisplayFixedOutput;
            public short dmColor;
            public short dmDuplex;
            public short dmYResolution;
            public short dmTTOption;
            public short dmCollate;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string dmFormName;
            public short dmLogPixels;
            public int dmBitsPerPel;
            public int dmPelsWidth;
            public int dmPelsHeight;
            public int dmDisplayFlags;
            public int dmDisplayFrequency;
            public int dmICMMethod;
            public int dmICMIntent;
            public int dmMediaType;
            public int dmDitherType;
            public int dmReserved1;
            public int dmReserved2;
            public int dmPanningWidth;
            public int dmPanningHeight;
        }
        [DllImport("user32.dll", CharSet = CharSet.Unicode, EntryPoint = "EnumDisplaySettingsW")]
        private static extern bool EnumDisplaySettingsW(string deviceName, int modeNum, ref DEVMODE devMode);
        [DllImport("user32.dll", CharSet = CharSet.Unicode, EntryPoint = "ChangeDisplaySettingsExW")]
        private static extern int ChangeDisplaySettingsExW(string deviceName, ref DEVMODE devMode, IntPtr hwnd, int flags, IntPtr lParam);
        [DllImport("user32.dll", CharSet = CharSet.Unicode, EntryPoint = "ChangeDisplaySettingsExW")]
        private static extern int CommitW(string deviceName, IntPtr devMode, IntPtr hwnd, int flags, IntPtr lParam);
        public static int Apply(string device, int hz) {
            if (hz <= 0 || string.IsNullOrEmpty(device)) { return -1; }
            DEVMODE dm = new DEVMODE();
            dm.dmSize = (short)Marshal.SizeOf(typeof(DEVMODE));
            dm.dmDeviceName = "";
            dm.dmFormName = "";
            if (!EnumDisplaySettingsW(device, -1, ref dm)) { return -2; }
            dm.dmDisplayFrequency = hz;
            dm.dmFields = 0x00040000 | 0x00080000 | 0x00100000 | 0x00400000 | 0x00000080;
            if (dm.dmDisplayFixedOutput != 0) { dm.dmFields |= 0x20000000; }
            if (ChangeDisplaySettingsExW(device, ref dm, IntPtr.Zero, 2, IntPtr.Zero) != 0) { return -3; }
            int rc = ChangeDisplaySettingsExW(device, ref dm, IntPtr.Zero, 1, IntPtr.Zero);
            CommitW(null, IntPtr.Zero, IntPtr.Zero, 0, IntPtr.Zero);
            return rc;
        }
    }
}
'@
        foreach ($ln in ($dispCs -split "`r?`n")) { $r.Add($ln) }
        $r.Add('''@')
        $r.Add('    if (-not (''VictusOptRestore.Display'' -as [type])) { Add-Type -TypeDefinition $dispCode -ErrorAction SilentlyContinue }')
        foreach ($dmc in $script:DisplayModeChanges) {
            $dEsc = ([string]$dmc.Device -replace "'", "''")
            $r.Add('    [VictusOptRestore.Display]::Apply(''' + $dEsc + ''', ' + [int]$dmc.OldHz + ') | Out-Null')
        }
        $r.Add('} catch { }')
        $r.Add('Write-Host ''HUOM: Näytön virkistystaajuus palautetaan seuraavalla kerralla; jos näyttö ei palaudu, valitse se Asetukset > Näyttö > Lisäasetukset.'' -ForegroundColor Yellow')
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

# --- PROSESSIYHTEENVETO (vain lukee) -------------------------------------------------------
function Get-ProcessSummary {
    $procs = @(Get-Process -ErrorAction SilentlyContinue)
    $total = 0
    foreach ($p in $procs) {
        try { $total += [int64]$p.WorkingSet64 } catch { }
    }
    $top = @()
    foreach ($p in @($procs | Sort-Object WorkingSet64 -Descending | Select-Object -First 6)) {
        try { $top += ("{0} ({1:N0} MB)" -f $p.ProcessName, ($p.WorkingSet64 / 1MB)) } catch { }
    }
    return [pscustomobject]@{
        Count   = $procs.Count
        TotalMB = [int64][math]::Round($total / 1MB)
        Top     = ($top -join ', ')
    }
}

# Vertaa prosessimäärää tavoitteeseen. Palauttaa Count, Limit, Over ja Ok. Tavoite ei tapa
# käyttäjän ohjelmia: se on raportointia ja muistutus käydä käynnistyskohteet läpi.
function Get-ProcessLimitStatus {
    param($Summary, [int]$Limit = 80)
    if ($Limit -lt 1) { $Limit = 80 }
    $count = 0
    if ($Summary) { $count = [int]$Summary.Count }
    $over = [Math]::Max(0, $count - $Limit)
    return [pscustomobject]@{ Count = $count; Limit = $Limit; Over = $over; Ok = ($over -eq 0) }
}

# Listaa käynnissä olevat kolmannen osapuolen ohjelmat (ei-Microsoft, Company tunnettu)
# nimen ja muistinkäytön mukaan. Vain lukee: auttaa löytämään, mitkä taustasovellukset
# vievät prosessipaikkoja, jotta tavoitteeseen päästään tappamatta käyttäjän ohjelmia.
function Get-ThirdPartyProcessSummary {
    $groups = @{}
    foreach ($p in @(Get-Process -ErrorAction SilentlyContinue)) {
        try {
            $co = ''
            try { $co = [string]$p.Company } catch { }
            if (-not $co -or $co -match '(?i)Microsoft') { continue }
            $n = [string]$p.ProcessName
            if (-not $n) { continue }
            if (-not $groups.ContainsKey($n)) { $groups[$n] = @{ N = 0; MB = [int64]0 } }
            $groups[$n].N++
            try { $groups[$n].MB += [int64]($p.WorkingSet64 / 1MB) } catch { }
        } catch { }
    }
    if ($groups.Count -eq 0) { return '(ei tunnistettuja kolmannen osapuolen prosesseja)' }
    $items = @($groups.GetEnumerator() | Sort-Object { $_.Value.MB } -Descending | Select-Object -First 10 | ForEach-Object { "{0} x{1} ({2} MB)" -f $_.Key, $_.Value.N, $_.Value.MB })
    return ($items -join ', ')
}

# --- CPU-BOOSTITESTI: lyhyt kuormitus ja Windowsin oma suorituskykymittari ------------------
# % Processor Performance = 100 tarkoittaa perusnopeutta; yli 100 tarkoittaa boostia.
# Ryzen 5 240: perus 4.3 GHz, max boost 5.0 GHz -> n. 116 % maksimistaan. Testi kuormittaa
# vain 2 säiettä, jotta kevyesti kuormitetut ytimet pääsevät maksimiboostiin (koko 12 säikeen
# kuorma jäisi 45 W:n tehorajan takia lähelle perusnopeutta ja antaisi väärän varoituksen).
# Mittari luetaan WMI-luokasta, jonka nimi ei ole kielikohtainen.
function Invoke-CpuBoostCheck {
    if ($AuditOnly) { return }
    $started = $false
    try {
        if (-not ('VictusCpuLoad' -as [type])) {
            Add-Type -Language CSharp -ErrorAction Stop -TypeDefinition @'
using System;
using System.Threading;
public static class VictusCpuLoad {
    private static volatile bool _stop;
    public static void Start(int threads) {
        _stop = false;
        for (int t = 0; t < threads; t++) {
            Thread th = new Thread(delegate() {
                double x = 1.1;
                while (!_stop) {
                    for (int k = 0; k < 4000; k++) { x = Math.Sqrt(x + k + 1.0); }
                }
            });
            th.IsBackground = true;
            th.Start();
        }
    }
    public static void Stop() { _stop = true; }
}
'@
        }
        Write-Log '   CPU-boostitesti: kevyt kuormitus (2 säiettä) ja kellon nousun mittaus...' -Color DarkGray
        $loadThreads = [Math]::Max(1, [Math]::Min(2, [Environment]::ProcessorCount))
        [VictusCpuLoad]::Start($loadThreads)
        $started = $true
        Start-Sleep -Milliseconds 1200
        $perf = $null
        for ($try = 0; $try -lt 3; $try++) {
            try {
                $rows = @(Get-CimInstance Win32_PerfFormattedData_Counters_ProcessorInformation -ErrorAction Stop | Where-Object { ([string]$_.Name) -notmatch '_Total' })
                $peak = 0
                foreach ($r in $rows) {
                    $v = [int]$r.PercentProcessorPerformance
                    if ($v -gt $peak) { $peak = $v }
                }
                if ($peak -gt 0) { $perf = $peak }
            } catch { }
            if ($null -ne $perf -and $perf -ge 112) { break }
            Start-Sleep -Milliseconds 400
        }
        [VictusCpuLoad]::Stop()
        $started = $false
        if ($null -ne $perf -and $perf -gt 0) {
            if ($perf -ge 108) {
                Write-Log (("   [OK - VALMIS] CPU-boostitesti: suurin ydin {0} % perustasosta -> boost toimii (100 % = perusnopeus 4.3 GHz, n. 116 % = 5.0 GHz)." -f $perf)) -Color Green
            } elseif ($perf -gt 100) {
                Write-Log (("   [HUOM] CPU-boostitesti: suurin ydin {0} % perustasosta -> boost toimii vain osittain (tavoite n. 116 % = 5.0 GHz)." -f $perf)) -Color Yellow
                Write-Log '          Tarkista OMEN Gaming Hub: suorituskykytila Performance, laturi kiinni, lämmöt ja BIOS. Aja skripti uudelleen AC:lla ja käynnistä kone uudelleen.' -Color DarkGray
            } else {
                Write-Log (("   [HUOM] CPU-boostitesti: suurin ydin vain {0} % perustasosta -> boost ei näytä toimivan (100 % = perusnopeus 4.3 GHz)." -f $perf)) -Color Yellow
                Write-Log '          Tarkista OMEN Gaming Hub: suorituskykytila Performance, laturi kiinni, lämmöt ja BIOS. Aja skripti uudelleen AC:lla ja käynnistä kone uudelleen.' -Color DarkGray
            }
        } else {
            Write-Log '   CPU-boostitesti: suorituskykymittaria ei saatu luettua (ohitettu).' -Color DarkGray
        }
    } catch {
        if ($started) { try { [VictusCpuLoad]::Stop() } catch { } }
        Write-Log ("   CPU-boostitesti ohitettu: {0}" -f $_.Exception.Message) -Color DarkGray
    }
}
# ==========================================================================================
# 1.  ALOITUS, LOKI, VARMUUSKOPIO JA LAITERAPORTIT (vain lukee)
# ==========================================================================================

$script:Log             = New-Object System.Collections.Generic.List[string]
$script:Backups         = New-Object System.Collections.Generic.List[string]
$script:BackupFiles     = New-Object System.Collections.Generic.List[object]
$script:NewValues       = New-Object System.Collections.Generic.List[object]
$script:ValueRestore    = New-Object System.Collections.Generic.List[object]
$script:OverlayValueRestore = New-Object System.Collections.Generic.List[object]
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
$script:NpuModeChanged   = $false
$script:NpuDevicesEnabled = New-Object System.Collections.Generic.List[string]
$script:ModernStandby   = $false
$script:PlanTemplate    = ''
$script:LogFile         = $null
$script:OnAc            = $true
$script:ManualNotes     = New-Object System.Collections.Generic.List[string]
$script:ProcStart       = $null
$script:PowerSchemesReg = 'HKLM:\SYSTEM\CurrentControlSet\Control\Power\User\PowerSchemes'
$script:PowerDefReg     = 'HKLM:\SYSTEM\CurrentControlSet\Control\Power\PowerSettings'
$script:NetAdapterChanges = New-Object System.Collections.Generic.List[object]
$script:NetPowerChanges   = New-Object System.Collections.Generic.List[object]
$script:TcpHeuristicsChanged = $false
$script:DisplayModeChanges = New-Object System.Collections.Generic.List[object]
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
    $script:LogFile = Join-Path $script:Backup 'changes.log'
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

# --- Odottaako Windows uudelleenkäynnistystä? ---
try {
    $rebootPending = (Test-Path -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending') -or
        (Test-Path -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired')
    if ($rebootPending) {
        Write-Log '   HUOM: Windows odottaa uudelleenkäynnistystä (päivitys kesken). Käynnistä kone ja aja skripti sitten uudelleen.' -Color Yellow
        $script:ManualNotes.Add('Windows odottaa uudelleenkäynnistystä: käynnistä kone ja aja skripti uudelleen.') | Out-Null
    }
} catch { }

# --- Malli ---
try {
    $cs0 = Get-CimInstance Win32_ComputerSystem -ErrorAction Stop
    $model = ("{0} {1}" -f $cs0.Manufacturer, $cs0.Model).Trim()
    Write-Log "   LAITE              : $model" -Color White
    if ($model -notmatch '(?i)Victus|HP') {
        Write-Log '   HUOM: Tämä skripti on tehty HP Victus -kannettavalle (AMD Ryzen + NVIDIA RTX). Yleiset asetukset ovat turvallisia, mutta tarkista silti tulos.' -Color Yellow
    }
} catch { Write-Log '   LAITE              : ei luettavissa' -Color DarkGray }

# --- Virtatila (AC/DC): root\WMI BatteryStatus.PowerOnline, varalla Win32_Battery ---
$script:OnAc = Test-OnAc
if ($script:OnAc) {
    Write-Log '   VIRTATILA          : verkkovirta (AC)' -Color White
} else {
    Write-Log '   VIRTATILA          : akku (DC)' -Color Yellow
    Write-Log '   VINKKI: aja skripti verkkovirralla, niin Best performance -tehotila, NPU:n performance-tila ja AC-asetukset tulevat käyttöön.' -Color Yellow
}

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
    Write-Log '       BIOS: HP Victusissa ei ole XMP/EXPO-asetusta; muisti käy JEDEC-profiililla (DDR5-5600).' -Color DarkGray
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
        try {
            $curHz = [int]$g.CurrentRefreshRate; $maxHz = [int]$g.MaxRefreshRate
            if ($curHz -gt 0 -and $maxHz -gt 0) {
                Write-Log ("   NÄYTÖN TAATUUS    : {0} Hz (WMI-arvio enintään {1} Hz)" -f $curHz, $maxHz) -Color DarkGray
                if (([int]$g.CurrentHorizontalResolution -gt 0) -and $curHz -lt $maxHz) {
                    Write-Log ("   ==> HUOM: näyttö on {0} Hz:n tilassa, vaikka se tukee jopa {1} Hz:ä. Asetetaan suurin tuettu virkistystaajuus automaattisesti (kohta 3b)." -f $curHz, $maxHz) -Color Yellow
                }
            }
        } catch { }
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

# --- C:-aseman vapaa tila ---
try {
    $sysLetter = ([string]$env:SystemDrive).TrimEnd(':')
    if ($sysLetter) {
        $ldC = Get-CimInstance Win32_LogicalDisk -Filter ("DeviceID='" + $sysLetter + ":'") -ErrorAction Stop | Select-Object -First 1
        if ($ldC -and $ldC.Size) {
            $freeC = [math]::Round($ldC.FreeSpace / 1GB, 1)
            Write-Log ("   C: VAPAA TILA      : {0} GB / {1} GB" -f $freeC, [math]::Round($ldC.Size / 1GB, 1)) -Color White
            if ($freeC -lt 15) {
                Write-Log '   ==> HUOM: C:-asemalla on alle 15 GB vapaata. Sivutiedosto ja pelit tarvitsevat tilaa; vapauta tilaa.' -Color Yellow
                $script:ManualNotes.Add('Vapauta C:-asemalta tilaa (alle 15 GB vapaana): sivutiedosto ja pelit tarvitsevat tilaa.') | Out-Null
            }
        }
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

# --- Prosessit ja muistinkäyttö (vain luku) ---
try {
    $script:ProcStart = Get-ProcessSummary
    $procStartChk = Get-ProcessLimitStatus -Summary $script:ProcStart -Limit $MaxProcesses
    Write-Log ("   PROSESSIT (nyt)    : {0} prosessia (tavoite enintään {1}), työmuistissa {2} MB. Suurimmat: {3}" -f $script:ProcStart.Count, $MaxProcesses, $script:ProcStart.TotalMB, $script:ProcStart.Top) -Color DarkGray
    if (-not $procStartChk.Ok) {
        Write-Log ("   ==> HUOM: prosesseja on {0}, eli {1} yli tavoitteen (enintään {2}). Skripti ei tapa käyttäjän ohjelmia: se poistaa turhat palvelut, taustasovellukset ja -tehtävät. Käynnistä kone uudelleen ja aja lopuksi -AuditOnly." -f $procStartChk.Count, $procStartChk.Over, $procStartChk.Limit) -Color Yellow
        Write-Log ("   Suurimmat kolmannen osapuolen prosessit: {0}. Sulje ne, joita et tarvitse." -f (Get-ThirdPartyProcessSummary)) -Color DarkGray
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

# 3e. AMD:n PPM-ajurin C-tila-estot pois (PLATINUM-skriptin tarkistus). Jos aiempi optimoija
# on asettanut DisableCstates / DisableCc6 / DisableDfCstates, poistetaan ne.
$ppmPath = 'HKLM:\SYSTEM\CurrentControlSet\Services\amdppm\Parameters'
foreach ($cn in @('DisableCstates', 'DisableCc6', 'DisableDfCstates')) {
    $cur = Get-RegRaw -Path $ppmPath -Name $cn
    if ($cur -and $cur.Exists) {
        Set-Reg -Path $ppmPath -Name $cn -Value $null -Type DWord -Remove -Why 'AMD:n C-tilat takaisin käyttöön (aiemman optimoijan jäänne; PLATINUM tarkistaa saman).'
    }
}

# 3f. Win32PrioritySeparation asetetaan oikeaan arvoon kohdassa 5 (38 = Programs).

# ==========================================================================================
# 3b. NÄYTTÖ: SUURIN TUETTU VIRKISTYSTAATUUS (144 Hz) KIINTEÄNÄ
# ==========================================================================================
Write-Section '3b. NÄYTTÖ: SUURIN TUETTU VIRKISTYSTAATUUS (144 Hz)'

# Victus 15:n paneeli on 144 Hz. Windows voi jäädä 60 Hz:n tilaan (uusi näyttö, ajuri,
# akkutila tai dynaaminen virkistystaajuus). Skripti lukee jokaisen aktiivisen näytön
# nykyisen tilan ja asettaa suurimman tuetun taajuuden SAMALLA resoluutiolla ja
# värisyvyydellä Win32 ChangeDisplaySettingsEx -kutsulla (CDS_UPDATEREGISTRY), joten
# asetus säilyy myös uudelleenkäynnistyksen jälkeen. Tämä on kiinteä tila. Windows 11:ssä
# ei ole tuettua julkista APIa/registryä dynaamisen virkistystaajuuden (DRR) erilliseen
# säätöön, joten kiinteä suurin taajuus on oikea tapa; jos Asetuksissa näkyy DRR-kytkin,
# se pidettävä pois päältä (skripti muistuttaa tästä). Tila testataan ensin CDS_TEST-kutsulla; jos ajuri estää asetuksen, skripti
# kertoo siitä eikä riko näyttöä. Palautus: RESTORE.ps1 (kohta 5g).
$dispRes = Set-DisplayMaxRefreshRate
if ($dispRes.Errors.Count -gt 0) {
    Write-Log ("   [HUOM] Näytön virkistystaajuuden asetuksessa oli {0} ongelmaa: {1}" -f $dispRes.Errors.Count, ($dispRes.Errors -join '; ')) -Color Yellow
    $script:ManualNotes.Add(("Tarkista näytön virkistystaajuus käsin (144 Hz): {0}. Asetukset > Näyttö > Lisäasetukset > Virkistystaajuus." -f ($dispRes.Errors -join '; '))) | Out-Null
} elseif ($dispRes.Displays.Count -eq 0) {
    Write-Log '   [HUOM] Aktiivista näyttöä ei löytynyt. Tarkista virkistystaajuus käsin: Asetukset > Näyttö > Lisäasetukset > Virkistystaajuus.' -Color Yellow
    $script:ManualNotes.Add('Tarkista näytön virkistystaajuus käsin: Asetukset > Näyttö > Lisäasetukset > Virkistystaajuus (144 Hz).') | Out-Null
}

# ==========================================================================================
# 4.  VIRRANSUUNNITELMA: "HP VICTUS ULTIMATE"
# ==========================================================================================
Write-Section '4. VIRRANSUUNNITELMA: HP VICTUS ULTIMATE'

$hpTemplate    = '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c'   # High Performance (ei Modern Standby -koneisiin)
$balancedGuid  = '381b4222-f694-41f0-9685-ff5bb260df2e'   # Windowsin Balanced
$subProc    = '54533251-82be-4824-96c1-47b60b740d00'   # Processor
$subPcie    = '501a4d13-42af-4429-9fd1-a8218c268e20'   # PCI Express
$subDisk    = '0012ee47-9041-4b5d-9b77-535fba8b1442'   # Hard disk
$subUsb     = '2a737441-1930-4402-8d77-b2bebba308a3'   # USB
$subVideo   = '7516b95f-f776-4464-8c53-06167f40cc99'   # Display
$subSleep   = '238c9fa8-0aad-41ed-83f4-97be242c8f20'   # Sleep
$subWireless = '19cbb8fa-5279-450e-9fac-8a3d5fedd0c1'  # Wireless Adapter Settings

# HP Victus on yleensä Modern Standby (S0 Low Power Idle) -kannettava. Microsoftin mukaan
# Modern Standby -koneessa vain Balanced tai siitä johdettu suunnitelma tukee Windows 11:n
# tehotilaa (Power mode). High Performance -pohjainen suunnitelma voi estää tehotilan ja
# jättää CPU:n peruskellolle, joten Modern Standby -koneessa käytetään Balanced-pohjaa.
$script:ModernStandby = Test-ModernStandby
if ($script:ModernStandby) {
    $script:PlanTemplate = $balancedGuid
    Write-Log '   Modern Standby (S0 Low Power Idle): käytetään Balanced-pohjaista suunnitelmaa, jotta Windows 11:n tehotila (Best performance) toimii.' -Color DarkGray
} else {
    $script:PlanTemplate = $hpTemplate
    Write-Log '   Perinteinen virransäästömalli: käytetään High Performance -pohjaista suunnitelmaa.' -Color DarkGray
}

# Onko kone verkkovirralla? Laskettu kohdassa 1 (Test-OnAc).
$onAc = $script:OnAc

$scheme = $null
if ($AuditOnly) {
    Write-Log (("   [TULISI   ] Luodaan suunnitelma '{0}' ({1}-pohjasta) ja aktivoidaan se." -f $script:PlanName, $(if ($script:ModernStandby) { 'Balanced' } else { 'High Performance' }))) -Color DarkGray
    $scheme = 'TULEVA'
} else {
    # Varmuuskopio: koko PowerSchemes-avain (suunnitelmat, overlay-arvot) talteen ennen muutoksia.
    Backup-RegKey -Path $script:PowerSchemesReg -Tag 'PowerSchemes'

    # Onko suunnitelma jo olemassa? (toinen ajo ei luo turhia duplikaatteja)
    $existingGuid = $null
    $listText = ((& powercfg /list 2>$null) -join "`n")
    foreach ($line in ($listText -split "`r?`n")) {
        if ($line -like "*$($script:PlanName)*") {
            if ($line -match '([0-9a-fA-F]{8}-([0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12})') { $existingGuid = $Matches[1].ToLower(); break }
        }
    }
    $planStateFile = Join-Path $script:RootDir 'plan-state.txt'
    $stateOrig = ''; $stateTemplate = ''
    if (Test-Path -LiteralPath $planStateFile) {
        $st = @(Get-Content -LiteralPath $planStateFile -ErrorAction SilentlyContinue)
        if ($st.Count -ge 1) { $stateOrig = ([string]$st[0]).Trim().ToLower() }
        if ($st.Count -ge 3) { $stateTemplate = ([string]$st[2]).Trim().ToLower() }
    }
    $needRecreate = $false
    if ($existingGuid) {
        $script:PlanGuid = $existingGuid
        $script:PlanCreated = $false
        # Jos suunnitelma luotiin tällä skriptillä aiemmalla ajolla, plan-state.txt kertoo
        # alkuperäisen suunnitelman. Silloin palautus osaa palata siihen ja poistaa tämän.
        if ($stateOrig -match '^[0-9a-f]{8}-([0-9a-f]{4}-){3}[0-9a-f]{12}$' -and $stateOrig -ne $existingGuid) {
            $script:PwrBeforeGuid = $stateOrig
            $script:PlanCreated = $true
        }
        # Vanha suunnitelma väärästä pohjasta (esim. High Performance ennen tätä versiota
        # Modern Standby -koneessa) -> poistetaan ja luodaan uusi oikeasta pohjasta.
        if ($script:PlanCreated -and $stateTemplate -ne $script:PlanTemplate) {
            if ($stateTemplate -or $script:ModernStandby) { $needRecreate = $true }
        } elseif (-not $script:PlanCreated -and $script:ModernStandby) {
            # Modern Standby -koneessa samanniminen suunnitelma ilman tilatietoa voi olla
            # vanha High Performance -pohjainen: varmistetaan oikea pohja tekemällä uusi.
            $needRecreate = $true
        }
        if ($needRecreate) {
            $backGuid = $balancedGuid
            if ($script:PwrBeforeGuid -match '^[0-9a-f]{8}-([0-9a-f]{4}-){3}[0-9a-f]{12}$' -and $script:PwrBeforeGuid -ne $existingGuid) { $backGuid = $script:PwrBeforeGuid }
            & powercfg /setactive $backGuid 2>$null | Out-Null
            Start-Sleep -Milliseconds 150
            $chkActive = ((& powercfg /getactivescheme 2>$null) -join ' ')
            if ($chkActive -match [regex]::Escape($existingGuid)) { & powercfg /setactive $balancedGuid 2>$null | Out-Null }
            & powercfg /delete $existingGuid 2>$null | Out-Null
            if ($script:PwrBeforeGuid -eq $existingGuid) { $script:PwrBeforeGuid = $balancedGuid }
            Write-Log ("   Vanha '{0}' ({1}) poistettiin: se oli tehty väärästä pohjasta. Luodaan uusi." -f $script:PlanName, $existingGuid) -Color Yellow
            $existingGuid = $null
            $script:PlanGuid = $null
            $script:PlanCreated = $false
        } else {
            if ($script:PlanCreated) {
                # Päivitetään tilatiedosto (myös vanha 2 rivin muoto -> 3 riviä).
                try { Set-Content -LiteralPath $planStateFile -Value @($script:PwrBeforeGuid, $script:PlanGuid, $script:PlanTemplate) -Encoding ASCII -ErrorAction Stop } catch { }
                Write-Log ("   Aiemman ajon tiedot: alkuperäinen suunnitelma {0}. Palautus poistaa tämän suunnitelman." -f $script:PwrBeforeGuid) -Color DarkGray
            }
            Write-Log ("   Suunnitelma '{0}' löytyi jo: {1} (käytetään uudelleen)" -f $script:PlanName, $script:PlanGuid) -Color DarkGray
        }
    }
    if (-not $existingGuid) {
        $dupOut = ((& powercfg /duplicatescheme $script:PlanTemplate 2>&1) -join "`n")
        if ($dupOut -match '([0-9a-fA-F]{8}-([0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12})') {
            $script:PlanGuid = $Matches[1].ToLower()
            $script:PlanCreated = $true
            & powercfg /changename $script:PlanGuid $script:PlanName 'HP Victus: AC = peli ja suorituskyky, akku = viileä ja säästeliäs' 2>$null | Out-Null
            try {
                Set-Content -LiteralPath $planStateFile -Value @($script:PwrBeforeGuid, $script:PlanGuid, $script:PlanTemplate) -Encoding ASCII -ErrorAction Stop
            } catch { }
            Write-Log ("   [PÄIVITETTY] Uusi virransuunnitelma luotu: {0}" -f $script:PlanGuid) -Color Green
            $script:Changed++
        } else {
            Write-Log ("   [HUOM] Virransuunnitelman luonti ei onnistunut ({0}). Asetukset tehdään nykyiseen suunnitelmaan; PowerSchemes-varmuuskopio palauttaa sen." -f $dupOut.Trim()) -Color Yellow
        }
    }

    # Aktivointi. Jos oma suunnitelma ei aktivoidu, palataan edelliseen suunnitelmaan ja
    # tehdään asetukset siihen - näin optimointi ei jää tekemättä.
    if ($script:PlanGuid) {
        & powercfg /setactive $script:PlanGuid 2>$null | Out-Null
        Start-Sleep -Milliseconds 200
        $activeNow = ((& powercfg /getactivescheme 2>$null) -join ' ')
        if ($activeNow -match [regex]::Escape($script:PlanGuid)) {
            Write-Log ("   [OK - VALMIS] Aktiivinen virransuunnitelma: {0}" -f $script:PlanName) -Color Green
            $scheme = $script:PlanGuid
        } else {
            Write-Log ("   [HUOM] Oman suunnitelman aktivointi ei onnistunut (aktiivinen: {0})." -f $activeNow.Trim()) -Color Yellow
            if ($script:PlanCreated) { & powercfg /delete $script:PlanGuid 2>$null | Out-Null; $script:PlanCreated = $false }
            $script:PlanGuid = $null
        }
    }
    if (-not $scheme) {
        $fallbackGuid = $script:PwrBeforeGuid
        if ($fallbackGuid -notmatch '^[0-9a-f]{8}-([0-9a-f]{4}-){3}[0-9a-f]{12}$') { $fallbackGuid = $balancedGuid }
        & powercfg /setactive $fallbackGuid 2>$null | Out-Null
        Start-Sleep -Milliseconds 150
        $activeNow = ((& powercfg /getactivescheme 2>$null) -join ' ')
        if ($activeNow -match '([0-9a-fA-F]{8}-([0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12})') { $scheme = $Matches[1].ToLower() }
        if (-not $scheme) { $scheme = $fallbackGuid }
        Write-Log ("   [HUOM] Asetukset tehdään nykyiseen suunnitelmaan {0} (ei uutta omaa suunnitelmaa)." -f $scheme) -Color Yellow
    }
}

if ($AuditOnly -or $scheme) {
    Write-Log '   AC = verkkovirta (peli/suorituskyky) | DC = akku (viileä ja säästeliäs)' -Color White
    Write-Log '   AC: boost on aina käytettävissä (Aggressive, boost-politiikka 100 %, EPP 25 %, max 100 %). Minimi 5 %: lepo-ytimet laskevat kelloja ja menevät C-tiloihin, joten kone viilenee ja boost lähtee heti kuormasta. Core parking on AC:lla pois (100 %): ytimiä ei parkkeerata -> ei parkkeerauksen herätysviivettä (ei mikronykimistä). Akulla minimi 5 %, boost Efficient Aggressive, core parking -minimi 10 %.' -Color DarkGray
    Write-Log '   HUOM: Windows tuntee vain 0-100 %:n prosenttiasetukset; "150 %" ei ole asetus vaan boost-kello yli perusnopeuden (4.3 -> 5.0 GHz = n. 116 %).' -Color DarkGray

    # Prosessori (AC): boost on aina käytettävissä, mutta lepo-ytimet saavat viilentyä.
    # Minimi 5 % = AMD:n/Windowsin oletus: lepo-ytimet laskevat kelloja ja menevät
    # C-tiloihin (viileä, hiljainen), ja boost lähtee heti kuormasta. 80 %:n minimi
    # olisi kova kellotaajuuslattia myös levossa -> lämpö ja tuulettimet nousevat.
    # PERFBOOSTMODE: 2 = Aggressive (AC), 4 = Efficient Aggressive (DC). Aggressive ei
    # pakota ytimiä korkealle, se vain sallii maksimiboostin kuormassa.
    # PERFBOOSTPOL = 100 %: kuinka paljon kelloa saa nostaa yli perusnopeuden (AC).
    # PERFEPP = 25 %: suorituskyky etusijalla, mutta ei EPP 0 %:n korkeaa idle-kulutusta.
    # CPMINCORES (AC) = 100 %: core parking pois päältä. Ytimiä ei parkkeerata, joten
    # niiden herättäminen ei aiheuta kymmenien millisekuntien viivettä (mikronykiminen).
    # Parkkeeraamaton lepo-ydin kuluttaa silti vähän (C-tilat hoitavat viilennyksen).
    # Akulla CPMINCORES = 10 %: parkkeeraus säästää akkua.
    Set-PowerCfgValue -Scheme $scheme -Sub $subProc -Setting '893dee8e-2bef-41e0-89c6-b55d0929964c' -AC 5 -DC 5 `
        -Label 'Prosessorin vähimmäistila' -Why 'AC ja akku: 5 % = lepo-ytimet laskevat kelloja (viileä), boost lähtee heti kuormasta. Ei 80 %:n kellolattiaa.'
    Set-PowerCfgValue -Scheme $scheme -Sub $subProc -Setting 'bc5038f7-23e0-4960-96da-33abaf5935ec' -AC 100 -DC 100 `
        -Label 'Prosessorin enimmäistila' -Why '100 %: molemmilla, jotta suorituskykyä ei rajoiteta.'
    Set-PowerCfgValue -Scheme $scheme -Sub $subProc -Setting 'be337238-0d82-4146-a960-4f3749d470c7' -AC 2 -DC 4 `
        -Label 'Boost-tila (PERFBOOSTMODE)' -Why 'AC: Aggressive (2), akku: Efficient Aggressive (4).'
    Set-PowerCfgValue -Scheme $scheme -Sub $subProc -Setting '45bcc044-d885-43e2-8605-ee0ec6e96b59' -AC 100 -DC 60 `
        -Label 'Boost-politiikka (PERFBOOSTPOL, %)' -Why 'AC: 100 % (max boost), akku: 60 % (viileä).'
    Set-PowerCfgValue -Scheme $scheme -Sub $subProc -Setting '36687f9e-e3a5-4dbf-b1dc-15eb381c6863' -AC 25 -DC 50 `
        -Label 'Energiatehokkuuspyyntö (PERFEPP, %)' -Why 'AC: 25 % = suorituskyky etusijalla, mutta lepo-ytimet saavat laskea kelloja (viileämpi kuin 0 %), akku: 50 % = tasapaino.'
    Set-PowerCfgValue -Scheme $scheme -Sub $subProc -Setting '75b0ae3f-bce0-45a7-8c89-c9611c25e100' -AC 0 -DC 0 `
        -Label 'Enimmäistaajuus (PROCFREQMAX)' -Why '0 = ei taajuuskattoa (Windowsin oletus).'
    Set-PowerCfgValue -Scheme $scheme -Sub $subProc -Setting '5d76a2ca-e8c0-402f-a133-2158492d58ad' -AC 0 -DC 0 `
        -Label 'Prosessorin lepotila (IDLEDISABLE)' -Why '0 = C-tilat käytössä (viileä lepo, ei estä boostia; PLATINUM käyttää samaa).'
    Set-PowerCfgValue -Scheme $scheme -Sub $subProc -Setting '0cc5b647-c1df-4637-891a-dec35c318583' -AC 100 -DC 10 `
        -Label 'Core parking -minimiydinmäärä' -Why 'AC: 100 % = core parking pois (ytimiä ei parkkeerata -> ei herätysviivettä eikä mikronykimistä; lepo-ytimet viilenevät silti C-tiloissa). Akku: 10 % = parkkeeraus säästää akkua.'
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
    Set-PowerCfgValue -Scheme $scheme -Sub $subWireless -Setting '12bbebe6-58d6-4636-95bb-3217ef867c1a' -AC 0 -DC 0 `
        -Label 'Wi-Fi:n virransäästö' -Why 'AC ja akku: max suorituskyky (0 = ei Wi-Fi:n virransäästöä -> pienempi viive ja suurempi nopeus).'
    Set-PowerCfgValue -Scheme $scheme -Sub $subVideo -Setting 'fbd9aa66-9553-4097-ba44-ed6e9d65eab8' -AC 0 -DC 0 `
        -Label 'Mukautuva kirkkaus' -Why 'Pois: näyttö ei himmene ympäristön valon mukaan (tasainen kirkkaus; anturipalvelut ovat myös pois).'
    Set-PowerCfgValue -Scheme $scheme -Sub $subUsb -Setting 'd4e98f31-5ffe-4ce1-be31-1b38b384c009' -AC 0 -DC 2 `
        -Label 'USB 3 -linkin virransäästö' -Why 'AC: pois (U1/U2-tilat pois -> pienempi viive hiirelle, näppäimistölle ja USB-headsetille), akku: kohtalainen säästö.'

    if (-not $AuditOnly -and $scheme) {
        & powercfg /setactive $scheme 2>$null | Out-Null
        Start-Sleep -Milliseconds 150
        # Tarkistus: luetaan todelliset arvot takaisin rekisteristä (myös piilotetut asetukset).
        $chkMin   = Get-PowerCfgValue -Scheme $scheme -Sub $subProc -Setting '893dee8e-2bef-41e0-89c6-b55d0929964c'
        $chkBoost = Get-PowerCfgValue -Scheme $scheme -Sub $subProc -Setting 'be337238-0d82-4146-a960-4f3749d470c7'
        $chkMax   = Get-PowerCfgValue -Scheme $scheme -Sub $subProc -Setting 'bc5038f7-23e0-4960-96da-33abaf5935ec'
        $chkPol   = Get-PowerCfgValue -Scheme $scheme -Sub $subProc -Setting '45bcc044-d885-43e2-8605-ee0ec6e96b59'
        $chkEpp   = Get-PowerCfgValue -Scheme $scheme -Sub $subProc -Setting '36687f9e-e3a5-4dbf-b1dc-15eb381c6863'
        $chkCp    = Get-PowerCfgValue -Scheme $scheme -Sub $subProc -Setting '0cc5b647-c1df-4637-891a-dec35c318583'
        $tMinAc   = if ($null -ne $chkMin.AC) { [string]$chkMin.AC } else { '?' }
        $tMinDc   = if ($null -ne $chkMin.DC) { [string]$chkMin.DC } else { '?' }
        $tBoostAc = if ($null -ne $chkBoost.AC) { [string]$chkBoost.AC } else { '?' }
        $tBoostDc = if ($null -ne $chkBoost.DC) { [string]$chkBoost.DC } else { '?' }
        $tMaxAc   = if ($null -ne $chkMax.AC) { [string]$chkMax.AC } else { '?' }
        $tMaxDc   = if ($null -ne $chkMax.DC) { [string]$chkMax.DC } else { '?' }
        $tPolAc   = if ($null -ne $chkPol.AC) { [string]$chkPol.AC } else { '?' }
        $tPolDc   = if ($null -ne $chkPol.DC) { [string]$chkPol.DC } else { '?' }
        $tEppAc   = if ($null -ne $chkEpp.AC) { [string]$chkEpp.AC } else { '?' }
        $tEppDc   = if ($null -ne $chkEpp.DC) { [string]$chkEpp.DC } else { '?' }
        $tCpAc    = if ($null -ne $chkCp.AC) { [string]$chkCp.AC } else { '?' }
        $tCpDc    = if ($null -ne $chkCp.DC) { [string]$chkCp.DC } else { '?' }
        Write-Log ("   TARKISTUS: suunnitelma={0} | Min-tila AC={1}/DC={2} % | Boost-tila AC={3}/DC={4} | Boost-politiikka AC={5}/DC={6} % | EPP AC={7}/DC={8} % | Max-tila AC={9}/DC={10} % | Core parking AC={11}/DC={12} %" -f `
            $scheme, $tMinAc, $tMinDc, $tBoostAc, $tBoostDc, $tPolAc, $tPolDc, $tEppAc, $tEppDc, $tMaxAc, $tMaxDc, $tCpAc, $tCpDc) -Color White
        $boostWarn = @()
        if ($null -eq $chkMin.AC -or $null -eq $chkBoost.AC -or $null -eq $chkMax.AC -or $null -eq $chkPol.AC -or $null -eq $chkEpp.AC) { $boostWarn += "Prosessori- ja boost-asetuksia ei saatu luettua takaisin" }
        if ($null -ne $chkMin.AC -and $chkMin.AC -ne 5) { $boostWarn += "Prosessorin vähimmäistila AC ei ole 5 %" }
        if ($null -ne $chkBoost.AC -and $chkBoost.AC -ne 2) { $boostWarn += "Boost-tila AC ei ole 2 (Aggressive)" }
        if ($null -ne $chkMax.AC -and $chkMax.AC -lt 100) { $boostWarn += "Prosessorin enimmäistila AC ei ole 100 %" }
        if ($null -ne $chkPol.AC -and $chkPol.AC -lt 95) { $boostWarn += "Boost-politiikka AC ei ole 100 %" }
        if ($null -ne $chkEpp.AC -and $chkEpp.AC -gt 35) { $boostWarn += "EPP AC on yli 35 %" }
        if ($null -ne $chkCp.AC -and $chkCp.AC -lt 100) { $boostWarn += "Core parking AC ei ole 100 % (ytimiä parkkeerataan -> herätysviive)" }
        if ($boostWarn.Count -gt 0) {
            Write-Log ("   ==> HUOM: " + ($boostWarn -join '; ') + ". Aja skripti uudelleen verkkovirralla tai tarkista OMEN Gaming Hubin suorituskykytila.") -Color Yellow
        } else {
            Write-Log '   [OK - VALMIS] CPU:n boost-asetukset ovat voimassa (AC: min 5 %, max 100 %, Aggressive, boost-politiikka 100 %, EPP 25 %, core parking 100 % = ei parkkeerausta).' -Color Green
        }
    }
}

# Windows 11:n tehotila (Power mode): AC:lla "Best performance" (ded574b5-...).
# Asetetaan Windowsin omalla PowerSetActiveOverlayScheme-kutsulla. Akulla tehotilaa EI
# muuteta: koneen oma tila (yleensä Balanced) jää akulle ja oma virransuunnitelma hoitaa
# akun säästöt. Jos skripti ajetaan akulla, overlay ohitetaan ja siitä kerrotaan.
if ($script:IsWin11) {
    $onAc = $script:OnAc

    # 4c. Best performance -tehotilan (overlay) AC-arvot. Overlay on oma piilotettu
    # "suunnitelmansa" (GUID ded574b5-...): jos siellä on arvo, se OHITTAA perussuunnitelman
    # (Windowsin oletus EPP overlaylle on AC:lla n. 33 %). Siksi samat AC-arvot kirjoitetaan
    # myös overlayyn, jotta Best performance ei jarruta boostia. Vain AC; DC jätetään Windowsille.
    $overlayMaxGuid = 'ded574b5-45a0-4f42-8737-46345c09c238'
    $ovSettings = @(
        @{ S = '893dee8e-2bef-41e0-89c6-b55d0929964c'; V = 5;   L = 'Vähimmäistila 5 %' }
        @{ S = 'bc5038f7-23e0-4960-96da-33abaf5935ec'; V = 100; L = 'Enimmäistila 100 %' }
        @{ S = 'be337238-0d82-4146-a960-4f3749d470c7'; V = 2;   L = 'Boost-tila Aggressive' }
        @{ S = '45bcc044-d885-43e2-8605-ee0ec6e96b59'; V = 100; L = 'Boost-politiikka 100 %' }
        @{ S = '36687f9e-e3a5-4dbf-b1dc-15eb381c6863'; V = 25;  L = 'EPP 25 %' }
        @{ S = '75b0ae3f-bce0-45a7-8c89-c9611c25e100'; V = 0;   L = 'Ei taajuuskattoa' }
        @{ S = '5d76a2ca-e8c0-402f-a133-2158492d58ad'; V = 0;   L = 'C-tilat käytössä' }
        @{ S = '0cc5b647-c1df-4637-891a-dec35c318583'; V = 100; L = 'Core parking pois (100 %)' }
        @{ S = '94d3a615-a899-4ac5-ae2b-e4d8f634367f'; V = 1;   L = 'Aktiivinen jäähdytys' }
    )
    if ($AuditOnly) {
        Write-Log '   [TULISI   ] Best performance -tehotilan (overlay) AC-arvot: min 5 %, max 100 %, boost Aggressive, boost-politiikka 100 %, EPP 25 %, ei taajuuskattoa, C-tilat käytössä, core parking pois (100 %), aktiivinen jäähdytys.' -Color DarkGray
    } elseif (-not ($script:Backups -contains $script:PowerSchemesReg)) {
        Write-Log '   [HUOM] PowerSchemes-varmuuskopio puuttuu: Best performance -overlayn arvoja ei muuteta (perussuunnitelma toimii).' -Color Yellow
    } else {
        $ovOk = 0
        $ovChanged = 0
        $ovFail = @()
        foreach ($ovItem in $ovSettings) {
            # Ennen kirjoitusta: oliko overlayn AC-arvo jo rekisterissä ja mikä se oli?
            # Uudet arvot poistetaan ja muutetut palautetaan RESTORE.ps1:ssä (kohta 5f).
            $ovKeyPath = $script:PowerSchemesReg + '\' + $overlayMaxGuid + '\' + $subProc + '\' + $ovItem.S
            $ovPre = Get-RegRaw -Path $ovKeyPath -Name 'ACSettingIndex'
            $ovHad = [bool]($ovPre -and $ovPre.Exists)
            $ovOldVal = if ($ovHad) { $ovPre.Value } else { $null }
            $rcOv = Set-PowerOverlayAcValue -Overlay $overlayMaxGuid -Sub $subProc -Setting $ovItem.S -Value $ovItem.V
            if ($rcOv -ge 1) {
                $ovOk++
                if ($rcOv -eq 2) {
                    $ovChanged++
                    $script:OverlayValueRestore.Add([pscustomobject]@{ Key = $ovKeyPath; Existed = $ovHad; OldValue = $ovOldVal }) | Out-Null
                }
            } else { $ovFail += $ovItem.L }
        }
        if ($ovChanged -gt 0) {
            $script:Changed += $ovChanged
            # Varmistetaan, että uudet overlay-arvot tulevat voimaan heti.
            if ($scheme) { & powercfg /setactive $scheme 2>$null | Out-Null }
        }
        if ($ovOk -eq $ovSettings.Count) {
            Write-Log ("   [OK - VALMIS] Best performance -tehotilan (overlay) AC-arvot: {0}/{1} voimassa (min 5 %, boost Aggressive, boost-politiikka 100 %, EPP 25 %, core parking 100 %)." -f $ovOk, $ovSettings.Count) -Color Green
        } else {
            Write-Log ("   [HUOM] Best performance -overlayn AC-arvoista {0}/{1} voimassa. Puuttuvat: {2}. Perussuunnitelman arvot ovat silti voimassa, mutta overlay voi peittää osan niistä; aja skripti AC:lla uudelleen." -f $ovOk, $ovSettings.Count, ($ovFail -join ', ')) -Color Yellow
        }
    }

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
# 4b. NPU (AMD RYZEN AI): LAITE KÄYTTÖÖN JA PERFORMANCE-TILA
# ==========================================================================================
Write-Section '4b. NPU (AMD RYZEN AI)'

# Ryzen 5 240 (Hawk Point) NPU on PCI\VEN_1022&DEV_1502, Device Managerissa
# "NPU Compute Accelerator Device" (luokka ComputeAccelerator). Ajuri tulee Windows Updaten
# valinnaisista päivityksistä (AMD ComputeAccelerator Driver Update) tai HP:n sivuilta.
$npuList = @()
try {
    $npuList = @(Get-PnpDevice -PresentOnly -ErrorAction SilentlyContinue | Where-Object {
        ([string]$_.Class -eq 'ComputeAccelerator') -or
        ([string]$_.FriendlyName -match '(?i)\bNPU\b|Neural Processing|Ryzen AI|AI Accelerator') -or
        ([string]$_.InstanceId -match '(?i)VEN_1022&DEV_(1502|17F0)')
    })
} catch { }

if ($npuList.Count -eq 0) {
    Write-Log '   NPU-laitetta (NPU Compute Accelerator Device) ei löytynyt. Asenna ajuri: Windows Update > Valinnaiset päivitykset > AMD ComputeAccelerator Driver Update, tai HP:n sivuilta koneen mallin mukaan.' -Color Yellow
} else {
    foreach ($nd in $npuList) {
        $npuName = if ($nd.FriendlyName) { [string]$nd.FriendlyName } else { 'NPU' }
        $npuStat = [string]$nd.Status
        $npuDrv = ''
        try {
            $dv = Get-PnpDeviceProperty -InstanceId $nd.InstanceId -KeyName 'DEVPKEY_Device_DriverVersion' -ErrorAction SilentlyContinue
            if ($dv -and $dv.Data) { $npuDrv = [string]$dv.Data }
        } catch { }
        $drvTxt = if ($npuDrv) { ", ajuri $npuDrv" } else { '' }
        Write-Log ("   NPU: {0} [{1}{2}]" -f $npuName, $npuStat, $drvTxt) -Color White
        if ($npuStat -ne 'OK') {
            $prob = $null
            try {
                $pp = Get-PnpDeviceProperty -InstanceId $nd.InstanceId -KeyName 'DEVPKEY_Device_ProblemCode' -ErrorAction SilentlyContinue
                if ($pp -and $null -ne $pp.Data) { $prob = [int]$pp.Data }
            } catch { }
            if ($prob -eq 22) {
                if ($AuditOnly) {
                    Write-Log '      [TULISI   ] NPU on poistettu käytöstä -> otetaan käyttöön.' -Color Green
                } else {
                    try {
                        Enable-PnpDevice -InstanceId $nd.InstanceId -Confirm:$false -ErrorAction Stop | Out-Null
                        $script:NpuDevicesEnabled.Add([string]$nd.InstanceId) | Out-Null
                        $script:Changed++
                        Write-Log '      [PÄIVITETTY] NPU otettu käyttöön.' -Color Green
                    } catch {
                        Write-Log ("      [HUOM] NPU:n käyttöönotto ei onnistunut: {0}" -f $_.Exception.Message) -Color Yellow
                    }
                }
            } else {
                $probTxt = if ($null -ne $prob) { [string]$prob } else { '?' }
                Write-Log ("      [HUOM] NPU ei ole kunnossa (ongelmakoodi {0}). Asenna tai päivitä AMD NPU -ajuri (Windows Update > Valinnaiset päivitykset tai HP)." -f $probTxt) -Color Yellow
            }
        }
    }
}

# NPU:n tehnytila: xrt-smi (asentuu NPU-ajurin mukana, C:\Windows\System32\AMD\xrt-smi.exe).
# performance = paras suorituskyky; default = seuraa Windowsin tehotilaa.
$xrt = Join-Path $env:SystemRoot 'System32\AMD\xrt-smi.exe'
if (-not (Test-Path -LiteralPath $xrt)) {
    $xrtCmd = Get-Command 'xrt-smi.exe' -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($xrtCmd -and $xrtCmd.Source) { $xrt = [string]$xrtCmd.Source }
}
if (Test-Path -LiteralPath $xrt) {
    if ($AuditOnly) {
        Write-Log '   [TULISI   ] xrt-smi configure --pmode performance (AC: NPU:n tehnytila)' -Color DarkGray
    } elseif (-not $onAc) {
        Write-Log '   NPU:n tehnytila: käytössä akku, ei muuteta. Aja verkkovirralla, jos haluat performance-tilan.' -Color DarkGray
    } else {
        try {
            $xOut = @(& $xrt configure --pmode performance 2>&1 | ForEach-Object { ([string]$_) -replace '[\x00-\x1F]', ' ' })
            $xCode = $LASTEXITCODE
            if ($xCode -eq 0) {
                $script:NpuModeChanged = $true
                $script:Changed++
                Write-Log '   [PÄIVITETTY] NPU: xrt-smi performance -tila (AC).' -Color Green
            } else {
                $xLast = @($xOut | Where-Object { $_.Trim() } | Select-Object -Last 1) -join ' '
                Write-Log ("   [HUOM] xrt-smi ei asettanut performance-tilaa (koodi {0}): {1}" -f $xCode, $xLast.Trim()) -Color Yellow
            }
        } catch {
            Write-Log ("   [HUOM] xrt-smi ei onnistunut: {0}" -f $_.Exception.Message) -Color Yellow
        }
    }
} else {
    Write-Log '   xrt-smi-työkalua ei löytynyt (tulee AMD NPU -ajurin mukana). NPU toimii silti; sen tehnytila seuraa Windowsin tehotilaa (Best performance).' -Color DarkGray
}

if (-not $AuditOnly -and $scheme -and $onAc) {
    Invoke-CpuBoostCheck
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

# 6b. Windows Graphics: ikkunallisten pelien optimoinnit (DX10/DX11 -> flip-malli).
# Sama kytkin kuin Asetukset > Näyttö > Grafiikka > Oletusgrafiikka-asetukset. Muut saman
# arvon parit (Auto HDR, VRR) säilyvät ennallaan.
Set-DxPreferencePair -Name 'DirectXUserGlobalSettings' -Key 'SwapEffectUpgradeEnable' -Value '1' `
    -Why 'Ikkunallisten/borderless-pelien optimoinnit päälle: DX10/DX11 flip-malli, pienempi viive, VRR/Auto HDR mahdollinen.'

if ($script:HasNvidia) {
    Write-Log '   RTX 5050 (NVIDIA): Windows-puolen optimoinnit: HAGS päällä, ikkunallisten pelien optimoinnit päällä, Game DVR pois, FSO pois, PCIe-ASPM pois AC:lla (kohta 4).' -Color DarkGray
    Write-Log '   KÄSIN (NVIDIA Control Panel > 3D-asetukset): Virranhallintatila = "Suosi enimmäissuorituskykyä"; Low Latency Mode = On (kilpapelit Ultra). NVIDIA Appista uusin ajuri. OMEN Gaming Hub: GPU-tila Discrete/MUX, jos tarjolla.' -Color DarkGray
} else {
    Write-Log '   NVIDIA-näytönohjainta ei tunnistettu: RTX-kohtaiset vinkit ohitettu.' -Color DarkGray
}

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
        if ($exe -match '^[A-Za-z]:\\' -or $exe -match '^\\\\') {
            Set-DxPreferencePair -Name $exe -Key 'GpuPreference' -Value '2' `
                -Why "Windows Graphics: $leaf käyttää RTX 5050 -näytönohjainta (GpuPreference=2) hybridikoneessa."
        } else {
            Write-Log "   VINKKI: anna -BoostGameExe täydellä polulla (esim. 'C:\Games\...\$leaf'), niin myös RTX 5050 -asetus (GpuPreference=2) asetetaan." -Color DarkGray
        }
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
Set-Reg -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem' -Name 'NtfsDisable8dot3NameCreation' -Value 1 -Type DWord `
    -Why 'Ei 8.3-lyhytnimiä uusille tiedostoille -> vähemmän NTFS-metatietoa ja nopeampi hakemistojen käsittely. Vanhat nimet säilyvät.'

# Prefetch/Superfetch-ajuriasetukset pois: SysMain on jo pois (kohta 12), eikä NVMe-levyllä ja
# 8 GB RAM:lla prefetch tuo hyötyä. Vähentää turhaa taustalevy-I/O:ta ja muistinkulutusta.
Set-Reg -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management\PrefetchParameters' -Name 'EnablePrefetcher' -Value 0 -Type DWord `
    -Why 'Prefetch pois: turha taustalevy-I/O ja muistin kulutus 8 GB:n koneella (SysMain on jo pois).'
Set-Reg -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management\PrefetchParameters' -Name 'EnableSuperfetch' -Value 0 -Type DWord `
    -Why 'Superfetch pois (sama syy; SysMain-palvelu on jo pois päältä).'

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

# 8 GB RAM: svchost-palveluiden ryhmitys. Windows 10/11 jakaa palvelut omiin svchost-
# prosesseihin, kun RAM > 3.5 GB. Kun kynnys nostetaan yli RAM:in, palvelut ryhmitetään
# takaisin harvempiin prosesseihin: prosessimäärä ja muistin kulutus laskevat hieman.
# HUONO PUOLI: palveluiden virhe-eristys heikkenee (yksi kaatunut svchost voi viedä
# mukanaan useamman palvelun). Palautuu RESTORE.ps1:llä (oletus 3670016 = 3.5 GB).
# Vaatii uudelleenkäynnistyksen.
if ($ramTotalGB -and $ramTotalGB -le 9) {
    # HUOM: arvo on Control-avaimen juuressa. Koko Control-avainta EI varmuuskopioida
    # (liian laaja: sisältää mm. Lsa- ja SecurityProviders-avaimet). Siksi -BackupValueOnly:
    # RESTORE.ps1 palauttaa vain tämän arvon (kohta 2b).
    Set-Reg -Path 'HKLM:\SYSTEM\CurrentControlSet\Control' -Name 'SvcHostSplitThresholdInKB' -Value 16777216 -Type DWord -BackupValueOnly `
        -Why '8 GB RAM: svchost-palvelut ryhmitetään harvempiin prosesseihin -> vähemmän prosesseja ja hieman vähemmän muistinkulutusta (vaatii uudelleenkäynnistyksen; heikentää palveluiden eristystä).'
} else {
    Write-Log '   SvcHost-ryhmitystä ei muuteta (RAM yli 9 GB tai kokoa ei saatu luettua).' -Color DarkGray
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
    $trimReg = Get-RegRaw -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem' -Name 'DisableDeleteNotify'
    $trimRegZero = ($trimReg -and $trimReg.Exists -and [int]$trimReg.Value -eq 0)
    if (($trimQ -match '(?i)DisableDeleteNotify\s*=\s*0') -or ($trimQ -notmatch '=\s*[1-9]' -and $trimRegZero)) {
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

# 8b2. TCP-vastaanottoikkunan automaattisäätö varmistetaan normaaliksi (Windowsin oletus,
# täysi kaistanleveys; jotkut "optimoijat" sammuttavat tämän). Ei koske DNS:ään.
if ($AuditOnly) {
    Write-Log '   [TULISI   ] netsh int tcp set global autotuninglevel=normal' -Color DarkGray
} else {
    try {
        $aOut = ((& netsh int tcp set global autotuninglevel=normal 2>&1) -join ' ').Trim()
        if ($LASTEXITCODE -eq 0) {
            Write-Log '   [OK - VALMIS] TCP-autotuning: normal (täysi vastaanottoikkuna, ei rajoitusta).' -Color DarkGray
        } else {
            Write-Log ("   [HUOM] TCP-autotuning: {0}" -f $aOut) -Color Yellow
        }
    } catch {
        Write-Log ("   [HUOM] TCP-autotuning: {0}" -f $_.Exception.Message) -Color Yellow
    }
}

# 8c. Verkkokorttien ajuriasetukset (NetAdapter-cmdletit, ei arvattuja rekisterinimiä).
# - Virransäästö pois: Energy Efficient Ethernet / Green Ethernet / Gigabit Lite /
#   Packet Coalescing / Power Saving Mode sekä Wi-Fi:ssä Selective Suspend, U-APSD
#   (WMM Power Save) ja Device Sleep on Disconnect. Nämä herättävät kortin viiveellä
#   -> nykiviä pingejä ja pienempi Wi-Fi-nopeus.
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
                            $script:Unsupported++
                            Write-Log ("      [EI TUETA ] {0} ({1}): ohjain palautti vanhan arvon (ei tuettu)." -f $p.DisplayName, $kw) -Color Yellow
                        }
                    } catch {
                        $script:Unsupported++
                        Write-Log ("      [EI TUETA ] {0} ({1}): ohjain ei salli muutosta: {2}" -f $p.DisplayName, $kw, $_.Exception.Message) -Color Yellow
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
                                $script:Unsupported++
                                Write-Log '      [EI TUETA ] Virransäästön poisto ei vahvistunut (ohjain ei salli).' -Color Yellow
                            }
                        } catch {
                            $script:Unsupported++
                            Write-Log ("      [EI TUETA ] Virransäästön poisto: {0}" -f $_.Exception.Message) -Color Yellow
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
# 9.  HIIRI JA NÄPPÄIMISTÖ
# ==========================================================================================
Write-Section '9. HIIRI JA NÄPPÄIMISTÖ'

# "Enhance pointer precision" pois (Hiiri > Lisäasetukset). Raw input -peleissä tällä ei ole
# vaikutusta; vanhemmissa peleissä ja työpöydällä hiiri liikkuu lineaarisesti. Arvot ovat
# merkkijonoja ("0") ja tulevat voimaan viimeistään uloskirjautumisen/käynnistyksen jälkeen.
foreach ($kv in @(
    @{ N = 'MouseSpeed';      V = '0'; W = 'Hiiren kiihdytys pois (Enhance pointer precision).' }
    @{ N = 'MouseThreshold1'; V = '0'; W = 'Kiihdytyksen kynnys 1 pois.' }
    @{ N = 'MouseThreshold2'; V = '0'; W = 'Kiihdytyksen kynnys 2 pois.' }
)) {
    Set-Reg -Path 'HKCU:\Control Panel\Mouse' -Name $kv.N -Value $kv.V -Type String -Why $kv.W
}

# 9b. Esteettömyyspikakuvakkeet pois: Shift 5x (Sticky Keys), oikea Shift 8 s (Filter Keys)
# ja Num Lock 5 s (Toggle Keys) eivät avaa ponnahdusikkunaa pelin päälle. Arvot ovat
# Windowsin oletukset ilman pikakuvakebittiä (Sticky 510->506, Filter 126->122,
# Toggle 62->58); jos ominaisuus oli itse päällä, sekin sammuu. Ominaisuudet saa takaisin
# Asetuksista (Esteettömyys > Näppäimistö) tai RESTORE.ps1:llä. Arvot luetaan uudelleen
# kirjautumisen tai käynnistyksen jälkeen.
foreach ($ak in @(
    @{ P = 'HKCU:\Control Panel\Accessibility\StickyKeys'; N = 'Flags'; V = '506'; W = 'Sticky Keys -pikakuvake pois (Shift 5x ei keskeytä peliä).' }
    @{ P = 'HKCU:\Control Panel\Accessibility\Keyboard Response'; N = 'Flags'; V = '122'; W = 'Filter Keys -pikakuvake pois (oikea Shift ei keskeytä peliä).' }
    @{ P = 'HKCU:\Control Panel\Accessibility\ToggleKeys'; N = 'Flags'; V = '58'; W = 'Toggle Keys -pikakuvake pois (Num Lock 5 s ei keskeytä peliä).' }
)) {
    Set-Reg -Path $ak.P -Name $ak.N -Value $ak.V -Type String -Why $ak.W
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
    'OemPreInstalledAppsEnabled', 'SoftLandingEnabled', 'RotatingLockScreenOverlayEnabled', 'RotatingLockScreenEnabled'
)) {
    Set-Reg -Path $cdmPath -Name $n -Value 0 -Type DWord `
        -Why 'Mainokset, vinkit, ehdotukset, hiljainen sovellusasennus ja Spotlight-lukitusnäytön kuvat pois.'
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

# 10b2. Privacy & security > General: kaikki neljä kytkintä pois. Mainos-ID, Start-seuranta ja
# Settings-ehdotukset on hoidettu muualla; tässä kieliluettelon esto verkkosivuilta.
Set-Reg -Path 'HKCU:\Control Panel\International\User Profile' -Name 'HttpAcceptLanguageOptOut' -Value 1 -Type DWord `
    -Why 'Verkkosivut eivät pääse käsiksi kieliluetteloon (Privacy & security > General).'

# 10c. Palaute ja telemetria
Set-Reg -Path 'HKCU:\Software\Microsoft\Siuf\Rules' -Name 'NumberOfSIUFInPeriod' -Value 0 -Type DWord `
    -Why 'Windows ei kysy palautetta kesken käytön.'
foreach ($kv in @(
    @{ N = 'AllowTelemetry';                  V = 0; W = 'Telemetria minimiin (Home: perustaso, Pro/Enterprise: pois).' }
    @{ N = 'AllowDeviceNameInTelemetry';      V = 0; W = 'Laitteen nimeä ei lähetetä.' }
    @{ N = 'DoNotShowFeedbackNotifications';  V = 1; W = 'Ei palautepyyntöjä.' }
    @{ N = 'LimitDiagnosticLogCollection';    V = 1; W = 'Diagnostiikkalokien keruu rajoitettu.' }
    @{ N = 'LimitDumpCollection';             V = 1; W = 'Muistivedosten keruu rajoitettu.' }
    @{ N = 'DisableOneSettingsDownloads';    V = 1; W = 'OneSettings-palvelun konfiguraatiohaut pois (vähemmän taustayhteyksiä Microsoftiin; Pro/Enterprise, Home voi ohittaa politiikan).' }
)) {
    Set-Reg -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection' -Name $kv.N -Value $kv.V -Type DWord -Why $kv.W
}

# Virheraportointi: ei automaattista lähetystä Microsoftille. Sovellukset ja pelit toimivat silti;
# kaatuminen vain sulkee sovelluksen kuten ennenkin.
Set-Reg -Path 'HKLM:\SOFTWARE\Microsoft\Windows\Windows Error Reporting' -Name 'Disabled' -Value 1 -Type DWord `
    -Why 'Windowsin virheraportointi pois (ei taustalähetystä Microsoftille).'
Set-Reg -Path 'HKLM:\SOFTWARE\Microsoft\Windows\Windows Error Reporting' -Name 'DontSendAdditionalData' -Value 1 -Type DWord `
    -Why 'Ei lisätietojen lähetystä virheraporteissa.'

# Syöte, käsiala, kontaktit, online-puhe ja kirjoitusvihjeet pois (yksityisyys, ei taustakeruuta).
foreach ($kv in @(
    @{ P = 'HKCU:\Software\Microsoft\InputPersonalization'; N = 'RestrictImplicitTextCollection'; V = 1; W = 'Kirjoitetun tekstin keruu pois.' }
    @{ P = 'HKCU:\Software\Microsoft\InputPersonalization'; N = 'RestrictImplicitInkCollection'; V = 1; W = 'Käsialan keruu pois.' }
    @{ P = 'HKCU:\Software\Microsoft\InputPersonalization\TrainedDataStore'; N = 'HarvestContacts'; V = 0; W = 'Yhteystietojen keruu pois.' }
    @{ P = 'HKCU:\Software\Microsoft\Personalization\Settings'; N = 'AcceptedPrivacyPolicy'; V = 0; W = 'Ei personointia syötetietojen perusteella.' }
    @{ P = 'HKCU:\Software\Microsoft\Input\Settings'; N = 'InsightsEnabled'; V = 0; W = 'Kirjoitusvihjeet (typing insights) pois.' }
    @{ P = 'HKCU:\Software\Microsoft\Speech_OneCore\Settings\OnlineSpeechPrivacy'; N = 'HasAccepted'; V = 0; W = 'Online-puheentunnistus pois (ei puheen lähetystä pilveen).' }
)) {
    Set-Reg -Path $kv.P -Name $kv.N -Value $kv.V -Type DWord -Why $kv.W
}
# Vanha (Windows 10 -aikainen) telemetriapolitiikan sijainti ja SQM/CEIP-keräys pois.
Set-Reg -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\DataCollection' -Name 'AllowTelemetry' -Value 0 -Type DWord `
    -Why 'Vanha telemetriapolitiikan sijainti: telemetria minimiin.'
Set-Reg -Path 'HKLM:\SOFTWARE\Microsoft\SQMClient\Windows' -Name 'CEIPEnable' -Value 0 -Type DWord `
    -Why 'Asiakaskokemusohjelman (CEIP) tiedonkeruu pois.'

# 10d. Haku: ei Bing-verkkoehdotuksia, ei Cortanaa, ei hakukorostuksia
Set-Reg -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Search' -Name 'BingSearchEnabled' -Value 0 -Type DWord `
    -Why 'Ei Bing-verkkotuloksia Start-valikon hakuun.'
Set-Reg -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Search' -Name 'BackgroundAppGlobalToggle' -Value 1 -Type DWord `
    -Why 'Taustasovellusten pääkytkin PÄÄLLE (1 = sallittu). Vain turhat sovellukset estetään erikseen kohdassa 10i; vanha arvo 0 esti kaikki.'
Set-Reg -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Search' -Name 'CortanaConsent' -Value 0 -Type DWord `
    -Why 'Cortana-pilvi pois.'
Set-Reg -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\SearchSettings' -Name 'IsDynamicSearchBoxEnabled' -Value 0 -Type DWord `
    -Why 'Hakukorostukset/mainokset pois hakuikkunasta.'
foreach ($kv in @(
    @{ N = 'DisableWebSearch';       V = 1; W = 'Ei verkkohakua Start-valikossa.' }
    @{ N = 'ConnectedSearchUseWeb';  V = 0; W = 'Ei verkkotuloksia.' }
    @{ N = 'AllowCloudSearch';       V = 0; W = 'Ei pilvihakua.' }
    @{ N = 'AllowCortana';           V = 0; W = 'Cortana pois.' }
    @{ N = 'EnableDynamicContentInWSB'; V = 0; W = 'Ei hakukorostuksia/-mainoksia Windows Search -palkkiin.' }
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
    @{ N = 'Start_IrisRecommendations'; V = 0; W = 'Ei suosituksia (vinkit, sovellusmainokset) Start-valikkoon.' }
    @{ N = 'Start_AccountNotifications'; V = 0; W = 'Ei tili-ilmoituksia Start-valikkoon.' }
    @{ N = 'Start_TrackProgs'; V = 0; W = 'Ei sovellusten käynnistysten seurantaa Start-valikkoa varten.' }
)) {
    Set-Reg -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' -Name $kv.N -Value $kv.V -Type DWord -Why $kv.W
}
Set-Reg -Path 'HKCU:\Software\Policies\Microsoft\Windows\WindowsCopilot' -Name 'TurnOffWindowsCopilot' -Value 1 -Type DWord `
    -Why 'Windows Copilot pois (ei taustaprosessia/verkkoa).'
Set-Reg -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot' -Name 'TurnOffWindowsCopilot' -Value 1 -Type DWord `
    -Why 'Windows Copilot pois koneenlaajuisesti (ei taustaprosessia/verkkoa).'
Set-Reg -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Explorer' -Name 'HideRecommendedSection' -Value 1 -Type DWord `
    -Why 'Start-valikon Recommended-osio pois (Pro/Enterprise; Home voi ohittaa politiikan).'
Set-Reg -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Explorer' -Name 'HideRecommendedPersonalizedSites' -Value 1 -Type DWord `
    -Why 'Ei personoituja verkkosivusuosituksia Start-valikkoon (Pro/Enterprise).'
Set-Reg -Path 'HKCU:\Software\Policies\Microsoft\Windows\CurrentVersion\AccountNotifications' -Name 'DisableAccountNotifications' -Value 1 -Type DWord `
    -Why 'Ei tili-ilmoituksia (politiikka; Pro/Enterprise).'
Set-Reg -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI' -Name 'DisableAIDataAnalysis' -Value 1 -Type DWord `
    -Why 'Recall/AI-analyysi pois (koskee Copilot+ -koneita, muilla harmiton).'
Set-Reg -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI' -Name 'AllowRecallEnablement' -Value 0 -Type DWord `
    -Why 'Recall ei tallenna ruudun sisältöä.'
Set-Reg -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Dsh' -Name 'AllowNewsAndInterests' -Value 0 -Type DWord `
    -Why 'Widgets/Uutiset ja kiinnostuksen kohteet pois päältä (ei taustaprosessia tai verkkoliikennettä).'
Set-Reg -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Chat' -Name 'ChatIcon' -Value 3 -Type DWord `
    -Why 'Teams/Chat-kuvake pois tehtäväpalkista politiikalla (3 = Disabled). Työ-Teamsia ei poisteta eikä estetä; kuluttaja-Chat ei käynnisty taustalle.'

# 10f. Delivery Optimization: ei P2P-vertaisjakamista (ei ylimääräistä kaistaa/CPU:ta)
Set-Reg -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\DeliveryOptimization\Config' -Name 'DODownloadMode' -Value 0 -Type DWord `
    -Why 'Päivitykset suoraan Microsoftilta (HTTP), ei vertaisverkosta.'
Set-Reg -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization' -Name 'DODownloadMode' -Value 0 -Type DWord `
    -Why 'Delivery Optimization -politiikka: ei P2P-vertaisjakamista (sama asia koneenlaajuisesti).'

# 10f2. Laite-metatietojen automaattinen haku pois: Windows ei asenna laitteen kytkemisen
# yhteydessä kumppanisovelluksia (esim. näyttö-, kuuloke- tai tulostinohjelmistoja) Storesta.
Set-Reg -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Device Metadata' -Name 'PreventDeviceMetadataFromNetwork' -Value 1 -Type DWord `
    -Why 'Ei automaattista laitekohtaisten kumppanisovellusten asennusta, kun laite kytketään (vähemmän taustaprosesseja ja yllättäviä asennuksia).'
Set-Reg -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Device Metadata' -Name 'PreventDeviceMetadataFromNetwork' -Value 1 -Type DWord `
    -Why 'Sama asetus myös paikallisessa avaimessa: toimii, vaikka Home-versio ohittaisi politiikan.'

# 10g. Selaimet: tausta-ajo ja "startup boost" pois sulkemisen jälkeen.
# Nämä ovat selainten omia dokumentoituja politiikkoja. Ne eivät muuta selaimen toimintaa
# sen ollessa auki, mutta estävät sitä jäämästä taustalle ja käynnistymästä etukäteen.
foreach ($kv in @(
    @{ N = 'BackgroundModeEnabled'; V = 0; W = 'Edge ei jää taustalle, kun viimeinen ikkuna suljetaan.' }
    @{ N = 'StartupBoostEnabled';   V = 0; W = 'Edge ei käynnisty etukäteen taustalle.' }
    @{ N = 'NetworkPredictionOptions'; V = 2; W = 'Edge ei esilataa sivuja taustalla (ei DNS-/yhteysennakointia eikä prerenderöintiä).' }
)) {
    Set-Reg -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' -Name $kv.N -Value $kv.V -Type DWord -Why $kv.W
}
Set-Reg -Path 'HKLM:\SOFTWARE\Policies\Google\Chrome' -Name 'BackgroundModeEnabled' -Value 0 -Type DWord `
    -Why 'Chrome ei jää taustalle, kun viimeinen ikkuna suljetaan.'
Set-Reg -Path 'HKLM:\SOFTWARE\Policies\Google\Chrome' -Name 'NetworkPredictionOptions' -Value 2 -Type DWord `
    -Why 'Chrome ei esilataa sivuja taustalla (ei DNS-/yhteysennakointia eikä prerenderöintiä).'
Set-Reg -Path 'HKLM:\SOFTWARE\Policies\Google\Chrome' -Name 'MetricsReportingEnabled' -Value 0 -Type DWord `
    -Why 'Chrome ei lähetä käyttö- ja kaatumistietoja Googlelle.'
# Brave (Chromium-pohjainen): samat tausta-ajon, esilatauksen ja mittaroinnin politiikat.
# Politiikat ovat voimassa, vaikka Brave asennettaisiin vasta tämän jälkeen (kohta 14).
foreach ($kv in @(
    @{ N = 'BackgroundModeEnabled'; V = 0; W = 'Brave ei jää taustalle, kun viimeinen ikkuna suljetaan.' }
    @{ N = 'NetworkPredictionOptions'; V = 2; W = 'Brave ei esilataa sivuja taustalla (ei DNS-/yhteysennakointia eikä prerenderöintiä).' }
    @{ N = 'MetricsReportingEnabled'; V = 0; W = 'Brave ei lähetä käyttö- ja kaatumistietoja.' }
)) {
    Set-Reg -Path 'HKLM:\SOFTWARE\Policies\BraveSoftware\Brave' -Name $kv.N -Value $kv.V -Type DWord -Why $kv.W
}
Set-Reg -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Communications' -Name 'ConfigureChatAutoInstall' -Value 0 -Type DWord `
    -Why 'Teams/Chat-sovelluksen automaattinen asennus pois.'

# 10h. Käynnistys ja käyttöliittymä: turha viive pois.
Set-Reg -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Serialize' -Name 'StartupDelayInMSec' -Value 0 -Type DWord `
    -Why 'Käynnistysohjelmat käynnistyvät heti ilman Windowsin tahallista viivettä.'
Set-Reg -Path 'HKCU:\Control Panel\Desktop' -Name 'MenuShowDelay' -Value '0' -Type String `
    -Why 'Valikot avautuvat heti (ei 400 ms viivettä).'

# 10i. Taustasovellukset: VAIN turhat estetään, tärkeät saavat toimia taustalla.
# Aiempi versio esti kaikki Store-sovellukset (LetAppsRunInBackground=2, GlobalUserDisabled=1,
# BackgroundAppGlobalToggle=0). Se oli liian raju: myös hyödylliset sovellukset menettivät
# taustailmoitukset ja -synkronoinnin. Nyt:
#   1) globaali kytkin palautetaan sallivaksi (GlobalUserDisabled=0,
#      Search\BackgroundAppGlobalToggle=1),
#   2) politiikkaa LetAppsRunInBackground EI aseteta: se piilottaisi sovelluskohtaiset
#      Taustasovellusten käyttöoikeudet Asetuksista (myös Pro-versiossa). Vanha kaikki
#      estävä arvo 2 poistetaan, jolloin palataan oletukseen (käyttäjä päättää),
#   3) jokaiselle estolistan sovellukselle kirjoitetaan sovelluskohtainen
#      Disabled=1 + DisabledByUser=1 (sama kuin Asetukset > ... > Taustasovellusten
#      käyttöoikeudet = Never; toimii kaikilla Windows-versioilla),
#   4) muiden sovellusten Disabled/DisabledByUser-arvot nollataan VAIN, jos vanha kaikki
#      estävä tila oli päällä (kertaluonteinen siivous). Sen jälkeen käyttäjän omat
#      valinnat säilyvät eivätkä seuraavat ajot koske niihin.
# Estolista on Get-BackgroundAppDenyList-funktiossa. Se sisältää bloat-/mainos-/
# turhasovellukset JA käyttäjän pyynnöstä myös Xbox/Game Pass -osat, Kuvat, Kamera,
# Muistio, Laskin, Turvallisuus, Shell, Start, Haku, kehyspaketit, koodekit, Quick Assist,
# työ-Teams sekä HP:n OMEN Gaming Hubin, HP Hotkey -sovelluksen, System Event Utilityn ja
# HP PC Hardware Diagnosticsin. Estot koskevat vain tausta-ajoa: sovellus käynnistyy ja
# toimii etualalla normaalisti. Store ja App Installer (winget) EIVÄT ole listalla.
# Vanha kaikki estävä tila tunnistetaan ENNEN kuin se korjataan. Vain silloin palautetaan
# kertaalleen ne muut sovellukset, jotka aiempi versio ehti estää. Käyttäjän itse myöhemmin
# estämiin sovelluksiin ei sen jälkeen enää kosketa.
$bgaLegacy = $false
$bgaOldGlobal = Get-RegRaw -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\BackgroundAccessApplications' -Name 'GlobalUserDisabled'
if ($bgaOldGlobal -and $bgaOldGlobal.Exists -and [int]$bgaOldGlobal.Value -eq 1) { $bgaLegacy = $true }
$bgaOldPolicy = Get-RegRaw -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy' -Name 'LetAppsRunInBackground'
if ($bgaOldPolicy -and $bgaOldPolicy.Exists -and [int]$bgaOldPolicy.Value -ne 0) { $bgaLegacy = $true }
$bgaOldToggle = Get-RegRaw -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Search' -Name 'BackgroundAppGlobalToggle'
if ($bgaOldToggle -and $bgaOldToggle.Exists -and [int]$bgaOldToggle.Value -eq 0) { $bgaLegacy = $true }
# Politiikkaa EI aseteta: jo pelkkä asetettu LetAppsRunInBackground piilottaa sovelluskohtaiset
# Taustasovellusten käyttöoikeudet Asetuksista (myös Pro). Vanha arvo 2 poistetaan, jolloin
# palataan oletukseen: käyttäjä päättää Asetuksista.
Set-Reg -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy' -Name 'LetAppsRunInBackground' -Remove `
    -Why 'Vanha kaikki estävä taustasovelluspolitiikka pois. Politiikkaa ei aseteta, jotta sovelluskohtaiset käyttöoikeudet näkyvät Asetuksissa; vain estolista estetään sovellusavaimilla.'
Set-Reg -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\BackgroundAccessApplications' -Name 'GlobalUserDisabled' -Value 0 -Type DWord `
    -Why 'Globaali taustasovelluskytkin PÄÄLLE (0 = sallittu). Aiempi kaikki estävä arvo 1 poistuu tässä.'

# Valitsee BackgroundAccessApplications-avaimen aliavainten nimet. Palauttaa merkkijonot
# (tai PSChildName-kentän) siivottuna ja ilman duplikaatteja; tyhjät ja nullit ohitetaan.
function Select-BackgroundAppEntries {
    param([object[]]$Keys = @())
    $out = @()
    foreach ($k in @($Keys)) {
        if (-not $k) { continue }
        $n = ''
        if ($k -is [string]) { $n = $k } else { $n = [string]$k.PSChildName }
        if ([string]::IsNullOrWhiteSpace($n)) { continue }
        if ($out -notcontains $n) { $out += $n }
    }
    return $out
}

# HP:n mainos-/taustaohjelmien tunnistus (Appx-nimi alkaa julkaisijatunnuksella AD2F1837).
# OMEN Gaming Hub, HP:n pikanäppäimet (Hotkey), System Event Utility, HP PC Hardware
# Diagnostics ja muut tärkeät HP-sovellukset EIVÄT täsmää tähän. Käytetään sekä debloatissa
# (Test-BloatAppx) että taustasovellusten estolistassa.
function Test-HpBloatApp {
    param([string]$Name)
    if ([string]::IsNullOrWhiteSpace($Name)) { return $false }
    if ($Name -notmatch '^AD2F1837\.') { return $false }
    # Tärkeät HP-sovellukset eivät ole bloatia (varmistus debloatille; taustasovellusesto
    # lisää ne erikseen nimellä estolistaansa).
    if ($Name -match '(?i)GamingHub|OmenCommandCenter|HPHotkey|HPSystemEventUtility|HPPCHardwareDiagnostics') { return $false }
    return ($Name -match '(?i)HPSupportAssistant|myHP|HPDocumentation|HPQuickDrop|HPPrivacySettings|HPWelcome|HPAnalytics|HPConnectedDrive|HPPrinterControl|HPSmart|HPSureClick|HPAudioSwitch|HPDisplayControl|HPConnectionOptimizer|HPPowerManager|HPNotices|HPInsights|HPCMS|HPSystemInfo|HPJumpStart|HPConnectedMusic|HPWorkWell|OMENCamera|OMEN.*Camera|HPAIExperienceCenter|HPConnectedPhoto|HPDesktopSupportUtilities|HPEasyClean|HPFileViewer|HPRegistration')
}

# Palauttaa ne Store-/UWP-sovellukset, joilta tausta-ajo estetään: uutiset, sää, pelit,
# mainokset, pois siivottavat/vanhat Microsoft-sovellukset, AI-/Widgets-/puhelinbloat JA
# käyttäjän pyynnöstä Xbox/Game Pass -osat, Kuvat, Kamera, Muistio, Laskin, Turvallisuus,
# Shell, Start, Haku, kehykset, koodekit, Quick Assist, työ-Teams sekä HP:n OMEN Gaming Hub,
# HP Hotkey, System Event Utility ja HP PC Hardware Diagnostics. Nämä estetään vain
# taustalta; sovellus toimii etualalla normaalisti. Store ja App Installer eivät ole listalla.
function Get-BackgroundAppDenyList {
    return @(
        'Microsoft.BingNews_8wekyb3d8bbwe'
        'Microsoft.BingWeather_8wekyb3d8bbwe'
        'Microsoft.BingFinance_8wekyb3d8bbwe'
        'Microsoft.BingSports_8wekyb3d8bbwe'
        'Microsoft.BingSearch_8wekyb3d8bbwe'
        'Microsoft.BingTranslator_8wekyb3d8bbwe'
        'Microsoft.BingTravel_8wekyb3d8bbwe'
        'Microsoft.GetHelp_8wekyb3d8bbwe'
        'Microsoft.Getstarted_8wekyb3d8bbwe'
        'Microsoft.Microsoft3DViewer_8wekyb3d8bbwe'
        'Microsoft.MicrosoftOfficeHub_8wekyb3d8bbwe'
        'Microsoft.MicrosoftSolitaireCollection_8wekyb3d8bbwe'
        'Microsoft.MixedReality.Portal_8wekyb3d8bbwe'
        'Microsoft.People_8wekyb3d8bbwe'
        'Microsoft.SkypeApp_kzf8qxf38zg5c'
        'Microsoft.WindowsFeedbackHub_8wekyb3d8bbwe'
        'Microsoft.WindowsMaps_8wekyb3d8bbwe'
        'Microsoft.ZuneMusic_8wekyb3d8bbwe'
        'Microsoft.ZuneVideo_8wekyb3d8bbwe'
        'Microsoft.WindowsAlarms_8wekyb3d8bbwe'
        'MicrosoftCorporationII.MicrosoftFamily_8wekyb3d8bbwe'
        'Microsoft.Windows.DevHome_8wekyb3d8bbwe'
        'Microsoft.MicrosoftStickyNotes_8wekyb3d8bbwe'
        'Microsoft.MicrosoftJournal_8wekyb3d8bbwe'
        'Microsoft.WindowsSoundRecorder_8wekyb3d8bbwe'
        'Microsoft.Todos_8wekyb3d8bbwe'
        'Microsoft.PowerAutomateDesktop_8wekyb3d8bbwe'
        'MicrosoftTeams_8wekyb3d8bbwe'
        'Microsoft.XboxApp_8wekyb3d8bbwe'
        'Microsoft.Copilot_8wekyb3d8bbwe'
        'Microsoft.Windows.Ai.Copilot.Provider_8wekyb3d8bbwe'
        'Microsoft.WindowsCopilot_8wekyb3d8bbwe'
        'Microsoft.Windows.AIHub_8wekyb3d8bbwe'
        'Microsoft.M365Companions_8wekyb3d8bbwe'
        'Microsoft.PCManager_8wekyb3d8bbwe'
        'Microsoft.MicrosoftPCManager_8wekyb3d8bbwe'
        'Microsoft.StartExperiencesApp_8wekyb3d8bbwe'
        'Microsoft.WidgetsPlatformRuntime_8wekyb3d8bbwe'
        'MicrosoftWindows.Client.WebExperience_cw5n1h2txyewy'
        'Microsoft.Whiteboard_8wekyb3d8bbwe'
        'Microsoft.NetworkSpeedTest_8wekyb3d8bbwe'
        'Microsoft.OneConnect_8wekyb3d8bbwe'
        'Microsoft.OutlookForWindows_8wekyb3d8bbwe'
        'Microsoft.YourPhone_8wekyb3d8bbwe'
        'MicrosoftWindows.CrossDevice_cw5n1h2txyewy'
        'Microsoft.Wallet_8wekyb3d8bbwe'
        'Microsoft.LinkedIn_8wekyb3d8bbwe'
        'Clipchamp.Clipchamp_yxz26nhyzhsrt'
        'Microsoft.WindowsCommunicationsApps_8wekyb3d8bbwe'
        'Microsoft.549981C3F5F10_8wekyb3d8bbwe'
        'Microsoft.Print3D_8wekyb3d8bbwe'
        # Xbox / Game Pass -osat (vain tausta-ajo; pelit ja sovellus toimivat etualalla)
        'Microsoft.GamingApp_8wekyb3d8bbwe'
        'Microsoft.GamingServices_8wekyb3d8bbwe'
        'Microsoft.XboxIdentityProvider_8wekyb3d8bbwe'
        'Microsoft.XboxGamingOverlay_8wekyb3d8bbwe'
        'Microsoft.XboxGameOverlay_8wekyb3d8bbwe'
        'Microsoft.Xbox.TCUI_8wekyb3d8bbwe'
        'Microsoft.XboxSpeechToTextOverlay_8wekyb3d8bbwe'
        # Windowsin omat sovellukset (vain tausta-ajo)
        'Microsoft.Windows.Photos_8wekyb3d8bbwe'
        'Microsoft.WindowsCamera_8wekyb3d8bbwe'
        'Microsoft.WindowsNotepad_8wekyb3d8bbwe'
        'Microsoft.WindowsCalculator_8wekyb3d8bbwe'
        'Microsoft.SecHealthUI_8wekyb3d8bbwe'
        'MicrosoftCorporationII.QuickAssist_8wekyb3d8bbwe'
        'MSTeams_8wekyb3d8bbwe'
        # Shell, Start ja Haku (vain tausta-ajo; käyttöliittymä toimii etualalla)
        'Microsoft.Windows.ShellExperienceHost_cw5n1h2txyewy'
        'Microsoft.Windows.StartMenuExperienceHost_cw5n1h2txyewy'
        'Microsoft.Windows.Search_cw5n1h2txyewy'
        'MicrosoftWindows.Client.CBS_cw5n1h2txyewy'
        # Kehyspaketit (eivät ole itsenäisiä sovelluksia; tausta-avain on tehoton eikä riko koodekkeja)
        'Microsoft.VCLibs.140.00_8wekyb3d8bbwe'
        'Microsoft.VCLibs.140.00.UWPDesktop_8wekyb3d8bbwe'
        'Microsoft.NET.Native.Framework.2.2_8wekyb3d8bbwe'
        'Microsoft.NET.Native.Runtime.2.2_8wekyb3d8bbwe'
        'Microsoft.UI.Xaml.2.7_8wekyb3d8bbwe'
        'Microsoft.UI.Xaml.2.8_8wekyb3d8bbwe'
        # Koodekit (tausta-avain ei estä koodekin käyttöä sovelluksissa)
        'Microsoft.AV1VideoExtension_8wekyb3d8bbwe'
        'Microsoft.HEVCVideoExtension_8wekyb3d8bbwe'
        'Microsoft.HEIFImageExtension_8wekyb3d8bbwe'
        'Microsoft.VP9VideoExtensions_8wekyb3d8bbwe'
        'Microsoft.WebMediaExtensions_8wekyb3d8bbwe'
        'Microsoft.WebpImageExtension_8wekyb3d8bbwe'
        'Microsoft.RawImageExtension_8wekyb3d8bbwe'
        'Microsoft.MPEG2VideoExtension_8wekyb3d8bbwe'
        # HP:n sovellukset (vain tausta-ajo; HSA-palvelut, pikanäppäinajuri ym. jäävät ennalleen)
        'AD2F1837.OMENCommandCenter_v10z8vjag6ke6'
        'AD2F1837.HPHotkey_v10z8vjag6ke6'
        'AD2F1837.HPSystemEventUtility_v10z8vjag6ke6'
        'AD2F1837.HPPCHardwareDiagnosticsWindows_v10z8vjag6ke6'
    )
}

# Onko sovellus estolistalla? Vertaa paketin perhe nimeä (ennen !App-päätettä) kirjainkoosta
# välittämättä ja tunnistaa lisäksi HP:n mainossovellukset. Tyhjä tai tuntematon nimi -> $false
# (turvallinen oletus: sovellusta EI estetä).
function Test-BackgroundAppDenied {
    param([string]$Name, [AllowEmptyCollection()][string[]]$DenyList = @())
    if ([string]::IsNullOrWhiteSpace($Name)) { return $false }
    $base = ($Name -split '!')[0].Trim()
    if ([string]::IsNullOrWhiteSpace($base)) { return $false }
    foreach ($d in @($DenyList)) {
        if (-not [string]::IsNullOrWhiteSpace($d) -and $base -ieq $d.Trim()) { return $true }
    }
    return (Test-HpBloatApp $base)
}

# Asettaa taustasovellusten tilan. Estää DenyListin sovellukset (Disabled=1, DisabledByUser=1)
# ja palauttaa muut - jos ne olivat estettyinä - sallituiksi (0/0) VAIN -ResetNonDenied-lipulla
# (kertaluonteinen siivous vanhasta kaikki estävästä tilasta). Ilman lippua käyttäjän omat
# valinnat säilyvät. Puuttuvat estettävät avaimet luodaan, jos EnsureDenyKeys on annettu.
# Ilman -Keys-listaa aliavaimet luetaan rekisteristä (-Keys on testausta varten). Palauttaa
# objektin: Blocked, Allowed, Created, Errors, ReadFailed. Virheet viedään myös OnWarning-
# kutsulle, jotta ne näkyvät lokissa eivätkä katoa hiljaa.
function Set-BackgroundAppState {
    param(
        [Parameter(Mandatory)][string]$Root,
        [AllowEmptyCollection()][string[]]$DenyList = @(),
        [AllowEmptyCollection()][object[]]$Keys = $null,
        [switch]$EnsureDenyKeys,
        [switch]$ResetNonDenied,
        [scriptblock]$OnWarning = $null
    )
    $stats = [pscustomobject]@{ Blocked = 0; Allowed = 0; Created = 0; Errors = 0; ReadFailed = $false }
    if ($null -eq $Keys) {
        $Keys = @()
        if (Test-Path -LiteralPath $Root) {
            try {
                $Keys = @(Get-ChildItem -LiteralPath $Root -ErrorAction Stop)
            } catch {
                $stats.ReadFailed = $true
                if ($OnWarning) { & $OnWarning ("Taustasovellusavainten luku epäonnistui: {0}" -f $_.Exception.Message) }
            }
        }
    }
    $seen = New-Object System.Collections.Generic.List[string]
    foreach ($name in @(Select-BackgroundAppEntries -Keys @($Keys))) {
        $seen.Add((($name -split '!')[0]).ToLowerInvariant()) | Out-Null
        $path = "$Root\$name"
        try {
            if (Test-BackgroundAppDenied -Name $name -DenyList $DenyList) {
                Set-Reg -Path $path -Name 'Disabled' -Value 1 -Type DWord `
                    -Why "Taustasovellus $name pois päältä (estolista: turha tausta-ajo)."
                Set-Reg -Path $path -Name 'DisabledByUser' -Value 1 -Type DWord `
                    -Why "Taustasovellus $name pois päältä (käyttäjän valinta)."
                $stats.Blocked++
            } elseif ($ResetNonDenied) {
                $wasDisabled = $false
                foreach ($vn in @('Disabled', 'DisabledByUser')) {
                    $cur = Get-RegRaw -Path $path -Name $vn
                    if ($cur -and $cur.Exists -and [int]$cur.Value -ne 0) { $wasDisabled = $true }
                }
                if ($wasDisabled) {
                    Set-Reg -Path $path -Name 'Disabled' -Value 0 -Type DWord `
                        -Why "Taustasovellus $name sallitaan taas (ei ole estolistalla; aiempi kaikki estävä säätö pois)."
                    Set-Reg -Path $path -Name 'DisabledByUser' -Value 0 -Type DWord `
                        -Why "Taustasovellus $name sallitaan taas (käyttäjä voi estää sen itse Asetuksista)."
                    $stats.Allowed++
                }
            }
        } catch {
            $stats.Errors++
            if ($OnWarning) { & $OnWarning ("Taustasovelluksen {0} asetus epäonnistui: {1}" -f $name, $_.Exception.Message) }
        }
    }
    if ($EnsureDenyKeys) {
        foreach ($pfn in @($DenyList)) {
            if ([string]::IsNullOrWhiteSpace($pfn)) { continue }
            $key = $pfn.Trim()
            if ($seen.Contains($key.ToLowerInvariant())) { continue }
            $path = "$Root\$key"
            try {
                Set-Reg -Path $path -Name 'Disabled' -Value 1 -Type DWord `
                    -Why "Taustasovellus $key estetty (estolista; sovellusavain luotu valmiiksi)."
                Set-Reg -Path $path -Name 'DisabledByUser' -Value 1 -Type DWord `
                    -Why "Taustasovellus $key estetty (käyttäjän valinta)."
                $stats.Created++
            } catch {
                $stats.Errors++
                if ($OnWarning) { & $OnWarning ("Taustasovelluksen {0} eston kirjoitus epäonnistui: {1}" -f $key, $_.Exception.Message) }
            }
        }
    }
    return $stats
}

$bgaRoot = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\BackgroundAccessApplications'
$bgaWarn = { param([string]$Msg) Write-Log ("   [HUOM] {0}" -f $Msg) -Color Yellow }
$bgaDeny = @(Get-BackgroundAppDenyList)
# Estot vain sovelluskohtaisilla avaimilla: toimii Home- ja Pro-versioissa eikä piilota
# Asetusten Taustasovellusten käyttöoikeuksia. Non-denied sovellukset palautetaan vain, jos
# vanha kaikki estävä tila oli päällä ($bgaLegacy); muuten käyttäjän omat valinnat säilyvät.
$bgaStats = Set-BackgroundAppState -Root $bgaRoot -DenyList $bgaDeny -EnsureDenyKeys -ResetNonDenied:$bgaLegacy -OnWarning $bgaWarn
if ($AuditOnly -and ($bgaStats.Blocked -gt 0 -or $bgaStats.Created -gt 0 -or $bgaStats.Allowed -gt 0)) {
    Write-Log ("   [TULISI   ] Taustasovellukset: {0} estolistan sovellusta estettäisiin ({1} avain luotaisiin valmiiksi), {2} aiemmin estetty palautettaisiin sallituksi (ei estolistalla), {3} virhettä." -f $bgaStats.Blocked, $bgaStats.Created, $bgaStats.Allowed, $bgaStats.Errors) -Color DarkGray
} elseif ($bgaStats.Blocked -gt 0 -or $bgaStats.Created -gt 0) {
    Write-Log ("   [OK] Taustasovellukset: {0} estolistan sovellusta estetty ({1} avainta luotu valmiiksi), {2} aiemmin estettyä palautettu sallituksi (ei estolistalla), {3} virhettä." -f $bgaStats.Blocked, $bgaStats.Created, $bgaStats.Allowed, $bgaStats.Errors) -Color DarkGray
} elseif ($bgaStats.Allowed -gt 0) {
    Write-Log ("   [OK] Taustasovellukset: {0} aiemmin estettyä sovellusta palautettu sallituksi (ei estolistalla). Estolistan sovelluksia ei ollut tällä koneella." -f $bgaStats.Allowed) -Color DarkGray
} elseif ($bgaStats.Errors -gt 0 -or $bgaStats.ReadFailed) {
    Write-Log '   [HUOM] Taustasovellusasetusten käsittelyssä oli virheitä. Tarkista Asetukset > Sovellukset > Asennetut sovellukset > sovellus > ... > Lisäasetukset > Taustasovellusten käyttöoikeudet.' -Color Yellow
} else {
    Write-Log '   [OK] Taustasovellukset: ei estettäviä tai palautettavia sovellusavaimia. Globaali kytkin on salliva; estolista on kirjoitettu valmiiksi sovellusavaimiksi.' -Color DarkGray
}

# 10j. Suorituskykyasetukset (System Properties > Performance, "system.cpl"): paras suorituskyky.
# VisualFXSetting=2 = "Säädä parhaan suorituskyvyn mukaan": animaatiot, varjot ja
# ikkunatehosteet pois. Vaatii uloskirjautumisen/käynnistyksen. Palautuu RESTORE.ps1:llä.
Set-Reg -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects' -Name 'VisualFXSetting' -Value 2 -Type DWord `
    -Why 'Suorituskykyasetukset: paras suorituskyky (animaatiot ja varjot pois; vaatii uloskirjautumisen).'
Set-Reg -Path 'HKCU:\Control Panel\Desktop\WindowMetrics' -Name 'MinAnimate' -Value '0' -Type String `
    -Why 'Ikkunoiden pienennys-/suurennusanimaatio pois.'
Set-Reg -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' -Name 'EnableTransparency' -Value 0 -Type DWord `
    -Why 'Läpinäkyvyystehosteet pois: hieman kevyempi työpöytä (sama linja kuin paras suorituskyky).'

# ==========================================================================================
# 11.  ESIASENNETUT TURHAOHJELMAT (debloat)
# ==========================================================================================
Write-Section '11. ESIASENNETUT TURHAOHJELMAT'

function Test-BloatAppx {
    param([string]$Name)
    if ([string]::IsNullOrWhiteSpace($Name)) { return $false }
    # OMEN Gaming Hub on HP:n suorituskykypaneeli: sitä EI koskaan poisteta.
    if ($Name -match '(?i)GamingHub|OmenCommandCenter') { return $false }
    $patterns = @(
        'Microsoft.549981C3F5F10'
        'Microsoft.BingNews'
        'Microsoft.BingWeather'
        'Microsoft.BingFinance'
        'Microsoft.BingSports'
        'Microsoft.BingSearch'
        'Microsoft.BingTranslator'
        'Microsoft.BingTravel'
        'Microsoft.3DBuilder'
        'Microsoft.Windows.AIHub'
        'Microsoft.M365Companions'
        'Microsoft.PCManager'
        'Microsoft.MicrosoftPCManager'
        'Microsoft.StartExperiencesApp'
        'Microsoft.WidgetsPlatformRuntime'
        'MicrosoftWindows.Client.WebExperience'
        'Microsoft.Whiteboard'
        'Microsoft.NetworkSpeedTest'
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
        'Microsoft.ZuneMusic'
        'Microsoft.WindowsAlarms'
        'MicrosoftCorporationII.MicrosoftFamily'
        'MicrosoftWindows.CrossDevice'
        'Microsoft.Wallet'
        'Microsoft.LinkedIn'
        'Microsoft.OutlookForWindows'
        'Microsoft.YourPhone'
        'Microsoft.Windows.DevHome'
        'Microsoft.MicrosoftStickyNotes'
        'Microsoft.MicrosoftJournal'
        'Microsoft.WindowsSoundRecorder'
        'Microsoft.Todos'
        'Microsoft.PowerAutomateDesktop'
        'MicrosoftTeams'
        'Microsoft.XboxApp'
        'Microsoft.Copilot'
        'Microsoft.Windows.Ai.Copilot.Provider'
        'Microsoft.WindowsCopilot'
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
    # Huom: MicrosoftWindows.CrossDevice on puhelin/Phone Link -tausta (CrossDeviceService.exe).
    # Koska Your Phone poistetaan, myös Cross Device poistetaan; puhelinintegrointi ei silloin
    # toimi. Paketin voi asentaa takaisin Microsoft Storesta.
    # HP:n omat mainos-/tuki-/taustasovellukset (Test-HpBloatApp). OMEN Gaming Hub, HP:n
    # pikanäppäimet (Hotkey), System Event Utility ja HP PC Hardware Diagnostics jäävät.
    if (Test-HpBloatApp $Name) { return $true }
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
            $script:Failed++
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
        Write-Log ("   Poistettavia sovelluksia: {0} (Game Pass/Xbox, Store, OMEN Gaming Hub, kuvat, laskin, muistio ja työ-Teams jäävät)." -f $bloatNames.Count) -Color Cyan
    } else {
        Write-Log ("   Sovelluksia poistettu: {0}. Xbox/Game Pass -osat, Store, OMEN Gaming Hub, kuvat, laskin, muistio ja työ-Teams jäivät." -f $removedNow) -Color Cyan
    }
    if (($bloatNames -contains 'MicrosoftWindows.CrossDevice') -or ($script:RemovedApps -contains 'MicrosoftWindows.CrossDevice')) {
        Write-Log '   HUOM: Puhelinintegrointi (Phone Link / Cross Device) ei toimi, koska Cross Device -taustapaketti poistettiin. Asennettavissa Storesta takaisin.' -Color DarkGray
    }
    $widgetsPkgs = @('MicrosoftWindows.Client.WebExperience', 'Microsoft.StartExperiencesApp', 'Microsoft.WidgetsPlatformRuntime')
    if (@($widgetsPkgs | Where-Object { ($bloatNames -contains $_) -or ($script:RemovedApps -contains $_) }).Count -gt 0) {
        Write-Log '   HUOM: Widgets/Uutiset-poletin taustapaketit poistettiin; Widgets (Win+W) ei toimi. Store voi asentaa ne takaisin ja Windows Update voi palauttaa ne.' -Color DarkGray
    }
}

# 11b. Win32-turvaohjelmat (McAfee/Norton) ja HP Support Assistant: tunnistus ja ohje
$avFound = @($script:UninstallEntries | Where-Object { $_.DisplayName -match '(?i)^(McAfee|Norton)\b|McAfee LiveSafe|Norton 360|WebAdvisor' })
foreach ($a in $avFound) {
    Write-Log ("   [HUOM] Kokeiluturvaohjelma: {0} {1}. Poista se käsin: Asetukset > Sovellukset > Asennetut sovellukset." -f $a.DisplayName, $a.DisplayVersion) -Color Yellow
    Write-Log '          Kolmannen osapuolen turvaohjelma hidastaa pelejä ja on turha, koska Defender on jo päällä.' -Color DarkGray
    $script:ManualNotes.Add(("Poista kokeiluturvaohjelma {0} käsin: Asetukset > Sovellukset > Asennetut sovellukset." -f $a.DisplayName)) | Out-Null
}
$hpSA = @($script:UninstallEntries | Where-Object { $_.DisplayName -match '(?i)HP Support Assistant' })
if ($hpSA.Count -gt 0 -and -not $SkipDebloat) {
    Write-Log '   [HUOM] HP Support Assistant (Win32) löytyi. Jos se on turha, poista se Asetuksista. BIOS-päivitykset saat hp.com-sivustolta.' -Color DarkGray
    $script:ManualNotes.Add('Poista HP Support Assistant käsin (Asetukset > Sovellukset), jos et käytä sitä. BIOS-päivitykset saat hp.com-sivustolta.') | Out-Null
}
$hpConn = @($script:UninstallEntries | Where-Object { $_.DisplayName -match '(?i)HP Connection Optimizer|HP Sure Connect' })
if ($hpConn.Count -gt 0 -and -not $SkipDebloat) {
    Write-Log '   [HUOM] HP Connection Optimizer (HP Sure Connect) löytyi. Se voi hidastaa Wi-Fi-yhteyttä ja vaihdella verkkoja automaattisesti. Suositus: poista se Asetuksista (Asennetut sovellukset).' -Color Yellow
    $script:ManualNotes.Add('Poista HP Connection Optimizer (HP Sure Connect) käsin: Asetukset > Sovellukset > Asennetut sovellukset. Se voi hidastaa Wi-Fi-yhteyttä.') | Out-Null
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

# HP:n oma telemetria: HP Touchpoint/Insights Analytics ja HP Insights -agentti. Palauttaa
# palveluiden nimet. OMEN Gaming Hubin tarvitsemiin HSA-palveluihin (HP App Helper HSA,
# HP Omen HSA, HP System Info HSA) EI kosketa, koska OMEN käyttää niitä mm. tuulettimiin.
function Select-HpTelemetryServices {
    param([object[]]$Services = @())
    $found = @()
    foreach ($s in @($Services)) {
        if (-not $s) { continue }
        $n = [string]$s.Name
        $d = [string]$s.DisplayName
        if ([string]::IsNullOrWhiteSpace($n)) { continue }
        if (($n -match '(?i)^(HpTouchpointAnalyticsService|hpLHAgent|WXPInsightsAgent|WXPInsightsAnalytics|HPInsightsAgent|HPInsightsAnalytics)$') -or ($d -match '(?i)HP (Touchpoint|Insights) Analytics|^HP Insights( Agent)?$' -and $d -notmatch '(?i)OMEN|HSA')) {
            if ($found -notcontains $n) { $found += $n }
        }
    }
    return $found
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
        'PrintNotify'      = 'Tulostimen laajennusilmoitukset. Itse tulostus (Spooler) toimii silti.'
        'WMPNetworkSvc'    = 'Windows Media Player -verkkostreamaus.'
        'RemoteRegistry'   = 'Etähallintarekisteri.'
        'SysMain'          = 'Superfetch: esilataa sovelluksia muistiin. NVMe-levyllä ja 8 GB RAM:lla turha muistin/levyn kuluttaja.'
        'WSearch'          = 'Windows-haku: indeksoi levyä taustalla ja vie RAM:ia. HUOM: Explorerin tiedostohaku ei toimi ilman tätä; palauta RESTORE.ps1:llä tai käytä -KeepServices.'
        'PcaSvc'           = 'Ohjelmien yhteensopivuusavustaja.'
        'WerSvc'           = 'Windowsin virheraportointi.'
        'DPS'              = 'Diagnostiikkakäytäntöpalvelu (telemetrian apuri).'
        'WdiServiceHost'   = 'Diagnostiikka-ajo.'
        'WdiSystemHost'    = 'Diagnostiikka-ajo.'
        'TrkWks'           = 'Linkkien seuranta.'
        'SCardSvr'         = 'Älykorttipalvelu.'
        'ScDeviceEnum'     = 'Älykortin lukijat.'
        'SCPolicySvc'      = 'Älykortin käytäntö.'
        'PhoneSvc'         = 'Puhelinpalvelu.'
        'TapiSrv'          = 'Puhelin-API.'
        'SmsRouter'        = 'SMS-reititys (mobiililaajakaista). Ei tarvita Wi-Fi-/Ethernet-koneessa.'
        'SEMgrSvc'         = 'Maksut / NFC.'
        'WalletService'    = 'Lompakko.'
        'wisvc'            = 'Windows Insider -palvelu.'
        'PushToInstall'    = 'Etäasennukset Storeen.'
        'RemoteAccess'     = 'Reititys ja etäkäyttö.'
        'stisvc'           = 'Kuvien haku skannereista (ei tarvita pelaamiseen).'
        'AJRouter'         = 'AllJoyn-esineiden reititys (IoT). Ei tarvita pelaamiseen.'
        'diagsvc'          = 'Vianmääritys (Get Help). Ei tarvita pelaamiseen.'
        'NvTelemetryContainer' = 'NVIDIA-telemetria (vain jos NVIDIA on asentanut sen).'
        'diagnosticshub.standardcollector.service' = 'Diagnostics Hub -kerääjä (Visual Studio / vianmääritys). Ei tarvita pelaamiseen.'
        'CscService'       = 'Offline Files: verkkojakojen offline-kopiot. Ei tarvita kotikoneessa.'
        'Wecsvc'           = 'Windows Event Collector: kerää tapahtumia etäkoneista (yrityskäyttö).'
        'lfsvc'            = 'Geolocation Service: sijainti ja geofencet. Sijaintia pyytävät sovellukset eivät saa sijaintia; pelaamiseen ei tarvita.'
        'InventorySvc'     = 'Laiteinventaario ja päivitysyhteensopivuuden arviointi; voi jumittaa CPU:ta ja vuotaa muistia. Compatibility Appraiser -tehtävä on jo pois.'
        'WSAIFabricSvc'    = 'Windows AI -komponenttien taustaisäntä (WorkloadsSessionHost). Paikalliset AI-ominaisuudet (Copilot, Recall, Click to Do) eivät toimi; ei vaikuta peleihin. Voi viedä useita gigatavuja RAM:ia, jos se pääsee lataamaan malleja.'
        'whesvc'           = 'Windows Health and Optimized Experiences: terveys- ja suorituskykyseuranta sekä energiansäästöautomaatio (Adaptive Energy Saver). Pois: paikalliset suorituskykylokit ja automaattinen energiansäästö eivät toimi; ei vaikuta päivityksiin eikä tietoturvaan.'
        'wuqisvc'          = 'Microsoft Usage and Quality Insights: käyttö- ja laatutietojen keruu (uusi 26H1/26H2). Ei vaikuta päivityksiin.'
        'Tzautoupdate'     = 'Aikavyöhykkeen automaattinen päivitys (sijainti/lfsvc on jo pois).'
        'SensrSvc'         = 'Anturien seuranta (mm. automaattinen kirkkaus). Ei tarvita pelaamiseen.'
        'WpcMonSvc'        = 'Lapsiperheiden valvonta (Microsoft Family). Ei tarvita aikuisen tilillä; Microsoft Family -sovellus poistetaan.'
        # Uusi kierros: loputkin kotikoneelle turhat palvelut (Microsoftin "OK to disable" -ohjeen
        # mukaisesti). Kaikki palautuvat RESTORE.ps1:llä.
        'WinRM'            = 'Windows Remote Management (etähallinta / PowerShell Remoting). Ei tarvita kotikoneessa; parantaa myös tietoturvaa.'
        'TroubleshootingSvc' = 'Microsoftin suosittelema automaattinen vianmääritys. Get Help ja vianmääritys ovat jo pois; ei vaikuta peleihin.'
        'DmEnrollmentSvc'  = 'Laitehallinnan (MDM/Intune) rekisteröinti. Ei tarvita henkilökohtaisessa kotikoneessa.'
        'NcdAutoSetup'     = 'Verkkolaitteiden automaattinen asennus (UPnP-verkkoon). Ei tarvita pelaamiseen.'
        'WebClient'        = 'WebDAV-asiakas (vanhentunut etätiedostojärjestelmä). Ei tarvita; poissa myös hyökkäyspinnasta.'
        'KtmRm'            = 'MSDTC:n transaktioiden hallinta. Ei tarvita ilman tietokantatransaktioita.'
        'MSDTC'            = 'Distributed Transaction Coordinator: tietokantatransaktiot (esim. SQL Server). Ei tarvita pelaamiseen.'
        'NetTcpPortSharing' = '.NET WCF -porttien jako. Vain palvelinsovelluksille; ei tarvita kotikoneessa.'
        'SNMPTRAP'         = 'SNMP-trap-valvontaloukku. Vain verkonvalvontatyökaluille.'
        'SensorService'    = 'Anturien hallinta (mm. näytön automaattinen kierto). Ei tarvita läppärissä, joka ei ole tablettitilassa.'
        'SensorDataService' = 'Anturitietojen jakelu sovelluksille. Anturipalvelut ovat muutenkin pois; ei vaikuta peleihin.'
        'PNRPsvc'          = 'Peer Name Resolution Protocol (vertaisverkko). Vanha; ei tarvita.'
        'p2psvc'           = 'Peer Networking Grouping (vertaisryhmät). Vanha; ei tarvita.'
        'p2pimsvc'         = 'Peer Networking Identity Manager. Vanha; ei tarvita.'
        'PNRPAutoReg'      = 'PNRP-konenimijulkaisu. Vanha; ei tarvita.'
        'RpcLocator'       = 'RPC Locator (vanhentunut etä-RPC-nimipalvelu).'
        'SSDPSRV'          = 'SSDP/UPnP-löytö. UPnP/DLNA-laitteet (esim. TV tai konsoli) eivät näy verkossa.'
        'upnphost'         = 'UPnP-isäntä. UPnP-laitteiden jako/isännöinti pois; ei vaikuta Wi-Fiin eikä nettiliikenteeseen.'
        'QWAVE'            = 'Quality Windows Audio Video Experience (QoS kotiverkon AV-striimaukseen). Ei tarvita pelaamiseen.'
        'WEPHOSTSVC'       = 'Windows Encryption Provider Host (yritysten EAS-salauspalvelut). Ei tarvita kotikoneessa.'
        'WiaRpc'           = 'Kuvaskaanninta edeltävät tapahtumat; stisvc on jo pois.'
        'WFDSConMgrSvc'    = 'Wi-Fi Direct -yhteydet (langaton näyttö / Miracast, telakointi). Ei tarvita pelaamiseen.'
        'Wcncsvc'          = 'Windows Connect Now (WPS-reitittimen asetusesikävely). Ei tarvita.'
        'lltdsvc'          = 'Link-Layer Topology Discovery Mapper (verkkokartan muodostus). Ei tarvita.'
        'fdPHost'          = 'Function Discovery Provider Host (verkkolaitteiden/jaettujen kansioiden löytö). Verkkolöytö pois.'
        'FDResPub'         = 'Function Discovery Resource Publication (tämän koneen julkaisu verkkoon). Verkkolöytö pois.'
        'MSiSCSI'          = 'iSCSI-initiaattori (verkkolevyt). Ei tarvita kotikoneessa.'
        'AxInstSV'         = 'ActiveX Installer (vanha Internet Explorer -komponentti).'
        'PeerDistSvc'      = 'BranchCache (yritysverkkojen välimuisti). Ei tarvita kotikoneessa.'
        'workfolderssvc'   = 'Work Folders (yrityksen työkansioiden synkronointi). Ei tarvita kotikoneessa.'
        'autotimesvc'      = 'Cellular Time (matkapuhelinverkon kellonaika). Koneessa ei ole matkapuhelinmodeemia.'
        'wlpasvc'          = 'SIM-profiilien hallinta (matkapuhelindata). Ei tarvita; Wi-Fi ei käytä tätä.'
        'WwanSvc'          = 'Mobiililaajakaista (WWAN). Koneessa ei ole matkapuhelinmodeemia; ei vaikuta Wi-Fiin.'
        'shpamsvc'         = 'Shared PC Account Manager (kioski-/yhteiskäyttökoneet). Ei tarvita henkilökohtaisessa koneessa.'
        'spectrum'         = 'Windows Perception Service (tilallinen laskenta / HoloLens). Ei tarvita.'
        'perceptionsimulation' = 'Windows Perception Simulation (tilallisen laskennan simulointi). Ei tarvita.'
        'smphost'          = 'Microsoft Storage Spaces SMP (tallennustilojen hallinta). Ei tarvita yhdellä NVMe-levyllä.'
    }
    foreach ($sn in $svcTrim.Keys) {
        Set-ServiceStart -Name $sn -Start 4 -Why $svcTrim[$sn] -Stop
    }
    # HP:n oma telemetria (HP Touchpoint/Insights Analytics, HP Insights -agentti) pois, jos
    # asennettu. OMEN Gaming Hubin tarvitsemiin HSA-palveluihin ei kosketa.
    $hpTelemetryNames = @(Select-HpTelemetryServices -Services @(Get-Service -ErrorAction SilentlyContinue))
    foreach ($hn in $hpTelemetryNames) {
        Set-ServiceStart -Name $hn -Start 4 -Why 'HP:n telemetria (Touchpoint/Insights Analytics). Ei vaikuta OMEN Gaming Hubiin eikä ajureihin.' -Stop
    }
    # Per-user-palveluiden mallit (eivät näy services.msc:ssä; Microsoftin dokumentoima tapa:
    # HKLM\SYSTEM\CurrentControlSet\Services\<malli>\Start = 4 -> palvelu jää pois käytöstä
    # seuraavasta kirjautumisesta alkaen). Nämä liittyvät puhelimeen, yhteystietoihin,
    # sähköposti-/kalenterisynkronointiin ja pelitallennukseen, jotka on jo poistettu tai
    # estetty. Ilmoitukset (WpnUserService), Bluetooth (BluetoothUserService), leikepöytä
    # (cbdhsvc), sieppaus (CaptureService) ja tulostus (PrintWorkflowUserSvc) JÄÄVÄT.
    $userSvcTrim = [ordered]@{
        'CDPUserSvc'            = 'Connected Devices Platform User Service: lähijako, puhelin- ja laitejatkot (Phone Link on jo poistettu).'
        'OneSyncSvc'            = 'Sync Host: sähköpostin, yhteystietojen ja kalenterin synkronointi. Posti-/kalenterisovellukset on poistettu.'
        'PimIndexMaintenanceSvc' = 'Contact Data: yhteystietojen indeksointi (People on poistettu).'
        'UnistoreSvc'           = 'User Data Storage: yhteystietojen, kalenterin ja viestien tallennus (sovellukset poistettu).'
        'UserDataSvc'           = 'User Data Access: sovellusten pääsy yhteystietoihin ja kalenteriin (sovellukset poistettu).'
        'BcastDVRUserService'   = 'Game DVR and Broadcast User Service: pelitallennus ja lähetys (Game DVR on jo pois).'
        'MessagingService'      = 'Messaging Service: tekstiviestit (Phone Link on jo poistettu).'
    }
    foreach ($un in $userSvcTrim.Keys) {
        Set-UserServiceTemplate -Name $un -Start 4 -Why $userSvcTrim[$un]
    }
    if (-not $AuditOnly) {
        Write-Log '   Xbox-palvelut, Defender, Windows Update, palomuuri, tulostus ja Event Log jätettiin ennalleen. Per-user-palvelut (CDP/OneSync/Contact/UserData/BcastDVR/Messaging) poistuvat käytöstä seuraavasta kirjautumisesta alkaen; ilmoitukset, Bluetooth, leikepöytä, kuvakaappaus ja tulostus jäivät ennalleen.' -Color DarkGray
    }
}

# Lisää NVIDIA:n telemetriatehtävät (NvTmRep/NvTmMon/NvTmCR) tehtävälistaan. Vain telemetria:
# NvProfileUpdater*- ja SelfUpdate-tehtäviin ei kosketa. Palauttaa lisättyjen määrän;
# jo listassa olevaa nimeä ei ylikirjoiteta.
function Add-NvidiaTelemetryTasks {
    param([System.Collections.Specialized.OrderedDictionary]$TaskTrim, [object[]]$Tasks = @())
    $added = 0
    foreach ($nt in @($Tasks)) {
        if (-not $nt) { continue }
        $name = [string]$nt.TaskName
        if ($name -notmatch '^NvTm(Rep|Mon|CR)') { continue }
        $key = '\' + $name
        if ($TaskTrim.Contains($key)) { continue }
        $TaskTrim[$key] = 'NVIDIA-telemetria (NvTm). Ei vaikuta näytönohjaimen toimintaan.'
        $added++
    }
    return $added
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
        '\Microsoft\Windows\Application Experience\StartupAppTask'                       = 'Käynnistys-sovellusten yhteensopivuustarkistus.'
        '\Microsoft\Windows\Application Experience\PcaPatchDbTask'                      = 'Yhteensopivuustietokannan päivitys.'
        '\Microsoft\Windows\Application Experience\MareBackup'                          = 'Yhteensopivuustietojen varmuuskopio (telemetria).'
        '\Microsoft\Windows\Maintenance\WinSAT'                                          = 'Kokoonpanon arviointi (WinSAT).'
        '\Microsoft\Windows\Power Efficiency Diagnostics\AnalyzeSystem'                  = 'Energiatehokkuusanalyysi.'
        '\Microsoft\Windows\MemoryDiagnostic\ProcessMemoryDiagnosticEvents'             = 'Muistidiagnostiikan tapahtumat.'
        '\Microsoft\Windows\MemoryDiagnostic\RunFullMemoryDiagnostic'                   = 'Muistin täysi diagnostiikka.'
        '\Microsoft\Windows\DiskFootprint\Diagnostics'                                  = 'Levytilan diagnostiikka.'
        '\Microsoft\Windows\CloudExperienceHost\CreateObjectTask'                       = 'Käyttöönottokokemus.'
        '\Microsoft\Windows\Maps\MapsUpdateTask'                                        = 'Karttapäivitys.'
        '\Microsoft\Windows\Maps\MapsToastTask'                                         = 'Karttailmoitukset.'
        '\Microsoft\Windows\Location\WindowsActionDialog'                               = 'Sijaintidialogi.'
        '\Microsoft\Windows\RetailDemo\CleanupOfflineContent'                           = 'Esittelysisällön siivous.'
        '\Microsoft\Windows\Device Information\Device'                                    = 'Laiteinventaario Microsoftille (devicecensus.exe).'
        '\Microsoft\Windows\Device Information\Device User'                               = 'Käyttäjäkohtainen laiteinventaario (devicecensus.exe).'
        '\Microsoft\Windows\Flighting\OneSettings\RefreshCache'                           = 'OneSettings-konfiguraatiovälimuistin päivitys (taustayhteydet).'
        '\Microsoft\Windows\Flighting\FeatureConfig\UsageDataFlushing'                    = 'Käyttötietopuskurin käsittely (telemetria).'
        '\Microsoft\Windows\Flighting\FeatureConfig\UsageDataReporting'                   = 'Käyttötietojen raportointi (telemetria).'
        '\Microsoft\Windows\Flighting\FeatureConfig\BootstrapUsageDataReporting'          = 'Käyttötietojen raportoinnin käynnistys (telemetria).'
        '\Microsoft\Windows\PI\Sqm-Tasks'                                                 = 'SQM-laadunseuranta (telemetria).'
        '\Microsoft\Windows\Sustainability\SustainabilityTelemetry'                      = 'Kestävyys-/energiatietojen telemetria.'
        '\Microsoft\Windows\Sysmain\ResPriStaticDbSync'                                   = 'SysMainin tietokannan synkronointi (SysMain on jo pois).'
        '\Microsoft\Windows\Sysmain\WsSwapAssessmentTask'                                 = 'SysMainin työmuistin arviointi (SysMain on jo pois).'
        '\Microsoft\Windows\Device Setup\Metadata Refresh'                              = 'Laite-metatietojen haku (kumppanisovellusten automaattiasennus on jo estetty politiikalla).'
        '\Microsoft\Windows\Diagnosis\Scheduled'                                         = 'Ajastettu vianmääritys.'
        '\Microsoft\Windows\WDI\ResolutionHost'                                          = 'WDI-ongelmanratkaisun taustatehtävä.'
        '\Microsoft\Windows\Workplace Join\Automatic-Device-Join'                       = 'Työpaikan/Azure AD -liitos (työkoneet). Ei tarvita henkilökohtaisessa koneessa.'
        '\Microsoft\Windows\SettingSync\BackgroundUploadTask'                            = 'Asetusten pilvisynkronoinnin taustalataus (settings sync).'
        '\Microsoft\Windows\SettingSync\NetworkStateChangeTask'                          = 'Asetusten pilvisynkronoinnin verkkotilatehtävä.'
        '\Microsoft\Windows\Speech\SpeechModelDownloadTask'                             = 'Puhemallien lataus (online-puhe on jo pois).'
        '\Microsoft\Windows\Shell\FamilySafetyMonitor'                                   = 'Microsoft Family -valvonnan tarkistus (Family-sovellus on poistettu).'
        '\Microsoft\Windows\Shell\FamilySafetyRefresh'                                   = 'Microsoft Family -valvonnan päivitys.'
        '\Microsoft\Windows\Shell\FamilySafetyUpload'                                    = 'Microsoft Family -valvonnan tietojen lähetys.'
    }
    # 13b. NVIDIA:n telemetriatehtävät (NvTmRep/NvTmMon/NvTmCR) vain vanhemmilla ajureilla.
    # Uusissa NVIDIA App -ajureissa niitä ei ole; päivitys- ja profiilitehtäviin
    # (NvProfileUpdater, SelfUpdate) EI kosketa. Lisäys tehdään Add-NvidiaTelemetryTasks-
    # funktiolla, joka on testattu myös Test-Optimize-Victus.ps1:ssä.
    if ($script:HasNvidia) {
        try {
            $nvRootTasks = @(Get-ScheduledTask -TaskPath '\' -ErrorAction SilentlyContinue)
            [void](Add-NvidiaTelemetryTasks -TaskTrim $taskTrim -Tasks $nvRootTasks)
        } catch { }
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
# 14.  OHJELMISTOJEN ASENNUS: BRAVE, MSI AFTERBURNER, RTSS, AMD SOFTWARE: ADRENALIN
# ==========================================================================================
Write-Section '14. OHJELMISTOJEN ASENNUS'

function Get-WingetPath {
    $c = Get-Command 'winget.exe' -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($c -and $c.Source) { return $c.Source }
    $alias = Join-Path $env:LOCALAPPDATA 'Microsoft\WindowsApps\winget.exe'
    if (Test-Path -LiteralPath $alias) { return $alias }
    return $null
}
# SHA-256 hex -tiiviste tiedostolle (pienet aakkoset).
function Get-FileSha256Hex {
    param([Parameter(Mandatory)][string]$Path)
    $sha = [System.Security.Cryptography.SHA256]::Create()
    try {
        $fs = [System.IO.File]::OpenRead($Path)
        try { $bytes = $sha.ComputeHash($fs) } finally { $fs.Dispose() }
        return (($bytes | ForEach-Object { $_.ToString('x2') }) -join '')
    } finally {
        $sha.Dispose()
    }
}

# Valitsee GitHub-julkaisusta Ohman.exe-asetan. Hyväksyy vain virallisen P4R1H/ohman-URL:n ja
# sha256-tiivisteen; palauttaa $null, jos kelvollista asetta ei ole.
function Select-OhmanAsset {
    param($Release)
    if (-not $Release -or -not $Release.assets) { return $null }
    foreach ($a in @($Release.assets)) {
        if (-not $a) { continue }
        if ([string]$a.name -ne 'Ohman.exe') { continue }
        $url = [string]$a.browser_download_url
        if ($url -notmatch '^https://github\.com/P4R1H/ohman/releases/download/[A-Za-z0-9._/-]+/Ohman\.exe$') { continue }
        $digest = [string]$a.digest
        if ($digest -notmatch '^sha256:[0-9a-fA-F]{64}$') { continue }
        return [pscustomobject]@{
            Url    = $url
            Sha256 = $digest.Substring(7).ToLowerInvariant()
            Tag    = [string]$Release.tag_name
        }
    }
    return $null
}

function Test-BraveInstalled {
    foreach ($p in @(
        "$env:ProgramFiles\BraveSoftware\Brave-Browser\Application\brave.exe",
        "${env:ProgramFiles(x86)}\BraveSoftware\Brave-Browser\Application\brave.exe",
        "$env:LOCALAPPDATA\BraveSoftware\Brave-Browser\Application\brave.exe"
    )) {
        if ($p -and (Test-Path -LiteralPath $p)) { return $true }
    }
    foreach ($u in @($script:UninstallEntries)) {
        if ($u -and ([string]$u.DisplayName -match '(?i)^Brave( Browser)?$|BraveSoftware Brave-Browser')) { return $true }
    }
    return $false
}
# Brave-asennusohjelma kelpaa vain, jos sen digitaalinen allekirjoitus on voimassa ja
# allekirjoittaja on Brave Software (ei pelkkä tiedostonimi tai URL).
function Test-BraveInstallerSignature {
    param([string]$Path)
    try {
        $sig = Get-AuthenticodeSignature -FilePath $Path -ErrorAction Stop
        if ($sig.Status -ne 'Valid' -or -not $sig.SignerCertificate) { return $false }
        return ([string]$sig.SignerCertificate.Subject -match '(?i)Brave Software')
    } catch { return $false }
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
        Write-Log '   Brave yritetään silti ladata virallisella asennusohjelmalla; MSI Afterburner käsin: https://www.msi.com/Landing/afterburner/graphics-cards' -Color DarkGray
    }

    # --- Ohman (tuuletinohjaus): ladataan käyttäjän kansioon, EI käynnistetä automaattisesti ---
    # MSI Afterburner näkee kannettavassa vain NVIDIA:n GPU-tuulettimen. HP:n CPU-/järjestelmätuuletin
    # kuuluu HP:n firmwarelle (WMI hpqBIntM), jota Ohman käyttää. Lataus varmistetaan GitHubin
    # julkaisun SHA-256-tiivisteellä. Ohman on kolmannen osapuolen sovellus, ei HP:n virallinen.
    $ohExe = Join-Path $env:LOCALAPPDATA 'Programs\Ohman\Ohman.exe'
    if (Test-Path -LiteralPath $ohExe) {
        Write-Log ("   [OK - VALMIS] Ohman (tuuletinohjaus) on jo ladattu: {0}" -f $ohExe) -Color DarkGray
    } elseif ($AuditOnly) {
        Write-Log ("   [LADATTAISIIN] Ohman (tuuletinohjaus, GitHub P4R1H/ohman) -> {0}" -f $ohExe) -Color Green
    } else {
        $ohTmp = $null
        try {
            [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
            $ohRel = Invoke-RestMethod -Uri 'https://api.github.com/repos/P4R1H/ohman/releases/latest' -Headers @{ 'User-Agent' = 'VictusOpt' } -TimeoutSec 30 -ErrorAction Stop
            $ohAsset = Select-OhmanAsset -Release $ohRel
            if (-not $ohAsset) { throw 'julkaisusta ei löytynyt Ohman.exe-asetta, jonka SHA-256 on saatavilla' }
            $ohDir = Split-Path -Parent $ohExe
            New-Item -Path $ohDir -ItemType Directory -Force | Out-Null
            $ohTmp = "$ohExe.download"
            Invoke-WebRequest -Uri $ohAsset.Url -OutFile $ohTmp -UseBasicParsing -TimeoutSec 120 -ErrorAction Stop
            $ohSize = (Get-Item -LiteralPath $ohTmp -ErrorAction Stop).Length
            if ($ohSize -lt 500KB -or -not (Test-PeFile -Path $ohTmp)) { throw 'ladattu tiedosto ei ole kelvollinen Ohman.exe' }
            $ohHash = Get-FileSha256Hex -Path $ohTmp
            if ($ohHash -ne $ohAsset.Sha256) { throw ("SHA-256 ei täsmää (saatiin {0}, odotettiin {1})" -f $ohHash, $ohAsset.Sha256) }
            Move-Item -LiteralPath $ohTmp -Destination $ohExe -Force -ErrorAction Stop
            $script:Changed++
            Write-Log ("   [LADATTU] Ohman {0} (tuuletinohjaus) -> {1} (SHA-256 vahvistettu)." -f $ohAsset.Tag, $ohExe) -Color Green
            Write-Log '   Ohman EI käynnistynyt automaattisesti. Avaa se itse järjestelmänvalvojana (Ohman.exe) ja valitse Max tai oma käyrä.' -Color DarkGray
            Write-Log '   Älä käytä OMEN Gaming Hubin tuuletinohjausta samaan aikaan. Jos et halua Ohmania, poista tiedosto.' -Color DarkGray
        } catch {
            if ($ohTmp -and (Test-Path -LiteralPath $ohTmp)) { try { Remove-Item -LiteralPath $ohTmp -Force -ErrorAction SilentlyContinue } catch { } }
            Write-Log ("   [HUOM] Ohmanin latausta ei tehty: {0}" -f $_.Exception.Message) -Color Yellow
            Write-Log '          Lataa käsin: https://github.com/P4R1H/ohman/releases (Ohman.exe).' -Color DarkGray
            $script:ManualNotes.Add('Lataa tuuletinohjaus Ohman GitHubista: https://github.com/P4R1H/ohman/releases -> Ohman.exe, aja järjestelmänvalvojana.') | Out-Null
        }
    }
    if (-not $AuditOnly -and (Test-Path -LiteralPath $ohExe)) {
        Write-Log '   Vinkki: Ohmanin Settings > Driver > Install (PawnIO) on valinnainen lisäosa; se antaa tarkan CPU-lämpötilan ja tehorajat (8E5F:n ACPI-anturi voi näyttää liian matalaa).' -Color DarkGray
    }

    # --- Brave (selain): asennetaan vain, jos sitä ei ole. Oletusselainta ei vaihdeta. ---
    if (Test-BraveInstalled) {
        Write-Log '   [OK - VALMIS] Brave-selain on jo asennettu.' -Color DarkGray
    } elseif ($AuditOnly) {
        Write-Log '   [ASENNETTAISIIN] Brave (winget: Brave.Brave tai virallinen Brave-asennusohjelma)' -Color Green
    } else {
        $braveOk = $false
        $braveHow = ''
        if ($winget) {
            Write-Log '   Asennetaan Brave (winget: Brave.Brave)...' -Color Cyan
            Install-WingetApp -Winget $winget -Id 'Brave.Brave' -FriendlyName 'Brave'
            $script:UninstallEntries = @(Get-UninstallEntries)
            if (Test-BraveInstalled) { $braveOk = $true; $braveHow = 'winget' }
        }
        if (-not $braveOk) {
            # Varakeino: Brave Softwaren virallinen asennusohjelma GitHubin uusimmasta julkaisusta.
            # Tiedosto varmistetaan PE-tarkistuksella ja Brave-allekirjoituksella ennen ajoa.
            $dlDir = Join-Path $script:RootDir 'Downloads'
            New-Item -Path $dlDir -ItemType Directory -Force | Out-Null
            $braveTmp = Join-Path $dlDir 'BraveBrowserStandaloneSetup.exe.download'
            $braveExe = Join-Path $dlDir 'BraveBrowserStandaloneSetup.exe'
            try {
                [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
                Write-Log '   Ladataan Brave-asennusohjelma (virallinen GitHub-julkaisu)...' -Color DarkGray
                Invoke-WebRequest -Uri 'https://github.com/brave/brave-browser/releases/latest/download/BraveBrowserStandaloneSetup.exe' -OutFile $braveTmp -UseBasicParsing -TimeoutSec 600 -ErrorAction Stop
                $braveSize = (Get-Item -LiteralPath $braveTmp -ErrorAction Stop).Length
                if ($braveSize -lt 20MB -or -not (Test-PeFile -Path $braveTmp)) { throw 'ladattu tiedosto ei ole kelvollinen Brave-asennusohjelma' }
                if (-not (Test-BraveInstallerSignature -Path $braveTmp)) { throw 'ladatun tiedoston allekirjoitus ei täsmää Brave Softwareen' }
                # Asennusohjelmalle .exe-pääte vasta varmistuksen jälkeen (Start-Process vaatii .exe:n).
                Move-Item -LiteralPath $braveTmp -Destination $braveExe -Force -ErrorAction Stop
                Write-Log ("   Ladattu {0:N1} MB (Brave-allekirjoitus vahvistettu). Asennetaan hiljaisesti..." -f ($braveSize / 1MB)) -Color Cyan
                $braveProc = Start-Process -FilePath $braveExe -ArgumentList '/silent','/install' -PassThru -Wait -ErrorAction Stop
                Start-Sleep -Seconds 2
                $script:UninstallEntries = @(Get-UninstallEntries)
                if (Test-BraveInstalled) {
                    $braveOk = $true
                    $braveHow = 'virallinen asennusohjelma'
                } else {
                    throw ("asennusohjelman paluukoodi {0}, Bravea ei löytynyt" -f $braveProc.ExitCode)
                }
            } catch {
                Write-Log ("   [HUOM] Brave-asennusohjelman asennus ei onnistunut: {0}" -f $_.Exception.Message) -Color Yellow
            } finally {
                # Siivotaan sekä latausjäämä että asennusohjelma aina (ei jätetä 175 MB:n tiedostoa).
                foreach ($bf in @($braveTmp, $braveExe)) {
                    if (Test-Path -LiteralPath $bf) { try { Remove-Item -LiteralPath $bf -Force -ErrorAction SilentlyContinue } catch { } }
                }
            }
        }
        if ($braveOk) {
            $script:Changed++
            Write-Log ("   [PÄIVITETTY] Brave asennettu ({0}). Oletusselainta ei vaihdettu." -f $braveHow) -Color Green
        } else {
            $script:Failed++
            Write-Log '   [EI ONNISTU] Braven asennus ei vahvistunut. Asenna käsin: https://brave.com/download' -Color Yellow
            $script:ManualNotes.Add('Asenna Brave käsin: https://brave.com/download (tai winget install --id Brave.Brave --exact).') | Out-Null
        }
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
        Write-Log '   AMD-näytönohjainta ei tunnistettu - AMD Software: Adrenalin Edition ohitettu.' -Color DarkGray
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
try {
    $procEnd = Get-ProcessSummary
    $procEndChk = Get-ProcessLimitStatus -Summary $procEnd -Limit $MaxProcesses
    $procDelta = ''
    if ($script:ProcStart) { $procDelta = " (ennen: {0})" -f $script:ProcStart.Count }
    Write-Log ("   PROSESSIT (nyt)          : {0}{1}, tavoite enintään {2}, työmuistissa {3} MB. Suurimmat: {4}" -f $procEnd.Count, $procDelta, $MaxProcesses, $procEnd.TotalMB, $procEnd.Top) -Color White
    if ($procEndChk.Ok) {
        Write-Log ("   [OK - VALMIS] Prosessitavoite: {0} prosessia (enintään {1})." -f $procEndChk.Count, $procEndChk.Limit) -Color Green
    } else {
        $procHint = Get-ThirdPartyProcessSummary
        Write-Log ("   [HUOM] Prosessitavoite: {0} prosessia, tavoite enintään {1} (+{2}). Skripti ei tapa käyttäjän ohjelmia. Käynnistä kone uudelleen, poista turhat käynnistyskohteet (Asetukset > Sovellukset > Käynnistys) ja sulje turhat taustasovellukset, sitten aja -AuditOnly ja tarkista määrä." -f $procEndChk.Count, $procEndChk.Limit, $procEndChk.Over) -Color Yellow
        Write-Log ("   Suurimmat kolmannen osapuolen prosessit: {0}. Sulje ne, joita et tarvitse." -f $procHint) -Color DarkGray
        $script:ManualNotes.Add(("Prosesseja oli ajon lopussa {0}, tavoite enintään {1}. Käynnistä kone uudelleen ja aja -AuditOnly; jos määrä on yhä yli tavoitteen, poista turhat käynnistyskohteet ja sulje taustasovellukset (myös RTSS/Afterburner voivat käynnistyä Windowsin mukana omista asetuksistaan)." -f $procEndChk.Count, $procEndChk.Limit)) | Out-Null
        $script:ManualNotes.Add(("Sulje tarpeettomat taustasovellukset; suurimmat kolmannen osapuolen prosessit: {0}." -f $procHint)) | Out-Null
    }
} catch { }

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
$failLines = @($script:Log | Where-Object { $_ -match '\[EI ONNISTU\]' })
if (-not $AuditOnly -and $failLines.Count -gt 0) {
    Write-Host ''
    Write-Host '  EPÄONNISTUNEET KOHDAT (sama lista lokissa changes.log):' -ForegroundColor Yellow
    foreach ($fl in $failLines) { Write-Host ("   " + $fl.Trim()) -ForegroundColor Yellow }
}
if (-not $AuditOnly -and $script:ManualNotes.Count -gt 0) {
    Write-Host ''
    Write-Host '  KÄSIN TEHTÄVÄT (tärkeät):' -ForegroundColor Yellow
    foreach ($mn in $script:ManualNotes) { Write-Host ("   - " + $mn) -ForegroundColor Yellow }
}
Write-Host ''
Write-Host '  JATKOTOIMENPITEET (käsin, 2 minuuttia):' -ForegroundColor Cyan
Write-Host '   1. Käynnistä kone uudelleen (HAGS, VBS, Fullscreen Optimizations, verkkokorttiasetukset ja Fast Startup tarvitsevat sen). Tarkista sen jälkeen Start-valikko, haku, Wi-Fi-yhteys ja Xbox/Game Pass -kirjautuminen; jos jokin ei toimi, aja RESTORE.ps1 tai palauta kyseisen sovelluksen taustaoikeus Asetuksista.' -ForegroundColor Gray
Write-Host '   2. Pelaa verkkovirralla ja aseta OMEN Gaming Hubista suorituskykytila (Performance) pelien ajaksi.' -ForegroundColor Gray
Write-Host '   2b. Virransuunnitelma: HP Victus Ultimate (AC: min 5 %, max 100 %, boost Aggressive, boost-politiikka 100 %, EPP 25 %, core parking pois/100 %) + Asetukset > Virta ja akku > Tehotila: Best performance, Energy Saver pois. NPU: tarkista Tehtävänhallinta > Suorituskyky > NPU0; jos puuttuu, asenna AMD NPU -ajuri (Windows Update > Valinnaiset päivitykset tai HP).' -ForegroundColor Gray
Write-Host '   2c. RTX 5050: NVIDIA Control Panel > 3D-asetukset > Virranhallintatila = Suosi enimmäissuorituskykyä; Low Latency Mode = On (kilpapelit Ultra). OMEN Gaming Hub: GPU-tila Discrete/MUX jos tarjolla. Peli täydellä polulla: -BoostGameExe "C:\Games\...\peli.exe" (asettaa myös GpuPreference=2).' -ForegroundColor Gray
Write-Host '   2d. Näyttö ja NVIDIA App: skripti asettaa suurimman tuetun virkistystaajuuden kiinteäksi (Victus 15: 144 Hz, kohta 3b). Jos jokin peli jää 60 Hz:iin, tarkista Asetukset > Näyttö > Lisäasetukset > Virkistystaajuus. NVIDIA App: Instant Replay / ShadowPlay pois, jos et käytä (vie GPU-tehoa).' -ForegroundColor Gray
Write-Host '   2e. Tuulettimet: MSI Afterburner säätää vain GPU:n tuuletinta. HP:n CPU-/järjestelmätuuletinta varten Ohman.exe (ladattu kansioon %LOCALAPPDATA%\Programs\Ohman, SHA-256 vahvistettu): aja järjestelmänvalvojana, valitse Max tai käyrä. Älä käytä OMEN Gaming Hubin tuuletinohjausta samaan aikaan. Vaihtoehto: OmenCore.' -ForegroundColor Gray
Write-Host '   2f. Asennetut sovellukset: Brave asennettiin vain, jos sitä ei ollut (oletusselainta ei vaihdettu). MSI Afterburner, RTSS, AMD Software: Adrenalin Edition ja Ohman tarkistettiin samoin; jos jokin asennus epäonnistui, se näkyy EPÄONNISTUNEET KOHDAT -listalla. Asenna puuttuvat käsin: Brave https://brave.com/download, Afterburner/RTSS wingetillä (Guru3D.Afterburner, Guru3D.RTSS), Adrenalin https://www.amd.com/en/support/download/drivers.html.' -ForegroundColor Gray
Write-Host '   3. MSI Afterburner: avaa kerran. Säädä OSD RTSS:llä. ÄLÄ flashaa VBIOS:ää. Alivoltitus (Ctrl+F) ja GPU:n tuuletinkäyrä vain käsin ja omalla vastuulla. CPU-/järjestelmätuuletinta Afterburner ei säädä (käytä Ohmania).' -ForegroundColor Gray
Write-Host '   4. AMD Software (Adrenalin): tarkista että ajuri asentui; Vari-Bright pois päältä jos kuva tummenee akulla.' -ForegroundColor Gray
Write-Host '   5. 8 GB RAM: lisää toinen 8 GB DDR5-5600 SO-DIMM -> 16 GB dual-channel. Se on tämän koneen suurin yksittäinen parannus. BIOSissa ei ole XMP/EXPO-asetusta: muisti käy JEDEC-profiililla (DDR5-5600), joten älä osta XMP/EXPO-only-muistia.' -ForegroundColor Gray
Write-Host '   6. Päivitä NVIDIA-ajuri (NVIDIA App / HP), BIOS (hp.com) ja AMD Chipset Driver (HP:n tukisivu) erikseen. Älä aja muita "optimizer"-skriptejä.' -ForegroundColor Gray
Write-Host '   7. Mittaa ennen/jälkeen: CapFrameX tai Afterburner/RTSS (keskiarvo-FPS, 1 % low, lämmöt).' -ForegroundColor Gray
Write-Host '   8. Prosessitavoite: käynnistyksen jälkeen Tehtävänhallinta > Suorituskyky näyttää prosessimäärän. Jos se on yli 80, poista turhat käynnistyskohteet (Asetukset > Sovellukset > Käynnistys) ja sulje taustasovellukset; skripti ei tapa käyttäjän ohjelmia. RTSS ja Afterburner voivat käynnistyä Windowsin mukana omista asetuksistaan. Aja sitten -AuditOnly ja tarkista PROSESSIT-rivi.' -ForegroundColor Gray
Write-Host ''
Write-Host '  MITÄ EI TEHTY (tarkoituksella):' -ForegroundColor Cyan
Write-Host '   - SystemResponsiveness = 0: EI. Arvo 0 rajautuu Windowsissa 20:een; käytössä turvallinen 10.' -ForegroundColor Gray
Write-Host '   - Defender, palomuuri, UAC, Windows Update, BitLocker: EI kosketa.' -ForegroundColor Gray
Write-Host '   - Sivutiedosto ja muistin pakkaus: EI poisteta (8 GB RAM tarvitsee ne).' -ForegroundColor Gray
Write-Host '   - VBS / muistin eheys (Core Isolation) sammutettiin oletuksena: TURVALLISUUS HEIKKENEE. -KeepVbs säilyttää.' -ForegroundColor Yellow
Write-Host '   - Credential Guard, Kernel Shadow Stack, bcdedit (HPET/dynamictick/hypervisorlaunchtype), MPO, DNS, audiodg-boost: EI kosketa.' -ForegroundColor Gray
Write-Host '   - GPU-ylikellotus, kellolukitus, tehoraja, VBIOS, TdrDelay: EI (kannettavan VBIOS/HP hallitsee; Afterburner käsin).' -ForegroundColor Gray
Write-Host '   - Prosessitavoite (oletus enintään 80): skripti ei tapa käyttäjän prosesseja eikä ohjelmia. Se poistaa vain turhat palvelut, taustasovellukset ja -tehtävät; yli tavoitteen menevästä määrästä se varoittaa ja neuvoo käymään käynnistyskohteet läpi.' -ForegroundColor Gray
Write-Host '   - Oletusselainta eikä oletusohjelmia ei vaihdeta. Brave asennetaan vain, jos sitä ei ole; Afterburner, RTSS, Adrenalin ja Ohman vain, jos ne puuttuvat.' -ForegroundColor Gray
Write-Host '   - NPU: ei ylikelloteta eikä BIOS:ia muuteta. xrt-smi performance -tila on tuettu tapa; NPU:n kellot ja virta tulevat AMD:n ajurista ja firmwaresta.' -ForegroundColor Gray
Write-Host '   - BIOS-alivoltus ja RAM:n lisäys: käsin (ei skriptattavissa).' -ForegroundColor Gray
Write-Host '   - BIOS: ei XMP/EXPO-asetusta eikä muistin taajuuden säätöä. HP Victus BIOSissa niitä ei ole; muisti käy JEDEC-profiililla. Tuuletinohjausta ei pakoteta BIOSiin: Ohman on erillinen kolmannen osapuolen sovellus, joka ladataan vain käyttäjän kansioon eikä käynnistetä automaattisesti.' -ForegroundColor Gray
Write-Host '   - OneDrive poistettiin, mutta sen henkilökohtaisia tiedostoja ei poistettu. Poistetut sovellukset eivät palaudu RESTORE.ps1:llä.' -ForegroundColor Gray
Write-Host '   - TIETOISET VALINNAT: AC-minimi 5 % ja EPP 25 % antavat lepo-ydinten viilentyä, mutta boost on aina käytettävissä (Aggressive, boost-politiikka 100 %, max 100 %, ei taajuuskattoa). Core parking on AC:lla pois (100 %): ytimiä ei parkkeerata, joten herätysviive ei aiheuta mikronykimistä; akulla parking -minimi 10 %. Best performance -overlay saa samat arvot. SvcHost-ryhmitys (8 GB) vähentää prosesseja mutta heikentää palveluiden eristystä. Kaikki palautuvat RESTORE.ps1:llä.' -ForegroundColor Gray
Write-Host '   - Puhelinintegrointi (Phone Link / Cross Device) poistettiin taustaprosessina; puhelintoiminnot eivät toimi, kunnes asennat Cross Devicen takaisin Storesta (Windows Update voi myös palauttaa sen). Poistetut sovellukset eivät palaudu RESTORE.ps1:llä.' -ForegroundColor Gray
Write-Host '   - Taustasovellukset: taustalta estetään turhat bloat-/mainossovellukset JA käyttäjän pyynnöstä Xbox/Game Pass -osat, Kuvat, Kamera, Muistio, Laskin, Turvallisuus, Shell, Start, Haku, kehykset, koodekit, Quick Assist, työ-Teams sekä OMEN Gaming Hub, HP Hotkey, System Event Utility ja HP PC Hardware Diagnostics. Estot koskevat vain tausta-ajoa: sovellukset toimivat etualalla, ja Store sekä App Installer saavat toimia taustalla. Globaali kytkin on salliva; aiemman version kaikki estävä säätö puretaan. Estolista on koodissa Get-BackgroundAppDenyList ja selitetty README:ssä. Selainten tausta-ajo estetään erikseen niiden omilla politiikoilla; käynnistys-sovellukset (Asetukset > Sovellukset > Käynnistys) käydään läpi käsin, koska listalla on myös ajureita, HP:n pikanäppäimiä ja oma fan-control-sovellus.' -ForegroundColor Gray
Write-Host '   - Wi-Fi: virransäästö pois päältä sekä AC:lla että akulla (max suorituskyky aina) ja ajurin sallimat Wi-Fi-virransäästöt (Selective Suspend, U-APSD, Device Sleep on Disconnect) pois. DNS:ään ei kosketa.' -ForegroundColor Gray
Write-Host '   - Suorituskykyasetukset (paras suorituskyky, system.cpl) poistavat animaatiot ja varjot: käyttöliittymä on nopeampi, mutta teksti voi näyttää karheammalta, kunnes "Sileät näytön reunat" palautetaan Suorituskykyasetuksista. Palautuu RESTORE.ps1:llä.' -ForegroundColor Gray
Write-Host '   - Ohman (tuuletinohjaus) ladataan käyttäjän kansioon eikä sitä käynnistetä automaattisesti; se on kolmannen osapuolen sovellus (ei HP:n virallinen). Älä käytä OMEN Gaming Hubin tuuletinohjausta samaan aikaan. RESTORE.ps1 ei poista ladattua Ohman.exe-tiedostoa eikä asennettuja sovelluksia (Brave, Afterburner, RTSS, Adrenalin); poista ne Asetuksista, jos et halua niitä.' -ForegroundColor Gray
Write-Host '   - Palvelut: 79 tavallista palvelua ja 7 per-user-palvelumallia pois. Verkkolöytö/UPnP (SSDPSRV, upnphost, fdPHost, FDResPub, lltdsvc, WFDSConMgrSvc, NcdAutoSetup) pois -> UPnP/DLNA-laitteet (TV, konsoli), langaton näyttö ja verkkokartan löytö eivät toimi; Wi-Fi, internet, tulostus (Spooler) ja Xbox/Game Pass -palvelut toimivat. WinRM pois -> etähallinta/PowerShell Remoting ei toimi. DsmSvc (Device Setup Manager) jäi päälle, koska Microsoft varoittaa sen haittaavan ajuri-/laiteohjelmien asennusta (laite-metatietojen automaattiasennus on jo estetty politiikalla). Per-user-palvelut (CDP/OneSync/Contact/UserData/BcastDVR/Messaging) pois -> lähijako, puhelinjatkot, posti-/kalenterisynkronointi ja pelitallennus eivät toimi; ilmoitukset, Bluetooth, leikepöytä, kuvakaappaus ja tulostus toimivat. Anturipalvelut (SensorService, SensorDataService, SensrSvc) pois -> automaattinen kierto/kirkkaus ja anturisovellukset eivät toimi. Kaikki palautuvat RESTORE.ps1:llä.' -ForegroundColor Gray
Write-Host '   - Näyttö: skripti asettaa suurimman tuetun virkistystaajuuden kiinteäksi (Victus 15: 144 Hz) Win32 ChangeDisplaySettingsEx -kutsulla samalla resoluutiolla; RESTORE.ps1 palauttaa aiemman taajuuden (kohta 5g). Dynaamista virkistystaajuutta (DRR) ei kytketä erikseen, koska Windows 11:ssä ei ole tuettua julkista APIa/registryä sille. Jos Asetukset > Näyttö > Lisäasetukset näyttää DRR-kytkimen, pidä se pois päältä.' -ForegroundColor Gray
Write-Host '   - Sijaintipalvelu (lfsvc) ja aikavyöhykkeen automaattipäivitys (Tzautoupdate) ovat pois: automaattinen aikavyöhyke ja sijaintia pyytävät sovellukset eivät toimi. Paikallinen AI-säntä (WSAIFabricSvc) on pois: Copilot-, Recall- ja Click to Do -toiminnot eivät toimi (selaimen Copilot toimii yhä). InventorySvc, whesvc ja wuqisvc (yhteensopivuus-, diagnostiikka- ja käyttötietokeruu; whesvc hoitaa myös energiansäästöautomaation) ovat pois. Virheraportointi on pois (ei automaattisia kaatumisraportteja); OneSettings-politiikka voi estää joidenkin osien dynaamisen konfiguraation (Pro/Enterprise). RESTORE.ps1 palauttaa nämä.' -ForegroundColor Gray
Write-Host '   - Widgets-paketit (Windows Web Experience Pack, Start Experiences, Widgets Platform Runtime) poistettiin: Widgets ja Win+W eivät toimi; Store tai Windows Update voi palauttaa ne. Poistetut sovellukset eivät palaudu RESTORE.ps1:llä.' -ForegroundColor Gray
Write-Host '   - Esteettömyyspikakuvakkeet (Sticky/Filter/Toggle Keys) eivät enää avaa ponnahdusikkunaa pelin päälle (oletusarvot ilman pikakuvakebittiä; jos ominaisuus oli päällä, sekin sammuu; takaisin Asetuksista tai RESTORE.ps1:llä). HP:n telemetriapalvelut (Touchpoint/Insights Analytics) ovat pois; OMEN Gaming Hubin HSA-palveluihin ei kosketa.' -ForegroundColor Gray
Write-Host '   - Yhteensopivuusarviointi on pois (Microsoft Compatibility Appraiser -tehtävä ja InventorySvc): Windows Update ei tee täyttä ohjelmisto-/ajuriyhteensopivuuden ennakkoarviota ennen ominaisuuspäivitystä, ja uusien versiotarjousten arviointi voi viivästyä. Pidä NVIDIA- ja AMD-ajurit ajan tasalla ennen isoja Windows-versiopäivityksiä.' -ForegroundColor Gray
Write-Host ''
