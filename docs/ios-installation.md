# iOS-App installieren (SideStore)

Die App kommt nicht aus dem App Store. GitHub Actions baut sie unsigniert, **SideStore** signiert sie auf dem iPhone mit deiner kostenlosen Apple-ID und installiert sie. Eine Signatur hält 7 Tage. Danach muss SideStore die App erneuern.

Stand 09.12.2026. SideStore ändert sich häufig. Bei Abweichungen gilt die offizielle Anleitung unter [docs.sidestore.io](https://docs.sidestore.io/docs/installation).

## Einmalig: SideStore einrichten

Du brauchst einen Windows-PC, WLAN, eine Apple-ID und auf dem iPhone einen Code.

1. **Entwicklermodus** einschalten: Einstellungen → Datenschutz & Sicherheit → Entwicklermodus. Das iPhone startet danach neu.
2. Auf dem iPhone **LocalDevVPN** aus dem App Store installieren. StosVPN und WireGuard sind veraltet.
3. Auf dem PC **iloader** installieren (iloader.app). Unter Windows braucht iloader iTunes von der Apple-Website (nicht aus dem Microsoft Store) oder die App „Apple Geräte“.
4. iPhone per Kabel anschließen und dem PC vertrauen. Dann mit iloader **SideStore** installieren und mit der Apple-ID anmelden.
   - **Mindestens Version 0.7.0** verwenden. Bis 0.6.4 ist die Anmeldung kaputt.
5. iloader legt die **Pairing-Datei** auf dem iPhone ab („Manage Pairing File“ → „Place“). Nach einem iOS-Update kann sie ungültig werden. Dann diesen Schritt wiederholen.
6. Auf dem iPhone dem Entwicklerzertifikat vertrauen: Einstellungen → Allgemein → VPN & Geräteverwaltung.

Ab hier braucht SideStore den PC nicht mehr.

## Jede neue Version installieren

1. Auf GitHub: **Actions → „iOS“ → „Run workflow“**, den Branch wählen und starten. Der Lauf dauert ein paar Minuten.
2. Im fertigen Lauf unter **Artifacts** `FitnessTracker-<Nummer>` herunterladen, am besten direkt auf dem iPhone in Safari (bei GitHub angemeldet). Die Datei landet in der Dateien-App.
3. In der Dateien-App auf die Zip-Datei tippen, dann entpackt sie sich zu `FitnessTracker.ipa`.
4. **LocalDevVPN** einschalten.
5. SideStore → **My Apps** → **+** → `FitnessTracker.ipa` wählen.
6. App öffnen. Unter „Installierter Stand“ müssen Build und Commit zum Lauf auf GitHub passen.

Eine neue Version über die alte zu installieren **behält die Daten**. Löschst du die App, sind ihre Daten weg.

## Jede Woche erneuern

- SideStore öffnen, LocalDevVPN einschalten, **My Apps → Refresh All**.
- Läuft die Signatur ab, startet die App nicht mehr. Die Daten bleiben erhalten, nach dem Erneuern geht es weiter.

## Grenzen der kostenlosen Apple-ID

- Höchstens **3 Apps** gleichzeitig, SideStore zählt mit.
- Höchstens **10 App-IDs pro Woche**. Neue Versionen derselben App verbrauchen keine neue ID.
- SideStore hängt deine Team-ID an die Bundle-ID an (`de.fitnesstracker.app.<TeamID>`). Das ist normal.

## Später wichtig (ab dem Sync im Hintergrund)

- Die App **nicht im App-Umschalter wegwischen**. Sonst weckt iOS sie für Bluetooth nicht mehr im Hintergrund, bis du sie wieder öffnest.
