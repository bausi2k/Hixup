# Hixup

Native macOS-App (macOS 26+), die Lags und Hick-ups diagnostiziert: Ein Hintergrundprozess loggt dauerhaft Systemwerte und meldet kritische Zustaende per Notification. Verteilung notarisiert ausserhalb des App Stores.

[![Buy Me A Coffee](https://cdn.buymeacoffee.com/buttons/v2/default-yellow.png)](https://www.buymeacoffee.com/bausi2k)

## Status

Veröffentlicht ist v0.8.0 (GitHub-Release mit unsigniertem DMG); v0.9.0 ist vorbereitet. Funktionsumfang:

- Hintergrunddienst mit Messung alle 5 s (Speicher, Speicherdruck, Pageins/Pageouts, Swap, Gesamt-CPU, Prozesse mit CPU, Energie, RAM-Footprint, Wakeups) und Benachrichtigungen bei Alarmen
- Dock-App und Menüleisten-Symbol (einzeln abschaltbar) mit Popover, Dashboard und Einstellungen (Deutsch/Englisch)
- Marker per Hotkey **⌃⌥⌘H** mit Notiz und Tiefenmessung; Alarme mit Tiefenmessung; Detailfenster mit möglichen Ursachen und Bericht für KI-Analysen
- Empfindlichkeit nach Hunderasse (Labrador, Border Collie, Dobermann) und feine Schwellen
- CI, Dependabot und Release-Pipeline auf GitHub

Offen: signierte und notarisierte Verteilung (bezahltes Developer Program), siehe [docs/notarization.md](docs/notarization.md) und "Offene Punkte und Ideen".

## Architektur

```
HixupApp   SwiftUI: Dock-App und Menüleiste, Popover, Dashboard, Einstellungen
HixupAgent Login-Item: Messung, Regeln, Benachrichtigungen, Hotkey, Notizfeld
HixupCore  Collectors, Regel-Engine, Storage (SQLite), Status, Bericht, Lokalisierung – ohne UI, voll testbar
```

App und Agent teilen sich nur die SQLite-Datei und `settings.json` in `~/Library/Application Support/Hixup/`. Collectors lesen ueber injizierbare Provider (`MemoryStatsProviding`, `ProcessListing`, `SystemDetailProviding`). Die System-Implementierungen nutzen `host_statistics64`, `sysctl`, `libproc` und SystemConfiguration; Tests laufen mit Stubs (255 Tests, Swift Testing).

## Entwicklung

Voraussetzung: Xcode (der Package-Manifest der Command Line Tools kennt macOS 26 nicht).

```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test
```

## Xcode-Projekt

Das Projekt wird mit [XcodeGen](https://github.com/yonaskolb/XcodeGen) aus `project.yml` erzeugt; die `.xcodeproj` ist nicht eingecheckt.

```bash
brew install xcodegen
xcodegen generate && open Hixup.xcodeproj
```

Aenderungen an Targets und Einstellungen gehoeren in `project.yml`, sonst gehen sie beim naechsten `generate` verloren.

- `HixupApp` (`casa.gruber.hixup`): Menueleisten-App mit Schalter fuer den Hintergrunddienst.
- `HixupAgent` (`casa.gruber.hixup.agent`): Hintergrund-App, eingebettet unter `Contents/Library/LoginItems`, misst dauerhaft und sendet Notifications.
- Signierung: Team-ID lokal in `Config/Local.xcconfig` eintragen (Vorlage: `Config/Local.xcconfig.example`, nicht eingecheckt).

Unsigniert bauen (Build und Tests):

```bash
xcodebuild -project Hixup.xcodeproj -scheme HixupApp CODE_SIGNING_ALLOWED=NO build
```

## App-Icon

Das Icon wird per Script erzeugt und als Asset Catalog (`Apps/Shared/Assets.xcassets`) von beiden Targets genutzt. Der Agent braucht es ebenfalls, weil Notifications und die Anmeldeobjekte sein Icon zeigen. Aenderungen am Motiv in `scripts/make-icon.swift`, danach neu erzeugen:

```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift scripts/make-icon.swift
```

An der Spitze der Kurve strahlen Schallboegen ab (der hoerbare "Hix"); kleine Groessen zeigen weniger oder keine Boegen. Das Menueleisten-Symbol bleibt das monochrome SF Symbol `waveform.path.ecg` (Apple HIG).

## Hintergrunddienst

`AgentRunner` misst im Takt von `sampleInterval`, speichert den Snapshot, wertet die Regeln aus und meldet neue Alerts an einen `AlertNotifier`. Messfehler werden protokolliert und beenden den Dienst nicht. Einmal taeglich werden Snapshots ausserhalb der Retention geloescht.

Einstellungen: `~/Library/Application Support/Hixup/settings.json` (wird bei jedem Durchlauf neu gelesen; fehlende Werte nutzen Standardwerte, ungueltige werden begrenzt).

| Schluessel | Standard | Bereich |
|---|---|---|
| `sampleInterval` | 5 | 1–300 s |
| `retentionDays` | 14 | 1–365 |
| `topProcessCount` | 10 | 1–50 |
| `watchedProcessNames` | [] | z. B. `["Citrix Viewer"]` |

**Dienstmodell: Login-Item (geprueft).** Der Agent ist ein eingebettetes Login-Item (`SMAppService.loginItem`). Auf macOS 26 verifiziert (Apple-Development-Signierung):

- Anmeldung ueber den Schalter in der Menueleiste, optional mit Freigabe unter Systemeinstellungen, Allgemein, Anmeldeobjekte.
- Der Agent startet nach einem Absturz (`kill -9`) innerhalb weniger Sekunden automatisch neu.
- Notifications werden zugestellt: Ein Prozess ueber 200 % CPU fuer mehr als 120 s loest eine Meldung mit Prozessnamen aus.
- Der Prozess heisst `casa.gruber.hixup.agent`.

Hinweis zur Team-ID: Sie steht im Feld `OU` des Zertifikats, nicht in der Klammer hinter dem Zertifikatsnamen.

## Storage und Regeln

- `SQLiteSnapshotStore`: Snapshots (Speicher + Top-Prozesse) als JSON in SQLite, Zeitraumabfrage, `purge(olderThan:)` fuer die Retention (Standard 14 Tage).
- `SQLiteEventStore`: ausgeloeste Alerts (JSON) und manuelle Marker (Zeitstempel, optionale Notiz) fuer den Verlauf in der Oberflaeche. Der Agent schreibt jeden Alert hinein; die Retention gilt auch hier.
- Beide Stores teilen sich eine Datei (`hixup.sqlite`) und nutzen den **WAL-Modus** mit `busy_timeout`: Die App kann lesen, waehrend der Agent schreibt.
- `RuleEngine`: Regel = Metrik, Schwellwert, Mindestdauer, Cooldown. Die Zeit stammt aus den Snapshots, nicht aus einer Uhr. Standardregeln: Speicher unter 15 % fuer 60 s (critical), Prozess ueber 200 % CPU fuer 120 s (warning), Prozess ueber 8 W geschaetzte Leistung fuer 120 s (warning).

## Status-Modell

`StatusEvaluator` berechnet aus dem Verlauf der Snapshots den aktuellen Zustand fuer Popover und Dashboard. Er ist zustandslos und liest nur Snapshots; die App braucht den internen Zustand der `RuleEngine` des Agents nicht.

- **Gesamtstatus** (`HealthLevel`): `critical` oder `warning`, sobald eine Regel ihre Mindestdauer erreicht hat; sonst `ok`. `unknown`, wenn keine Daten vorliegen oder der neueste Snapshot aelter als 30 s ist (z. B. Dienst aus).
- **Aktive Verstoesse:** alle aktuell verletzten Regeln mit Wert, Schwelle, Verursacher, Beginn und Dauer. Noch nicht anhaltende Verstoesse werden gelistet (`isSustained == false`), heben den Status aber nicht an.
- **Verursacher:** Prozesse gleichen Namens werden zusammengefasst und ueber ein Fenster von 30 s gemittelt. Die Rangliste ordnet nach einem Score (Summe der Verhaeltnisse zu den Referenzwerten). Als Grund (`reasons`) gelten CPU ab 150 %, Energie ab 5 W, Speicher ab 4 GiB und Wakeups ab 1000/s.
- Die letzten Alerts werden durchgereicht.

## Energie

Hixup zeigt zwei Werte: die **Leistung des ganzen Macs** (gemessen, `SystemPowerCollector` liest `SystemLoad` in Milliwatt aus `PowerTelemetryData` des Treibers AppleSmartBattery; inklusive Display, Grafik und System) und die **Energie der Apps** (Schätzung je Prozess, siehe unten). Desktop-Macs ohne Akku liefern keine Telemetrie; dann zeigt das Dashboard nur die Apps.

Pro Prozess erfasst Hixup die vom System geschaetzte Energie (`proc_pid_rusage`, `ri_energy_nj`) als Leistung in Watt sowie Wakeups pro Sekunde. Das ist eine Schaetzung des Systems, kein Messgeraet. Orientierung auf Apple Silicon: ein voll ausgelasteter Kern liegt bei rund 6 W, vier Threads bei rund 13 W. Daher feuert die Standardregel erst ab 8 W. Prozesse mit hohem Verbrauch und niedriger CPU-Last (z. B. GPU-lastig) werden zusaetzlich zur Top-N nach CPU erfasst.

## Laufzeit

macOS beendet Apps ohne offenes Fenster sonst still ("Automatic Termination"). App und Agent schalten das ab (`NSSupportsAutomaticTermination = false` in `project.yml`, `AutomaticTerminationGuard.keepAlive()` beim Start), damit Menueleiste und Messung dauerhaft laufen.

## Absturzberichte

Mit Einwilligung ("Absturzberichte senden" in den Einstellungen, Standard aus) melden App und Agent Abstürze und Hänger an Sentry (Projekt `klox-43/hixup`, EU-Region). `sendDefaultPii` ist aus, automatische Breadcrumbs ebenso; Messwerte und Prozessnamen werden nicht gesendet. Die Entscheidung trifft `CrashReportingConfiguration` (Einwilligung plus DSN), den Start `Apps/Shared/CrashReporter.swift`.

- Lokal: `SENTRY_DSN` in `Config/Local.xcconfig` (Vorlage: `Local.xcconfig.example`, `//` als `/$()/` schreiben).
- Release: GitHub-Variablen `SENTRY_DSN`, `SENTRY_ORG`, `SENTRY_PROJECT` und Secret `SENTRY_AUTH_TOKEN` (dSYM-Upload per `sentry-cli`).

## Bekannte Einschraenkungen

- `kernel_task` (PID 0) ist ueber `libproc` ohne Root nicht lesbar und fehlt in der Prozessliste; seine Last erscheint in der Gesamt-CPU.

Die urspruenglichen Diagnose-Scripts bleiben vorerst als Referenz im Repo `scripts`.

## Menueleisten-Popover

Das Symbol in der Menueleiste zeigt den Zustand (Puls normal, Dreieck bei Warnung, Achteck bei Kritisch). Ein Klick oeffnet das Popover mit Status, Verlaufskacheln, ueberschrittenen Schwellen und den ressourcenhungrigsten Apps. Die App liest dafuer alle 5 s ueber `StatusService` die Datenbank, die der Agent befuellt; Logik und Texte liegen in `HixupCore`, die Views in `Apps/HixupApp/Views`.

## Dashboard

"Dashboard öffnen" im Popover zeigt oben Hixup als Hund im aktuellen Zustand und vier große Zahlen (freier Speicher, CPU gesamt, Energie, Alarme im Zeitraum). Darunter folgen Verlaufsdiagramme mit Kennzahlenleiste (Min, Ø, Max, Zeit jenseits der Schwelle; `SeriesSummary`), dann (freier Speicher, CPU gesamt, Energie) im 2x2-Raster mit beschrifteten Schwellenlinien und Tooltip, die Tabelle der ressourcenhungrigsten Apps und die Ereignisse (nach Tag gruppiert, filterbar) mit Vorschau der moeglichen Ursachen fuer 1 Std., 24 Std. oder 14 Tage. Ein Klick waehlt ein Ereignis fuer die Vorschau, ein Doppelklick oder "Details…" oeffnet das Detailfenster. `HistoryService` duennt lange Zeitraeume SQL-seitig auf ca. 400 Punkte aus. Das Diagramm behaelt je Zeitabschnitt den am hoechsten belasteten Snapshot (kurze Spitzen bleiben sichtbar); die Rangliste der ressourcenhungrigsten Apps nutzt gleichmaessig verteilte Stichproben, damit sie nicht nach oben verzerrt wird.

## Einstellungen und Marker

Das Einstellungsfenster schreibt `~/Library/Application Support/Hixup/settings.json`; der Agent liest sie bei jeder Messung neu. Mit **⌃⌥⌘H** (oder "Marker setzen" im Popover) markierst Du den Moment, in dem es ruckelt. Marker erscheinen im Dashboard als blaue Linien. Der Hotkey laeuft im Agent und funktioniert daher auch, wenn die App beendet ist.

## Release

Hinweis: Der Agent wird von launchd per Bundle-ID gefunden. Jede registrierte Kopie von `Hixup.app` (z. B. Build-Ordner) kann statt `/Applications/Hixup.app` gestartet werden. `build-release.sh` meldet seine Kopie daher ab. Startet der Agent trotzdem aus einem Build-Ordner (pruefen mit `lsof -p $(pgrep -f casa.gruber.hixup.agent) | grep MacOS`), die Kopie mit `lsregister -u <Pfad>` abmelden und den Hintergrunddienst im Popover aus- und wieder einschalten.

`scripts/build-release.sh` baut die App und packt `dist/Hixup-<Version>.dmg`. Ohne Zertifikat ist das DMG unsigniert und nur zum Testen gedacht; die Registrierung des Hintergrunddienstes funktioniert so nicht zuverlaessig. Fuer die oeffentliche Verteilung noetig: Developer-ID-Zertifikat, `TEAM_ID`, `DEVELOPER_ID` und ein `notarytool`-Profil (`NOTARY_PROFILE`). Pushes von `v*`-Tags loesen den Release-Workflow aus; Dependabot haelt Actions und Swift-Pakete aktuell.

## Schwellen anpassen

Das Einstellungsfenster hat Reiter in der Symbolleiste (Alarme, Messung, Marker, Darstellung, Datenschutz), wie es die HIG für App-Einstellungen vorsieht. Änderungen gelten sofort: `SettingsView` speichert per `task(id:)` nach 0,5 s Ruhe und schreibt nur bei echten Änderungen (`AgentSettings.save(to:ifChangedFrom:)`). Im Einstellungsfenster stellst Du ein, ab wann Hixup warnt (freier Speicher, Prozess-CPU, Prozess-Energie) und wie lange der Zustand anhalten muss. Der Agent uebernimmt Aenderungen bei der naechsten Messung; Popover und Dashboard nutzen dieselben Werte.

Unter *Immer erfassen* pflegst Du Prozesse, die Hixup bei jeder Messung aufnimmt, auch ohne Last. **+** zeigt die laufenden Prozesse mit genau den Namen, die Hixup misst (`SystemProcessLister`), damit es keine Tippfehler gibt; Namen nicht laufender Prozesse gibst Du unten im Popover ein. `WatchedProcessList` verhindert leere Einträge und Duplikate.

## Temperatur

`ThermalCollector` misst bei jedem Snapshot die Temperatur. `SMCTemperatureSensor` zählt beim ersten Aufruf die SMC-Schlüssel `Tp…`/`Te…` (Leistungs- und Effizienzkerne) und `Tg…` (GPU) auf, über `SMCConnection`, die sich die Verbindung mit `SMCPowerSensor` teilt. Danach liest er nur noch diese Schlüssel. `TemperatureSummary` nimmt je Gruppe den heißesten Wert zwischen 20 und 125 °C, denn ungenutzte Schlüssel liefern -4, 0 oder 40 °C. Dazu kommt `ProcessInfo.thermalState` als `ThermalLevel`. Gespeichert wird das im Snapshot (`thermal`) und in den Spalten `t_cpu`, `t_gpu` und `t_level`.

Im Dashboard zeigt die Kachel „Temperatur CPU“ den heißesten Kern. Die Ampel folgt der thermischen Stufe: ab „erhöht“ orange, „kritisch“ rot. Die Füllung reicht bis 100 °C. Das Diagramm zeigt den heißesten CPU-Kern, die GPU gestrichelt und Abschnitte mit erhöhter Stufe hinterlegt (`ThermalSpans`). Wie die Leistung braucht das den Zugriff auf `AppleSMC` und geht deshalb nicht in der App-Store-Sandbox.

## Gesamt-CPU

Neben der Last einzelner Prozesse misst der Agent die Gesamtauslastung aller Kerne. Sie enthaelt auch Last, die keinem erfassten Prozess zugeordnet ist (z. B. `kernel_task`, das ueber die Prozessliste nicht sichtbar ist). Die Regel "Gesamt-CPU-Last hoch" warnt, wenn sie laenger ueber der Schwelle liegt.

## Empfindlichkeit

In den Einstellungen waehlt ein Schieberegler die Alarm-Schwellen: Labrador (gelassen), Border Collie (Standard) oder Dobermann (wachsam). Die Feineinstellung der einzelnen Werte bleibt moeglich.

## Sprache

Hixup gibt es auf Deutsch und Englisch. In den Einstellungen waehlt "Sprache" zwischen System, Deutsch und English; die Auswahl gilt sofort und wird auch vom Hintergrunddienst fuer Benachrichtigungen genutzt. Neue Texte werden als Schluessel (deutscher Text) in `Sources/HixupCore/Resources/{de,en}.lproj/Localizable.strings` eingetragen.

## Dock und Menueleiste

Hixup ist eine Dock-App mit Hauptfenster und Menues; das Menueleisten-Symbol ist ein Helfer (Vorbild Docker Desktop). Mit Helfer steht Hixup nur im Dock, solange ein Fenster offen ist (`AppVisibility.showsDockIcon(windowOpen:)`); das Schliessen des Dashboards beendet die App nicht. Erneutes Oeffnen oder ein Dock-Klick ohne Fenster oeffnet das Dashboard. Das Ablage-Menue enthaelt "Dashboard öffnen" (⌘0) und "Marker setzen". In den Einstellungen lassen sich Dock-Symbol und Menueleisten-Symbol getrennt abschalten, mindestens eines bleibt aktiv.

## Notarisierung

Schritte fuer ein signiertes, notarisiertes DMG stehen in [docs/notarization.md](docs/notarization.md).

## Tiefenmessung am Marker

Beim Setzen eines Markers erfasst Hixup einmalig Speicherdruck, Swap, thermischen Zustand, Energiesparmodus und Netzwerkdaten (Schnittstelle, Latenz und Paketverlust zum Router und per Ping zu 1.1.1.1). Die Werte hängen am Marker und dienen der Ursachenanalyse, z. B. im geplanten Export für KI-Analysen.

Zusätzlich liest Hixup am Marker die fünf Prozesse mit dem größten Speicher-Footprint über alle Benutzer (`top -l 1 -o mem -n 5`, ca. 0,7 s; `top` kürzt Namen, der volle Name kommt über die PID). Im 5-s-Takt sieht Hixup den Footprint (`ri_phys_footprint`) nur für eigene Prozesse; die Top 5 nach Speicher sind dort immer in der Auswahl, auch ohne CPU-Last.

**Befund Speicherknappheit:** Druck *kritisch* → Hoch; *Warnung* → Mittel, mit anhaltenden Pageins Hoch; *normal* nur bei anhaltenden Pageins (über 1.000/s in zwei aufeinanderfolgenden Messpunkten, also ca. 10 s) **und** mindestens 64 MB Swap-Zuwachs im Fenster → Mittel. Wenig freier Speicher allein ist kein Befund mehr (macOS nutzt freien Speicher als Cache), steht aber als Info-Zeile im Block *Speicher* des Berichts. Der größte Verbraucher wird genannt; bei einer VM folgt der Hinweis auf ihre RAM-Einstellung.

**Befund CPU je App:** Prozesse werden über die äußerste `.app` im Pfad ihrer App zugeordnet (`ProcessSample.appName`). Liegt eine App mit allen Helfern in drei aufeinanderfolgenden Messpunkten (ca. 15 s) über 80 %, meldet die Marker-Diagnose *Hohe CPU-Last* (Mittel) mit App, Prozesszahl und Spitze (`AppLoadAnalysis`). Das wirkt nur in der Diagnose; die Alarm-Regel bleibt bei 200 % / 120 s. Rangliste und Dashboard gruppieren weiterhin nach Prozessname.

**Netzwerk am Marker:** Hixup pingt das Gateway der primären Route und, wenn diese ein VPN ist, zusätzlich den Router der physischen Schnittstelle (`SCDynamicStore`, `State:/Network/Service/*/IPv4`). *Netzwerkprobleme* gilt nur für das lokale Gateway (über 20 ms, über 1 % Verlust) und das Internet. Die Strecke durch den Tunnel bewertet der Befund *VPN-Strecke* (Verlust ab 5 %, oder doppelte Latenz gegenüber dem Mittel früherer VPN-Marker der letzten 7 Tage, `VPNBaseline`). WLAN-Werte kommen aus CoreWLAN (`wlanChannel`, `rssiValue`, `noiseMeasurement`, `transmitRate`) und brauchen keine Ortungsfreigabe; SSID und BSSID liest Hixup nicht. Ein iPhone-Hotspot wird am Netz 172.20.10.0/28 erkannt.

**Bluetooth am Marker:** Eingabegeräte kommen aus der HID-Liste von IOKit (`Transport` = Bluetooth/Bluetooth Low Energy, Generic Desktop 6/7 = Tastatur, 1/2 = Zeigegerät, gezählt je `LocationID`), Headsets aus CoreAudio (Transport Bluetooth, je Geräte-UID ohne `:input`/`:output`). *Telefonie-Modus* heißt: Der Bluetooth-Eingang läuft gerade mit höchstens 16 kHz; im Leerlauf melden Headsets 16 kHz ebenfalls, deshalb zählt nur ein laufender Eingang. Gespeichert werden nur Anzahlen. Eine Bluetooth-Freigabe ist nicht nötig.

**Diagnoseberichte, Eigenlast, Anonymisierung:** Am Marker liest Hixup Dateinamen und Änderungszeit in `~/Library/Logs/DiagnosticReports` und `/Library/Logs/DiagnosticReports` (beides ohne Root lesbar) von 5 min vor dem Marker bis zum Ende der Messung (`DiagnosticReport`). Gespeichert werden App, Art und Zeit, nicht der Inhalt und nicht der Rechnername aus dem Dateinamen. Hänger, Stocken, Absturz und Jetsam ergeben den Befund *Diagnosebericht von macOS*. `MeasurementCost` hält Dauer und CPU-Zeit der Tiefenmessung fest (inkl. `ping`/`top`, Ziel unter 5 s). `ReportAnonymizer` ersetzt im fertigen Bericht Benutzer- und Rechnernamen.

**Leistungsaufteilung:** `ComponentPowerCollector` liest die Gruppe *Energy Model* über `libIOReport` (zur Laufzeit per `dlopen` geladen, private Apple-Schnittstelle, ohne Root) und rechnet die Kanäle `CPU Energy`, `GPU Energy`, `ANE` und `DRAM` aus der Differenz zweier Messungen in Watt um. Der Rest zur gemessenen Gesamtlast (`SystemLoad`) sind Bildschirm, SSD und Anschlüsse. Die Werte landen im Snapshot und in den Spalten `pw_cpu`, `pw_gpu`, `pw_ane`, `pw_dram`. Ohne IOReport bleibt es bei der Gesamtleistung. Externe Bildschirme sind nicht messbar.

**Gesamtleistung und Live-Modus:** `SystemPowerCollector` liest zuerst `PSTR` über `SMCPowerSensor` (IOKit `AppleSMC`, ohne Root, jede Sekunde neu). Fehlt der Schlüssel, bildet er aus `AccumulatedSystemLoad` und `SystemLoadAccumulatorCount` des Akku-Treibers den Mittelwert seit dessen letzter Aktualisierung (~60 s). Die CPU- und RAM-Zähler von IOReport springen nur etwa alle 2 s; `LivePowerSampler` mittelt deshalb Gesamtwert und Aufteilung über dasselbe Fenster. Er läuft nur, solange die App aktiv und das Dashboard sichtbar ist (`LivePowerModel`). Das Tempo kommt aus `PowerUpdatePace`: standardmäßig ruhig (alle 3 s, Fenster 15 s, Übergang 2,5 s), mit der Einstellung „Quick Power Updates“ wie früher (1 s, 5 s, 1,2 s).

## Marker-Export für KI

Im Dashboard erzeugt "Für KI exportieren" (Bereich Ereignisse) einen Markdown-Bericht mit den Messwerten rund um die Marker (±5 Minuten), der Tiefenmessung, Systeminfos und einem Analyseauftrag. Der Bericht landet in der Zwischenablage oder in einer Datei und lässt sich direkt in eine KI einfügen. Er enthält nur Prozessnamen und Messwerte. Ein einzelner Marker lässt sich per Rechtsklick exportieren.

## Marker-Details

Ein Klick auf einen Marker im Dashboard zeigt die Messwerte zum Zeitpunkt, mögliche Ursachen (regelbasierte Einschätzung, keine Gewissheit) und eine Vorschau des Berichts, der an eine KI übergeben werden kann. Hixup sendet selbst nichts; der Bericht verlässt die App nur, wenn er kopiert oder gesichert wird.

## Speicherdruck-Alarm

Neben dem freien Speicher überwacht Hixup den Speicherdruck, den macOS selbst meldet (normal, Warnung, kritisch). Bei anhaltender Warnung entsteht ein Alarm "Speicherdruck erhöht", bei kritischem Druck "Speicherdruck kritisch". Der Alarm lässt sich in den Einstellungen (Feineinstellung) abschalten.

## Ressourcenverbrauch

Hixup soll selbst kaum Last erzeugen: Der Hintergrunddienst braucht rund 0,2 % CPU und 9 MB, die App im Ruhezustand rund 0,3 % CPU und 30 MB. Popover und Dashboard lesen nur, solange sie sichtbar sind, und Diagramme werden aus vorberechneten Spalten gelesen statt aus dem JSON der Snapshots.

## Notiz zum Marker

Nach dem Hotkey fragt ein kleines Feld "Was hakt?" nach einem Stichwort. Die Notiz lässt sich später im Marker-Detailfenster ändern und fließt in den Bericht für die KI-Analyse ein.

## Alarme analysieren

Ein Klick auf einen Alarm im Dashboard zeigt Auslöser, Messwerte und mögliche Ursachen und erzeugt denselben Bericht wie für Marker. Beim Auslösen eines Alarms misst Hixup zusätzlich einmalig Netzwerk, Swap und Thermik (drei Pings an 1.1.1.1).

## Weiterarbeiten

Einstieg nach einer Pause:

```bash
cd Hixup && git checkout main && git pull
xcodegen generate
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild -project Hixup.xcodeproj -scheme HixupApp -configuration Debug -derivedDataPath .build/xcode -allowProvisioningUpdates build
```

Den Build installieren und den Dienst neu starten:

```bash
pkill -x Hixup; pkill -f casa.gruber.hixup.agent; rm -rf /Applications/Hixup.app && cp -R .build/xcode/Build/Products/Debug/Hixup.app /Applications/ && open /Applications/Hixup.app
```

Arbeitsweise: pro Aenderung ein `feature/`- oder `bugfix/`-Branch, Tests zuerst, `CHANGELOG.md` und diese README pflegen, je Branch eine Datei in `docs/commits/`. Gemergt wird auf `main` durch den Projektinhaber; Releases entstehen per Tag `vX.Y.Z` (der Workflow baut das DMG). Neue Texte kommen als deutscher Schluessel in beide `Localizable.strings` (siehe "Sprache"); ein Test prueft, dass jeder Schluessel uebersetzt ist.

Hinweise aus der Praxis:

- Signierte Debug-Builds laufen mit dem kostenlosen Apple-Konto; das unsignierte DMG startet auf verwalteten Geraeten mit Device Policy nicht.
- `swift test` braucht Xcode als Toolchain (`DEVELOPER_DIR`), nicht die Command Line Tools.
- Der Debug-Build braucht mehr Speicher als das Release; Verbrauchsmessungen gelten fuer den Release-Build (Ruhezustand rund 0,3 % CPU und 30 MB).
- Das Entwicklungsboard (`.wallpainter/`, Wallpainter-Protokoll) ist lokal und nicht Teil des Repos.

## Offene Punkte und Ideen

- Signierte und notarisierte Verteilung, danach Signierung im Release-Workflow
- Speicherdruck als eigenes Diagramm im Dashboard
- Netzwerk (Latenz, Schnittstelle) dauerhaft statt nur bei Marker und Alarm messen
- Klick auf eine Benachrichtigung oeffnet das Detailfenster des Alarms
- Ziel der Internet-Latenz (derzeit 1.1.1.1) einstellbar machen
- Schwerpunkt der Marker-Einschaetzung erweitern (Festplatte, GPU werden nicht erfasst)
- Menueleisten-Symbol laeuft ueber SwiftUI `MenuBarExtra`; dessen Setter-Aufrufe sind die Ursache des frueheren Fokus-Problems (siehe Changelog "Fix: Fokus-Diebstahl")
