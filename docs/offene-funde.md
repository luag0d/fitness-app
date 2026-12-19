# Offene Funde

Funde aus Reviews und Prüfungen, die nicht sofort behoben wurden. Ist ein Fund behoben, wird er hier gestrichen. Die Behebung steht dann in der Commit-Message.

## Daten auf dem iPhone nicht mehr vorhanden

**Gefunden:** 19.12.2026 bei der Auswertung der Exporte ([feldcheck.md](feldcheck.md)).

Der Export vom 19.12. enthält nur die Sitzung vom 19.12. Ein Export schreibt immer alle Sitzungen und alle Pakete der Datenbank (`Exporter.write`). Die App hatte die Daten vom 07. bis 10.12. also nicht mehr. Nach [ios-installation.md](ios-installation.md) sollen die Daten beim erneuten Installieren und nach Ablauf der Signatur erhalten bleiben.

Ursache offen. Denkbar sind eine gelöschte App oder eine andere Bundle-ID beim Signieren, weil die Team-ID angehängt werden kann. Beides ist ungeprüft. Bis zur Klärung vor jedem Neuinstallieren einen Export ziehen und auf den PC kopieren.

## Feld-Check mischt Formatversionen

**Gefunden:** 19.12.2026 beim ersten Lauf.

`fieldcheck` rechnet die Abschnitte 3, 4 und 6 über alle Datensätze. Version 25 trägt an Offset 21 und 22 aber keinen Puls und keine RR-Anzahl. Dadurch weist die Puls-Verteilung Werte von 1 bis 29 und 255 aus, die in Version 24 nicht vorkommen, und die RR-Anzahl je Datensatz ist verfälscht.

Vorschlag: Die Abschnitte 3 bis 6 rechnen nur mit Version 24, die übrigen Versionen werden im Überblick getrennt gezählt.

## Feld-Check meldet eine längste Lücke, wenn es keine gibt

**Gefunden:** 19.12.2026 beim Lauf mit dem Export der Web-App.

Gibt es keine Lücke über 5 s, steht in Abschnitt 2 „längste: 0.0 min ab 01.01. 01:00“. Gemeint ist der Unix-Zeitpunkt 0.

Vorschlag: Die Angabe zur längsten Lücke nur ausgeben, wenn es eine gibt.
