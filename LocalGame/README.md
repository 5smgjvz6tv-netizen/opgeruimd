# Zelfstandige iPhone-app

Open `LocalGame.xcodeproj` in Xcode, kies het schema **LocalGame** en een iPhone of simulator en druk op ⌘R. Het project staat klaar in de repository. SwiftUI en UserNotifications komen uit de iOS-SDK. Er is geen npm-installatie, serverconfiguratie of API-sleutel nodig. De app ondersteunt iOS 16 en hoger, de testtarget iOS 17 en hoger.

De tijdelijke app-ID `com.tidyrally.local` houdt de spelgegevens gescheiden van het eerdere project. De uiteindelijke winkelnaam en distributie-ID moeten bij de keuze van de naam worden vastgesteld. Het oudere IPA-bestand van Capacitor bevat deze Swift-versie niet.

## Werking

- Milo, Nederlandse en Engelse onboarding, persoonlijke starterstaken, één tot vier woonlagen, rustdagen en standaard een kwartier per speler.
- Eén huishouden met één tot acht spelers die dit toestel delen. Spelers wisselen via Vandaag. Het toestel heeft één lopende timer en één herinneringsschema voor het huishouden.
- Lokale dagplanning op basis van taakduur, herhaling, vaste toewijzing en verdeling van recente XP. Dagwissels worden op het toestel verwerkt bij terugkeer en tijdens gebruik.
- Alle 107 bibliotheektaken zijn ingebouwd. Taken zijn doorzoekbaar in beide talen. Eigen taken, vaste dagen, intervallen, extra taken, uitstel, overdracht en het ongedaan maken van afvinken worden ondersteund.
- Voortgang, XP, niveaus en rondes op rij blijven in een lokaal JSON-bestand in Application Support. Via Instellingen kan de speler het hele huishouden exporteren of wissen. Een export bevat de namen en taken van alle spelers.
- Iedere gekozen speeldag heeft één terugkerende iOS-melding. De timer en het eenmalige seintje over een uur voegen elk hoogstens één melding toe. Er zijn dus maximaal negen geplande meldingen per installatie. De vaste herinnering blijft ook op een al afgeronde speeldag ingepland. Toestemming, Focus en iOS bepalen of een melding verschijnt.
- De app verstuurt zelf geen gegevens over het netwerk. Delen via het iOS-deelmenu en de normale back-upinstellingen van de gebruiker staan daar los van.

## Verschillen met de webapp

Geen import uit Supabase of herstel van een JSON-export, geen automatische synchronisatie of sociale push tussen telefoons. Een handmatig ingedeeld huis uit de webapp wordt niet overgenomen. Ook de thuiskomstautomatisering, weekuitdagingen, uitgebreide badges, het registreren van eerdere klussen en de PNG-deelkaart ontbreken in deze versie. Delen gebruikt tekst. Wie de app verwijdert kan de lokale voortgang kwijtraken.

## Controles

Zeven XCTest-tests via ⌘U. Deze dekken de catalogus, gepersonaliseerde starterstaken, verdeling, XP en lokale opslag, rustdagen en uitstel, eenmalige taken en terugkerende en tijdelijke notificatieverzoeken. Op iOS 18.2 in de simulator zijn onboarding, afvinken en behoud na opnieuw openen gecontroleerd. De releasebuild voor een generiek iOS-toestel is geslaagd. Test de daadwerkelijke bezorging bij een vergrendelde fysieke iPhone, geweigerde toestemming, zomer- en wintertijd en Focus nog voor publicatie.

Om na aanpassingen aan de webcatalogus de lokale kopie bij te werken, gebruik je vanuit de repository `npx tsx scripts/local-catalog.ts`. Na veranderingen aan de projectstructuur kan XcodeGen het project opnieuw genereren met `cd LocalGame && xcodegen generate`.
