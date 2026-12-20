import React from 'react'
import { renderToStaticMarkup } from 'react-dom/server'
import { writeFileSync } from 'node:fs'
import { Contact, PrivacyNL, PrivacyEN } from '../src/components/LegalSheet'

for (const privacy of [false, true]) {
  const html = renderToStaticMarkup(<html lang="en"><head>
    <meta charSet="utf-8"/><meta name="viewport" content="width=device-width, initial-scale=1"/>
    <title>{privacy ? 'TidyRally · Privacy' : 'TidyRally · Support'}</title>
    <style>{`body{font:17px/1.6 system-ui;margin:2rem auto;max-width:42rem;padding:0 1.3rem;background:#f5f7f5;color:#18362c}a{color:#17643e}section{margin:2rem 0 4rem}img{border-radius:24px}h1,h2,h3{line-height:1.2}nav{display:flex;gap:1em;flex-wrap:wrap}`}</style>
  </head><body>
    <img alt="" width="90" height="90" src="/bas-pine-192.png"/>
    <h1>TidyRally · {privacy ? 'Privacy' : 'Support'}</h1>
    <nav><a href="#nl">Nederlands</a><a href={privacy ? '/support.html' : '/privacy.html'}>{privacy ? 'Support' : 'Privacy'}</a><a href="/">TidyRally</a></nav>
    <section>{privacy ? <PrivacyEN/> : <>
      <h2>Need a hand?</h2><p>Email Titus de Bruijn at <Contact/>. Include your device, app version and what happened. Leave out passwords, invitation codes and arrival links.</p>
      <h3>Can’t sign in?</h3><p>Enter your email on the login screen and choose “Forgot your password?”. Check your spam folder and open the latest email.</p>
      <h3>Missing reminders?</h3><p>Allow notifications in your device settings. Check the reminder time and rest days in TidyRally. If you use Safari on iPhone, add the app to your Home Screen first.</p>
      <h3>Offline?</h3><p>Open today’s round while connected first. Check off tasks offline, then reconnect before signing out or removing the app.</p>
      <h3>Leaving?</h3><p>Open Settings to export your data or delete your account. Shared tasks remain for the rest of the household.</p>
    </>}</section>
    <section lang="nl" id="nl"><h2>{privacy ? 'Privacybeleid' : 'Hulp en contact'}</h2>{privacy ? <PrivacyNL/> : <>
      <p>Mail Titus de Bruijn via <Contact/>. Vermeld je toestel, appversie en wat er gebeurde. Stuur geen wachtwoorden, uitnodigingscodes of thuiskomstlinks mee.</p>
      <h3>Inloggen lukt niet?</h3><p>Vul je e-mailadres in en kies ‘Wachtwoord vergeten?’. Controleer je spammap en open de nieuwste mail.</p>
      <h3>Geen herinnering?</h3><p>Sta meldingen toe op je telefoon en controleer je tijd en rustdagen in TidyRally. Gebruik je Safari op je iPhone? Zet de app eerst op je beginscherm.</p>
      <h3>Geen verbinding?</h3><p>Open de ronde van vandaag eerst online. Vink offline af en maak weer verbinding voordat je uitlogt of de app verwijdert.</p>
      <h3>Stoppen?</h3><p>Exporteer je gegevens of verwijder je account via Instellingen. Gedeelde taken blijven beschikbaar voor je huisgenoten.</p>
    </>}</section>
  </body></html>)
  writeFileSync('dist/' + (privacy ? 'privacy' : 'support') + '.html', '<!doctype html>' + html)
}
