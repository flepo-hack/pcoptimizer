# pcoptimizer

Mun setuppi: **MSI Nightblade X2** | **Intel i5-6400** (Skylake 4C/4T) | **GTX 970 4 GB**
| 16 GB RAM | Kingston A400 240 GB (C:) | Seagate 2 TB SSD | Windows 10 + **AtlasOS**

## Käyttö

Aja **PowerShellissa järjestelmänvalvojana**, **OMALLA TILILLÄSI** (ks. alta):

```powershell
# 1. ensin vain tarkistus - ei muuta mitään
.\Optimize-NightbladeX2.ps1 -AuditOnly

# 2. normaali ajo
.\Optimize-NightbladeX2.ps1

# 3. SUOSITUS: viileämpi GPU lähes ilman FPS-menetystä
.\Optimize-NightbladeX2.ps1 -GpuPowerLimit 85

# 4. jos "muistin eheys" (VBS) on päällä - se maksaa i5-6400:lla oikeasti
.\Optimize-NightbladeX2.ps1 -DisableVbs

# 5. yhden pelin prioriteetti ylös (ei Realtime!)
.\Optimize-NightbladeX2.ps1 -BoostGameExe cs2.exe

# palautus
& "$env:ProgramData\NightbladeOpt\Backup-<aikaleimme>\RESTORE.ps1"
```

Kaikki liput: `-GpuPowerLimit` `-GpuCoreClock` `-GpuMemClock` `-ResetGpu` `-DisableVbs`
`-MpoFix` `-FixDriveNag` `-BoostGameExe` `-TrimServices` `-NetworkTuning` `-SkipHeatAudit`
`-Experimental` `-MinCpuPercent`

Varmuuskopiot + `RESTORE.ps1` + `changes.log` -> `%ProgramData%\NightbladeOpt\Backup-*`
(kansio lukitaan ACL:llä - vain YLLÄPIDONJÄRJESTÄJÄ ja SYSTEM)

## Rehellinen tilanne

Tämän skriptin rekisteriasetukset ovat yhteensä **0-3 %**. Se on normaalia - Windows on
jo 30 vuotta optimoitu. Oikeat voitot tällä kokoonpanolla, tärkeysjärjestyksessä:

| # | Toimenpide | Hyöty | Hinta |
|---|---|---|---|
| 1 | CPU-alitus BIOSissa (FIVR, -100 mV) | -15...-25 C **ja** +1-3 % FPS | ilmainen |
| 2 | GPU VBIOS-alitus Afterburnerilla (-50...-100 mV) | -10...-15 C **ja** +3...+7 % FPS | ilmainen |
| 3 | 2x8 GB dual channel (jos nyt on 1x16) | +15-30 % | ~30-50 e |
| 4 | Puhdistus + uusi tahma | -5...-15 C, pidempi boost | ilmainen |
| 5 | BIOS: PL1 45-55 W | -5...-15 C ilman FPS-menetystä | ilmainen |
| 6 | Uusi näytönohjain (RX 6600 8GB / RTX 3060 12GB) | 3-4x suorituskyky, 2-4x VRAM | ~160-220 e |

i5-6400 on Skylake, jossa on Intelin 0x129-jännitebugi. Siksi kohta 1 on yksittäisin
paras yksittäinen säätö koko järjestelmässä. Ohjeet ovat skriptin lopussa.

Jos GPU käy 95-99 % ja muistinkäyttö on lähellä 3.9 GB, ongelma on **970:n 4 GB VRAM** -
sitä ei korjaa yksikään rekisteri.

## Tärkein osa: kohta 9c (TURVAVERKOSTO)

Jos olet joskus ajanut valmis "optimizer"-skriptin, Reddit-ohjeen tai optimointi-ISON,
älä aja niitä. Kohta 9c etsii ja peruu niiden jättämät asetukset:

- **piirin suojaus pois** (`ThermalThrottlingSoftwareDisable`, `AutonomousCurrentLimitDisable`)
- **kellot jäädytettyyn** (`ProcessorPerformanceMinimum=100`, `CStateLimit`, GPU `PowerMizerEnable=0`)
- **suorituskykymittarit pois** -> et näe FPS:ää Task Managerissa / HWiNFOna / Afterburnerissa
- `HwSchMode=2` (haitallinen kun alle 6 ydintä), `DisableWriteCombining`, `RMPcieLinkSpeed=4`
- levy- ja muisti-"turvoukset" jotka aiheuttavat stutteria
- VBS/FeatureSettingsOverride, vanhat keskeytysarvot, kuolleet avaimet

Täydellinen lista perusteluineen on skriptin lopussa (kohta 6/6).