# Solar Ring 6.9 — audit, herstel en heraudit

**31 december 2026 · Garmin Forerunner 965 · Connect IQ SDK 9.3.1 · Device API 5.2**

De audit vergelijkt de door Tibo goedgekeurde v6.8 met de hardening van v6.9.
Het ontwerp, de datum, originele zonnetijd, automatische dimmodus, batterijduur
in plaats van percentage, slimme meldingen/weer en alle 60 dag-/nachtcijfers
blijven behouden. De fysieke werking is niet bevestigd door deze audit.

## 1. Initiële audit

V6.8: lokale FR965-compilatie, testbundlecompilatie, archive-integriteit,
ondertekend manifest en dezelfde publieke ontwikkelaarssleutel gecontroleerd.
GitHub Actions #32: generieke compilatie geslaagd, privé-targetexport overgeslagen.
63 gedocumenteerde rechtstreeks gebruikte API-referenties gecontroleerd.
De 8 native regressietests waren gecompileerd, niet uitgevoerd.

| Bevinding | Ernst | Herstel in v6.9 |
|---|---|---|
| Weermaximum kon na het verlopen van een uurvak nog 30 minuten oud blijven | Middel | Maximaal 5 primitieve, gesorteerde uurvakken cachen; maximaal 3 geldige opnieuw beoordelen per minuut, ook bij uurwisseling. Native weeroproep maximaal eens per 30 minuten. |
| Batterijtrend kon na onwaargenomen laden of een langdurige onderbreking onbetrouwbaar worden | Middel | Nieuwe beperkte v2-checkpoint met laatst waargenomen minuut, herstart/reset bij >12 uur onderbreking, laden, batterijtoename of klokterugzetting. Native schatting als terugval; percentage indien geen betrouwbare schatting. Schrijft hoogstens een periodieke checkpoint per 6 uur, bij echte meetsessie, eerste start of laadtransitie. |
| Fout vóór afronding van dataverversing kon elke seconde opnieuw proberen | Hoog | Minuut direct registreren vóór fallibele API's; batterijstatistieken slechts eenmaal per minuut. Onafhankelijke datablokken. |
| Gelijktijdige cijferwisseling kon tijdelijk oude en nieuwe bitmapreferenties vasthouden | Middel | Alle verouderde hoofdslots vrijgeven vóór nieuwe resources laden. Reguliere cache blijft behouden; bij opvangbare resourcefout native klok, optionele halo vrijgeven en na een minuut herproberen. |
| Grote weerallocatie/halo bij krap appgeheugen | Middel | Guard op gerapporteerd vrij appgeheugen; optionele uurforecast/halo uitstellen, halo na lage-geheugenmelding tijdelijk vrijgeven. Geen aanname over aparte graphics resource pool. |
| Tijdzone-, ontbrekende/ontbrekend gedateerde locatie- en weergegevens, zomerse schemering rond middernacht | Middel | Tijdzone/teruglopende klok cache-invalidatie, geldigheidsgrenzen, geen valse wolk bij onbekende conditie, verouderde locatie niet eindeloos vernieuwen, datumvalidatie zonmomenten; circulaire schemering bij korte zomernachten. |
| Grote meldingsaantallen, wind bij imperiale eenheden en minder dan één uur batterij over | Laag | 99+, km/u of mph volgens afstandseenheid, <1h. |
| Touchafhandeling had een onbeschermde coördinatenstap | Middel | Volledige verwerking achter guard en try/catch, geen extra sensor of achtergrondtaak. |
| Herhaald herkleuren van seconden week af van goedgekeurde pixels | Middel | Immutable eigen seconds-bronassets; hergeneratie in scratch en identieke-pixelcontrole. |
| API-check keek vooral naar directe modules; package-verificatie controleerde geen targetidentiteit | Hoog | Gedocumenteerde lifecycle-/instance-membercontrole; FR965 part/API/firmware, app-id, app-type, permissies, verwacht uitvoerbestand en exact bestandsoverzicht controleren. |
| Verouderde CI-runtimes en publieke repo/self-hosted signing-risico | Middel | Checkout v6, setup-java v5, upload-artifact v6, geen opgeslagen checkout-credentials; overtollige CI-runs annuleren; generieke testbundle compileren; private releasejob alleen bij expliciete workflow_dispatch in privé-repo. |

**Bewust niet gewijzigd:** de weergave is goedgekeurd; geen extra gegevens,
netwerkdienst, sensor, volledige offscreen framebuffer, timer, always-on
animatie of afzonderlijke batterijbesparingsinstelling toegevoegd. De 131072 bytes
appgeheugen van FR965 is niet identiek aan de grafische resourcepool.
De werkelijke batterijbesparing kan niet uit code alleen worden afgeleid.

## 2. Heraudit en reproduceerbaarheid

- 70 drawable PNG's gecontroleerd op integriteit, dimensies en referenties;
  twee fontatlassen, layout en manifest gecontroleerd. De twee nieuwe tekens
  (plus en kleiner-dan) wijzigen bestaande glyph-pixels niet.
- 105 gedocumenteerde module- en instance-API's gecontroleerd tegen API 5.2;
  negatieve controle met te lage API-ceiling wordt afgewezen.
- 71 goedgekeurde drawable PNG's byte-voor-byte gelijk aan v6.8
  (70 geregistreerde middelen plus historisch niet-geregistreerd bestand).
- 60 opnieuw gegenereerde cijfers zijn pixel- en byte-identiek, alle bijhorende
  dag-/nachtalphakanalen gelijk. Vijf statische native 454 × 454 previews
  (dag, nacht, regen, wind, notificaties, batterijpercentage/duur) pixel-identiek.
- 11 Monkey C-regressietests: onder andere weeruurwisseling, niet-gesorteerde/
  dubbele forecastrecords, verlopen forecast, batterijonderbreking, laadreset,
  99+, korte resterende duur, zomer-middernacht en ongeldige weerconditie.
  Tests worden gecompileerd; uitvoering vereist Garmin simulator.
- FR965-code en tests lokaal gecompileerd, export en archive getest,
  manifest-RSA-signatuur en dezelfde publieke sleutel geverifieerd; target
  006-B4315-00, API 5.2, minimum firmware 2502, manifest-ID en permissies
  vastgesteld. Garmin product-signatuurmetadata aanwezig; de interne
  product-signatuur wordt niet zelfstandig herberekend.
- De officiële Garmin simulator kon in de cloud niet worden gestart: de lokale
  virtuele X-displayserver kon geen socket openen, ook bij een afzonderlijke
  poging. Geen native testuitvoering, simulatorscreenshot, hardwarecrashvrijheid
  of meting van batterijbesparing geclaimd. v5.8 is de laatst expliciet door de
  gebruiker bevestigde werkende hardwareversie.

## 3. Herhalen

- `bash scripts/build.sh test` (target testbundle compileren)
- `bash scripts/build.sh export` (target release, ondertekend manifest/archief controleren)
- `bash scripts/build.sh test-smoke` (generieke testbundle compilatie)
- `python scripts/audit-host.py --sdk /path/to/sdk --baseline /path/to/v6.8-checkout`
  (lokale host-tests, require Pillow/NumPy/SciPy; geen Garmin VM)
- `python scripts/check-art-reproducible.py` (30 dagglyphs + 30 nachtglyphs).

De eerste releasecheck moet fysiek gebeuren: nieuwe wijzerplaat activeren,
meerdere minuten en minutenovergangen testen; datum/zonsopgang op/na middernacht,
lege/gevulde meldingen en lange druk op weer en meldingen; niet-beschikbare
weersdata, uurwisseling, laden en terugkeer vanuit low-power/AOD. Daarna 24–48
uur batterijverbruik meten onder vergelijkbare instellingen en activiteiten
tegenover de standaard Garmin-wijzerplaat. Ga bij onmiddellijke crash met de
bevestigde werkende v5.8 terug en isoleer de nieuwste functies stapsgewijs.

CI-actieversies: [Checkout](https://github.com/actions/checkout/releases),
[Setup Java](https://github.com/actions/setup-java/releases),
[Upload Artifact](https://github.com/actions/upload-artifact/releases).
