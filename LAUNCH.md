# TidyRally · lanceringsrapport 20 december 2026

> Dit rapport beschrijft de eerdere web- en Capacitor-build. De naam is afgewezen. Voor de zelfstandige SwiftUI-app geldt [dit overzicht](LocalGame/README.md).

**Advies: eerst een besloten TestFlight-ronde na de backenduitrol.** De webapp is live en de iOS-build is lokaal ondertekend voor App Store-distributie. De nieuwe database- en serverfuncties zijn lokaal getest en nog niet uitgerold. Er is niets naar TestFlight of App Review gestuurd.

## Wat is aangepast

### Naam, taal en gebruik

1. Eén internationale naam voor beide talen, TidyRally. De interne opslagcodes en het webadres blijven behouden voor bestaande gebruikers.
2. De titel, het manifest, de iPhone-snelkoppeling en de standaardtekst bij webmeldingen gebruiken de nieuwe naam.
3. De Engelse begroeting legt meteen uit wie Milo is en wat je gaat doen.
4. De uitleg over alleen en samen spelen is korter.
5. De teksten over rondelengte, rustdagen en herinneringen sluiten beter aan bij de gekozen instellingen.
6. Milo reageert in natuurlijker Engels op voortgang, bonustaken en voltooide rondes.
7. Teksten over offline gebruik en toestemming voor meldingen zijn gecorrigeerd.
8. De accountstap legt uit wat er op andere apparaten beschikbaar blijft.
9. Engelse zoekwoorden helpen bij het raden van ruimte en duur van eigen taken.
10. De zoekfunctie, sortering en bevestiging bij ‘Al gedaan’ gebruiken de vertaalde taaknaam.
11. De opgeslagen offlineronde toont de taal van de laatst bewaarde ronde.
12. De taakeditor toont de vertaalde titel. Een eigen hernoeming blijft zichtbaar na een taalwissel.
13. De editor stuurt alleen bewerkbare velden terug en overschrijft geen oude voltooiingsgegevens.
14. Opslagfouten bij taken, bibliotheek en ‘Al gedaan’ krijgen een melding in plaats van een onterechte bevestiging.
15. De eerste ronde forceert geen voorbeeldtaken op een rustdag.
16. Uitnodigingscodes hebben een toegankelijk label, schonere invoer en aparte feedback bij een verbindingsfout.
17. Dialoogvensters houden de achterliggende app buiten toetsenbordnavigatie en geven de focus na sluiten terug.
18. Zichtbare focus, woordafbreking, betere regelafstand en compactere weergave op lage schermen.
19. De deelkaart gebruikt de nieuwe naam, duidelijkere tijdsaanduiding en enkelvoud of meervoud.

### Account, ondersteuning en privacy

20. Aanmelden en inloggen verwijderen onbedoelde spaties rond het e-mailadres.
21. Wachtwoord vergeten en een formulier voor een nieuw wachtwoord toegevoegd. De link opent de webapp.
22. Verwijdering gebruikt uitsluitend de serveractie voor het hele account. Bij mislukking verdwijnt niet alleen het lidmaatschap.
23. Bij verwijderen worden lokale gegevens van de betreffende speler opgeruimd zonder alle andere sessiegegevens te wissen.
24. Uitloggen geldt voor dit apparaat en ruimt de opgeslagen ronde en lokale meldingen op. De webapp probeert ook de pushregistratie te beëindigen.
25. De export haalt oudere rondes op buiten het normale venster van zestig dagen, met eigen betrokkenheid, XP, profiel en gedeelde taken.
26. Openbare [supportpagina](https://opgeruimd.vercel.app/support.html) in twee talen, bereikbaar zonder account.
27. Openbare [privacypagina](https://opgeruimd.vercel.app/privacy.html) uit dezelfde tekstbron als de app.
28. Contact in Instellingen en de privacypagina met de aanbieder en het openbare adres uit Vroink.
29. Uitleg over gedeelde gegevens, uitnodigingen, lokale meldingen en wat er achterblijft bij huisgenoten.
30. Webheaders beperken externe inhoud, framing, doorgifte van verwijzers en ongebruikte browserrechten.

### iOS

31. Een Capacitor-project met meegeleverde webbestanden, de bestaande Milo-afbeelding, een eigen startsymbool en een opstartscherm.
32. Nederlands en Engels geregistreerd in iOS. In de geïnstalleerde app vervallen de instructies voor Safari-installatie.
33. Lokale meldingen voor rondetimers, inclusief aanpassing en annulering bij synchronisatie.
34. Dagelijkse herinneringen op apparaattijd worden 28 dagen vooruit gepland en bij appgebruik aangevuld. Rustdagen worden overgeslagen.
35. Lokaal uitstellen, testen van meldingen en opnieuw plannen na toestemming.
36. Platformspecifieke instellingen verbergen webfuncties die in de iOS-app nog ontbreken, waaronder thuiskomst en sociale pushmeldingen.
37. Het iOS-deelmenu ondersteunt uitnodigingen, PNG-trofeekaarten en JSON-export. Tijdelijke bestanden worden daarna opgeruimd.
38. Een privacymanifest met onder meer de reden voor gebruik van bestandsmetadata.
39. Apple-team uit Swerve, bundle-ID com.tidyrally.app en een ondertekende distributie-export. De naam is nog niet gereserveerd in App Store Connect.

### Synchronisatie en prestaties

40. Geschiedenis en taken laden in pagina’s van 500 met vaste sortering.
41. Live updates zijn per huishouden gefilterd. De periodieke verversing bij een zichtbare app ging van één naar vijf minuten. Terugkeer naar de app en verbindingherstel blijven verversen.
42. De dagwissel wordt apart gecontroleerd, ook als de app open blijft.
43. Een mislukte planning geeft de dagmarkering vrij voor een nieuwe poging.
44. React en Supabase hebben afzonderlijke cachebare bundels. De serviceworker volgt de hash van de appbundel.
45. De app kan met het oude schema werken tot de migratie is uitgevoerd.

### Backend gereed in de repository, nog niet live

46. De thuistijdzone wordt bij het aanmaken van het huishouden uit het apparaat overgenomen en gecontroleerd. Bestaande huishoudens blijven op Europe/Amsterdam.
47. De planner, ‘Al gedaan’, offline datum, thuiskomst en tijdmeldingen gebruiken de huishoudkalender.
48. Zeven extra database-indexen voor taken, leden, recente voltooiingen, pushabonnementen en de wachtrij.
49. Alleen de speler zelf mag het volledige eigen profiel lezen en wijzigen. Huisgenoten krijgen een beperkte ledenlijst zonder persoonlijke thuiskomstlink.
50. Gewone spelers kunnen een gedeeld huishouden niet direct verwijderen.
51. De server voorkomt ongemerkt wisselen van huishouden via opnieuw aanmaken of deelnemen en begrenst deelname op acht personen.
52. Taaktoewijzingen, helpers, ruilverzoeken en ontvangers worden op lidmaatschap gecontroleerd.
53. Spelers lezen en annuleren alleen hun eigen uitgaande meldingen. Tekstlengtes zijn begrensd.
54. De database selecteert maximaal 100 verschuldigde herinneringen per aanroep, met rijvergrendeling en zonder de oude grens van de eerste 1.000 profielen.
55. Ook de gewone uitgaande wachtrij heeft een begrensde batch en vaste volgorde.
56. De worker behandelt maximaal acht berichten tegelijk per groep en rapporteert fouten. Een mislukte planningspoging kan opnieuw worden opgepakt.
57. De cronjob authenticeert met een privéwaarde uit de database. Een directe appaanroep vereist een geldige gebruikerssessie en start geen algemene herinneringsronde.
58. Webpush is begrensd tot bekende pushdiensten met een time-out en beknopte foutlogging.
59. Geautomatiseerde tests voor vertalingen, huisindeling, planner, migraties, toegang en wachtrijen.

## Uitgevoerde controles

| Onderdeel | Resultaat en grens van de controle |
| --- | --- |
| npm test | 17 van 17 geslaagd. Inclusief 573 tekstsleutels en variabelen, 107 Engelse taaktitels en 15 groepen. Dit meet dekking. Een moedertaalspreker heeft de volledige app nog niet beoordeeld. |
| Planner | Eén tot vier woonlagen, handmatige keuzes, kat, schoonmaakhulp, Engelse invoer, rustdag, toewijzing, eerlijke verdeling, dubbele planning, uitstel, XP, schrikkeldag, datumgrens en opnieuw proberen. |
| PostgreSQL via PGlite | Alle migraties vanaf nul, gesimuleerde Supabase-rollen, drie testaccounts, toegang tussen huishoudens, afgeschermde profielen, loggen, offline mutatie, account verwijderen en afgeschermde worker. |
| Schaalproef | 1.250 testhuishoudens met één ontvanger per huishouden in twee tijdzones. Alle ontvangers precies één keer geclaimd in 13 batches en de 14e was leeg. Aparte outboxtest met 100 geclaimde rijen. Geen externe berichten verstuurd. |
| Web en server | TypeScript, Vite, generatie openbare pagina’s, Deno-typecontrole van arrive en tick en git diff --check geslaagd. npm audit --omit=dev gaf nul bekende kwetsbaarheden. |
| Productie | Vercel gaf READY. Startpagina, privacy, support, manifest, serviceworker en hoofdscript gaven HTTP 200, de beveiligingsheader en identieke bytes aan de lokale build. |
| iOS | Releasebuild voor simulator en toestel, archief, App Store-export en codesign-controle geslaagd. iOS 18.2-simulator geopend, Engelse begroeting en naamstap bekeken, naam ingevoerd, gewisseld naar NL met behoud van naam. Na installatie van de laatste build kwam de Nederlandse begroeting terug. |
| Ondertekend pakket | TidyRally 1.0 build 1, iOS 15+, SDK 27.3. Privacymanifest gecontroleerd met plutil en de ingebouwde startpagina vergeleken met de productiebuild. |

## Voor de eerste externe testers

1. **Supabase-uitrol is de grootste blokkade.** De CLI heeft geen toegang. De projectbestanden, Git-geschiedenis, lokale configuratie en Vercel-variabelen bevatten geen bruikbaar beheertoken. De publieke app-sleutel geeft geen beheerrechten. Maak een herstelpunt, vergelijk het productieschema, voer alleen de ontbrekende migratie uit, vernieuw de bestaande cronjob met de projectreferentie in supabase/cron.sql en deploy daarna arrive en tick samen. Controleer de eerste cronrespons. Laat oude clients herladen vanwege de nieuwe profielrechten.
2. **Test met twee echte accounts** in twee talen. Controleer registratie, bevestigingsmail, wachtwoordherstel, uitnodiging, ruilen, gedeelde XP, tijdzone, opnieuw openen zonder internet, synchronisatie, export en verwijderen. Controleer ook een onafgemaakt account zonder huishouden. Het accountverwijderingsscherm staat nu na de onboarding.
3. **E-mail en toegang.** Controleer productie-SMTP, afzenderdomein, limieten, afleverbaarheid, tweetalige templates en de redirect naar https://opgeruimd.vercel.app/. Beperk pogingen op uitnodigingscodes en maak intrekken of vernieuwen mogelijk. De huidige code is kort en de controle is openbaar.
4. **Op een fysieke iPhone** toestemming weigeren en toestaan, timer op vergrendelscherm, sluimeren, dagwisseling, zomer-/wintertijd, notificaties na afvinken, delen en annuleren, VoiceOver, grote tekst, donkere modus, beperkte beweging en het Clear-icoon testen. De lokale herinnering kent geen live serverstatus als de app gesloten is. Het icoon is opgeschaald uit 512 px. Controleer de scherpte.
5. **App Store Connect.** Reserveer de naam na merkonderzoek, maak de appvermelding, controleer privacyantwoorden inclusief verwerkers en bewaartermijnen, leeftijdsclassificatie, EU-handelaarsstatus, encryptievragen, landen en prijs. Lever echte screenshots per ondersteunde apparaatgroep en taal, een werkend reviewaccount en testinstructies. Upload pas na acceptatie van de backend. Een lokale export zegt niets over goedkeuring door Apple.

## Groeien naar 1.000 actieve spelers en verder

- Meet in staging bij gelijktijdige starts en na een netwerkstoring de p95-laadtijd, fouten, databasebelasting, Realtime-verbindingen en wachtrijleeftijd. De lokale proef meet uitsluitend selectie en rechten in PostgreSQL.
- Bij één cronaanroep per minuut duurt het claimen van 1.250 gelijktijdige tijdmeldingen minstens 13 aanroepen. Meet de vertraging en schaal op met meerdere begrensde workers of een aparte queue. Voeg retries met back-off, leveringsstatus, herstel van vastgelopen claims en een bewaartermijn voor verzonden regels toe. Geclaimd betekent nog niet bezorgd.
- Meet het dataverkeer van 60 dagen geschiedenis per verversing, de totaalsom voor XP en de plannerqueries bij zeer grote taakbibliotheken. De planner zelf haalt actieve taken nog in één query op. Overweeg samenvattingen per dag en alleen gewijzigde rijen. Na de migratie kunnen wijzigingen in profielen van huisgenoten tot de volgende verversing wachten.
- Plan APNs voor sociale iOS-meldingen als dat bij de eerste versie hoort. Controleer gemengde huishoudens waar servermeldingen nog een opgeslagen taaltitel of de taal van de afzender gebruiken.
- Stel waarschuwingen voor foutpercentages, mailquota, databasegroei en kosten in. Test herstel van back-ups. Beoordeel misbruik van gedeelde tekst, blokkeren of verlaten van een huishouden en supportafhandeling vóór brede publicatie.

## Concept voor de winkel

**EN · TidyRally**
*Daily chores, shared fairly*

Meet Milo, your tidy-up buddy. Tell him about your home and pick a time that works for you. Start with a 15-minute round, tick off chores and earn XP as you go. Play solo or invite the people you live with to share the work. Taking a day off? Choose your rest days and come back when you’re ready. You can tick off a saved round offline and sync it later.

**NL · TidyRally**
*Samen het huis op orde*

Maak kennis met Milo, je opruimmaatje. Vertel hoe je woont en kies een moment dat bij je past. Begin met een ronde van 15 minuten, vink klusjes af en verdien XP. Speel alleen of nodig je huisgenoten uit om het werk eerlijk te verdelen. Kies zelf je rustdagen. Ook zonder verbinding kun je een opgeslagen ronde afvinken. Zodra je weer online bent, werkt de app je voortgang bij.

De laatste controle voor indiening volgt de [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/), [SDK-eisen](https://developer.apple.com/support/upcoming-requirements/) en [privacyvragen van Apple](https://developer.apple.com/app-store/app-privacy-details/).
