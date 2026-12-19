# iOS-App installieren (iloader)

Die App kommt nicht aus dem App Store. GitHub Actions baut sie unsigniert. **iloader** auf dem PC signiert sie mit deiner kostenlosen Apple-ID und installiert sie per Kabel auf dem iPhone. Eine Signatur hält 7 Tage. Danach musst du die App mit iloader erneut installieren.

Stand 09.12.2026. Eigentlich sollte **SideStore** die App direkt auf dem iPhone installieren und erneuern. Seit dem 20.11.2026 scheitert dort aber die Anmeldung (siehe [unten](#sidestore-zurzeit-nicht-nutzbar)). Bis ein offizielles Update das behebt, läuft alles über iloader.

## Einmalig einrichten

Du brauchst einen Windows-PC, ein USB-Kabel und eine Apple-ID.

1. **Entwicklermodus** einschalten: Einstellungen → Datenschutz & Sicherheit → Entwicklermodus. Das iPhone startet danach neu.
2. Auf dem PC **iloader** installieren, nur von [iloader.app](https://iloader.app) oder [GitHub](https://github.com/nab138/iloader). Unter Windows braucht iloader iTunes von der Apple-Website (nicht aus dem Microsoft Store) oder die App „Apple Geräte“.
3. iPhone per Kabel anschließen, dem PC vertrauen und in iloader mit der Apple-ID anmelden.

## Jede neue Version installieren

1. Auf GitHub: **Actions → „iOS“ → „Run workflow“**, den Branch wählen und starten. Der Lauf dauert ein paar Minuten.
2. Im fertigen Lauf unter **Artifacts** `FitnessTracker-<Nummer>` auf den PC herunterladen und entpacken. Darin liegt `FitnessTracker.ipa`.
3. iPhone per Kabel anschließen. In iloader **„Import IPA“** wählen und `FitnessTracker.ipa` auswählen. iloader signiert und installiert die App.
4. Beim ersten Mal dem Entwicklerzertifikat vertrauen: Einstellungen → Allgemein → VPN & Geräteverwaltung → Eintrag unter „Entwickler-App“ → „Vertrauen“. Dafür braucht das iPhone Internet.
5. App öffnen. Unter „Installierter Stand“ müssen Build und Commit zum Lauf auf GitHub passen.

Eine neue Version über die alte zu installieren **behält die Daten**. Löschst du die App, sind ihre Daten weg. Vorher einen Export ziehen und auf den PC kopieren.

## Jede Woche erneuern

- Vor Ablauf der 7 Tage die App mit iloader erneut installieren (Schritt 3 oben). Dafür reicht dieselbe `FitnessTracker.ipa`, ein neuer Build ist nicht nötig. Die Daten bleiben erhalten.
- Ist die Signatur abgelaufen, startet die App nicht mehr. Die Daten sind dann trotzdem noch da. Nach dem erneuten Installieren geht es weiter.

## Anmeldung in iloader scheitert mit 503

Meldung wie `HTTP status server error (503 Service Temporarily Unavailable) for url (https://gsa.apple.com/grandslam/GsService2)` nach „Failed to get xcode token from Apple account“. Der Fehler kommt von Apples Anmeldeserver, nicht von Apple-ID oder Passwort.

1. In iloader **„Reset Anisette State“** wählen und neu anmelden. Am 19.12.2026 hat das mit iloader 2.4.5 gereicht.
2. Hilft das nicht: einige Stunden warten und einmal erneut versuchen. Nicht oft hintereinander, sonst bremst Apple mit `429 Too Many Requests`.
3. Auf ein neues iloader-Release achten. Seit September 2026 trat der Fehler mehrfach nach Änderungen bei Apple auf und war jeweils nach ein bis drei Tagen per Update behoben.

Passwort nicht ändern, keine andere Apple-ID nehmen und keine inoffiziellen Builds oder Patches aus den Issues installieren.

## Grenzen der kostenlosen Apple-ID

- Höchstens **3 selbst installierte Apps** gleichzeitig.
- Höchstens **10 App-IDs pro Woche**. Neue Versionen derselben App verbrauchen keine neue ID.
- Beim Signieren kann deine Team-ID an die Bundle-ID angehängt werden (`de.fitnesstracker.app.<TeamID>`). Das ist normal.

## SideStore: zurzeit nicht nutzbar

Mit SideStore ginge Installieren und Erneuern ohne PC. Die Anmeldung in SideStore 0.7.0 schlägt seit dem 20.11.2026 fehl, je nach Einstellung mit `HTTP 401` (PTM/TK endpoint) oder `503 Service Temporarily Unavailable`. Ursache ist eine Änderung bei Apple, siehe [SideStore Issue #1745](https://github.com/SideStore/SideStore/issues/1745). An Apple-ID oder Passwort liegt es nicht.

- Auf ein **offizielles** SideStore-Update warten, dann SideStore mit iloader neu installieren und die [offizielle Anleitung](https://docs.sidestore.io/docs/installation) befolgen (zusätzlich LocalDevVPN aus dem App Store und die Pairing-Datei über iloader).
- **Keine inoffiziellen SideStore-Builds mit „Fix“ installieren.** In diese App gibst du dein Apple-ID-Passwort ein.
- Ein installiertes, nicht nutzbares SideStore kann gelöscht werden. Das gibt einen der 3 App-Plätze frei.

## Wichtig für den Sync im Hintergrund (ab 0.4.0)

- Die App **nicht im App-Umschalter wegwischen**. Sonst weckt iOS sie für Bluetooth nicht mehr im Hintergrund, bis du sie wieder öffnest.
- Läuft die Signatur ab, synchronisiert die App auch im Hintergrund nicht mehr. Deshalb rechtzeitig erneuern.
