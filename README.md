# pcoptimizer

Mun setuppi: **MSI Nightblade X2** | **Intel i5-6400** (Skylake 4C/4T) | **GTX 970 4 GB**
| 16 GB RAM | Kingston A400 240 GB (C:) | Seagate 2 TB SSD | Windows 10 + **AtlasOS**

## Käyttö

Aja **PowerShellissa järjestelmänvalvojana**, **OMALLA TILILLÄSI**:

```powershell
# 1. ensin vain tarkistus - ei muuta mitään. Lue kohta 1b: kuka syö CPU:ta?
.\Optimize-NightbladeX2.ps1 -AuditOnly

# 2. normaali ajo
.\Optimize-NightbladeX2.ps1

# 3. jos CPU% nousi etkä halua sitä
.\Optimize-NightbladeX2.ps1 -Calm -TrimTasks -TrimServices

# 4. SUOSITUS: viileämpi GPU lähes ilman FPS-menetystä
.\Optimize-NightbladeX2.ps1 -GpuPowerLimit 85

# 5. jos "muistin eheys" (VBS) on päällä - se maksaa i5-6400:lla oikeasti
.\Optimize-NightbladeX2.ps1 -DisableVbs

# palautus
& "$env:ProgramData\NightbladeOpt\Backup-<aikaleimme>\RESTORE.ps1"
```

## Liput

| Lipu | Vaikutus |
|---|---|
| `-AuditOnly` | vain tarkistus, ei muuta mitään |
| `-Calm` | **palauttaa ne asetukset jotka nostavat idle-CPU:aa** |
| `-TrimTasks` | **poistaa turhat ajastetut tehtävät** (yleisin idle-CPU-syöjä) |
| `-TrimServices` | poistaa turhat palvelut + WSearch |
| `-Inventory` | laaja vain-luku-raportti (käynnistys, ajurit, tehtävät, logit) |
| `-GpuPowerLimit 85` | GPU:n tehorajoitus: -8...-15 C, -0...-4 % FPS |
| `-ResetGpu` / `-GpuCoreClock` / `-GpuMemClock` | GPU:n kellot |
| `-DisableVbs` | VBS / muistin eheys pois (kysyy ensin) |
| `-DefenderExclusion 'D:\Games'` | **ei poista Defenderia**, vain sulkee yhden kansion skannauksesta |
| `-AudioBoost` | nostaa äänen prioriteetin (aiheuttaa audiodg.pyörän → CPU) |
| `-SkipCpuTrace` / `-SkipHeatAudit` | älä tee idle-CPU- / lämpömittausta |
| `-BoostGameExe cs2.exe` | yhden pelin prioriteetti (ei Realtime) |
| `-FixDriveNag` / `-MpoFix` / `-NetworkTuning` / `-Experimental` | lisäkokeilut |

## "CPU% kasvoi" - kolme syytä, ei yksi

1. **`SystemResponsiveness = 0`** - Windows ei enää jätä 20 % varaa. *Tämä on
   oikea asetus*: peli saa nyt koko neljä ydintä. Sama työ näyttää isommalta.
   Takaisin: `-MinCpuPercent 20`.
2. **`PowerThrottlingOff = 1`** - taustasovellukset eivät enää hidastu. Kauppa:
   tasaisempi etualan suorituskyky, korkeampi idle-kuorma. Takaisin: `-Calm`.
3. **`audiodg.exe` kiertää** - Windows pitää äänen tarkoituksella normaalissa
   luokassa. Nostaminen vie 4C/4T:llä yhden ytimen neljästä. Oletuksena EI
   nosteta. Lue kohta 1b:stä mikä prosessi oikeasti syö.

Oikea syy usein on **`WSearch`** tai **ajastetut tehtävät**, ei rekisteri.
Skripti mittaa idle-CPU%:n ennen ja jälkeen ja listaa syöjät nimeltä + PID.

## Salaisuudet

- `Set-Reg` **kieltää** kirjoittamasta 20 salaisuuspolkua (HKLM\SAM, SECURITY,
  LSA, Credentials, Vault, DPAPI, Cryptography, WDigest, verkkotunnusavaimet...).
- `Backup-RegKey` **kieltää** niiden viemisen levylle. Testattu: 26/26.
- Loki maskkaa pitkät heksa-/base64-sarjat.
- Varmuuskopio vain muutetut avaimet + kansiosta ACL pois (Admini + SYSTEM).
- Ei kirjoiteta koneen tunnistettä, MAC-osoitetta, sarjanumeroa tai
  käyttäjätunnusta mihinkään tiedostoon.

## Rehellinen tilanne

Rekisteriasetukset yhteensä **0-3 %**. Oikeat voitot:

| # | Toimenpide | Hyöty | Hinta |
|---|---|---|---|
| 1 | CPU-alitus BIOSissa (FIVR, -100 mV) | -15...-25 C **ja** +1-3 % FPS | ilmainen |
| 2 | GPU VBIOS-alitus Afterburnerilla | -10...-15 C **ja** +3...+7 % FPS | ilmainen |
| 3 | 2x8 GB dual channel (jos nyt on 1x16) | +15-30 % | ~30-50 e |
| 4 | Puhdistus + uusi tahma | -5...-15 C, pidempi boost | ilmainen |
| 5 | BIOS: PL1 45-55 W | -5...-15 C ilman FPS-menetystä | ilmainen |
| 6 | Uusi näytönohjain (RX 6600 8GB / RTX 3060 12GB) | 3-4x suorituskyky, 2-4x VRAM | ~160-220 e |

Jos GPU käy 95-99 % ja VRAM lähellä 3.9 GB, ongelma on **970:n 4 GB** - sitä ei
korjaa yksikään rekisteri.

## Kohta 9c: turvaverkosto

Aja joskus valmis "optimizer", Reddit-ohje tai optimointi-ISO? Kohta 9c peruu niiden
jättämät asetukset: piirin suojaus pois, kellot jäädytettyyn, **suorituskykymittarit
pois** (et näe FPS:ää), `HwSchMode=2`, `DisableWriteCombining`, `RMPcieLinkSpeed=4`,
muisti- ja levy-"turvoukset", VBS/FeatureSettingsOverride, kuolleet avaimet.
Perustelut kokonaan skriptin lopussa (kohta 7/7).