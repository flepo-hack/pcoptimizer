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
```

Jos PowerShell ei anna ajaa skriptiä: `powershell -ExecutionPolicy Bypass -File .\Optimize-Victus.ps1`

## Liput

| Lippu | Vaikutus |
|---|---|
| `-AuditOnly` | vain tarkistus: tulostaa mitä tekisi, ei muuta mitään |
| `-SkipApps` | älä asenna MSI Afterburneria, RTSS:ää tai AMD Adrenalinia |
| `-SkipDebloat` | älä poista esiasennettuja turhaohjelmia |
| `-KeepServices` | älä poista palveluita (WSearch, SysMain, telemetria...) |
| `-KeepTasks` | älä poista ajastettuja taustatehtäviä |
| `-KeepVbs` | jätä VBS / muistin eheys (Core Isolation) päälle (oletus: pois) |
| `-KeepOneDrive` | älä poista OneDrivea (oletus: poistetaan) |
| `-DisableHibernate` | hibernaatio pois (vapauttaa hiberfil.sys-tiedoston tilan) |
| `-DefenderExclusion 'D:\Games'` | yksi pelikansio Defenderin skannauksen ulkopuolelle |
| `-BoostGameExe 'cs2.exe'` | yhden pelin prioriteetti High (ei Realtime) |
| `-NoRestorePoint` | älä luo Windowsin palautuspistettä |

## Mitä oletusajo tekee

1. **Varmuuskopio + palautus.** Muutettavat rekisteriavaimet viedään `.reg`-tiedostoina,
   ajastetut tehtävät `.xml`-tiedostoina, ja kansioon syntyy `RESTORE.ps1`, `changes.log`
   ja tarvittaessa `removed-apps.txt` (kansio `C:\ProgramData\VictusOpt\Backup-<aikaleima>`).
2. **Oma virransuunnitelma "HP Victus Ultimate"** (kopio High Performancesta):
   - Verkkovirralla (AC): prosessori 5–100 %, Aggressive boost, ytimien parkkeeraus pois,
     jäähdytys aktiivinen, PCIe-ASPM pois, kiintolevy ei sammu, USB-valikoiva keskeytys pois,
     näyttö 10 min, lepo 30 min, langaton maksimiteho.
   - Akulla (DC): prosessori 5–100 %, Efficient Aggressive boost, 10 % ytimistä parkkiin,
     passiivinen jäähdytys, ASPM L1, levy 20 min, USB-keskeytys sallittu, näyttö 5 min,
     lepo 15 min, langaton säästö.
   - Windows 11:n **tehotila** asetetaan AC:lla tilaan **Best performance** Windowsin omalla
     `PowerSetActiveOverlayScheme`-kutsulla. Akulla tehotilaa ei muuteta; jos skripti ajetaan
     akulla, tämä kohta ohitetaan ja siitä kerrotaan.
3. **MMCSS ja ajoitus:** `SystemResponsiveness = 10` (ei 0), `NetworkThrottlingIndex` pois,
   Games-tehtävälle GPU-prioriteetti 8, Priority 6, High-prioriteetti,
   `Win32PrioritySeparation = 38` (Programs).
4. **Pelitila ja suorituskyky:** Game Mode päälle, Game DVR / taustatallennus pois,
   Fullscreen Optimizations pois koko koneelta (`HKCU\System\GameConfigStore`), HAGS päälle
   (`HwSchMode=2`). **VBS / muistin eheys (Core Isolation) sammutetaan oletuksena**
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
     Edge ja Chrome eivät jää taustalle eivätkä käynnisty etukäteen (selainten omat
     politiikat). Game Mode lykkää taustatyötä pelin aikana.
   - **SSD TRIM:** varmistetaan `DisableDeleteNotify = 0` ja `fsutil behavior set DisableDeleteNotify 0`,
     ja ajastettu TRIM-tehtävä (`\Microsoft\Windows\Defrag\ScheduledDefrag`) pidetään päällä.
   - Muistin pakkaus ja sivutiedosto tarkistetaan; rikkinäinen sivutiedosto korjataan
     automaattiseksi (ei koskaan poisteta).
6. **Verkko ja hiiri:**
   - TCP: `TcpAckFrequency=1`, `TCPNoDelay=1` jokaiselle liitännälle ja TCP-heuristiikka pois
     (`netsh int tcp set heuristics disabled`). DNS:ään ei kosketa.
   - Verkkokortit (NetAdapter-cmdletit, fyysiset kortit): virransäästö pois päältä
     (Energy Efficient Ethernet / Green Ethernet / Gigabit Lite / Packet Coalescing /
     Power Saving Mode, kun kortti tukee 0/1-asetusta), keskeytysten moderointi pois
     (`*InterruptModeration=0`), Receive Side Scaling päälle (`*RSS=1`) ja
     "Salli tietokoneen sammua virran säästämiseksi" pois (WMI `MSPower_DeviceEnable`).
     Asetukset kirjoitetaan ajurin rekisteriarvoina, joten ne toimivat suomenkielisessä
     Windowsissa; ne tulevat voimaan uudelleenkäynnistyksellä.
   - Hiiren kiihdytys pois (vain HKCU).
7. **Mainokset, telemetria, ehdotukset, Widgets/Copilot/Spotlight-politiikat** pois
   (myös `AllowNewsAndInterests=0`, vanhat DataCollection/CEIP-avaimet, Search-suggestiot pois,
   Resurssienhallinnan mainokset pois). Lisäksi käynnistysviive pois (`StartupDelayInMSec=0`),
   valikkoviive pois (`MenuShowDelay=0`), NTFS:n viimeisen käyttöajan päivitys pois
   (`NtfsDisableLastAccessUpdate=1`) ja Teams/Chat-sovelluksen automaattinen asennus pois.
8. **Esiasennetut turhaohjelmat ja OneDrive** pois. Turhaohjelmat: McAfee/Norton-kokeilut,
   HP-mainosohjelmat, some, uutiset, pelit, Elokuvat ja TV -sovellus sekä vanha
   Sähköposti/Kalenteri. **OneDrive poistetaan oletuksena** (virallinen
   `OneDriveSetup.exe /uninstall`, Store-paketti `Microsoft.OneDriveSync` jos on, sekä
   `DisableFileSyncNGSC=1` ja vanha käynnistysmerkintä; henkilökohtaisia tiedostoja ja
   OneDrive-kansiota ei poisteta). `-KeepOneDrive` säilyttää OneDriven.
   **OMEN Gaming Hub, Xbox/Game Pass -osat, Store, kuvat, laskin ja muistio jäävät.**
9. **Palvelut ja ajastetut tehtävät:** kevyt, valikoitu lista (DiagTrack, dmwappushservice,
   MapsBroker, RetailDemo, Fax, WMPNetworkSvc, RemoteRegistry, SysMain, WSearch; 10 turhaa
   taustatehtävää). **Defender, palomuuri, Windows Update, BitLocker, Event Log, Xbox-palvelut
   ja TRIM-tehtävä jäävät ennalleen.** HUOM: `WSearch` pois päältä tarkoittaa, ettei
   Explorerin tiedostohaku löydä tiedostoja; palauta `RESTORE.ps1`:llä tai käytä `-KeepServices`.
10. **Asennukset:**
    - **MSI Afterburner** + **RTSS** (FPS-näyttö) wingetillä (`Guru3D.Afterburner`,
      `Guru3D.RTSS`). Asennus on hiljainen; jos winget ei ole käytettävissä, skripti kertoo
      sen eikä valehtele onnistumisesta.
    - **AMD Software: Adrenalin Edition** AMD:n virallisella Auto-Detect-asennusohjelmalla
      (linkki haetaan AMD:n tukisivulta, tarkistetaan että se on aidolta AMD-osoitteelta,
      kelvollinen ohjelmatiedosto ja AMD:n digitaalisesti allekirjoittama, ja asennusohjelma
      ajetaan näkyvissä ikkunassa). Jos tämä ei onnistu, skripti antaa linkin ja HP:n
      OEM-ohjeen. Asennetuksi katsotaan vasta Adrenalin-ohjauspaneeli, ei pelkkä ajuri.
    - Akku-ohjaimet ja HP:n OMEN Gaming Hub -toiminnot (suorituskykytilat) eivät asennu
      tästä skriptistä; OMEN Gaming Hub on yleensä valmiina koneessa.
11. **Turvaverkko:** peruu aiempien "optimizer"-skriptien haitalliset jäljet
    (SystemResponsiveness 0/20, rikottu TRIM, poistettu muistin pakkaus, disabloitu HAGS,
    rikkinäinen sivutiedosto, poistettu kirjoitusvälimuistin tyhjennys ym.).
12. **Yhteenveto** laskee oikeat luvut (muutetut, epäonnistuneet, ohitetut) ja kertoo
    palautusskriptin polun. Lopuksi suositus uudelleenkäynnistyksestä.

## Mitä skripti EI tee (tarkoituksella)

- **Ei aseta `SystemResponsiveness = 0`.** Microsoftin mukaan arvot alle 10 ja yli 100
  rajataan arvoon 20, joten 0 ei edes toimi. Arvo 10 jättää taustalle 10 % ja antaa MMCSS:lle
  enemmän aikaa. (Lähde: Microsoft Learn, Multimedia Class Scheduler Service.)
- Ei poista Defenderiä, palomuuria, UAC:ta, Windows Updatea eikä BitLockeria. Ei estä
  päivityksiä eikä ajureiden päivitystä. `-DefenderExclusion` sulkee vain yhden kansion
  skannauksesta, ja Defender jää päälle.
- Ei poista sivutiedostoa (pagefile) eikä muistin pakkausta: 8 GB RAM tarvitsee ne.
- **VBS / muistin eheys (Core Isolation) sammutetaan oletuksena** (`-KeepVbs` säilyttää). Tämä
  heikentää tietoturvaa ja vaatii uudelleenkäynnistyksen. Skripti ei koske Credential Guardiin,
  Kernel Shadow Stackiin eikä bcdedit-hypervisorasetuksiin (`hypervisorlaunchtype`). Jos
  Credential Guard on päällä, VBS:ää ei sammuteta lainkaan. Jos DeviceGuard on UEFI-lukittu
  (`Locked=1`), skripti poistaa lukon rekisteristä ja varoittaa; jos valitsin jää silti päälle,
  sammuta se Windowsin tietoturvasta (Ydinten eristys) tai BIOSin Secure Boot -asetuksesta.
- Ei ylikellota GPU:ta, ei lukitse kelloja eikä pakota tehorajaa. Kannettavan VBIOS ja HP:n
  firmware hallitsevat niitä; Afterburnerilla voi säätää käsin omalla vastuulla.
- Ei koske bcdedit-ajastimiin (HPET, dynamictick, useplatformclock), ei disabloi MPO:ta, ei
  muuta DNS:ää eikä nosta audiodg.exe:n MMCSS-prioriteettia.
- Ei koske moniarvoisiin verkkokorttiasetuksiin (nopeus, kanava, lähetysteho) eikä
  offload-asetuksiin; vain selkeät virransäästö- ja viiveasetukset (0/1) sekä RSS.
- Ei kirjoita rekisteriin kuolleita "GPU-teho" -avaimia (TdrDelay, TdrLevel, MSI-tila,
  NVTweak, HwSch_QueueDepth...).
- Ei tee BIOS-alivoltusta (Curve Optimizer) eikä lisää RAM:ia: ne tehdään käsin.
- Ei tee Windows-, ajuri- eikä BIOS-päivityksiä.
- Ei poista McAfee/Norton-kokeiluja automaattisesti (Win32-turvaohjelmat skripti tunnistaa ja
  käskee poistaa Asetuksista) eikä poista käyttäjän henkilökohtaisia tiedostoja.

## Palautus

`RESTORE.ps1` palauttaa `.reg`-varmuuskopiot (myös VBS/muistin eheys, Fullscreen
Optimizations ja OneDrive-politiikka), poistaa arvot joita ei ollut ennen skriptiä,
käynnistää aiemmin käynnissä olleet palvelut, ottaa ajastetut tehtävät takaisin päälle,
vaihtaa vanhan virransuunnitelman takaisin ja poistaa luodun suunnitelman, palauttaa
Windows 11 -tehotilan, muistin pakkauksen, hibernaation, Defenderin poikkeuksen sekä
verkkokorttien advanced-asetukset, virransäästön ja TCP-heuristiikan (viimeiset vaativat
käynnistyksen uudelleen).

- **Aja `RESTORE.ps1` verkkovirralla (AC).** Windowsin tehotila on eri verkkovirralle ja
  akulle; palautus osuu siihen tilaan, joka on käytössä palautushetkellä.
- Jos skripti ajettiin useamman kerran, palautus muistaa ensimmäisen ajon alkuperäisen
  virransuunnitelman (`C:\ProgramData\VictusOpt\plan-state.txt`) ja poistaa luodun
  "HP Victus Ultimate" -suunnitelman.
- Poistetut Appx-sovellukset ja OneDrive eivät palaudu automaattisesti (ks. `removed-apps.txt`);
  OneDrive asennetaan tarvittaessa uudelleen osoitteesta onedrive.live.com. VBS/muistin eheys
  palautuu `.reg`-varmuuskopiosta vasta uudelleenkäynnistyksen jälkeen.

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
3. Tarkista **AMD Software: Adrenalin Edition** (jos Auto-Detect ei asentanut, aja se AMD:n
   sivulta tai HP:n tukisivuston OEM-versio). Ajurit kannattaa päivittää NVIDIA Appilla ja
   HP:n sivuilta.
4. **MSI Afterburner:** käytä oman harkinnan mukaan (esim. undervolt tai tuuletinprofiili).
   Älä väläytä VBIOS:ää. RTSS näyttää FPS:n peleissä.
5. **Muisti:** 8 GB DDR5 on tälle koneelle vähän. Jos koneessa on yksi 8 GB SO-DIMM ja vapaa
   paikka, toinen 8 GB samanlainen SO-DIMM antaa 16 GB ja dual channel -moodin. Tarkista
   paikat HP:n huoltomanuaalista ennen ostoa.
6. **Mittaa ennen ja jälkeen** (esim. CapFrameX tai pelin oma FPS-laskuri). Asetusmuutokset
   tuovat yleensä 0–3 %; suurimmat voitot tulevat muistista, lämpötiloista ja ajureista.
7. Jos verkkokortin asetukset aiheuttavat ongelmia (esim. Wi-Fi pätkii), aja `RESTORE.ps1`:
   verkkokorttiasetukset palautuvat uudelleenkäynnistyksellä.

## Tarkistukset

Skripti on tarkistettu kehityksen aikana PowerShellin jäsentimellä (0 virhettä),
PSScriptAnalyzerilla (ei virheitä; vain tyylihuomautuksia) ja yksikkötesteillä
(powercfg-tulosteen luku suomeksi ja englanniksi, rekisteriapurit, bloat-tunnistus,
verkkokorttiasetusten valintalogiikka, RESTORE.ps1:n generointi ja jäsennys, C#-lisäosien
kääntö). **Skriptiä ei ole ajettu oikeassa Windowsissa** tässä ympäristössä; siksi ensimmäinen
aio kannattaa tehdä `-AuditOnly`-lipulla ja katsoa tuloste läpi. Verkkokorttien
NetAdapter-asetukset (EEE, Interrupt Moderation, RSS) ja WMI-virransäästö ovat
laitekohtaisia: jos jokin kohta ei tue asetusta, skripti kertoo siitä eikä kaada konetta.

## Vanha Nightblade X2 -skripti (säilytetty)

Vanhan koneen tiedostot ovat tallessa: `Optimize-NightbladeX2.ps1`, `NightbladeOpt-v2.ps1`
ja `Platinu`. Tärkeimmät komennot vanhalle koneelle:

```powershell
.\Optimize-NightbladeX2.ps1 -AuditOnly          # vain tarkistus
.\Optimize-NightbladeX2.ps1                     # normaali ajo
.\Optimize-NightbladeX2.ps1 -Calm -TrimTasks -TrimServices   # jos idle-CPU nousi
& "$env:ProgramData\NightbladeOpt\Backup-<aikaleima>\RESTORE.ps1"   # palautus
```
