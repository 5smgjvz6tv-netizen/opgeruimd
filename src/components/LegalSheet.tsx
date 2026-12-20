import { lang, t } from '../lib/i18n'
import { Sheet } from './Sheet'

export type LegalDoc = 'privacy' | 'terms'

export function LegalSheet({ doc, onClose }: { doc: LegalDoc | null; onClose: () => void }) {
  const nl = lang === 'nl'
  const title = doc === 'privacy' ? t('legal.privacy') : doc === 'terms' ? t('legal.terms') : ''
  return (
    <Sheet open={!!doc} onClose={onClose} title={title}>
      <div className="legal">
        {doc === 'privacy' && (nl ? <PrivacyNL /> : <PrivacyEN />)}
        {doc === 'terms' && (nl ? <TermsNL /> : <TermsEN />)}
      </div>
      <button className="btn primary block" onClick={onClose}>{t('common.close')}</button>
    </Sheet>
  )
}

export function PrivacyNL() {
  return (
    <>
      <p className="legal-meta">Laatst bijgewerkt: december 2026 · TidyRally</p>
      <p>TidyRally is een huishoudapp waarmee je alleen of met huisgenoten je taken bijhoudt. We verzamelen alleen de gegevens die strikt nodig zijn om de app te laten werken — geen advertenties, geen tracking en geen nieuwsbrieven.</p>

      <h3>1. Welke gegevens slaan we op?</h3>
      <ul>
        <li><strong>Accountgegevens:</strong> je e-mailadres en een wachtwoordhash om veilig in te loggen.</li>
        <li><strong>Profiel &amp; voorkeuren:</strong> je voornaam, profielkleur, taalvoorkeur, rondelengte, rustdagen en herinneringstijd.</li>
        <li><strong>Huishouden &amp; taken:</strong> je verdiepingen, kamers, thuissituaties, takenlijst, afgevinkte rondes, XP en uitnodigingscode.</li>
        <li><strong>Meldingen (optioneel):</strong> een apparaat-token voor pushmeldingen en een persoonlijke thuiskomst-link voor de webapp. De iPhone-app plant herinneringen lokaal.</li>
        <li><strong>Lokale opslag:</strong> op dit apparaat bewaren we je concept-onboarding, taalvoorkeur en de ronde van vandaag zodat je ook offline kunt afvinken.</li>
      </ul>

      <h3>2. Waarvoor gebruiken we je gegevens?</h3>
      <p>Uitsluitend om je opruimrondes te plannen, je voortgang te bewaren, samen te werken met huisgenoten binnen jouw huishouden en (alleen als jij dat aanzet) herinneringen te sturen. We sturen nooit reclame- of nieuwsbriefmails en verkopen of delen je gegevens niet met derden voor marketing.</p>

      <h3>3. Delen binnen je huishouden</h3>
      <p>Iedereen met de huishoudcode kan meedoen en namen, profielkleuren, taken, timers, redenen voor uitstel en voortgang zien. Deel de code alleen met huisgenoten. Je e-mailadres en wachtwoord zijn nooit zichtbaar voor anderen.</p>

      <h3>4. Opslag &amp; verwerkers</h3>
      <p>TidyRally gebruikt Supabase voor authenticatie en database-opslag en Vercel voor het hosten van de webapp. Gegevens worden versleuteld verzonden (HTTPS) en afgeschermd per huishouden (Row Level Security).</p>

      <h3>5. Bewaartermijn &amp; jouw rechten (AVG)</h3>
      <p>We bewaren accountgegevens zolang je account bestaat. Gedeelde taken blijven beschikbaar voor achterblijvende huisgenoten. Je hebt altijd recht op inzage, correctie, export en verwijdering:</p>
      <ul>
        <li><strong>Exporteren:</strong> via <em>Instellingen → Mijn gegevens exporteren</em> download je direct je profiel, gedeelde taken en eigen rondes.</li>
        <li><strong>Verwijderen:</strong> via <em>Instellingen → Account en gegevens verwijderen</em> verwijder je direct en definitief je account, profiel, meldingen en afgevinkte rondes. Ben je het enige lid van het huishouden, dan wordt ook het hele huishouden inclusief taken verwijderd.</li>
      </ul>

      <h3>6. Vragen</h3>
      <p>Heb je vragen over je privacy of wil je iets laten nakijken? Mail Titus de Bruijn via <Contact />. Vermeld geen wachtwoorden of uitnodigingscodes.</p>
    </>
  )
}

export function PrivacyEN() {
  return (
    <>
      <p className="legal-meta">Last updated: December 2026 · TidyRally</p>
      <p>TidyRally is a household app that helps you keep up with chores on your own or with housemates. We only collect the data strictly needed to run the app — no ads, no tracking, and no marketing emails.</p>

      <h3>1. Data we store</h3>
      <ul>
        <li><strong>Account details:</strong> your email address and a password hash to sign in securely.</li>
        <li><strong>Profile &amp; preferences:</strong> your first name, profile colour, language preference, round length, rest days and reminder time.</li>
        <li><strong>Household &amp; tasks:</strong> your floors, rooms, home setup, chore list, completed rounds, XP and invite code.</li>
        <li><strong>Notifications (optional):</strong> a push subscription token and personal arrival link for the web app. The iPhone app schedules reminders locally.</li>
        <li><strong>Local device storage:</strong> your onboarding draft, language choice and today’s round so you can check off tasks offline.</li>
      </ul>

      <h3>2. How we use your data</h3>
      <p>Strictly to plan your tidy-up rounds, save your progress, sync with housemates in your household, and send reminders when you enable them. We never send newsletters or spam and never sell or share your data for advertising.</p>

      <h3>3. Sharing within your household</h3>
      <p>Anyone with the invite code can join your household and see names, colours, tasks, timers, snooze reasons and progress. Only share the code with housemates. Your email address and password are never visible to others.</p>

      <h3>4. Storage &amp; processors</h3>
      <p>TidyRally uses Supabase for authentication and database storage and Vercel for web hosting. All traffic is encrypted via HTTPS and household data is isolated with Row Level Security.</p>

      <h3>5. Retention &amp; your rights (GDPR)</h3>
      <p>We keep account data while your account is active. Shared tasks remain available to other household members. You can access, export or delete your data at any time:</p>
      <ul>
        <li><strong>Export:</strong> go to <em>Settings → Export my data</em> to download your profile, shared tasks and your own rounds.</li>
        <li><strong>Delete:</strong> go to <em>Settings → Delete account &amp; data</em> to permanently delete your account, profile, notifications and rounds. If you are the last member of your household, the entire household and its tasks are deleted as well.</li>
      </ul>

      <h3>6. Questions</h3>
      <p>If you have questions about your privacy, email Titus de Bruijn at <Contact />. Never send passwords or invite codes.</p>
    </>
  )
}

function TermsNL() {
  return (
    <>
      <p className="legal-meta">Laatst bijgewerkt: december 2026 · TidyRally</p>
      <p>Door een account aan te maken of TidyRally te gebruiken ga je akkoord met deze gebruiksvoorwaarden.</p>

      <h3>1. Gebruik van TidyRally</h3>
      <p>TidyRally is bedoeld voor persoonlijk gebruik in je eigen huishouden. Je bent zelf verantwoordelijk voor het veilig bewaren van je inloggegevens en voor met wie je de uitnodigingscode van je huishouden deelt.</p>

      <h3>2. Beschikbaarheid &amp; ontwikkeling</h3>
      <p>TidyRally wordt continu doorontwikkeld en aangeboden zoals de app op dat moment werkt (“as is”). We doen ons best om de app betrouwbaar en beschikbaar te houden, maar kunnen geen ononderbroken werking of garantie op meldingen geven (bijvoorbeeld door telefoon- of browserinstellingen).</p>

      <h3>3. Gedrag &amp; eigen invoer</h3>
      <p>Je blijft eigenaar van de taken en teksten die je zelf toevoegt. Gebruik de app niet om onrechtmatige, kwetsende of schadelijke inhoud op te slaan of om de dienst te verstoren.</p>

      <h3>4. Stoppen &amp; account verwijderen</h3>
      <p>Je kunt op elk moment stoppen met TidyRally en je account en gegevens direct verwijderen via <em>Instellingen → Account en gegevens verwijderen</em>.</p>

      <h3>5. Wijzigingen</h3>
      <p>We kunnen deze voorwaarden of het privacybeleid aanpassen als de app verandert. De meest actuele versie is altijd in de app te lezen onder Instellingen.</p>
    </>
  )
}

function TermsEN() {
  return (
    <>
      <p className="legal-meta">Last updated: December 2026 · TidyRally</p>
      <p>By creating an account or using TidyRally, you agree to these terms of service.</p>

      <h3>1. Using TidyRally</h3>
      <p>TidyRally is intended for personal use within your household. You are responsible for keeping your login credentials safe and for whom you share your household invite code with.</p>

      <h3>2. Availability &amp; ongoing development</h3>
      <p>TidyRally is actively developed and provided “as is”. We aim to keep the app reliable and available, but cannot guarantee uninterrupted service or notification delivery (which also depends on device and browser settings).</p>

      <h3>3. Your content</h3>
      <p>You keep ownership of any custom tasks or text you add. Please do not use the app to store unlawful or harmful content or to disrupt the service.</p>

      <h3>4. Leaving &amp; deleting your account</h3>
      <p>You can stop using TidyRally at any time and permanently delete your account and data via <em>Settings → Delete account &amp; data</em>.</p>

      <h3>5. Changes</h3>
      <p>We may update these terms or the privacy policy as the app evolves. The latest version is always available inside the app under Settings.</p>
    </>
  )
}

export function Contact() {
  return <a className="link" href="mailto:titus.debruijn@icloud.com?subject=TidyRally">titus.debruijn@icloud.com</a>
}
