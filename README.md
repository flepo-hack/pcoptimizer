# pcoptimizer – HP Victus Ultimate Optimizer

Kone: **HP Victus** | **AMD Ryzen 5 240** (6C/12T) | **NVIDIA RTX 5050 Laptop 8 GB** |
**8 GB DDR5 SO-DIMM** | NVMe SSD | **Windows 11**

Pääskripti: **`Optimize-Victus.ps1`**. Vanhat Nightblade-tiedostot (`Optimize-NightbladeX2.ps1`,
`NightbladeOpt-v2.ps1`, `Platinu`) jäävät talteen vanhaa konetta varten.

## Käyttö

Aja **PowerShellissa järjestelmänvalvojana omalla tililläsi**, verkkovirralla:

```powershell
# 1. ensin vain tarkistus – ei muuta mitään
.\Optimize-Victus.ps1 -AuditOnly

# 2. täysi optimointi (suositus)
.\Optimize-Victus.ps1

# 3. palautus (jos jokin meni pieleen)
& "$env:ProgramData\VictusOpt\Backup-<aikaleima>\RESTORE.ps1"

# 4. testit (ei muuta konetta; kaikki kutsut on korvattu muisteilla)
powershell -NoProfile -ExecutionPolicy Bypass -File .\Test-Optimize-Victus.ps1
```

Jos PowerShell ei anna ajaa skriptiä: `powershell -ExecutionPolicy Bypass -File .\Optimize-Victus.ps1`

## Liput

| Lippu | Vaikutus |
|---|---|
| `-AuditOnly` | vain tarkistus: tulostaa mitä tekisi, ei muuta mitään |
| `-SkipApps` | älä asenna Bravea, MSI Afterburneria, RTSS:ää tai AMD Adrenalinia äläkä lataa Ohmania |
| `-SkipDebloat` | älä poista esiasennettuja turhaohjelmia |
| `-KeepServices` | älä poista palveluita (WSearch, SysMain, telemetria...) |
| `-KeepTasks` | älä poista ajastettuja taustatehtäviä |
| `-KeepVbs` | jätä VBS / muistin eheys (Core Isolation) päälle (oletus: pois) |
| `-KeepOneDrive` | älä poista OneDrivea (oletus: poistetaan) |
| `-DisableHibernate` | hibernaatio pois (vapauttaa hiberfil.sys-tiedoston tilan) |
| `-DefenderExclusion 'D:\Games'` | yksi pelikansio Defenderin skannauksen ulkopuolelle |
| `-BoostGameExe 'cs2.exe'` | yhden pelin prioriteetti High (ei Realtime). Täydellä polulla (`'C:\Games\...\peli.exe'`) myös `GpuPreference=2` eli RTX 5050 käyttöön |
| `-MaxProcesses 80` | prosessimäärän tavoite (oletus 80). Skripti ei tapa käyttäjän ohjelmia; se varoittaa, jos määrä on yli tavoitteen |
| `-NoRestorePoint` | älä luo Windowsin palautuspistettä |

## Mitä oletusajo tekee

1. **Varmuuskopio + palautus.** Muutettavat rekisteriavaimet viedään `.reg`-tiedostoina,
   ajastetut tehtävät `.xml`-tiedostoina, ja kansioon syntyy `RESTORE.ps1`, `changes.log`
   ja tarvittaessa `removed-apps.txt` (kansio `C:\ProgramData\VictusOpt\Backup-<aikaleima>`).
2. **Oma virransuunnitelma "HP Victus Ultimate":**
   - **Modern Standby (S0 Low Power Idle):** HP Victus -kannettavissa suunnitelma tehdään
     **Balanced-pohjasta**, koska Microsoftin mukaan vain Balanced tai siitä johdettu
     suunnitelma tukee Windows 11:n tehotilaa (Power mode). Vanha High Performance -pohjainen
     "HP Victus Ultimate" poistetaan automaattisesti ja tilalle luodaan oikeanlainen. Muilla
     koneilla pohja on High Performance. Jos luonti tai aktivointi ei onnistu, asetukset
     tehdään nykyiseen suunnitelmaan; koko `PowerSchemes`-avain varmuuskopioidaan `.reg`-tiedostoon.
   - Verkkovirralla (AC): prosessori **5–100 %** (minimi 5 %: lepo-ytimet laskevat kelloja ja
     menevät C-tiloihin, joten kone viilenee ja tuulettimet pysyvät hiljaisempina),
     **boost-tila Aggressive (2)** = boost on aina käytettävissä kuormassa,
     **boost-politiikka 100 %** (`PERFBOOSTPOL`), **EPP 25 %** (`PERFEPP`: suorituskyky
     etusijalla, mutta ei EPP 0 %:n korkeaa idle-kulutusta), ei taajuuskattoa
     (`PROCFREQMAX=0`), C-tilat käytössä (`IDLEDISABLE=0`), **core parking pois
     (`CPMINCORES=100 %`)**: ytimiä ei parkkeerata, joten niiden herättäminen ei aiheuta
     kymmenien millisekuntien viivettä eikä mikronykimistä; parkkeeraamaton lepo-ydin
     kuluttaa silti vähän, koska C-tilat hoitavat viilennyksen. Jäähdytys aktiivinen,
     PCIe-ASPM pois, kiintolevy ei sammu,
     USB-valikoiva keskeytys pois, USB 3 -linkin virransäästö (U1/U2) pois AC:lla
     (akulla kohtalainen = 2), mukautuva kirkkaus pois AC:lla ja akulla, näyttö 10 min,
     lepo 30 min, langaton maksimiteho.
     **"150 %" ei ole Windowsin asetus:** prosenttiasetukset ovat 0–100 %, ja kellon nousu
     perusnopeuden yli tulee boostista (100 % = 4.3 GHz, n. 116 % = 5.0 GHz).
   - Akulla (DC): prosessori 5–100 %, Efficient Aggressive boost, boost-politiikka 60 %,
     EPP 50 %, core parking -minimi 10 % (vähintään 10 % ytimistä hereillä, muut saavat
     parkkiintua), passiivinen jäähdytys, ASPM L1, levy 20 min,
     USB-keskeytys sallittu, USB 3 -linkin virransäästö kohtalainen (2), mukautuva kirkkaus
     pois, näyttö 5 min, lepo 15 min, langaton maksimiteho (virransäästö pois myös akulla).
   - Asetukset luetaan ja tarkistetaan suoraan rekisteristä (`PowerSchemes`), joten myös
     piilotetut asetukset näkyvät. Virtatila (AC/DC) tunnistetaan `root\WMI`
     `BatteryStatus.PowerOnline` -arvosta; varalla on `Win32_Battery` (1 = purkaa,
     4 = matala, 5 = kriittinen -> akku; 2/3/6-11 = laturi kiinni -> AC). Jos tietoja
     ei saada, oletus on AC. Skripti tulostaa `TARKISTUS`-rivin (myös minimitila
     AC/DC) ja tekee lopussa **CPU-boostitestin** (2 säiettä, n. 3 s; Windowsin
     `% Processor Performance` -mittari): ≥ 108 % = OK, 100–108 % = osittain, ≤ 100 % =
     boost ei näytä toimivan. 100 % = perusnopeus 4.3 GHz, n. 116 % = 5.0 GHz.
   - Windows 11:n **tehotila** asetetaan AC:lla tilaan **Best performance** Windowsin omalla
     `PowerSetActiveOverlayScheme`-kutsulla. Akulla tehotilaa ei muuteta; jos skripti ajetaan
     akulla, tämä kohta ohitetaan ja siitä kerrotaan.
   - **Best performance -tehotilan (overlay) AC-arvot (kohta 4c):** Windowsin tehotila on
     oma piilotettu suunnitelmansa (`ded574b5-...`), jonka arvot **ohittavat** perussuunnitelman
     (Windowsin oletus EPP overlaylle on AC:lla n. 33 %). Siksi samat AC-arvot kirjoitetaan
     myös overlayyn: min 5 %, max 100 %, boost Aggressive, boost-politiikka 100 %, EPP 25 %,
     ei taajuuskattoa, C-tilat käytössä, core parking pois (100 %; ytimiä ei parkkeerata),
     aktiivinen jäähdytys. Vain AC;
     akun arvoja ei muuteta. Kirjoitus tehdään vain, jos `PowerSchemes`-varmuuskopio onnistui;
     arvot kirjoitetaan ensin Microsoftin dokumentoimalla `OVERLAY_SCHEME_MAX`-aliaksella
     ja tarvittaessa suoralla overlay-GUIDilla (varakirjoitus); jokainen kirjoitus
     varmistetaan rekisteristä ja tulos raportoidaan (`[OK - VALMIS]` / `[HUOM]`).
     Muutoksen jälkeen aktiivinen suunnitelma aktivoidaan `powercfg /setactive` -kutsulla,
     jotta arvot tulevat heti voimaan.
     `RESTORE.ps1` palauttaa koko `PowerSchemes`-avaimen ja lisäksi overlayn AC-arvot
     arvotasolla: ennen skriptiä olleet arvot palautetaan ja skriptin luomat uudet arvot
     poistetaan (kohta 5f).
   - **PLATINUM/Platinum+ -skriptistä otettu oppi:** High Performance ei toimi kunnolla Modern
     Standby -koneissa, joten käytetään Balanced-pohjaa. Lisäksi AMD:n PPM-ajurin C-tila-estot
     (`DisableCstates`, `DisableCc6`, `DisableDfCstates`) poistetaan ja C-tilat pidetään
     käytössä (`IDLEDISABLE=0`). Core parking on AC:lla pois (100 %) ja akulla 10 %:
     AC:lla boost on aina käytettävissä eikä ytimien parkkeeraus aiheuta herätysviivettä
     (mikronykimistä); lepo-ytimet viilenevät silti C-tiloissa. `TARKISTUS`-rivi näyttää
     myös core parking -minimin ja varoittaa, jos AC-arvo on alle 100 % (ytimiä parkkeerataan).
2b. **NPU (AMD Ryzen AI):** skripti tunnistaa NPU-laitteen (`NPU Compute Accelerator Device`,
   `PCI\VEN_1022&DEV_1502`), ottaa sen käyttöön jos se on poistettu käytöstä ja asettaa
   `xrt-smi configure --pmode performance` -tilan AC:lla (`xrt-smi.exe` tulee AMD NPU -ajurin
   mukana). Jos ajuria ei ole, skripti kertoo: Windows Update > Valinnaiset päivitykset >
   AMD ComputeAccelerator Driver Update tai HP:n sivut. NPU:ta ei ylikelloteta; performance
   -tila on tuettu tapa vaikuttaa NPU:n virta-/suorituskykytilaan.
3. **MMCSS ja ajoitus:** `SystemResponsiveness = 10` (ei 0), `NetworkThrottlingIndex` pois,
   Games-tehtävälle GPU-prioriteetti 8, Priority 6, High-prioriteetti,
   `Win32PrioritySeparation = 38` (Programs).
4. **Pelitila ja suorituskyky:** Game Mode päälle, Game DVR / taustatallennus pois,
   Fullscreen Optimizations pois koko koneelta (`HKCU\System\GameConfigStore`), HAGS päälle
   (`HwSchMode=2`), **ikkunallisten pelien optimoinnit** päälle
   (`DirectXUserGlobalSettings`: `SwapEffectUpgradeEnable=1`; muut parit kuten Auto HDR/VRR
   säilyvät). Jos `-BoostGameExe` annetaan täydellä polulla, pelille asetetaan myös
   `GpuPreference=2` (RTX 5050 hybridikoneessa). `-BoostGameExe` ilman polkua asettaa vain
   CPU-prioriteetin ja tulostaa vinkin. **VBS / muistin eheys (Core Isolation) sammutetaan oletuksena**
   (`HypervisorEnforcedCodeIntegrity\Enabled=0`, `EnableVirtualizationBasedSecurity=0`;
   UEFI-lukko `Locked` poistetaan rekisteristä). Tämä vaatii uudelleenkäynnistyksen ja
   **heikentää tietoturvaa**; `-KeepVbs` jättää VBS:n ja muistin eheyden ennalleen.
   Skripti tulostaa ensin `Win32_DeviceGuard`-tilan (VBS, muistin eheys, Credential Guard).
   Jos Credential Guard on päällä (`LsaCfgFlags` 1 tai 2 taikka käynnissä), VBS:ää ei
   sammuteta automaattisesti; skripti kertoo ja neuvoo sammuttamaan muistin eheyden
   Windowsin tietoturvasta. Jos DeviceGuard on UEFI-lukittu (`Locked=1`) eikä asetus
   uudelleenkäynnistyksen jälkeen tehoa, sammuta muistin eheys Windowsin tietoturvasta
   (Ydinten eristys) tai BIOSin Secure Boot -asetuksesta.
5. **"Trim" ja taustakuorma (molemmat merkitykset):**
   - **Taustasovellukset:** Power Throttling pidetään päällä (`PowerThrottlingOff = 0`), joten
     taustalla olevat selaimet ja sovellukset ajetaan EcoQoS-tilassa ja peli saa koneen.
     Edge, Chrome ja Brave eivät jää taustalle eivätkä käynnisty etukäteen; lisäksi
     verkkosivujen esilataus (network prediction) on pois ja Chrome ja Brave eivät lähetä
     käyttö- ja kaatumistietoja (selainten omat politiikat). Game Mode lykkää taustatyötä
     pelin aikana.
   - **SSD TRIM:** varmistetaan `DisableDeleteNotify = 0` ja `fsutil behavior set DisableDeleteNotify 0`,
     ja ajastettu TRIM-tehtävä (`\Microsoft\Windows\Defrag\ScheduledDefrag`) pidetään päällä.
   - Muistin pakkaus ja sivutiedosto tarkistetaan; rikkinäinen sivutiedosto korjataan
     automaattiseksi (ei koskaan poisteta).
6. **Verkko, Wi-Fi, hiiri ja näppäimistö:**
   - TCP: `TcpAckFrequency=1`, `TCPNoDelay=1` jokaiselle liitännälle, TCP-heuristiikka pois
     (`netsh int tcp set heuristics disabled`) ja vastaanottoikkunan automaattisäätö
     varmistetaan normaaliksi (`netsh int tcp set global autotuninglevel=normal`).
     **DNS:ään ei kosketa** (ei palvelimia, DoH:ta eikä hosts-tiedostoa).
   - Verkkokortit (NetAdapter-cmdletit, fyysiset kortit): virransäästö pois päältä
     (Energy Efficient Ethernet / Green Ethernet / Gigabit Lite / Packet Coalescing /
     Power Saving Mode, kun kortti tukee 0/1-asetusta), keskeytysten moderointi pois
     (`*InterruptModeration=0`), Receive Side Scaling päälle (`*RSS=1`) ja
     "Salli tietokoneen sammua virran säästämiseksi" pois (WMI `MSPower_DeviceEnable`).
     Asetukset kirjoitetaan ajurin rekisteriarvoina, joten ne toimivat suomenkielisessä
     Windowsissa; ne tulevat voimaan uudelleenkäynnistyksellä.
   - **Wi-Fi aina maksimisuorituskykyyn:** virtasuunnitelman Wi-Fi:n virransäästö on 0
     (Maximum Performance) sekä AC:lla että akulla (aiemmin akulla 2 = keskitason säästö).
     Lisäksi ajurin sallimat 0/1-virransäästöt laitetaan pois: Selective Suspend,
     U-APSD (WMM Power Save), Device Sleep on Disconnect ja muut power saving -nimet.
     Moniarvoisiin asetuksiin (kanava, kaistanleveys, lähetysteho, roaming) ei kosketa,
     koska oikea arvo riippuu reitittimestä. DNS:ää ei muuteta.
   - **Hiiren "Enhance pointer precision" pois** (`HKCU\Control Panel\Mouse`: `MouseSpeed`,
     `MouseThreshold1`, `MouseThreshold2` = `"0"`). Raw input -peleissä tällä ei ole vaikutusta,
     mutta työpöydällä ja vanhemmissa peleissä hiiri liikkuu lineaarisesti ilman kiihdytystä.
     Voimaan viimeistään uudelleenkäynnistyksellä.
   - **Näppäimistön esteettömyyspikakuvakkeet pois:** Sticky Keys (Shift 5x, `Flags=506`),
     Filter Keys (oikea Shift 8 s, `Flags=122`) ja Toggle Keys (Num Lock 5 s, `Flags=58`).
     Ne eivät enää avaa ponnahdusikkunaa pelin päälle. Arvot ovat Windowsin oletukset ilman
     pikakuvakebittiä; jos jokin ominaisuus oli itse päällä, sekin sammuu. Ominaisuudet saa
     takaisin Asetuksista (Esteettömyys > Näppäimistö) tai `RESTORE.ps1`:llä; arvot
     luetaan uudelleen kirjautumisen tai käynnistyksen jälkeen.
7. **Mainokset, telemetria, ehdotukset, Widgets/Copilot/Spotlight-politiikat** pois
   (myös `AllowNewsAndInterests=0`, vanhat DataCollection/CEIP-avaimet, Search-suggestiot pois,
   Resurssienhallinnan mainokset pois, lukitusnäytön Spotlight-kuvat pois). Lisäksi:
   - **Telemetria:** `DisableOneSettingsDownloads=1` (Pro/Enterprise; Home voi ohittaa
     politiikan), virheraportointi pois (`Disabled=1`, `DontSendAdditionalData=1`),
     syötteen/käsialan ja kontaktien keruu pois, kirjoitusvihjeet pois, online-
     puheentunnistus pois, Delivery Optimization -politiikka `DODownloadMode=0` ja
     Copilot-politiikka sekä HKCU- että HKLM-tasolla. HUOM: OneSettings-politiikka voi
     estää joidenkin Windows-osien dynaamisen konfiguraation (Microsoftin mukaan harvinaiset
     OneSettingsia käyttävät sovellukset voivat lakata toimimasta), ja virheraportoinnin
     ollessa pois ei synny automaattisia kaatumisraportteja. `RESTORE.ps1` palauttaa
     molemmat.
   - **Start ja käyttöliittymä:** Start-valikon suositukset ja tili-ilmoitukset pois
     (`Start_IrisRecommendations=0`, `Start_AccountNotifications=0`, `Start_TrackProgs=0`;
     politiikat `HideRecommendedSection=1`, `HideRecommendedPersonalizedSites=1`,
     `DisableAccountNotifications=1` – Pro/Enterprise, Home voi ohittaa politiikat),
     käynnistysviive pois (`StartupDelayInMSec=0`), valikkoviive pois (`MenuShowDelay=0`).
   - **Levy:** NTFS:n viimeisen käyttöajan päivitys pois (`NtfsDisableLastAccessUpdate=1`),
     NTFS:n 8.3-lyhytnimet pois uusilta tiedostoilta (`NtfsDisable8dot3NameCreation=1`;
     vanhat nimet säilyvät), prefetch/superfetch-ajuriasetukset pois (`EnablePrefetcher=0`,
     `EnableSuperfetch=0`; SysMain on jo pois) ja Teams/Chat-sovelluksen automaattinen
     asennus pois.
   - **Uudet pienet turhat toiminnot pois:** Teams/Chat-kuvake pois tehtäväpalkin oikeasta
     reunasta (`ChatIcon=3`, politiikka), hakukorostukset ja -mainokset pois
     (`EnableDynamicContentInWSB=0`), laitevalmistajien kumppanisovellusten automaattinen
     asentaminen verkosta pois (`PreventDeviceMetadataFromNetwork=1`: sekä politiikka-avain
     että paikallinen avain, koska Home voi ohittaa politiikan) ja läpinäkyvyystehosteet pois
     (`EnableTransparency=0`). Skripti lukee näytön virkistystaajuuden (WMI
     `CurrentRefreshRate` vs `MaxRefreshRate`) ja **asettaa jokaisen aktiivisen näytön
     suurimpaan tuettuun virkistystaajuuteen** (Victus 15: 144 Hz) samalla resoluutiolla ja
     värisyvyydellä Win32 `ChangeDisplaySettingsEx` -kutsulla (kohta 3b). Tila testataan
     ensin `CDS_TEST`-kutsulla, tallennetaan rekisteriin (`CDS_UPDATEREGISTRY`) ja
     tarkistetaan takaisin lukemalla. Tämä on **kiinteä** tila. Windows 11:ssä ei ole
     tuettua julkista APIa eikä registry-avainta dynaamisen virkistystaajuuden (DRR)
     erilliseen kytkemiseen, joten kiinteä suurin taajuus on oikea tapa. Jos Asetukset >
     Näyttö > Lisäasetukset näyttää **Dynaaminen virkistystaajuus** -kytkimen, pidä se pois
     päältä; skripti muistuttaa tästä. Jos ajuri estää asetuksen, skripti kertoo siitä,
     lisää käsintyölistalle merkinnän eikä riko näyttöä. `RESTORE.ps1` palauttaa aiemman
     taajuuden (kohta 5g).
   **8 GB RAM:** `SvcHostSplitThresholdInKB = 16777216` (16 GB) ryhmittää svchost-palvelut
   harvempiin prosesseihin, kun RAM on enintään 9 GB: prosessimäärä ja muistinkulutus
   laskevat hieman. **Huono puoli:** palveluiden virhe-eristys heikkenee (yksi kaatunut
   svchost voi viedä useamman palvelun mukanaan). Vaatii uudelleenkäynnistyksen; palautuu
   `RESTORE.ps1`:llä (oletus 3670016 = 3.5 GB). Yli 9 GB:n koneilla kohtaa ei tehdä.
   Arvo on `Control`-avaimen juuressa, joten koko avainta **ei** varmuuskopioida (se
   sisältäisi mm. `Lsa`- ja `SecurityProviders`-avaimet); `RESTORE.ps1` palauttaa vain
   tämän yksittäisen arvon arvotasolla.
   **Taustasovellukset: estolista estetään taustalta (kohta 10i).** Globaali kytkin on
   salliva (`GlobalUserDisabled=0`, `Search\BackgroundAppGlobalToggle=1`). Politiikkaa
   `LetAppsRunInBackground` **ei aseteta**: jo pelkkä asetettu politiikka piilottaisi
   sovelluskohtaiset Taustasovellusten käyttöoikeudet Asetuksista (myös Pro-versiossa), ja
   vanha kaikki estävä arvo 2 poistetaan. Estolista (`Get-BackgroundAppDenyList`, 87 paketin
   perhenimeä) sisältää:
   - bloat-/mainos-/turhasovellukset: Bing-uutiset, -sää, -rahoitus, -urheilu, -haku,
     -kääntäjä ja -matkat, Get Help, Get Started, 3D Viewer, Office Hub, Solitaire, Mixed
     Reality, People, vanha Skype, Feedback Hub, Kartat, Zune Music/Video, Herätyskello,
     Microsoft Family, DevHome, Sticky Notes, Journal, Ääninauhuri, Todos, Power Automate,
     vanha Teams (consumer), vanha Xbox-sovellus, Copilot ja Copilot-lisäosat, AI Hub,
     M365 Companions, PC Manager, StartExperiences, Widgets-paketit, WebExperience,
     Whiteboard, Network Speed Test, OneConnect, Outlook for Windows, Your Phone, Cross
     Device, Wallet, LinkedIn, Clipchamp, Cortana, Print 3D ja vanha Sähköposti/Kalenteri;
     sekä HP:n
     mainossovellukset `Test-HpBloatApp`-säännöllä (esim. HP Support Assistant, myHP);
   - **Xbox/Game Pass -osat** (Xbox-sovellus, Gaming Services, Xbox Identity Provider,
     Game Bar / XboxGamingOverlay, XboxGameOverlay, Xbox TCUI, Xbox Speech-to-Text);
   - **Kuvat, Kamera, Muistio, Laskin, Windows Security (`SecHealthUI`), Quick Assist ja
     työ-Teams (`MSTeams`)**;
   - **Shell, Start ja Haku** (`ShellExperienceHost`, `StartMenuExperienceHost`,
     `Microsoft.Windows.Search`, `MicrosoftWindows.Client.CBS`);
   - **kehyspaketit** (VCLibs, .NET Native, UI.Xaml) ja **koodekit** (AV1, HEVC, HEIF,
     VP9, WebMedia, WebP, RAW, MPEG-2);
   - **HP:n sovellukset:** OMEN Gaming Hub, HP Hotkey, System Event Utility ja HP PC
     Hardware Diagnostics.
   Estot kirjoitetaan sovelluskohtaisiin avaimiin (`BackgroundAccessApplications\<paketti>`:
   `Disabled=1`, `DisabledByUser=1`; sama asia kuin Asetukset > Sovellukset > Asennetut
   sovellukset > sovellus > ... > Lisäasetukset > Taustasovellusten käyttöoikeudet = Never).
   Puuttuvat estolistan avaimet luodaan valmiiksi, jotta esto toimii myös sovelluksilla,
   joita ei vielä ole asennettu. Tämä toimii sekä Home- että Pro-versiossa eikä piilota
   Asetuksia. **Store, App Installer (winget), Snipping Tool, Paint ja Terminaali eivät ole
   listalla.** Estot on tarkoitettu koskemaan **vain tausta-ajoa**, joten sovellusten
   pitäisi käynnistyä ja toimia etualalla normaalisti. Tätä ei ole vielä varmistettu
   oikealla Victus-koneella: Start/Search/Shell-, Xbox- ja HP-avaimet ovat uusia, eikä
   niiden vaikutusta etualakäyttöön ole testattu oikeassa Windowsissa. Käytännössä
   Xbox-sovellus, Game Bar, Game Pass- ja cloud gaming -taustatoiminnot sekä Xbox Live-
   / Game Pass -kirjautuminen (Xbox Identity Provider ja Gaming Services) voivat vaatia
   taustan takaisin; samoin Teamsin ilmoitukset kun sovellus on kiinni, Windows Securityn
   taustailmoitukset sekä HP:n pikanäppäin-/OMEN-taustatoiminnot voivat lakata.
   HSA-palvelut ja pikanäppäinajuri jäävät ennalleen. Kehyspaketit ja koodekit eivät ole
   itsenäisiä sovelluksia: niiden tausta-avaimen pitäisi olla tehoton eikä estää koodekkien
   käyttöä sovelluksissa. Jos Start-valikko, haku, Xbox-kirjautuminen tai jokin muu lakkaa
   toimimasta, poista vastaava avain `BackgroundAccessApplications`-avaimesta, aseta
   sovelluksen Taustasovellusten käyttöoikeudet takaisin (Power optimized / Always) tai aja
   `RESTORE.ps1` (se palauttaa tausta-avaimet, ei poistettuja sovelluksia). Aiempien versioiden kaikki estänyt asetus
   (`GlobalUserDisabled=1`, `LetAppsRunInBackground=2`, `BackgroundAppGlobalToggle=0`)
   puretaan: globaalit arvot palautetaan salliviksi ja muiden kuin estolistan sovellusten
   `Disabled`/`DisabledByUser` nollataan **vain, jos tällainen vanha tila havaitaan**
   (kertaluonteinen siivous). Sen jälkeen käyttäjän itse tekemiin valintoihin ei enää
   kosketa. Ilmoituspalveluihin (`WpnService`, `WpnUserService_*`) ei kosketa, jotta
   Windowsin omat ilmoitukset toimivat. Selainten tausta-ajon estävät niiden omat
   politiikat (kohta 10g). Muut Store-sovellukset (esim. Spotify) saavat käyttää taustaa;
   voit estää ne itse em. polusta (koskee paketoituja Store-sovelluksia: työpöytäsovellukset
   kuten Steam ja Discord eivät näy siellä, vaan niiden tausta-ajo estetään sovelluksen
   omista asetuksista ja käynnistyskohteet Tehtävänhallinnasta). Lisäksi Privacy & security
   > General -kytkimet on hoidettu (mainos-ID, kieliluettelo `HttpAcceptLanguageOptOut=1`,
   Start-seuranta, Settings-ehdotukset). Työpöytäohjelmien käynnistystä varten on erikseen
   Asetukset > Sovellukset > Käynnistys, joka pitää käydä läpi käsin: skripti ei sammuta
   kaikkia käynnistyskohteita, koska siellä on myös ajureita, HP:n pikanäppäimiä ja oma
   fan-control-sovellus.
   **Suorituskykyasetukset (system.cpl):** `VisualFXSetting=2` ("Säädä parhaan suorituskyvyn
   mukaan") ja `MinAnimate=0`: käyttöliittymäanimaatiot, varjot ja ikkunoiden animaatiot pois.
   Teksti voi näyttää karheammalta, kunnes "Sileät näytön reunat" -valinta palautetaan
   Suorituskykyasetuksista; asetus tulee voimaan uloskirjautumisella/uudelleenkäynnistyksellä.
8. **Esiasennetut turhaohjelmat ja OneDrive** pois. Turhaohjelmat: McAfee/Norton-kokeilut,
   HP-mainos- ja taustasovellukset (mm. HP Support Assistant, HP Connection Optimizer,
   HP Connected Music, HP WorkWell, myHP, OMEN Camera, HP AI Experience Center,
   HP Desktop Support Utilities, HP Easy Clean, HP File Viewer, HP Registration ja
   HP Connected Photo), some, uutiset, pelit, Elokuvat ja TV -sovellus, Media Player,
   vanha Sähköposti/Kalenteri, Outlook for Windows, Your Phone, DevHome, Microsoft Journal,
   Sticky Notes, ääninauhuri, Windowsin Kello/Herätys, Microsoft Family, Copilot+ AI Hub
   (`Microsoft.Windows.AIHub`), Microsoft 365 Companions, PC Manager (`Microsoft.PCManager`,
   `Microsoft.MicrosoftPCManager`), Whiteboard, Network Speed Test, vanhat Bing
   Translator/Travel ja 3D Builder, Copilot-lisäosat (`Microsoft.Windows.Ai.Copilot.Provider`,
   `Microsoft.WindowsCopilot`) ja **puhelin/Cross Device -tausta**
   (`MicrosoftWindows.CrossDevice`, `CrossDeviceService.exe`). Koska Your Phone ja Cross
   Device poistetaan, puhelinintegrointi (Phone Link) ei toimi; Cross Devicen voi asentaa
   takaisin Microsoft Storesta, ja Windows Update voi myös palauttaa sen.
   **Widgets-paketit poistetaan myös:** `MicrosoftWindows.Client.WebExperience` (Windows
   Web Experience Pack), `Microsoft.StartExperiencesApp` ja
   `Microsoft.WidgetsPlatformRuntime`. Widgets ja Win+W eivät tämän jälkeen toimi;
   Microsoft Store tai Windows Update voi palauttaa paketit. Politiikat
   (`AllowNewsAndInterests=0`, `TaskbarDa=0`) pitävät Widgetsin lisäksi pois päältä.
   **OneDrive poistetaan oletuksena** (virallinen
   `OneDriveSetup.exe /uninstall`, Store-paketti `Microsoft.OneDriveSync` jos on, sekä
   `DisableFileSyncNGSC=1` ja vanha käynnistysmerkintä; henkilökohtaisia tiedostoja ja
   OneDrive-kansiota ei poisteta). `-KeepOneDrive` säilyttää OneDriven.
   **OMEN Gaming Hub, HP:n pikanäppäimet (Hotkey), System Event Utility, HP PC Hardware
   Diagnostics, Xbox/Game Pass -osat, Store, kuvat, laskin, muistio, työ-Teams (MSTeams)
   ja Quick Assist jäävät asennetuiksi** (nekin estetään vain taustalta, paitsi Store;
   ks. kohta 10i). Vanha kuluttaja-Teams (`MicrosoftTeams`) poistetaan edelleen.
9. **Palvelut ja ajastetut tehtävät:** **79 tavallista palvelua** ja **7 per-user-palvelumallia**
   sekä **43 taustatehtävää**.
   - Tavalliset palvelut (42 aiempaa + 37 uutta): DiagTrack, dmwappushservice, MapsBroker,
     RetailDemo, Fax, PrintNotify, WMPNetworkSvc, RemoteRegistry, SysMain, WSearch, PcaSvc,
     WerSvc, DPS, WdiServiceHost, WdiSystemHost, TrkWks, älykortti- (SCardSvr, ScDeviceEnum,
     SCPolicySvc), puhelin- (PhoneSvc, TapiSrv), maksu- ja lompakkopalvelut, wisvc,
     PushToInstall, RemoteAccess, stisvc, AJRouter, diagsvc, NvTelemetryContainer,
     Diagnostics Hub (`diagnosticshub.standardcollector.service`), Offline Files (`CscService`),
     Windows Event Collector (`Wecsvc`), Geolocation (`lfsvc`), InventorySvc
     (laiteinventaario/yhteensopivuus), WSAIFabricSvc (paikallinen AI-säntä, voi viedä
     useita gigatavuja RAM:ia), whesvc (terveys-/suorituskykydiagnostiikka), wuqisvc
     (käyttö- ja laatutiedot), Tzautoupdate (automaattinen aikavyöhyke), SensrSvc (anturit),
     WpcMonSvc (lapsiperheiden valvonta) ja SmsRouter (vanha SMS/MMS-reititin).
     **Uudet 37:** WinRM (etähallinta), TroubleshootingSvc (automaattinen vianmääritys),
     DmEnrollmentSvc (MDM/Intune), NcdAutoSetup (UPnP-verkkolaitteet), WebClient (WebDAV),
     KtmRm, MSDTC (tietokantatransaktiot), NetTcpPortSharing, SNMPTRAP, SensorService ja
     SensorDataService (anturit), PNRPsvc, p2psvc, p2pimsvc, PNRPAutoReg (vertaisverkko),
     RpcLocator, SSDPSRV, upnphost (UPnP-löytö/isännöinti), QWAVE (AV-QoS), WEPHOSTSVC,
     WiaRpc, WFDSConMgrSvc (langaton näyttö/telakointi), Wcncsvc (WPS), lltdsvc (verkkokartta),
     fdPHost ja FDResPub (verkkolöytö), MSiSCSI (iSCSI), AxInstSV, PeerDistSvc (BranchCache),
     workfolderssvc, autotimesvc (matkapuhelinverkko), wlpasvc (SIM), WwanSvc (mobiilidata),
     shpamsvc (kioski/yhteiskäyttö), spectrum ja perceptionsimulation (tilallinen laskenta) sekä
     smphost (Storage Spaces).
   - **7 per-user-palvelumallia** (eivät näy services.msc:ssä; Microsoftin dokumentoima tapa:
     `HKLM\SYSTEM\CurrentControlSet\Services\<malli>\Start = 4`, voimaan seuraavasta
     kirjautumisesta): `CDPUserSvc` (lähijako/puhelinjatkot), `OneSyncSvc`
     (posti-/kalenterisynkronointi), `PimIndexMaintenanceSvc` (yhteystiedot), `UnistoreSvc` ja
     `UserDataSvc` (yhteystietojen/kalenterin tallennus), `BcastDVRUserService` (pelitallennus)
     sekä `MessagingService` (tekstiviestit). **Ilmoitukset** (`WpnUserService`), **Bluetooth**
     (`BluetoothUserService`), **leikepöytä** (`cbdhsvc`), **kuvakaappaus** (`CaptureService`),
     **tulostus** (`PrintWorkflowUserSvc`) ja laitevalinnat (`DevicesFlowUserSvc`) jäävät
     ennalleen. Puuttuvat mallit ohitetaan `[OHITETTU ]`-rivillä.
   - **43 taustatehtävää** (aiemmat 36 + 7 uutta: työpaikan/Azure AD -liitos
     `Workplace Join\Automatic-Device-Join`, asetussynkronoinnin
     `SettingSync\BackgroundUploadTask` ja `SettingSync\NetworkStateChangeTask` (ei
     `NetworkStateManager`), puhemallien lataus `Speech\SpeechModelDownloadTask` sekä
     Microsoft Family -valvonnan `Shell\FamilySafetyMonitor`, `FamilySafetyRefresh` ja
     `FamilySafetyUpload`). Aiemmat 36: laiteinventaario `Device Information\Device` ja
     `Device User`, `Device Setup\Metadata Refresh`, OneSettings `RefreshCache`,
     FeatureConfig-käyttötietotehtävät `UsageDataFlushing`, `UsageDataReporting` ja
     `BootstrapUsageDataReporting`, SQM `PI\Sqm-Tasks`, kestävyystelemetria
     `SustainabilityTelemetry`, SysMainin jäänteet `ResPriStaticDbSync` ja
     `WsSwapAssessmentTask`, vianmäärityksen ajoitus `Diagnosis\Scheduled` ja WDI-ratkaisuisäntä
     `WDI\ResolutionHost`; puuttuvat tehtävät eri Windows-versioissa ohitetaan
     `[OHITETTU ]`-rivillä. Lisäksi NVIDIA:n `NvTm*`-telemetriatehtävät poistetaan, jos
     vanha ajuri on ne asentanut; `NvProfileUpdater`- ja päivitystehtäviin ei kosketa.
   - **HP:n oma telemetria** (HP Touchpoint/Insights Analytics -palvelut ja HP Insights
     -agentti) poistetaan, jos ne ovat asennettuna. OMEN Gaming Hubin tarvitsemiin
     HSA-palveluihin (HP App Helper HSA, HP Omen HSA, HP System Info HSA) ei kosketa.
   - **Defender, palomuuri, Windows Update, BitLocker, Event Log, Xbox-palvelut, ääni, verkko,
     Bluetooth, ilmoitukset, tulostus ja TRIM-tehtävä jäävät ennalleen.** `DsmSvc`
     (Device Setup Manager) jää tarkoituksella päälle: Microsoft varoittaa, että sen poisto
     voi estää ajuri-/laiteohjelmien asentamisen; laite-metatietojen automaattiasennus on jo
     estetty politiikalla. `CDPSvc` (Connected Devices Platform Service) jää myös päälle,
     jotta Bluetooth-laitteiden liittäminen ja löytäminen toimivat varmasti. `WSearch` pois
     päältä tarkoittaa, ettei Explorerin tiedostohaku löydä tiedostoja. Sijainti ei toimi, kun
     `lfsvc` on pois. `WSAIFabricSvc` pois tarkoittaa, etteivät paikalliset AI-toiminnot
     (Copilot, Recall, Click to Do, paikallinen kuvankäsittely) toimi; selaimen Copilot toimii
     yhä. `InventorySvc`, `whesvc` ja `wuqisvc` ovat diagnostiikka-, yhteensopivuus- ja
     käyttötietokeruupalveluita; `whesvc` hoitaa myös automaattista energiansäästöä (Adaptive
     Energy Saver), joten se lakkaa. `SensrSvc`, `SensorService` ja `SensorDataService` pois
     ottavat anturit (mm. automaattinen kirkkaus/kierto) pois ja `WpcMonSvc` pois
     lapsiperheiden valvonnan.
   - **Tietoiset rajoitukset:** verkkolöytö/UPnP (SSDPSRV, upnphost, fdPHost, FDResPub,
     lltdsvc, WFDSConMgrSvc, NcdAutoSetup) pois -> UPnP/DLNA-laitteet (TV, konsoli),
     langaton näyttö ja verkkokartan löytö eivät toimi; Wi-Fi, internet, tulostus (Spooler)
     ja Xbox/Game Pass -palvelut toimivat. WinRM pois -> etähallinta/PowerShell Remoting ei
     toimi. Per-user-palvelut pois -> lähijako, puhelinjatkot, posti-/kalenterisynkronointi ja
     pelitallennus eivät toimi; ilmoitukset, Bluetooth, leikepöytä, kuvakaappaus ja tulostus
     toimivat. Kaikki palautuvat `RESTORE.ps1`:llä (per-user-mallit `.reg`-varmuuskopiosta).

10. **Asennukset (vain jos sovellus puuttuu; oletusselainta ei vaihdeta):**
    - **Brave-selain:** asennetaan wingetillä (`Brave.Brave`). Jos winget ei ole
      käytettävissä tai asennus ei vahvistu, skripti lataa Brave Softwaren virallisen
      asennusohjelman GitHubin uusimmasta julkaisusta (`BraveBrowserStandaloneSetup.exe`),
      tarkistaa PE-rakenteen ja digitaalisen allekirjoituksen (voimassa ja allekirjoittaja
      Brave Software) ja ajaa sen hiljaisesti (`/silent /install`). Asennuksen jälkeen
      tarkistetaan, että Brave löytyy. Asennettuun Braveen kirjoitetaan samat tausta-ajon,
      esilatauksen ja mittaroinnin politiikat kuin Chromeen (kohta 10g). Bravea ei
      käynnistetä eikä oletusselainta vaihdeta. Jos asennus epäonnistuu, skripti antaa
      linkin https://brave.com/download.
    - **MSI Afterburner** + **RTSS** (FPS-näyttö) wingetillä (`Guru3D.Afterburner`,
      `Guru3D.RTSS`). Asennus on hiljainen; jos winget ei ole käytettävissä, skripti kertoo
      sen eikä valehtele onnistumisesta.
    - **AMD Software: Adrenalin Edition** (AMD:n hallintapaneeli) AMD:n virallisella
      Auto-Detect-asennusohjelmalla (linkki haetaan AMD:n tukisivulta, tarkistetaan että se
      on aidolta AMD-osoitteelta, kelvollinen ohjelmatiedosto ja AMD:n digitaalisesti
      allekirjoittama, ja asennusohjelma ajetaan näkyvissä ikkunassa). Jos tämä ei onnistu,
      skripti antaa linkin ja HP:n OEM-ohjeen. Asennetuksi katsotaan vasta
      Adrenalin-ohjauspaneeli, ei pelkkä ajuri. Jos koneessa ei tunnisteta AMD-näytönohjainta,
      kohta ohitetaan.
    - **Ohman (tuuletinohjaus):** skripti lataa `Ohman.exe`-sovelluksen GitHubin virallisesta
      julkaisusta (`P4R1H/ohman`, uusin release) käyttäjän kansioon
      `%LOCALAPPDATA%\Programs\Ohman\Ohman.exe`. Lataus varmistetaan GitHubin julkaisun
      SHA-256-tiivisteellä ja PE-tarkistuksella; sovellusta **ei käynnistetä automaattisesti**.
      Ohman on kolmannen osapuolen (ei HP:n virallinen) työkalu, joka käyttää HP:n WMI BIOS
      -rajapintaa ja osaa säätää myös CPU-/järjestelmätuuletinta, johon MSI Afterburner ei pääse.
      Käynnistä se itse järjestelmänvalvojana ja valitse Max tai käyrä. Älä käytä OMEN Gaming Hubin
      tuuletinohjausta samaan aikaan. Jos lataus epäonnistuu (esim. GitHub API -raja), skripti
      antaa linkin. Vaihtoehto: OmenCore (`theantipopau/omencore`).
    - Akku-ohjaimet ja HP:n OMEN Gaming Hub -toiminnot (suorituskykytilat) eivät asennu
      tästä skriptistä; OMEN Gaming Hub on yleensä valmiina koneessa.
11. **Turvaverkko:** peruu aiempien "optimizer"-skriptien haitalliset jäljet
    (SystemResponsiveness 0/20, rikottu TRIM, poistettu muistin pakkaus, disabloitu HAGS,
    rikkinäinen sivutiedosto, poistettu kirjoitusvälimuistin tyhjennys, AMD:n C-tilojen estot ym.).
12. **Yhteenveto ja tarkistus:** laskee oikeat luvut (muutetut, epäonnistuneet, ei tuetut),
    tulostaa prosessimäärän ja suurimmat muistinkäyttäjät ennen ja jälkeen, vertaa
    prosessimäärää tavoitteeseen (oletus enintään 80, `-MaxProcesses`) ja antaa
    `[OK - VALMIS]`- tai `[HUOM]`-rivin, listaa epäonnistuneet kohdat erikseen ja kertoo
    palautusskriptin polun. Skripti ei tapa käyttäjän ohjelmia: prosessitavoite täyttyy
    poistamalla turhat palvelut, taustasovellukset ja -tehtävät sekä käymällä
    käynnistyskohteet läpi. Jos määrä on yli tavoitteen, skripti listaa lisäksi suurimmat
    kolmannen osapuolen (ei-Microsoft) prosessit, jotta näkee mitkä taustasovellukset
    vievät prosessipaikkoja. Loki kirjoitetaan
    `changes.log`-tiedostoon jo ajon aikana, joten se säilyy myös keskeytyneestä ajosta.
    Verkkokorttien ohjainten hylkäämät asetukset merkitään `[EI TUETA ]` (eivät ole virheitä);
    vain `[EI ONNISTU]` on oikea epäonnistuminen. Kohdassa 1 skripti kertoo myös virtatilan
    (AC/DC), odottaako Windows uudelleenkäynnistystä ja paljonko C:-asemalla on vapaata tilaa
    (alle 15 GB -> huomautus). Lopussa on **KÄSIN TEHTÄVÄT** -lista: kokeiluturvaohjelmat
    (McAfee/Norton), HP Support Assistant, odottava uudelleenkäynnistys ja loppuva levytila.

## Mitä skripti EI tee (tarkoituksella)

- **Ei aseta `SystemResponsiveness = 0`.** Microsoftin mukaan arvot alle 10 ja yli 100
  rajataan arvoon 20, joten 0 ei edes toimi. Arvo 10 jättää taustalle 10 % ja antaa MMCSS:lle
  enemmän aikaa. (Lähde: Microsoft Learn, Multimedia Class Scheduler Service.)
- Ei poista Defenderiä, palomuuria, UAC:ta, Windows Updatea eikä BitLockeria. Ei estä
  päivityksiä eikä ajureiden päivitystä. `-DefenderExclusion` sulkee vain yhden kansion
  skannauksesta, ja Defender jää päälle.
- **Ei tapa käyttäjän prosesseja eikä ohjelmia prosessitavoitteen vuoksi.** Prosessitavoite
  (oletus enintään 80, `-MaxProcesses`) on raportointi- ja muistutusraja: skripti poistaa
  vain turhat palvelut, taustasovellukset ja -tehtävät. Jos prosesseja on yli tavoitteen,
  se varoittaa ja neuvoo poistamaan turhat käynnistyskohteet ja sulkemaan taustasovellukset.
  RTSS ja Afterburner voivat käynnistyä Windowsin mukana omista asetuksistaan.
- **Ei vaihda oletusselainta eikä muita oletusohjelmia.** Brave asennetaan vain, jos sitä ei
  ole; MSI Afterburner, RTSS, AMD Software: Adrenalin Edition ja Ohman vain, jos ne
  puuttuvat. Selaimista Edge, Chrome ja Brave saavat samat tausta-ajon, esilatauksen ja
  mittaroinnin politiikat (kohta 10g).
- Ei poista sivutiedostoa (pagefile) eikä muistin pakkausta: 8 GB RAM tarvitsee ne.
- **VBS / muistin eheys (Core Isolation) sammutetaan oletuksena** (`-KeepVbs` säilyttää). Tämä
  heikentää tietoturvaa ja vaatii uudelleenkäynnistyksen. Skripti ei koske Credential Guardiin,
  Kernel Shadow Stackiin eikä bcdedit-hypervisorasetuksiin (`hypervisorlaunchtype`). Jos
  Credential Guard on päällä, VBS:ää ei sammuteta lainkaan. Jos DeviceGuard on UEFI-lukittu
  (`Locked=1`), skripti poistaa lukon rekisteristä ja varoittaa; jos valitsin jää silti päälle,
  sammuta se Windowsin tietoturvasta (Ydinten eristys) tai BIOSin Secure Boot -asetuksesta.
- Ei ylikellota GPU:ta, CPU:ta eikä NPU:ta, ei lukitse kelloja eikä pakota tehorajaa.
  Kannettavan VBIOS ja HP:n firmware hallitsevat niitä; Afterburnerilla voi säätää GPU:ta
  käsin omalla vastuulla. NPU:n performance-tila (`xrt-smi`) on tuettu tapa; sen kellot ja
  virta tulevat AMD:n ajurista ja firmwaresta.
- **Ei aseta yli 100 %:n prosenttiarvoja:** Windowsin prosenttiasetukset ovat 0–100 %.
  "150 %" ei ole asetus; boost-kello hoitaa nousun perusnopeuden yli (4.3 -> 5.0 GHz
  = n. 116 %). AC-minimi on 5 % ja EPP 25 %, joten boost on aina käytettävissä
  (Aggressive + boost-politiikka 100 % + max 100 %), mutta lepo-ytimet saavat viilentyä.
  Akulla minimi on 5 %. Arvot kirjoitetaan myös Best performance -overlayyn.
- **Core parking on AC:lla pois (100 %), ei pakotettu kellotaajuus.** Kaikkia ytimiä ei
  pakoteta korkealle kellotaajuudelle (minimi 5 %, EPP 25 %), mutta niitä ei myöskään
  parkkeerata: parkkeerauksen herättäminen kestää kymmeniä millisekunteja ja aiheuttaa
  mikronykimistä. Akulla core parking -minimi on 10 % (säästää akkua). Myös Best
  performance -overlayyn kirjoitetaan samat AC-arvot (mukaan lukien core parking 100 %).
- **Yhteensopivuusarviointi on pois** (`Microsoft Compatibility Appraiser` -tehtävä ja
  `InventorySvc`): Windows Update ei tee täyttä ohjelmisto-/ajuriyhteensopivuuden
  ennakkoarviota ennen ominaisuuspäivitystä, ja uusien versiotarjousten arviointi voi
  viivästyä. Pidä NVIDIA- ja AMD-ajurit ajan tasalla ennen isoja Windows-versiopäivityksiä.
  `RESTORE.ps1` palauttaa palvelun ja tehtävän.
- **Ei koske NVIDIA Control Paneliin, NVAPIin eikä ajuriprofiileihin.** RTX 5050:n
  virranhallintatila ja Low Latency Mode suositellaan asetettavaksi käsin (ks. alla).
- **SvcHost-ryhmitys (8 GB)** vähentää prosesseja ja hieman muistinkulutusta, mutta
  heikentää palveluiden virhe-eristystä. Palautuu `RESTORE.ps1`:llä ja vaatii
  uudelleenkäynnistyksen.
- **Taustasovelluksista estetään estolistan sovellukset** (ks. kohta 10i): turhat
  bloat-sovellukset sekä Xbox/Game Pass -osat, Kuvat, Kamera, Muistio, Laskin,
  Turvallisuus, Shell, Start, Haku, kehykset, koodekit, Quick Assist, työ-Teams ja HP:n
  OMEN/Hotkey/System Event Utility/Diagnostics. Estot koskevat vain tausta-ajoa, eivät
  etualalla käyttöä. Store, App Installer, Snipping Tool, Paint ja Terminaali saavat
  toimia taustalla. Skripti ei aseta `LetAppsRunInBackground`-politiikkaa, joten
  sovelluskohtaiset Taustasovellusten käyttöoikeudet pysyvät näkyvissä Asetuksissa (myös
  Pro-versiossa). Käyttäjän itse estämät sovellukset säilyvät ennallaan seuraavilla
  ajoilla; vain vanhan kaikki estävän tilan siivous nollataan kerran. Työpöytäsovellusten
  (pelit, selaimet, Steam, Discord) tausta-ajoa skripti ei estä; selainten omat politiikat
  (kohta 10g) hoitavat selaimet. Käynnistys-
  sovellukset (Asetukset > Sovellukset > Käynnistys) käydään läpi käsin, koska listalla on
  myös ajureita, HP:n pikanäppäimiä ja oma fan-control-sovellus. Palautuu `RESTORE.ps1`:llä.
- **Ei muuta DNS:ää.** Wi-Fi asetetaan maksimisuorituskykyyn (virransäästö pois AC:lla ja
  akulla, Selective Suspend/U-APSD/Device Sleep on Disconnect pois, TCP-autotuning
  normal), mutta DNS-palvelimet, DoH-asetukset ja hosts-tiedosto jäävät ennalleen.
- Suorituskykyasetukset (paras suorituskyky, `system.cpl`) poistavat animaatiot ja varjot:
  käyttöliittymä on nopeampi, mutta teksti voi näyttää karheammalta, kunnes "Sileät näytön
  reunat" palautetaan Suorituskykyasetuksista. Palautuu `RESTORE.ps1`:llä.
- **Tietoiset telemetria- ja taustarajaukset:** virheraportointi on pois (ei automaattisia
  kaatumisraportteja; `RESTORE.ps1` palauttaa), OneSettings-politiikka voi estää joidenkin
  Windows-osien dynaamisen konfiguraation (Pro/Enterprise), sijaintipalvelu `lfsvc` ja
  automaattinen aikavyöhyke (`Tzautoupdate`) ovat pois (sijaintia pyytävät sovellukset eivät
  toimi) ja `MicrosoftWindows.CrossDevice` poistetaan (Phone Link ei toimi; Windows Update
  voi palauttaa paketin tai sen voi asentaa Storesta). Paikallinen AI-säntä `WSAIFabricSvc`
  on pois (Copilot-, Recall- ja Click to Do -toiminnot eivät toimi; ei vaikuta peleihin
  eikä selaimen Copilotiin), samoin `InventorySvc`, `whesvc` (myös automaattinen
  energiansäästö / Adaptive Energy Saver lakkaa), `wuqisvc`, `SensrSvc` ja
  `WpcMonSvc`. Widgets-paketit poistetaan (Widgets ja Win+W eivät toimi; Store tai Windows
  Update voi palauttaa ne). Näppäimistön esteettömyyspikakuvakkeet (Sticky/Filter/Toggle
  Keys) eivät avaa ponnahdusikkunaa pelin päälle (oletusarvot ilman pikakuvakebittiä; jos
  ominaisuus oli päällä, sekin sammuu; takaisin Asetuksista tai `RESTORE.ps1`:llä). HP:n
  telemetriapalvelut (Touchpoint/Insights Analytics) ovat pois; OMEN Gaming Hubin
  HSA-palveluihin ei kosketa.
- **Ei disabloi DsmSvc-palvelua** (Device Setup Manager): Microsoft varoittaa, että sen
  poisto voi estää laiteohjelmien/ajurien asentamisen. Laite-metatietojen ja
  kumppanisovellusten automaattinen asennus on jo estetty politiikalla. **CDPSvc** jää
  päälle Bluetooth-laitteiden liittämisen varmistamiseksi. Verkkolöytö/UPnP- ja
  vertaisverkkopalvelut ovat pois (ks. palvelut), samoin WinRM (etähallinta ei toimi).
- **Näyttö asetetaan kiinteään suurimpaan virkistystaajuuteen** (144 Hz) Win32-kutsulla.
  Dynaamista virkistystaajuutta (DRR) ei kytketä erikseen, koska Windows 11:ssä ei ole
  tuettua julkista APIa tai registry-avainta sille. Kiinteä 144 Hz on oikea tapa; jos
  Dynaaminen virkistystaajuus -kytkin näkyy Asetuksissa, pidä se pois päältä.
- Ei koske bcdedit-ajastimiin (HPET, dynamictick, useplatformclock), ei disabloi MPO:ta, ei
  muuta DNS:ää eikä nosta audiodg.exe:n MMCSS-prioriteettia.
- **Hylätyt "optimizer"-twakit (tietoisesti):** Defenderin, Windows Updaten, BitLockerin,
  ilmoitusten, IPv6:n tai Teredon sammutus; Store-päivitysten esto; ajurien poissulkeminen
  Windows Updatesta; WPBT:n tai FTH:n esto; MSI-tila; TdrDelay; MPO:n esto; 0.5 ms:n
  timer resolution; Spectre-suojan esto; QoS 20 %; IPv6- tai Teredo-twakit; bcdedit-
  ajastinkikat (HPET, dynamictick, useplatformclock); prosessien prioriteettien nostaminen
  Realtimeen. Nämä joko rikkovat toimintoja, heikentävät tietoturvaa, perustuvat
  vanhentuneeseen tietoon tai eivät vaikuta mitattavasti.
- Ei koske moniarvoisiin verkkokorttiasetuksiin (nopeus, kanava, lähetysteho) eikä
  offload-asetuksiin; vain selkeät virransäästö- ja viiveasetukset (0/1) sekä RSS.
- Ei kirjoita rekisteriin kuolleita "GPU-teho" -avaimia (TdrDelay, TdrLevel, MSI-tila,
  NVTweak, HwSch_QueueDepth...).
- Ei tee BIOS-alivoltusta (Curve Optimizer) eikä lisää RAM:ia: ne tehdään käsin.
- **Ei säädä XMP/EXPO-profiileja eikä muistin taajuutta:** HP Victus BIOSissa niitä ei ole.
  Muisti käy JEDEC-profiililla (DDR5-5600); muistin lisäys on käsin tehtävä.
- **Ei pakota BIOSin tuuletinasetuksia eikä asenna ydinajureja.** Ohman ladataan erikseen
  käyttäjän kansioon eikä sitä käynnistetä automaattisesti; se on kolmannen osapuolen sovellus.
  MSI Afterburnerin tuuletinohjaus koskee vain NVIDIA:n GPU-tuuletinta, ei HP:n CPU-/
  järjestelmätuuletinta.
- Ei tee Windows-, ajuri- eikä BIOS-päivityksiä.
- Ei poista McAfee/Norton-kokeiluja automaattisesti (Win32-turvaohjelmat skripti tunnistaa ja
  käskee poistaa Asetuksista) eikä poista käyttäjän henkilökohtaisia tiedostoja.

## Palautus

`RESTORE.ps1` palauttaa `.reg`-varmuuskopiot (myös VBS/muistin eheys, Fullscreen
Optimizations, OneDrive-politiikka ja koko `PowerSchemes`-avain), poistaa arvot joita ei
ollut ennen skriptiä, käynnistää aiemmin käynnissä olleet palvelut, ottaa ajastetut tehtävät
takaisin päälle, vaihtaa vanhan virransuunnitelman takaisin ja poistaa luodun suunnitelman,
palauttaa Windows 11 -tehotilan, muistin pakkauksen, hibernaation, Defenderin poikkeuksen,
NPU:n oletustilan (`xrt-smi configure --pmode default`), näytön aiemman virkistystaajuuden
(kohta 5g, Win32 `ChangeDisplaySettingsEx`) sekä verkkokorttien advanced-asetukset,
virransäästön ja TCP-heuristiikan (viimeiset vaativat käynnistyksen uudelleen).

- `.reg`-varmuuskopiot importoidaan **ylätason avaimet ensin ja tarkemmat aliavaimet
  viimeiseksi** (syvyysjärjestyksessä). Näin esimerkiksi `DeviceGuard`-yläavaimen myöhemmin
  otettu tilannekuva ei peitä `HypervisorEnforcedCodeIntegrity`-aliavaimen omaa
  varmuuskopiota, vaikka HVCI oli jo muutettu ennen yläavaimen vientiä.
- Arvot, joita ei voi varmuuskopioida koko avaimen `.reg`-viennillä (mm.
  `SvcHostSplitThresholdInKB` `Control`-avaimen juuressa), palautetaan arvotasolla:
  vanha arvo takaisin tai uusi arvo pois (kohta 2b).
- Best performance -overlayn AC-arvot palautetaan erikseen (kohta 5f): uudet arvot
  poistetaan ja ennen skriptiä olleet arvot asetetaan takaisin.
- Näytön virkistystaajuus palautetaan erikseen (kohta 5g): jokaiselle muutetulle näytölle
  asetetaan skriptiä edeltänyt taajuus samalla resoluutiolla. Jos palautus ei onnistu,
  taajuuden voi valita Asetukset > Näyttö > Lisäasetukset -valikosta.

- **Aja `RESTORE.ps1` verkkovirralla (AC).** Windowsin tehotila on eri verkkovirralle ja
  akulle; palautus osuu siihen tilaan, joka on käytössä palautushetkellä.
- **RESTORE palauttaa viimeisimmän ajon tilan:** rekisteri-, palvelu- ja tehtävämuutokset
  varmuuskopioidaan ennen jokaista ajoa, joten usean ajon jälkeen palautus palauttaa
  tilanteen ennen viimeisintä ajoa (esim. aiemman ajon minimiteho palautuu sitä edeltävään
  arvoon). Virransuunnitelman alkuperäinen valinta muistetaan ensimmäisestä ajosta.
- Jos skripti ajettiin useamman kerran, palautus muistaa ensimmäisen ajon alkuperäisen
  virransuunnitelman (`C:\ProgramData\VictusOpt\plan-state.txt`) ja poistaa luodun
  "HP Victus Ultimate" -suunnitelman.
- `PowerSchemes.reg` ja RESTORE:n oma overlay-palautus (kohta 5f) palauttavat Best
  performance -overlayn AC-arvot. `SvcHostSplitThresholdInKB` palautetaan arvotasolla
  (vaatii uudelleenkäynnistyksen), 8.3-nimet ja DirectX-preferenssit `.reg`- tai
  arvokohtaisesta varmuuskopiosta.
- Poistetut Appx-sovellukset (mm. Phone Link / Cross Device, Copilot-lisäosat, Widgets-
  paketit, AI Hub) ja OneDrive eivät palaudu automaattisesti (ks. `removed-apps.txt`);
  OneDrive asennetaan tarvittaessa uudelleen osoitteesta onedrive.live.com, Cross Device ja
  Widgets Microsoft Storesta ja HP:n sovellukset Storesta tai HP:n tukisivulta. VBS/muistin
  eheys palautuu `.reg`-varmuuskopiosta vasta uudelleenkäynnistyksen jälkeen. Myös uudet
  rekisteriasetukset (taustasovellusten sovelluskohtaiset avaimet, Privacy & security -kytkimet,
  Suorituskykyasetukset) palautuvat `.reg`- tai arvotasoisesta varmuuskopiosta. Ladattua
  `Ohman.exe`-tiedostoa eikä asennettuja sovelluksia (Brave, MSI Afterburner, RTSS, AMD
  Software: Adrenalin Edition) `RESTORE.ps1` ei poista; poista ne käsin / Asetuksista, jos
  et halua niitä.

## Tietoturva ja lokit

- `Set-Reg` kieltää kirjoittamisen ja `Backup-RegKey` viennin salaisuuspolkuihin (SAM,
  SECURITY, LSA, Credentials, Vault, DPAPI, Cryptography, verkkotunnusavaimet...).
- Loki maskaa pitkät heksa-/base64-sarjat. Käyttäjätunnusta, konenimeä, MAC-osoitetta eikä
  sarjanumeroa ei kirjoiteta tiedostoihin.
- Varmuuskopiokansion käyttöoikeudet rajataan vain Administrators- ja SYSTEM-ryhmiin.

## Manuaaliset askeleet skriptin jälkeen

1. **Käynnistä kone uudelleen.** Tarkista sen jälkeen Windowsin tietoturva > Laitteen suojaus >
   Ydinten eristys: muistin eheyden pitäisi olla pois (`-KeepVbs` jätti sen päälle). Tarkista
   myös, että Wi-Fi/Ethernet toimii ja että pelit käynnistyvät aidossa koko näytön tilassa
   (Fullscreen Optimizations pois). Jos jokin peli ei tottele globaalia asetusta, laita pelin
   .exe-tiedoston Ominaisuudet > Yhteensopivuus > Poista koko näytön optimoinnit käytöstä.
2. Tarkista **OMEN Gaming Hub**: verkkovirralla Performance-tila, akulla Balanced/Auto.
   Tämä on HP Victus -koneen oma suorituskyky-/tuuletintila, ja se vaikuttaa siihen, kuinka
   korkealle CPU boostaa.
2b. Tarkista **virransuunnitelma ja tehotila:** Asetukset > Järjestelmä > Virta ja akku >
   Tehotila (Plugged in) = **Best performance**. Virransuunnitelma on Control Panelissä
   "HP Victus Ultimate" (Balanced-pohjainen). Jos tehotila on harmaana: valitse
   virransuunnitelmaksi ensin **Balanced**, aseta tehotila, ja valitse sitten takaisin
   **HP Victus Ultimate**. Tarkista samalta sivulta, että **Energy Saver
   (Energiansäästäjä)** on asetettu "Vain akulla" tai pois päältä: se voi rajoittaa
   suorituskykyä myös verkkovirralla. Skriptin `TARKISTUS`-rivi näyttää AC-arvot (min 5 %,
   boost 2, boost-politiikka 100 %, EPP 25 %, core parking 100 %).
2c. Tarkista **NPU:** Tehtävänhallinta > Suorituskyky > **NPU0**. Jos NPU0 puuttuu, asenna
   AMD NPU -ajuri: Windows Update > Valinnaiset päivitykset > AMD ComputeAccelerator Driver
   Update, tai HP:n sivuilta koneen mallin mukaan. Skriptin `-AuditOnly` ja `TARKISTUS`-rivi
   kertovat, löytyikö NPU ja asettuiko `xrt-smi performance`.
2d. Tarkista **RTX 5050 (NVIDIA Control Panel > 3D-asetukset):** Virranhallintatila =
   **Suosi enimmäissuorituskykyä**, Low Latency Mode = **On** (kilpapelit **Ultra**).
   OMEN Gaming Hub: GPU-tila **Discrete/MUX**, jos tarjolla. Pelin voi pakottaa RTX:lle
   komennolla `-BoostGameExe 'C:\Games\...\peli.exe'` (`GpuPreference=2`). Windowsin
   puolen RTX-optimoinnit (HAGS, ikkunallisten pelien optimoinnit, Game DVR pois, FSO pois,
   PCIe-ASPM pois AC:lla) skripti tekee itse. Skripti asettaa myös suurimman tuetun
   virkistystaajuuden kiinteäksi (Victus 15: 144 Hz, kohta 3b). Tarkista Asetukset > Näyttö >
   Lisäasetukset vain, jos peli jää 60 Hz:iin; jos sivulla näkyy **Dynaaminen
   virkistystaajuus (DRR)** -kytkin, pidä se pois päältä. Pidä NVIDIA Appin Instant Replay /
   ShadowPlay pois, jos et käytä sitä.
2e. **Tuulettimet:** MSI Afterburner säätää kannettavassa vain NVIDIA:n GPU-tuuletinta. HP:n
   CPU-/järjestelmätuuletin kuuluu HP:n firmwarelle, jota Ohman käyttää (skripti lataa sen:
   `%LOCALAPPDATA%\Programs\Ohman\Ohman.exe`). Aja Ohman järjestelmänvalvojana, valitse **Max**
   tai oma käyrä. Ohman palauttaa tuulettimet BIOSille suljettaessa ja nostaa ne täysille, jos
   CPU ≥ 90 °C, runko ≥ 56 °C tai tuulettimet pysähtyvät. Älä käytä OMEN Gaming Hubin
   tuuletinohjausta samaan aikaan. Ohmanin Settings > Driver > Install (PawnIO) -ajuri on
   valinnainen: se antaa tarkan CPU-lämpötilan ja tehorajat (8E5F:n ACPI-anturi voi näyttää
   liian matalaa). Vaihtoehto (asennusohjelma, 8E5F-profiili vahvistettu):
   OmenCore (`github.com/theantipopau/omencore/releases`).
2f. **Brave ja muut asennukset:** Brave asennettiin vain, jos sitä ei ollut (oletusselainta ei
   vaihdettu). Myös MSI Afterburner, RTSS, AMD Software: Adrenalin Edition ja Ohman
   tarkistettiin ja asennettiin vain, jos ne puuttuivat. Jos jokin asennus epäonnistui, se
   näkyy skriptin `EPÄONNISTUNEET KOHDAT` -listalla. Asenna puuttuvat käsin: Brave
   (https://brave.com/download), Afterburner/RTSS (`winget install --id Guru3D.Afterburner
   --exact`, `Guru3D.RTSS`), Adrenalin (https://www.amd.com/en/support/download/drivers.html).
3. Tarkista **AMD Software: Adrenalin Edition** (jos Auto-Detect ei asentanut, aja se AMD:n
   sivulta tai HP:n tukisivuston OEM-versio). Asenna myös **AMD Chipset Driver** HP:n
   tukisivulta (piirisarja/PSP): se hoitaa Ryzenin virransäästöjä ja vakautta. Ajurit
   kannattaa päivittää NVIDIA Appilla ja HP:n sivuilta.
4. **MSI Afterburner:** käytä oman harkinnan mukaan (esim. GPU:n alivoltitus tai GPU:n
   tuuletinkäyrä). Älä väläytä VBIOS:ää. RTSS näyttää FPS:n peleissä. CPU-/järjestelmätuuletinta
   Afterburner ei säädä (siihen Ohman tai OmenCore).
5. **Muisti ja XMP/EXPO:** 8 GB DDR5 on tälle koneelle vähän, ja se on yksi 8 GB:n SO-DIMM
   (1 x 8 GB). Toinen samanlainen 8 GB DDR5-5600 SO-DIMM antaa 16 GB ja dual channel -moodin.
   **XMP/EXPO-valintaa ei ole HP Victusin BIOSissa:** BIOS on lukittu eikä muistin taajuutta
   tai ajoituksia voi säätää, joten muisti käy JEDEC-profiililla (DDR5-5600). Älä osta
   XMP/EXPO-only-muistia. Koneessa on kaksi SO-DIMM-paikkaa; HP ilmoittaa tälle kokoonpanolle
   enimmäismääräksi 24 GB (2 x 12 GB tai 1 x 24 GB). Tarkista nykyinen nopeus ja moduulit
   Tehtävänhallinnasta (Suorituskyky > Muisti) tai skriptin `-AuditOnly`-raportista.
6. **Mittaa ennen ja jälkeen** (esim. CapFrameX tai pelin oma FPS-laskuri). Asetusmuutokset
   tuovat yleensä 0–3 %; suurimmat voitot tulevat muistista, lämpötiloista ja ajureista.
7. Jos verkkokortin asetukset aiheuttavat ongelmia (esim. Wi-Fi pätkii), aja `RESTORE.ps1`:
   verkkokorttiasetukset palautuvat uudelleenkäynnistyksellä.
8. **Taustasovellukset:** skripti estää estolistan sovellukset taustalta (kohta 10i),
   mukaan lukien Xbox/Game Pass -osat, Kuvat, Kamera, Muistio, Laskin, Turvallisuus, Shell,
   Start, Haku, kehykset, koodekit, Quick Assist, työ-Teams ja HP:n OMEN/Hotkey/System
   Event Utility/Diagnostics. Jos jokin näistä tarvitsee taustatoimintoja (esim. Game Bar
   tai Teamsin ilmoitukset), aseta sen kohdalla Asetukset > Sovellukset > Asennetut
   sovellukset > sovellus > ... > Lisäasetukset > Taustasovellusten käyttöoikeudet =
   Power optimized tai Always, tai aja `RESTORE.ps1`. Tarkista samasta valikosta myös
   muut paketoidut sovellukset (esim. Spotify): estä ne, joita et halua taustalle. Valikko
   on vain paketoiduille Store-sovelluksille; Steam ja Discord eivät näy siellä, joten
   estä niiden tausta-ajo sovelluksen omista asetuksista. Käyttämättömät
   käynnistyskohteet: Tehtävänhallinta > Käynnistyssovellukset > Poista käytöstä (jätä
   HP:n pikanäppäimet, oma fan-control sekä ääni- ja verkkopalvelut).
9. **Näytön virkistystaajuus:** skripti asettaa sen automaattisesti suurimpaan tuettuun
   (144 Hz) kiinteäksi (kohta 3b) ja palauttaa aiemman taajuuden `RESTORE.ps1`:llä (5g).
   Tarkista Asetukset > Näyttö > Lisäasetukset > Virkistystaajuus vain, jos peli tai työpöytä
   jää 60 Hz:iin, ja varmista ettei Dynaaminen virkistystaajuus (DRR) ole päällä. Skripti
   tulostaa `NÄYTÖN TAATUUS` -tarkistuksen ja kertoo `[HUOM]`-rivin, jos asetus ei onnistunut.
   **HP Connection Optimizer (HP Sure Connect):** jos se näkyy Asennetut sovellukset
   -listalla, poista se käsin; se voi hidastaa Wi-Fi-yhteyttä ja vaihdella verkkoja
   automaattisesti.
10. **Prosessitavoite (enintään 80):** skripti tulostaa prosessimäärän alussa ja lopussa sekä
    `[OK - VALMIS]`- tai `[HUOM]`-rivin. Se ei tapa käyttäjän ohjelmia. Jos määrä on yli 80,
    käynnistä kone uudelleen ja aja `-AuditOnly`. Jos määrä on yhä yli tavoitteen, poista
    turhat     käynnistyskohteet (Tehtävänhallinta > Käynnistyssovellukset tai Asetukset >
    Sovellukset > Käynnistys) ja sulje turhat taustasovellukset. Jos määrä on yli
    tavoitteen, skripti listaa suurimmat kolmannen osapuolen prosessit (nimi, kappalemäärä,
    muisti), joten näet mitkä ohjelmat vievät paikkoja. RTSS ja Afterburner voivat
    käynnistyä Windowsin mukana omista asetuksistaan (RTSS: Settings > General > Start with
    Windows; harkitse pois päältä, jos et tarvitse overlayta joka käynnistyksellä). Tavoitetta
    voi muuttaa: `-MaxProcesses 70`.

## Tuulettimet ja BIOS: usein kysytyt

- **Miksi MSI Afterburner säätää vain GPU:n tuuletinta?** Kannettavan CPU-/järjestelmätuuletin on
  HP:n firmwaren/EC:n hallinnassa, ei NVIDIA:n. Afterburner käyttää NVIDIA:n rajapintaa eikä näe
  HP:n tuuletinta. HP:n WMI BIOS -rajapintaa käyttävät OMEN Gaming Hub, Ohman ja OmenCore.
- **Helpoin ja suositeltu fan control -sovellus: Ohman** (`github.com/P4R1H/ohman/releases`,
  `Ohman.exe`). Yksi tiedosto, ei asennusta, käyttää HP:n WMI BIOS -rajapintaa ja tukee Victus 15
  -malleja (myös 15-fb3xxx / 8E5F): Auto, Max, Manual ja käyrä erikseen CPU- ja GPU-tuulettimelle.
  Turvatoiminnot: täysi teho, jos CPU ≥ 90 °C, runko ≥ 56 °C tai tuulettimet pysähtyvät; ohjaus
  palautuu BIOSille, kun Ohman suljetaan. Skripti lataa `Ohman.exe`:n ja tarkistaa SHA-256:n.
  Settings > Driver > Install (PawnIO) on valinnainen, allekirjoitettu lisäosa: se antaa tarkan
  CPU-lämpötilan ja tehorajat (8E5F:n ACPI-anturi voi näyttää liian matalaa; tuulettimien
  nopeudet tulevat HP:n WMI-rajapinnasta jo ilman sitä).
  Ohman on kolmannen osapuolen avointa lähdekoodia, ei HP:n virallinen; käytä omalla vastuulla.
  Älä käytä kahta tuuletinohjainta yhtä aikaa (esim. OMEN Gaming Hubin fan control + Ohman).
- **Vaihtoehto: OmenCore** (`github.com/theantipopau/omencore/releases`, `OmenCoreSetup-*.exe`):
  asennusohjelma, laajempi mallitietokanta (8E5F:lle vahvistettu käyrätuki Guided Fan
  Verification -testillä), fan watchdog ja enemmän säätöjä. Raskaampi kuin Ohman.
- **Miksi BIOSissa ei ole XMP/EXPO-valintaa?** HP Victus -kannettavien BIOS on lukittu: XMP-,
  EXPO- eikä muistin taajuus-/ajoitussäätöjä ole. Muisti käy JEDEC-profiililla. Ryzen 5 240 tukee
  DDR5-5600:ta; 8 GB on yksi 8 GB:n SO-DIMM. Toinen 8 GB DDR5-5600 (JEDEC, CL46) -> 16 GB ja
  dual-channel, mikä on tämän koneen suurin yksittäinen parannus. Kaksi SO-DIMM-paikkaa; HP:n
  ilmoittama enimmäismäärä tälle kokoonpanolle on 24 GB. BIOS-päivitykset: HP:n tukisivut.

## Vianetsintä

- Jos skripti tulostaa `[EI ONNISTU]`-rivejä (punaisia tai keltaisia), ne näkyvät myös
  yhteenvedon lopussa kohdassa **EPÄONNISTUNEET KOHDAT**. Myös sovelluksen poisto voi
  epäonnistua, jos sovellus on käytössä tai suojattu; se näkyy silloin samalla listalla. Koko ajon loki on tiedostossa
  `C:\ProgramData\VictusOpt\Backup-<aikaleima>\changes.log`. Lähetä se (tai kopioi
  virherivit), niin syyt saa korjattua.
- Keltaiset `[EI TUETA ]`- ja `[HUOM]`-rivit eivät ole virheitä: esimerkiksi verkkokortin
  ohjain ei salli jotakin virransäästöasetusta, tai tietokone oli akulla eikä tehotilaa /
  NPU:n performance-tilaa muutettu.
- Jos CPU-boostitesti sanoo, ettei boost näytä toimivan: tarkista OMEN Gaming Hubin
  Performance-tila, laturi, lämmöt ja BIOS; käynnistä kone uudelleen ja aja skripti uudelleen
  verkkovirralla. 100–108 % on "osittain" (tavoite n. 116 % = 5.0 GHz).
- Jos Best performance -overlayn kohdalla lukee `[HUOM] ... overlayn AC-arvoista`: perus-
  suunnitelma on voimassa, mutta Windowsin tehotila voi peittää osan arvoista. Aja skripti
  verkkovirralla (AC) uudelleen. Jos `PowerSchemes`-varmuuskopio ei onnistunut, skripti ei
  koske overlayhin lainkaan (turvallinen oletus).
- Jos oma virransuunnitelma ei ilmesty tai tehotila on harmaana: valitse Control Panelissä
  suunnitelmaksi ensin Balanced, aseta Asetukset > Virta ja akku > Tehotila = Best performance,
  ja valitse sitten takaisin HP Victus Ultimate. Skriptin varmuuskopio (`NNN_PowerSchemes.reg`)
  palauttaa kaikki suunnitelmat.

## Vertaillut one-click-optimizerit

Kierroksella käytiin läpi GitHubin one-click-optimizereita ja verrattiin niiden tweakkeja
tähän skriptiin: **WinUtil** (`ChrisTitusTech/winutil`), **Platinum+ / PLATINUM+**
(paikallinen `Platinu`-tiedosto, V9.3), **framecalm**, **GameOptimizerPro**,
**NautilusOptimizer**, **Oneclick**, **PleaseTweakWindows** ja **Project Ronin**.
Vertailu perustuu repositorioiden julkisiin tweak-listoihin; tarkat tweakit vaihtelevat
versioittain. Suurin osa on samoja tweakkeja, jotka tämä skripti teki jo (Delivery
Optimization P2P pois, Edge/Chrome/Brave-politiikat, Spotlight pois, Game Mode/DVR, HAGS,
fullscreen optimizations, telemetria- ja bloat-poistot, palvelu- ja tehtävälistat).

**Tästä kierroksesta hyväksytyt ja lisätyt:**
- valikoiva taustasovellusesto (ks. kohta 10i). Platinum+:ssa taustasovellukset hoidetaan
  karkeammin (`LetAppsRunInBackground=1` ja Kuvat-sovelluksen tausta pois); tässä
  skriptissä estetään vain estolistan turhat sovellukset sovelluskohtaisilla avaimilla ja
  Asetusten käyttöoikeudet pidetään näkyvissä;
- Teams/Chat-kuvake pois (`ChatIcon=3`), hakukorostukset pois
  (`EnableDynamicContentInWSB=0`), laitemetatietojen verkkohaku pois
  (`PreventDeviceMetadataFromNetwork=1` politiikka- ja paikallisessa avaimessa),
  läpinäkyvyys pois (`EnableTransparency=0`);
- virkistystaajuuden tarkistus ja automaattinen asetus suurimpaan tuettuun taajuuteen
  (144 Hz) kiinteäksi Win32-kutsulla;
- `SmsRouter`-palvelu ja kolme turhaa taustatehtävää;
- AC-virran boost-asetukset: minimi 5 %, EPP 25 %, boost Aggressive + politiikka 100 %,
  core parking pois (100 %) -> boost aina käytettävissä, kone viilenee levossa eikä
  parkkeeraus aiheuta mikronykimistä.

**Kierros 6 (uusin silmin):**
- näyttö 144 Hz: kiinteä suurin tuettu virkistystaajuus Win32 `ChangeDisplaySettingsEx`
  -kutsulla, `CDS_TEST`-varmistus ja palautus RESTORE:ssa (5g); DRR:ää ei kytketä erikseen,
  koska tuettua julkista kytkintä ei ole;
- palvelut 42 -> 79 ja 7 per-user-palvelumallia (CDP/OneSync/Contact/UserData/BcastDVR/
  Messaging; ilmoitukset, Bluetooth, leikepöytä, kuvakaappaus ja tulostus säilyvät);
- tehtävät 36 -> 43 (Workplace Join, SettingSync, Speech, Family Safety);
- virransuunnitelma: mukautuva kirkkaus pois AC/DC, USB 3 -linkin virransäästö pois AC:lla
  (akulla kohtalainen), overlay kirjoitetaan alias edellä + suora GUID -varakirjoitus ja
  rekisterivarmistus, aktiivinen suunnitelma aktivoidaan muutoksen jälkeen;
- taustasovellusesto 87 pakettiin (Cortana, Print 3D) ja HP Connection Optimizer
  (HP Sure Connect) -muistutus.

**Hylätyt (eivät tule skriptiin):**
- **Platinum+/PLATINUM+ (`Platinu`):** `bcdedit`-ajastinkikat (HPET, dynamictick,
  useplatformclock), Defenderin ja Windows Updaten sammutus, timer resolution 0.5 ms,
  Spectre-suojan esto, MSI-X/MSI-tila, WSH:n esto, Store-päivitysten esto ym. Nämä
  heikentävät tietoturvaa, rikkovat päivitykset tai eivät perustu nykyiseen Windows 11:een.
- **WinUtil ja muut vastaavat tweak-listat:** tyypillisiä hylättyjä tweakkeja ovat
  IPv6/Teredo-off, QoS 20 %, ajurien poissulkeminen Windows Updatesta, WPBT/FTH-off,
  TdrDelay, MPO-off ja prosessien Realtime-prioriteetit. Kaikkia ei ole jokaisessa
  työkalussa; tarkka sisältö kannattaa katsoa työkalun omasta tweak-listasta.
- **Mikään näistä ei ole skriptissä oletuksena.** Jos haluat kokeilla jotain hylättyä,
  tee se erikseen ja varmuuskopioi ensin; `RESTORE.ps1` ei palauta käsin tehtyjä muutoksia.

## Tarkistukset

Skripti on tarkistettu PowerShellin jäsentimellä (0 virhettä), PSScriptAnalyzerilla
(0 virhettä; vain tyylihuomautuksia) ja **426 testitarkistuksella** skriptissä
`Test-Optimize-Victus.ps1` (testattu PowerShell 7.7.1:llä; suunniteltu toimimaan myös
Windows PowerShell 5.1:ssä; ei muuta konetta).
Testit kattavat:
- power-asetusten luku ja kirjoitus rekisterin kautta (myös piilotetut boost-asetukset),
  idempotenssi, tukemattomat asetukset, ristiriidat ja `-AuditOnly`;
- Best performance -overlayn AC-arvot (`Set-PowerOverlayAcValue`: vaihto, jo voimassa,
  alias `OVERLAY_SCHEME_MAX` ensin, suora GUID -varakirjoitus, täysi epäonnistuminen) sekä
  vanhojen arvojen tallennus RESTORE:a varten;
- näytön virkistystaajuus (`Get-DisplayMaxRateTarget`: 60 -> 144, jo maksimissa, tyhjä lista,
  ei koskaan nykyistä pienempi, järjestämätön lista; `Initialize-DisplayModeApi`-C#-kääntö;
  `Set-DisplayMaxRefreshRate -WhatIfOnly`-tulosobjekti) ja RESTORE:n 5g-osio
  (`VictusOptRestore.Display`, `Apply('\\.\DISPLAY1', 60)`, ei `Start-Service`-kutsua
  käyttäjäpalvelumallille);
- per-user-palvelumallit (`Set-UserServiceTemplate`: Start 3 -> 4, RESTORE-kirjaus
  `WasRunning=false`, jo 4 ei kirjoita, puuttuva malli ohitetaan, `-AuditOnly` ei kirjoita);
- DirectX/GpuPreference-yhdistely (`Merge-KeyValueString`, `Set-DxPreferencePair`;
  muiden parien säilytys, idempotenssi, täysi exe-polku);
- AC/DC-tunnistus (`Test-OnAc`: PowerOnline, Win32_Battery-tilat 1-11, virhetilanteet);
- arvotason varmuuskopiointi (`Add-ValueRestore`: duplikaatit, vanha arvo, uusi arvo);
- Modern Standby -tunnistus (EN/FI, S0 vain saatavilla-kappaleessa, CsEnabled-fallback);
- CPU-boostitestin raja-arvot (116 % OK, 104 % osittain, 95 % ei, ei mittaria, CIM-virhe,
  AuditOnly) ja C#-latauksen kääntö;
- bloat-tunnistus (HP/OMEN-säännöt, YourPhone/DevHome/Journal, Alarms/Family/CrossDevice/
  Copilot-lisäosat, AI Hub, M365 Companions, PC Manager, Widgets-paketit, Whiteboard,
  Network Speed Test, Bing Translator/Travel, 3D Builder, HP AI Experience Center, HP
  Desktop Support Utilities, HP Easy Clean, HP File Viewer, HP Registration, HP Connected
  Photo; säilytettävät sovellukset kuten Store, Xbox Identity Provider, Quick Assist,
  työ-Teams (MSTeams), HP:n pikanäppäimet, System Event Utility ja HP PC Hardware
  Diagnostics; vanha kuluttaja-Teams poistetaan);
- HP:n telemetriapalveluiden tunnistus ja poisto (`Select-HpTelemetryServices`: Touchpoint/
  Insights Analytics, HP Insights -agentti ja legacy-nimet `HPInsightsAgent`/
  `HPInsightsAnalytics` pois; HSA-/OMEN-palvelut, Windows-palvelut ja duplikaatit eivät)
  sekä silmukka `Set-ServiceStart`in läpi mokitulla `Get-Service`llä (Start=4,
  pysäytys, RESTORE-kirjaus, HSA/Spooler koskematta);
- taustasovellukset (`Get-BackgroundAppDenyList`: 87 uniikkia paketin perhenimeä,
  tunnetut bloat-sovellukset, Xbox/Game Pass -osat, Kuvat, Kamera, Muistio, Laskin,
  SecHealthUI, Quick Assist, MSTeams, Shell/Start/Haku, kehyspaketit, koodekit ja HP:n
  OMEN/Hotkey/System Event Utility/Diagnostics mukana; Store, App Installer, Snipping
  Tool, Paint ja Terminaali eivät listalla; `Test-BackgroundAppDenied`: tarkka osuma,
  `!App`-pääte, kirjainkoko, HP:n mainossovellukset `Test-HpBloatApp`-säännöllä, pyydetyt
  HP-sovellukset estetään, Store/App Installer eivät, tyhjät/nullit;
  `Select-BackgroundAppEntries`: objektit, merkkijonot,
  duplikaatit, tyhjät/nullit; `Set-BackgroundAppState`: estolistan sovellukset saavat
  `Disabled=1` + `DisabledByUser=1`, aiemmin estetty ei-estolistan sovellus palautetaan
  `0/0`, käyttäjän itse estämä ei-estolistan sovellus säilyy ilman `-ResetNonDenied`-lippua
  ja toinen ajo ei palauta sitä, `-ResetNonDenied` palauttaa vain kertaalleen, jo sallittuun
  ei kirjoiteta, `!App`-duplikaatti ei kirjoita kahdesti, puuttuvat estolistan avaimet
  luodaan `-EnsureDenyKeys`-lipulla, tyhjä lista ja puuttuva juuri) sekä
  `HttpAcceptLanguageOptOut=1`;
- Ohman-latauksen turvatarkistus (`Select-OhmanAsset`: oikea nimi, virallinen GitHub-URL,
  SHA-256-tiiviste, null-safe; `Get-FileSha256Hex`: tunnettu "abc"-testivektori);
- Brave-asennuksen turvatarkistus (`Test-BraveInstalled`: kolme asennuspolkua mokitulla
  `Test-Path`-funktiolla (tulos ei riipu siitä, onko Brave oikeasti asennettu), "Brave"- ja
  "Brave Browser" -uninstall-merkinnät, Nightly tai muu vastaava ei kelpaa; tyhjät/nullit
  ohitetaan; `Test-BraveInstallerSignature`: voimassa oleva Brave Software -allekirjoitus
  hyväksytään, väärä allekirjoittaja, ei-voimassa oleva tila ja virhetilanne hylätään) ja
  prosessitavoite (`Get-ProcessLimitStatus`: 52/80 OK, tasan 80 OK, 81/80 yli yhdellä,
  oma raja 85 → 91 yli kuudella, null-turva, virheellinen raja palautuu 80:een;
  `Get-ThirdPartyProcessSummary`: Microsoft- ja tuntemattoman yrityksen prosessit pois,
  nimen mukaan ryhmittely ja muistin mukainen järjestys, tyhjä tulos → teksti, oikea
  prosessilista palauttaa ei-tyhjän merkkijonon);
- verkkokorttiasetusten valintalogiikka, RESTORE.ps1:n generointi ja jäsennys, mukaan
  lukien `.reg`-importtien syvyysjärjestys (yläavain ennen aliavainta), arvotason palautus
  (2b) ja overlayn palautus (5f);
- staattiset sopimukset: ei ylikellotusta (ei `bcdedit /set`, ei `nvidia-smi`-lukituksia,
  ei TdrDelay-kirjoitusta), ei yli 100 %:n prosenttiarvoja ("150 %" ei ole asetus),
  AC-minimi 5 % / DC 5 %, EPP 25 %, SystemResponsiveness 10, ei `LetAppsRunInBackground`-
  politiikkaa (ei arvoa eikä ForceDeny-listaa; vanha arvo poistetaan `-Remove`lla),
  suojatut palvelut ja tehtävät
  (Defender, palomuuri, Windows Update, BitLocker, Event Log, Xbox, TRIM) eivät ole
  poistolistalla, SvcHost-raja vain 8 GB:n koneille, 8.3-nimet, RTX-asetukset, ei koko
  `Control`-avaimen varmuuskopiota eikä varmuuskopiota salaisuuspolkujen yläavaimista,
  CRLF + UTF-8 BOM; Brave asennetaan vain puuttuessa (winget `Brave.Brave` tai virallinen
  GitHub-lataus PE- ja Brave Software -allekirjoitustarkistuksella, `/silent /install`,
  ei automaattista käynnistystä, Brave-politiikat), Brave/Afterburner/RTSS/Adrenalin/Ohman
  -asennukset yhä mukana, NPU/CPU/GPU-optimoinnit yhä mukana, prosessitavoite
  (`-MaxProcesses 80`, `Get-ProcessLimitStatus` alussa ja lopussa, yli tavoitteen myös
  kolmannen osapuolen prosessilista, ei käyttäjäsovellusten tappamista) ja oletusselainta
  ei vaihdeta;
- AC-boost ja core parking: boost-tila Aggressive + politiikka 100 % + EPP 25 % AC:lla,
  core parking 100 % AC:lla (pois) ja 10 % akulla (ei 100 % akulla, ei 10 % AC:lla;
  myös overlay 100 %), arvon tarkistus (`$chkMin`, `$chkEpp`, `$chkCp`) ja varoitukset
  (min 5 %, EPP yli 35 %, core parking AC alle 100 %); 79 palvelua (myös `SmsRouter`,
  `WinRM`, `MSDTC`, `SSDPSRV`, `WwanSvc`, `spectrum`; `DsmSvc` ja suojatut palvelut eivät
  listalla), 7 per-user-palvelumallia (ilmoitus-, Bluetooth-, leikepöytä-, sieppaus- ja
  tulostusmallit eivät listalla) ja 43 tehtävää (myös `Device Setup\Metadata Refresh`,
  `Diagnosis\Scheduled`, `WDI\ResolutionHost`, Workplace Join, SettingSync, Speech,
  Family Safety), NVIDIA NvTm -tehtävien
  lisäysfunktio (`Add-NvidiaTelemetryTasks`: vain NvTmRep/NvTmMon/NvTmCR, ei
  NvProfileUpdater/SelfUpdate, ei duplikaatteja), HP-telemetriapalveluiden valinta
  (`Select-HpTelemetryServices`), esteettömyyspikakuvakkeiden arvot (506/122/58),
  AI-/inventaario-/terveys-/käyttötietopalvelut (`WSAIFabricSvc`, `InventorySvc`, `whesvc`,
  `wuqisvc`, `Tzautoupdate`, `SensrSvc`, `WpcMonSvc`), WER pois, OneSettings-politiikka,
  syötteen/puheen keruu pois, Start-suositukset pois, selainten esilataus pois ja
  prefetch/superfetch pois;
- uusi kierros: hiiren kiihdytys pois, HAGS (`HwSchMode=2`), Privacy & security -kytkimet,
  `system.cpl`-visuaalitehosteet, `PrintNotify`, XMP/EXPO-ohjeet ja Ohman-latauksen
  SHA-256/PE-tarkistus (ei automaattista käynnistystä);
- valikoiva taustasovellusesto: globaali kytkin salliva (`GlobalUserDisabled=0`,
  `BackgroundAppGlobalToggle=1`), ei mitään kaikki estävää asetusta jäljellä, vanha
  `LetAppsRunInBackground` poistetaan `-Remove`lla eikä uutta politiikkaa (eikä ForceDeny-
  listaa) kirjoiteta, joten Asetusten Taustasovellusten käyttöoikeudet pysyvät näkyvissä;
  vanhan kaikki estävän tilan tunnistus (`$bgaLegacy`) ja siihen sidottu kertaluonteinen
  palautus (`-ResetNonDenied`, `Disabled=0` / `DisabledByUser=0`), käyttäjän omien
  valintojen säilyminen seuraavilla ajoilla ja `-EnsureDenyKeys`;
- uudet turvalliset tweakit: `ChatIcon=3`, `EnableDynamicContentInWSB=0`,
  `PreventDeviceMetadataFromNetwork=1` (politiikka + paikallinen avain),
  `EnableTransparency=0` ja virkistystaajuuden tarkistus (`CurrentRefreshRate` /
  `MaxRefreshRate`, `NÄYTÖN TAATUUS`, automaattinen asetus kohta 3b);
- kierros 6: 144 Hz -näyttöosio (`EnumDisplaySettingsW`, `ChangeDisplaySettingsExW`,
  `CDS_TEST`, `CDS_UPDATEREGISTRY`, `Set-DisplayMaxRefreshRate`, RESTORE 5g:n C#-kääntö,
  lomitettujen tilojen ohitus `DM_INTERLACED`-bitillä 0x2, orientaation ja
  skaalauksen säilytys, virhetilan käsintyömerkintä), mukautuva
  kirkkaus pois AC/DC, USB 3 -linkin virransäästö AC 0 / DC 2, overlay alias ensin ja
  `/setactive` muutoksen jälkeen, Cortana ja Print 3D estolistalla, HP Connection
  Optimizer -muistutus, DsmSvc-päätös ja palveluiden/tehtävien uudet määrät;
- `Test-HpBloatApp` suojaa OMEN Gaming Hubin, HP Hotkey -sovelluksen, System Event
  Utilityn ja HP PC Hardware Diagnosticsin debloatilta (poistolta); taustasovellusestossa
  ne estetään erikseen nimellä estolistassa;
- Wi-Fi ja verkko: `Get-NicAdvancedTarget` laittaa pois myös `*SelectiveSuspend`,
  `*uAPSD` ja `*DeviceSleepOnDisconnect` (ja tunnistaa WMM Power Save / valikoiva
  keskeytys -nimet), jättää moniarvoiset (MIMO Power Save) ennalleen, virtasuunnitelman
  Wi-Fi:n virransäästö on 0/0 (AC/DC), TCP-autotuning asetetaan normaaliksi eikä DNS:ään
  kirjoiteta mitään.

**Skriptiä ei ole ajettu oikeassa Windowsissa** tässä kehitysympäristössä, eikä käyttäjän
koneesta ole `changes.log`-tiedostoa. Siksi ensimmäinen ajo kannattaa tehdä
`-AuditOnly`-lipulla ja katsoa tuloste läpi. Verkkokorttien NetAdapter-asetukset (EEE,
Interrupt Moderation, RSS) ja WMI-virransäästö ovat laitekohtaisia: jos jokin kohta ei tue
asetusta, skripti kertoo siitä eikä kaada konetta. Testien mokit eivät korvaa oikeaa ajoa:
esimerkiksi overlayn kirjoitus, per-user-palvelumallien vaikutus seuraavassa kirjautumisessa,
näytön 144 Hz:n asetus (`ChangeDisplaySettingsEx`) ja CPU-boostin mittaus on varmistettava
oikealla Victus-koneella skriptin `TARKISTUS`-, `[PÄIVITETTY]`- ja boost-testiriveiltä.

## Vanha Nightblade X2 -skripti (säilytetty)

Vanhan koneen tiedostot ovat tallessa: `Optimize-NightbladeX2.ps1`, `NightbladeOpt-v2.ps1`
ja `Platinu`. Tärkeimmät komennot vanhalle koneelle:

```powershell
.\Optimize-NightbladeX2.ps1 -AuditOnly          # vain tarkistus
.\Optimize-NightbladeX2.ps1                     # normaali ajo
.\Optimize-NightbladeX2.ps1 -Calm -TrimTasks -TrimServices   # jos idle-CPU nousi
& "$env:ProgramData\NightbladeOpt\Backup-<aikaleima>\RESTORE.ps1"   # palautus
```
