# Deployment-Checkliste

Deployments löst ausschließlich der Mensch aus.

## iOS-App

Der Workflow `.github/workflows/ios.yml` läuft nur, wenn er von Hand gestartet wird. Er erzeugt mit XcodeGen das Projekt, baut die App unsigniert und stellt `FitnessTracker.ipa` als Artefakt bereit (14 Tage aufbewahrt).

- [ ] Keine Exporte oder Mitschnitte im Commit (`git status`, siehe `.gitignore`)
- [ ] Branch gepusht
- [ ] Actions → „iOS“ → „Run workflow“ → Branch wählen → starten
- [ ] Artefakt `FitnessTracker-<Nummer>` laden und mit iloader installieren, siehe [ios-installation.md](ios-installation.md)
- [ ] In der App unter „Installierter Stand“ Build-Nummer und Commit prüfen

## Alte Seite auf GitHub Pages

Die Web-App ist seit Version 0.7.0 entfernt, ihr Code liegt in der Git-Historie. Die zuletzt veröffentlichte Seite bleibt online, bis der Mensch sie im Repo unter Settings → Pages abschaltet.

Das Repo ist bewusst öffentlich. Deshalb kommen nie persönliche Daten hinein, weder als Export oder Mitschnitt noch in der Doku.
