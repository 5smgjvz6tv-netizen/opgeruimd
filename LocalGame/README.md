# Zelfstandige iPhone-app

Open `LocalGame.xcodeproj` in Xcode, kies het schema **LocalGame** en een iPhone of simulator en druk op ⌘R. Het project staat klaar in de repository. SwiftUI en UserNotifications komen uit de iOS-SDK. Er is geen npm-installatie, serverconfiguratie of API-sleutel nodig. De app ondersteunt iOS 16 en hoger, de testtarget iOS 17 en hoger.

De tijdelijke app-ID `com.tidyrally.local` houdt de spelgegevens gescheiden van het eerdere project. De uiteindelijke winkelnaam en distributie-ID moeten bij de keuze van de naam worden vastgesteld. Het oudere IPA-bestand van Capacitor bevat deze Swift-versie niet.

## Wijzigingen in de zelfstandige versie

1. Oefenronde zonder invloed op de score.
2. Advies over rondeduur op basis van huis en huishouden.
3. Bewerkbare indeling met één tot vier woonlagen.
4. Handmatige kamerkeuzes blijven bewaard bij tijdelijk minder verdiepingen.
5. Persoonlijke starterstaken houden rekening met schoonmaakhulp en schoonmaakniveau.
6. Het huis achteraf wijzigen zonder bestaande taken te wissen.
7. Instelbare profielkleuren.
8. Afzonderlijke instellingen voor geluid en trillingen.
9. Meerdere bibliotheektaken tegelijk toevoegen.
10. Filters op weekdag en achterstallige taken.
11. Een datum voor eenmalige taken.
12. Een dagdeel per taak.
13. Vroeg uitgevoerde weektaken tellen mee voor de geplande dag.
14. Eerdere klussen registreren met hun werkelijke duur.
15. Samen uitgevoerde klussen leveren beide spelers XP op.
16. Hulp vragen, verzoeken accepteren of afwijzen.
17. Een high five geven voor afgerond werk.
18. Timer pauzeren en hervatten.
19. Timerbericht afzonderlijk aan- en uitzetten.
20. Herinnering uitstellen met een reden.
21. Thuiskomst via de actie **Arrive home** in een persoonlijke automatisering in Opdrachten.
22. Testmelding vanuit de instellingen.
23. Zes wisselende weekuitdagingen.
24. Zeven individuele en twee gezamenlijke badges.
25. Kalender van de afgelopen vier weken.
26. Weekscores en voortgang per kamer.
27. Niveautitels in het Nederlands en Engels.
28. Advies om de rondeduur aan te passen aan de voortgang.
29. Deelbare PNG met spelresultaten.
30. Hulp, privacy en contact in Instellingen.
31. Lokale JSON-back-up herstellen met controle van onder meer spelers en taakgegevens.
32. Een persoonlijke webexport inlezen met woning, taken en beschikbare geschiedenis. Nieuwe webexports bevatten het spelers-ID om geholpen en overgenomen taken te onderscheiden.
33. Afzonderlijke toegang tot het bestaande webaccount via de ingebouwde Safari-weergave.
34. Optioneel een huishouden delen via een zelf gekozen map in Bestanden.
35. Wijzigingen per taak en dag samenvoegen, inclusief verwijderingen.

## Gegevens en grenzen

Het spel werkt lokaal zonder account of eigen server. Eén tot acht spelers kunnen hetzelfde toestel gebruiken. Er is één actieve speler, timer en herinneringsschema per toestel. De 107 taken en teksten zitten in de app. Werk de kopie vanuit de repository bij met `npx tsx scripts/local-catalog.ts`. Na veranderingen aan de projectstructuur kan XcodeGen het project opnieuw genereren met `cd LocalGame && xcodegen generate`.

De iPhone plant maximaal zeven terugkerende speeldagen plus een timer en een uitgesteld bericht via UserNotifications. De vaste herinnering blijft ook op een afgeronde dag ingepland. Toestemming, Focus en iOS bepalen of een melding verschijnt. Er is geen achtergrondpush van andere spelers.

Maak voor het koppelen een export. Kies een lege iCloud Drive-map via Instellingen, deel die in Bestanden met bewerkrechten en laat de andere spelers diezelfde map kiezen. Voeg spelers op één toestel toe en kies op elk toestel je eigen profiel. De app controleert de map tijdens gebruik elke 15 seconden en bij terugkeer. De bestandsdienst bepaalt hoe snel wijzigingen aankomen. Elke deelnemer kan de namen, taken en geschiedenis lezen én aanpassen. Ontkoppelen of lokaal wissen laat de bestanden en toegangsrechten in Bestanden bestaan.

Bij gelijktijdige wijzigingen aan dezelfde dagtaak wint het laatste tijdstempel van de apparaten. Huisinstellingen en spelerslijst vormen samen één record. Bij twee gelijktijdige wijzigingen daaraan kan een wijziging verloren gaan. De taal, actieve speler, timer en meldingskeuzes blijven lokaal. De map is experimenteel tot het testen met twee fysieke iPhones is afgerond.

Webimport vervangt na bevestiging het lokale spel door één profiel. Het is geen doorlopende synchronisatie met Supabase. Historische webexports zonder spelers-ID kunnen overgenomen taken onjuist meetellen. De webapp blijft nodig voor bestaande webaccounts, uitnodigingscodes en accountbeheer. De webapp heeft haar eigen backend en meldingsinstellingen.

## Controles op 20 december 2026

- Alle 15 XCTest-tests slaagden op iOS 18.2. Ze dekken de catalogus, starterstaken, taakverdeling, XP, opslag, rustdagen, uitstel, eenmalige taken, meldingsverzoeken, hulp, high fives, ongedaan maken, weekplanning, woonlagen, herstel, voorbeeldimport, samenvoegen van twee lokale bestanden en verwijderingen.
- In de simulator behield het bestaande profiel na heropenen 1 van 3 taken en 4 XP. De Engelse voortgangspagina toonde het niveau, de weekuitdaging en kalender.
- De Release-build voor een generiek iOS-apparaat slaagde. De webbuild en alle 17 webtests slaagden.

## Voor publicatie en groei

- Test mapdeling met twee Apple-accounts, offline bewerkingen, intrekken van toegang, volle iCloud-opslag, tijdzones, herstart en gelijktijdig afvinken. Controleer herstel met een echte webexport.
- Test Opdrachten, geweigerde toestemming, vergrendeld scherm, Focus en zomer- en wintertijd op een fysieke iPhone. Controleer VoiceOver, grote tekst en de Nederlandse en Engelse winkelteksten.
- Duizend onafhankelijke installaties delen geen planningsserver. Meet wel batterijverbruik, geheugengebruik en de kosten van het telkens lezen van alle geschiedenisbestanden bij langdurig gebruik. De importgrens is 25 MB per bestand. Test de afzonderlijke webbackend onder belasting voordat je capaciteit toezegt.
- Kies een onderscheidende winkelnaam, controleer merken, stel de distributie-ID vast en controleer App Store-privacy, screenshots, ondertekening en TestFlight. Er is geen App Store-inzending gedaan.
