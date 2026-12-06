# CLAUDE.md — Arbeitsregeln

## Tech-Stack

Ergänze den Tech Stack hier.

## Architektur-Leitplanken

Ergänze die Leitplanken zur Architektur hier.

## Git

- Gitflow: Arbeit nur in Feature-Branches von `develop` aus; der Hauptbranch heißt `main`.
- Branch-Benennung: `feature/<Slug>` — der Slug beschreibt den Kern der Änderung, z. B. `feature/rechnungen-schnellerfassung` (deutsch oder englisch, Umlaute meiden, keine Leerzeichen).
- **Kleine Commits** mit aussagekräftiger Nachricht auf Deutsch; Konvention: `<Bereich>: <Änderung>`, z. B. `Rechnungen: Rundungsfehler bei automatischer Erstellung beheben`.
- Commit-Messages enthalten **keine KI-Attributierung** und **keine KI-Selbstverweise**: kein `Co-Authored-By:`, `Authored-By:`, `Generated with...`, `Claude-Session:`, etc. (gilt für alle KI-Tools; Eigenwerbung ist verboten)
- **Nie ohne explizite menschliche Anweisung mergen oder pushen**; nie direkt nach `main`.
- Vor dem Merge ein Code-Review durchführen (z. B. `/code-review` oder CodeRabbit).
- **Versionsnummern haben immer drei Segmente** nach Semantic Versioning (`MAJOR.MINOR.PATCH`), z. B. `1.0.0`, `1.1.0` oder `1.0.1` — nie verkürzt wie `1.0`. Das gilt überall: Release-Branch `release/1.1.0`, Tag `v1.1.0`, Überschrift im `CHANGELOG.md`, Commit-Messages.
- **Ein Release erhöht standardmäßig die Minor-Version** (z. B. `1.1.0` → `1.2.0`). Eine neue **Major-Version** (z. B. `2.0.0`) entsteht nur auf ausdrücklichen menschlichen Wunsch.
- **Vor jedem Release einen Security-Check** über alle Änderungen seit dem letzten Release durchführen (z. B. `/security-review`); Funde werden vor dem Release behoben oder bewusst dokumentiert.

## Arbeitsweise

- Bei fehlender oder uneindeutiger Vorgabe **nachfragen statt annehmen**; bei Unsicherheit über projekt- oder framework-spezifische Interna erst in Code bzw. Doku nachschlagen — **nicht raten**. Vor dem Bauen erst einen **Plan** vorschlagen (Plan-Mode), dann in kleinen Commits umsetzen.
- Neue Abhängigkeiten nur nach menschlicher Freigabe; feste Versionsnummern; nur etablierte, gepflegte Open-Source-Pakete. Ein Paket mit einer Handvoll GitHub-Stars kommt nicht in den Auth- oder Zahlungs-Pfad.
- **Deployments löst ausschließlich der Mensch aus.** Die KI bereitet vor (Skripte, Doku, Checklisten), triggert aber kein Deployment.
- Stößt du beim Arbeiten auf übrig gebliebene Vorlagen-Kommentare (PFLICHT-/OPTIONAL-Anweisungen), die längst durch echten Inhalt ersetzt sind: den Nutzer mit einer **deutlichen Warnung** darauf hinweisen und die Platzhalter in einem **separaten Commit** entfernen.
- Doku **in derselben Iteration** wie den Code nachziehen: `README.md` für Einrichtung und Befehle, `docs/` für Konzept, Datenmodell, Feature-Dokus und die Deployment-Checkliste.

## Sprache

- **Deutsch:** UI-Texte, E-Mails, Doku, Commits, Kommunikation.
- **Englisch:** Code (Klassen, Methoden, Variablen, DB-Spalten) sowie etablierte Fachbegriffe.





