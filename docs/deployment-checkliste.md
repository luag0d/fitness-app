# Deployment-Checkliste

Deployments löst ausschließlich der Mensch aus.

## iOS-App

Der Workflow `.github/workflows/ios.yml` läuft nur, wenn er von Hand gestartet wird. Er erzeugt mit XcodeGen das Projekt, baut die App unsigniert und stellt `FitnessTracker.ipa` als Artefakt bereit (14 Tage aufbewahrt).

- [ ] Keine Exporte oder Mitschnitte im Commit (`git status`, siehe `.gitignore`)
- [ ] Branch gepusht
- [ ] Actions → „iOS“ → „Run workflow“ → Branch wählen → starten
- [ ] Artefakt `FitnessTracker-<Nummer>` laden und mit SideStore installieren, siehe [ios-installation.md](ios-installation.md)
- [ ] In der App unter „Installierter Stand“ Build-Nummer und Commit prüfen

## Web-App (GitHub Pages, übergangsweise)

Der Workflow `.github/workflows/pages.yml` läuft nur, wenn er von Hand gestartet wird. Er führt erst die Tests aus und veröffentlicht dann nur den Ordner `app/`.

### Einmalig einrichten

1. Auf GitHub ein Repository anlegen. Öffentlich ist nötig für GitHub Pages im kostenlosen Plan. Das ist unkritisch, solange dort nur Code liegt und nie Daten.
2. Lokal das Remote eintragen und die Branches pushen:
   ```bash
   git remote add origin git@github.com:<konto>/<repo>.git
   ```
   ```bash
   git push -u origin develop feature/verbindungstest
   ```
3. Auf GitHub: Settings → Pages → Source: **GitHub Actions**.
4. Settings → Environments → `github-pages` → Deployment branches: den Branch erlauben, von dem veröffentlicht werden soll (für Phase 1 `feature/verbindungstest` oder `develop`).

### Jedes Deployment

- [ ] `npm test` lokal grün
- [ ] Keine Exporte oder Mitschnitte im Commit (`git status`, siehe `.gitignore`)
- [ ] Branch gepusht
- [ ] Actions → „Pages“ → „Run workflow“ → Branch wählen → starten
- [ ] Nach dem Lauf die URL aus dem Job `deploy` in Bluefy öffnen
- [ ] Versionsnummer unten auf der Seite prüfen

### Hinweise

- Bluefy muss die Seite über HTTPS laden, das erledigt GitHub Pages.
- Die Seite setzt eine Content-Security-Policy: kein fremdes Skript, keine Verbindung zu anderen Servern.
- Für den Home-Bildschirm: in Bluefy über das Teilen-Menü „Zum Home-Bildschirm“, sobald es die Oberfläche aus einer späteren Phase gibt.
