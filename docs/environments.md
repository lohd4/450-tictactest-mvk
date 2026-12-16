# Umgebungskonzept (Auftrag 324-1)

Dieses Dokument hält fest, welche Umgebungen TicTacTest hat, wofür jede da ist
und was zwischen ihnen gleich bleiben muss. Es ist die Grundlage für
Auftrag 324-2 (prod aufbauen), 324-3 (Promotion und Hotfix) und 450-1
(Testkonzept und Quality Gates).

Vorgelagert: [docs/deployment.md](deployment.md) beschreibt die heutige
Infrastruktur und das Deployment, [docs/webkonsole.md](webkonsole.md) die
Web-Konsole selbst, [RELEASE.md](../RELEASE.md) den Release-Prozess.

> **Status dieses Dokuments:** Teil 2 (Umgebungsmatrix) und Teil 3
> (Szenarien A–D) sind ausgefüllt. Teil 1 (Diskussion), die
> Gleich/verschieden-Analyse unter der Matrix und Teil 4 (verbindlicher
> Ablauf) folgen.
>
> **Angebaut:** [Auftrag 324-2 – Aus einer Umgebung werden zwei](#auftrag-324-2--aus-einer-umgebung-werden-zwei)
> am Ende dieses Dokuments (Ansatzwahl, State-Migration, prod, Unterschiede).
> Die Pipeline dazu – Promotion, Gates, Hotfix – steht in
> [docs/deployment.md](deployment.md).
>
> **Zur Status-Spalte der Matrix:** sie beschreibt den Stand von Auftrag 324-1.
> Mehrere 🧩 sind seither umgesetzt; was genau, steht in der Tabelle unter
> [Teil 5 – Unterschiede zwischen staging und prod](#teil-5--unterschiede-zwischen-staging-und-prod)
> und in der Gate-Tabelle des Testkonzepts (§5.7). Die Matrix selbst bleibt als
> Momentaufnahme von 324-1 stehen, damit der Fortschritt sichtbar bleibt.

---

## Teil 2 – Umgebungsmatrix

### Leitlinie

Die drei Umgebungen unterscheiden sich entlang **einer** Achse, und zwar
bewusst und in jeder Zeile gleich gerichtet:

| | Leitlinie |
| --- | --- |
| **dev** | **Vollständig unbeschränkt.** Maximale Freiheit, maximale Sichtbarkeit. Alles ist erlaubt, nichts muss überleben, niemand muss gefragt werden. Die Umgebung darf jederzeit kaputtgehen – das ist ihr Zweck. |
| **staging** | **Dazwischen.** So frei wie möglich, so streng wie nötig: technisch eine Kopie von prod, im Umgang aber noch nachgiebig. Fehler sind hier erlaubt, weil sie niemandem wehtun – aber sie müssen *auffallen*. |
| **prod** | **Vollständig abgeriegelt.** Minimale Rechte, minimale Angriffsfläche, kein manueller Eingriff. Jede Änderung kommt aus der Pipeline, ist freigegeben und nachvollziehbar. Was nicht ausdrücklich erlaubt ist, ist verboten. |

Wichtig: Diese Achse betrifft **Zugriff, Rechte, Verbindlichkeit und
Sichtbarkeit** – nicht den technischen Aufbau. staging und prod müssen sich
*technisch* so ähnlich wie möglich sein, sonst sagt eine Abnahme auf staging
nichts über prod aus (siehe die Analyse unter der Matrix).

### Legende der Status-Spalte

| Zeichen | Bedeutung |
| --- | --- |
| ✅ | **Umgesetzt** – existiert heute im Projekt (Code, Terraform, Workflow). |
| ⚠️ | **Teilweise umgesetzt** – vorhanden, aber noch nicht für alle Umgebungen oder noch von Hand. |
| 🧩 | **Nur konzeptionell** – so würden wir es machen; im Learner Lab bzw. im heutigen Projektumfang nicht gebaut. |

### Die Matrix

| Kriterium | dev | staging | prod | Status |
| --- | --- | --- | --- | --- |
| **Zweck** | entwickeln, ausprobieren, Dinge absichtlich kaputt machen | einen **fertigen Release** prüfen und abnehmen, bevor Spielende ihn sehen; Verhalten unter prod-nahen Bedingungen messen (Speicher, parallele Partien) | die Umgebung, in der echte Partien gespielt werden; hat als einzige einen Betriebsauftrag | ✅ dev/staging · 🧩 prod |
| **Wer benutzt die Umgebung?** | **nur ich selbst** als Entwickler – jede Person hat ihre eigene, niemand sonst sieht sie | das Entwicklungsteam und die **abnehmende Person** (Lehrperson / Reviewer / PO); bewusst ein kleiner, bekannter Kreis | **Spielerinnen und Spieler** – anonym, unangekündigt, ohne Einweisung | ✅ dev/staging · 🧩 prod |
| **Wo läuft sie?** | Devcontainer bzw. lokal (`./gradlew run`, lokale Web-Konsole über `ops/local/`) | AWS: die bestehende Umgebung aus Web-App-Auftrag 2 (EC2 + Elastic IP + zwei S3-Buckets) | AWS: **neu** aufzubauen, getrennter Terraform-State, eigene Ressourcennamen (`tictactest-prod-*`) | ✅ dev/staging · 🧩 prod |
| **Was wird deployt (lokaler Build oder Release-Artefakt)?** | **lokaler Build** – der aktuelle Arbeitsstand, auch uncommittet und schmutzig (`-DIRTY`-Version) | das **unveränderte Release-Artefakt** aus dem GitHub Release (`tictactest-<v>.jar`, `tictactest-frontend-<v>.zip`) | **dasselbe Artefakt-Bit für Bit**, das auf staging abgenommen wurde. Für prod wird **nie neu gebaut** – *build once, deploy many*. Ein Neubau wäre ein anderes Artefakt und damit eine ungeprüfte Software | ✅ dev/staging · 🧩 prod |
| **Was löst ein Deployment aus?** | **jeder Tastendruck** – ein `./gradlew run` oder ein Neustart des Containers. Kein Trigger, kein Gate, keine Pipeline | ein **Release (Tag `v*`)**: `release.yaml` baut und veröffentlicht, `deploy.yaml` deployt automatisch und ohne Rückfrage | eine **manuelle Freigabe**: Promotion eines auf staging abgenommenen Tags über ein GitHub **Environment `prod`** mit *Required Reviewers* und *Deployment Tag Rules* (nur `v*`). Kein Push, kein Merge, kein Tag deployt direkt nach prod | ✅ staging · 🧩 prod |
| **Debug-Ausgaben, Fehlermeldungen, Log-Level** | **alles an**: `DEBUG`/`TRACE`, vollständige Stacktraces direkt im Terminal, gern auch `System.out`. Je lauter, desto besser | `INFO`, für die eigene Anwendung `DEBUG`. Stacktraces landen **in den Logs**, aber nicht im Browser – sonst prüft man ein Verhalten, das prod nicht hat | `WARN`/`INFO`, **keine Stacktraces nach aussen**. Nutzende sehen eine neutrale Meldung, Details stehen nur im Log des Betreibers. Ein Stacktrace auf prod ist eine Informationspreisgabe, kein Komfort | ⚠️ (Level heute nicht pro Umgebung konfiguriert) |
| **Daten: Welche gibt es, dürfen sie verloren gehen? Backup?** | **Wegwerfdaten.** Nur selbst erfundene Testdaten, dürfen jederzeit verloren gehen, kein Backup. `docker compose down -v` ist ein normaler Arbeitsschritt | **eigene, künstliche Daten.** Dürfen verloren gehen, müssen aber **reproduzierbar** sein (Seed-Skript), damit eine Abnahme wiederholbar ist. Kein Backup nötig. **Niemals Kopien echter prod-Daten** – und wenn doch, nur anonymisiert | **echte Daten.** Dürfen **nicht** verloren gehen: täglicher Backup, versionierte Ablage, **regelmässig geprüfte Wiederherstellung** (ein ungetestetes Backup ist keins). Aufbewahrung und Löschung geregelt, Zugriff protokolliert | 🧩 |
| ↳ *heute* | TicTacTest speichert **keine** Daten: der Spielstand lebt im Prozess und ist mit der Partie vorbei. Die Zeile beschreibt daher, was gelten **würde**, sobald es Spielstände oder eine Rangliste gibt. Einzige heute existierende „Daten": der private Artefakt-Bucket (versioniert ✅) und die Logs | | | ✅ Artefakte |
| **Zugriff: Wer darf was (Applikation, Logs, SSH)?** | **keine Einschränkung.** Applikation, Logs und Shell gehören derselben Person; `root` im Container, Shell direkt daneben, Dateien offen. Es gibt nichts zu schützen, weil hier nichts Echtes liegt | Applikation **öffentlich** erreichbar (sie muss sich wie prod verhalten); Logs für das **ganze Team** lesbar; **SSH nur bei Bedarf und nur für die eigene Adresse** (`ssh_ingress_cidrs = ["<meine-ip>/32"]`), danach wieder zu | Applikation **öffentlich** – das ist ihr Zweck, und die einzige Öffnung. Sonst: **SSH dauerhaft geschlossen** (`ssh_ingress_cidrs = []`), kein Key-Pair, **kein Mensch auf der Box**. Logs **nur lesend** und nur für Betreiber. Jede Änderung ausschliesslich über die Pipeline, Deployment per **SSM** statt Shell, Freigabe im Vier-Augen-Prinzip | ✅ SSH-Politik · 🧩 Rollentrennung |
| **Grösse der Infrastruktur** | ein Container auf dem Laptop. Keine AWS-Ressourcen, keine Kosten | **gleiche Form und gleicher Instanztyp wie prod** (heute `t3.micro`) – sonst ist ein Speichertest wertlos. Kleiner darf nur sein, was die Aussage nicht verfälscht, z. B. `ttyd_max_clients` | nach Last bemessen: Instanztyp und `ttyd_max_clients` nach gemessenem Bedarf, später Load Balancer und mehrere Instanzen. **Grösser als staging darf prod nur in der Menge sein, nicht in der Art** | ⚠️ (eine Umgebung existiert, Parametrisierung über Variablen ✅) |
| **Darf die Umgebung jederzeit abgebaut werden?** | **ja**, ohne Rückfrage – und das passiert täglich (Container neu bauen) | **ja**, aber **angekündigt**: `terraform destroy` am Abend ist in Ordnung (Kosten), ein Wiederaufbau dauert Minuten. Nicht während einer laufenden Abnahme, sonst ist das Prüfergebnis weg | **nein.** Abbau nur geplant, mit Ankündigung, Wartungsfenster und Freigabe. Technisch abgesichert durch `prevent_destroy` auf Instanz, Elastic IP und Buckets sowie `force_destroy = false` | ✅ dev · 🧩 prod-Schutz |
| **Woran erkennt man, in welcher Umgebung man ist?** | URL ist `localhost`; Shell-Prompt und Container-Name sagen `devcontainer`; Version endet auf `-DIRTY` | **gelbes Band** „STAGING" im Frontend-Header und ein Banner beim Start der Web-Konsole; Ressourcen heissen `tictactest-staging-*`, Tag `Environment = staging`; eigene Adresse/Domain; `/env` liefert `staging` | **kein Band** (prod ist der Normalfall), aber unverwechselbar: eigene Domain, Namen `tictactest-prod-*`, Tag `Environment = prod`, `/env` liefert `prod`. Zusätzlich ein **rotes** Band in jedem Werkzeug, das auf prod zeigt (z. B. das Deployment-Log), weil dort die Verwechslungsgefahr sitzt | ⚠️ `/version` existiert ✅, `/env` + Banner 🧩 |
| **Kosten und Betriebszeit** *(eigene Zeile)* | 0 CHF, läuft nur während der Arbeit | läuft nur, wenn gebraucht; abends abgebaut oder Instanz gestoppt. Keine Verfügbarkeitszusage | läuft **24/7**, weil jederzeit jemand spielen kann. Budget-Alarm auf das Konto, Kosten pro Umgebung über `default_tags` auswertbar | 🧩 |
| **Netzwerk-Exposition** *(eigene Zeile)* | ttyd lauscht auf `127.0.0.1`, erreichbar nur vom eigenen Rechner. Nichts aus dem Internet | Port 80 offen (0.0.0.0/0), Egress offen. ttyd nur über nginx erreichbar, Port 7681 bleibt geschlossen. SSH temporär möglich | **nur** 80/443 eingehend, **nichts** sonst. Egress auf das Nötige eingeschränkt (Paketspiegel, S3, SSM – idealerweise VPC-Endpoints statt offenem Internet). IMDSv2 erzwungen, Root-Volume verschlüsselt | ✅ Port-/IMDSv2-Politik · 🧩 Egress-Einschränkung |
| **Secrets und Credentials** *(eigene Zeile)* | **keine echten.** Nur Dummy-Werte, lokal in einer nicht eingecheckten Datei. Ein Leak hier ist harmlos, weil nichts davon irgendwo gilt | eigene Credentials im GitHub **Environment `staging`**. Sie dürfen **nichts** in prod anfassen – getrennte Konten bzw. getrennte Rollen | eigene Credentials, **nur** dem Environment `prod` zugänglich, geschützt durch *Required Reviewers*. Kurzlebig per OIDC statt dauerhafter Schlüssel, niemals im Repository, niemals im Terraform-Output, niemals im öffentlichen Frontend-Bucket | ⚠️ Secrets-Konzept in [deployment.md](deployment.md) ✅, Trennung pro Umgebung 🧩 |
| **Monitoring und Alarmierung** *(eigene Zeile)* | keins. Wenn etwas kaputt ist, merke ich es, weil ich davorsitze | Logs auf Zuruf ansehen; nach dem Deployment automatische Prüfung von `/version`. Kein Alarm – niemand wird nachts geweckt, weil staging hängt | **aktive Überwachung**: Erreichbarkeit, `/version`, Speicherauslastung (der echte Engpass dieser Anwendung), plus Alarm an einen definierten Kanal. Ein Ausfall auf prod ist ein Vorfall mit Reaktionspflicht | ⚠️ `/version`-Prüfung im Deployment ✅, Alarmierung 🧩 |
| **Umgang mit einem Fehler** *(eigene Zeile)* | reparieren und neu starten. Kein Prozess, keine Spur, kein Rollback-Bedarf | nächsten Release drüber deployen. Der Fehler ist eine **Erkenntnis**, kein Vorfall – genau dafür ist staging da: er darf hier passieren | definierter **Rollback** auf das letzte abgenommene Artefakt (Knopf, aber ein Mensch drückt ihn), danach Analyse und Hotfix auf dem geordneten Weg. Nie „schnell auf der Box reparieren" – das wäre eine Änderung ohne Artefakt und ohne Spur | 🧩 (Rollback-Weg in Auftrag 324-3) |

### Umgesetzt oder nur konzeptionell – die Kurzfassung

* **Heute wirklich vorhanden (✅):** dev (Devcontainer, lokale Web-Konsole) und
  eine AWS-Umgebung, die zu staging wird; Release-Artefakte aus GitHub
  Releases; automatisches Deployment bei Tag `v*`; `/version`-Prüfung nach dem
  Deployment; privater, versionierter Artefakt-Bucket; SSH standardmässig
  geschlossen, Deployment per SSM; IMDSv2 und verschlüsseltes Root-Volume;
  Trennung von Infrastruktur und Applikation (ein Release braucht kein
  `terraform apply`).
* **Teilweise (⚠️):** Log-Level und Infrastrukturgrösse sind über Variablen
  einstellbar, aber es gibt nur eine Umgebung, die sie setzt; die
  Umgebungskennzeichnung beschränkt sich auf `/version`.
* **Nur konzeptionell (🧩):** prod selbst, GitHub Environments mit Required
  Reviewers, getrennter State und getrennte Credentials pro Umgebung,
  `prevent_destroy`, Datenhaltung und Backup (TicTacTest speichert nichts),
  Monitoring mit Alarmierung, eingeschränkter Egress, OIDC statt
  Lab-Credentials. Grund in den meisten Fällen: Learner-Lab-Grenzen (keine
  IAM-Rollen, kein Remote-State, Credentials pro Session) – nicht fehlende
  Notwendigkeit.

---

## Teil 3 – Szenarien durchspielen

Alle vier Szenarien benutzen dieselbe Tabellenform. Gelesen wird sie als
Momentaufnahme *nach* dem jeweiligen Schritt; **fett** markiert, was sich in
diesem Schritt geändert hat.

* **main** – der Stand des Branches bzw. der Tag, der darauf zeigt
* **dev** – was lokal läuft (immer ein lokaler Build, nie ein Release)
* **staging** / **prod** – die Version, die dort *tatsächlich bedient wird*

Wo Backend und Frontend auseinanderlaufen, steht das ausdrücklich so da – genau
diese Fälle sind der interessante Teil der Szenarien B, C und D.

---

### Szenario A – Normale Promotion

`v1.2.0` läuft auf staging und prod, `main` hat drei Commits darüber hinaus.
`v1.3.0` wird erstellt, auf staging abgenommen und nach prod befördert.

| Schritt | main | dev | staging | prod |
| --- | --- | --- | --- | --- |
| 0 Ausgangslage | `v1.2.0` + 3 Commits | lokaler Build | `v1.2.0` | `v1.2.0` |
| 1 CHANGELOG-Abschnitt `1.3.0` ergänzt (PR nach main) | **`v1.2.0` + 4 Commits** | lokaler Build | `v1.2.0` | `v1.2.0` |
| 2 Tag `v1.3.0` auf main gesetzt und gepusht | **`v1.3.0`** | lokaler Build | `v1.2.0` | `v1.2.0` |
| 3 `release.yaml`: Tests, Coverage, Build, GitHub Release | `v1.3.0` | lokaler Build | `v1.2.0` | `v1.2.0` |
| 4 `deploy.yaml` (per `workflow_call`) deployt nach staging | `v1.3.0` | lokaler Build | **`v1.3.0`** | `v1.2.0` |
| 5 Abnahme auf staging bestanden → freigegeben | `v1.3.0` | lokaler Build | `v1.3.0` | `v1.2.0` |
| 6 Promotion angefordert, Freigabe im Environment `prod` | `v1.3.0` | lokaler Build | `v1.3.0` | `v1.2.0` *(wartet)* |
| 7 `deploy.yaml` gegen prod – **dasselbe Artefakt** | `v1.3.0` | lokaler Build | `v1.3.0` | **`v1.3.0`** |
| 8 Endzustand | `v1.3.0` | lokaler Build | `v1.3.0` | `v1.3.0` |

#### Was ist das Artefakt, das befördert wird? Wird für prod neu gebaut?

Befördert werden genau die Dateien, die am Release `v1.3.0` hängen:

| Artefakt | woher |
| --- | --- |
| `tictactest-1.3.0.jar` (+ `.sha256`) | GitHub Release `v1.3.0`, erzeugt von `release.yaml` |
| `tictactest-frontend-1.3.0.zip` | dito, gepackt von `package-frontend.sh` |

**Für prod wird nicht neu gebaut.** Der Grund ist nicht Bequemlichkeit, sondern
Aussagekraft: ein zweiter Build wäre ein *anderes* Artefakt – andere
Zeitstempel, womöglich anders aufgelöste Abhängigkeiten, anderer Prüfsummen-Hash.
Was auf staging abgenommen wurde, wäre dann nicht das, was auf prod läuft, und
die Abnahme hätte ihren Wert verloren. *Build once, deploy many.*

Das ist im Projekt nicht nur eine Absichtserklärung, sondern erzwungen:
`deploy-backend.sh` lädt das Jar mit
`curl .../releases/download/v${VERSION}/tictactest-${VERSION}.jar` herunter. Im
ganzen Deployment-Pfad kommt **kein Gradle vor** – ein Neubau ist dort technisch
nicht vorgesehen.

#### Was löst das Deployment in welche Umgebung aus?

| Umgebung | Auslöser | heute |
| --- | --- | --- |
| dev | ein Mensch, der `./gradlew run` tippt. Kein Trigger, kein Gate | ✅ |
| staging | **der Tag `v*`**. `release.yaml` ruft `deploy.yaml` per `workflow_call` auf, sobald das Release existiert – automatisch und ohne Rückfrage | ✅ |
| prod | **eine manuelle Freigabe.** Kein Push, kein Merge und kein Tag deployt nach prod. Promotion eines abgenommenen Tags über das GitHub Environment `prod` mit *Required Reviewers* | 🧩 |

Dass `deploy.yaml` per `workflow_call` statt über ein `release:`-Event
angebunden ist, hat einen handfesten Grund: Events, die der `GITHUB_TOKEN`
auslöst, starten keine weiteren Workflows. Der Nebeneffekt ist praktisch – es
gibt genau **eine** Definition von „wie deployt man", die auch der manuelle
Rollback-Weg (`workflow_dispatch`) benutzt.

#### Entscheidungspunkte im Ablauf

```
   Arbeit auf main
         │
         ▼
   ┌───────────┐
   │ ◆ E1      │  Mensch: Ist dieser Stand veröffentlichungsreif?
   │           │  Welche Versionsnummer? CHANGELOG-Abschnitt da?
   └─────┬─────┘  → Ergebnis: Tag v1.3.0
         ▼
   release.yaml
   ┌───────────┐
   │ ◆ E2      │  Automatisch: test, e2eTest, Coverage-Gate, Jar startet?
   └─────┬─────┘  → fällt etwas durch, entsteht KEIN Release und KEIN Artefakt
         ▼
   GitHub Release v1.3.0  ── unveränderlich, ab hier die einzige Quelle
         │
         ▼  deploy.yaml
   ┌───────────┐
   │  staging  │
   └─────┬─────┘
   ┌───────────┐
   │ ◆ E3      │  Automatisch: /version meldet 1.3.0, version.json meldet 1.3.0,
   └─────┬─────┘  config.js noch da? → sonst schlägt das Deployment fehl
         ▼
   ┌───────────┐
   │ ◆ E4      │  Mensch: Abnahme auf staging. DAS ist das Promotion-Gate.
   └─────┬─────┘  Was geprüft wird und wer entscheidet → Auftrag 450-1
         ▼
   ┌───────────┐
   │ ◆ E5      │  Mensch: Freigabe im Environment prod (Required Reviewers).
   └─────┬─────┘  Eigene Entscheidung, weil der ZEITPUNKT eine
         │         Geschäftsentscheidung ist (Wartungsfenster), keine technische
         ▼
   ┌───────────┐
   │   prod    │
   └─────┬─────┘
   ┌───────────┐
   │ ◆ E6      │  Automatisch: /version meldet 1.3.0.
   └───────────┘  Schlägt fehl → Rollback (Szenario D)
```

| Punkt | Art | heute |
| --- | --- | --- |
| E1 Release-Entscheid und Versionsnummer | Mensch | ✅ (RELEASE.md) |
| E2 Quality Gates im Release-Build | automatisch | ✅ |
| E3 Verifikation nach dem staging-Deployment | automatisch | ✅ |
| E4 Abnahme auf staging | Mensch | 🧩 |
| E5 Freigabe für prod | Mensch | 🧩 |
| E6 Verifikation nach dem prod-Deployment | automatisch | ✅ (Mechanik vorhanden) |

Wichtig an E2: die Gates laufen **vor** dem Veröffentlichen. Ein durchgefallener
Test erzeugt deshalb kein halbes Release, das man versehentlich deployen könnte –
der Tag bleibt stehen, zeigt aber auf einen Stand ohne Artefakt.

---

### Szenario B – Abgelehnter Release

`v1.3.0` ändert nur das Backend und fällt auf staging durch. `v1.4.0` ändert das
Frontend und enthält die Backend-Änderungen aus `v1.3.0` inklusive Korrektur.
**prod steht die ganze Zeit auf `v1.2.0`**, weil `v1.3.0` nie befördert wurde.

| Schritt | main | dev | staging | prod |
| --- | --- | --- | --- | --- |
| 0 Ausgangslage | `v1.2.0` + Commits | lokaler Build | `v1.2.0` | `v1.2.0` |
| 1 Tag `v1.3.0` (nur Backend) | **`v1.3.0`** | lokaler Build | `v1.2.0` | `v1.2.0` |
| 2 automatisches Deployment nach staging | `v1.3.0` | lokaler Build | **`v1.3.0`** | `v1.2.0` |
| 3 Abnahme **durchgefallen** → abgelehnt | `v1.3.0` | lokaler Build | `v1.3.0` *(abgelehnt, bleibt aber liegen)* | `v1.2.0` |
| 4 Korrektur + Frontend-Änderung auf main | **`v1.3.0` + Commits** | lokaler Build | `v1.3.0` | `v1.2.0` |
| 5 Tag `v1.4.0` | **`v1.4.0`** | lokaler Build | `v1.3.0` | `v1.2.0` |
| 6 Deployment nach staging, Erkennung vergleicht `v1.3.0..v1.4.0` | `v1.4.0` | lokaler Build | **`v1.4.0`** *(hier korrekt: staging lief wirklich auf `v1.3.0`)* | `v1.2.0` |
| 7 Abnahme bestanden → Promotion nach prod | `v1.4.0` | lokaler Build | `v1.4.0` | `v1.2.0` |
| 8 **Mit der heutigen Erkennung:** sie vergleicht wieder `v1.3.0..v1.4.0` | `v1.4.0` | lokaler Build | `v1.4.0` | ❌ **Backend `v1.2.0` + Frontend `v1.4.0`** |
| 8′ **Richtig wäre:** Vergleich `v1.2.0..v1.4.0` → beide Hälften | `v1.4.0` | lokaler Build | `v1.4.0` | ✅ **`v1.4.0`** |

#### Was muss nach prod deployt werden: nur das Frontend oder beides?

**Beides.** Die Frage „was hat sich geändert?" hat keine absolute Antwort – sie
hat nur eine *bezogen auf eine Umgebung*. prod läuft auf `v1.2.0`, und
`v1.4.0` unterscheidet sich davon in beiden Hälften: das Frontend ist neu, und
das Backend enthält alles aus `v1.3.0` plus die Korrektur. Würde nur das
Frontend deployt, liefe auf prod ein `v1.4.0`-Frontend gegen ein
`v1.2.0`-Backend – eine Kombination, die **nie irgendwo getestet wurde** und die
es in keinem Release gibt.

Für staging ist im selben Schritt die *andere* Antwort richtig: dort läuft
wirklich `v1.3.0`, also genügt dort das Frontend. Dieselbe Promotion, zwei
verschiedene richtige Antworten – das ist der Kern des Szenarios.

#### Funktioniert die Änderungserkennung noch? Womit künftig vergleichen?

**Nein, sie funktioniert nicht mehr.** `detect-changes.sh` sucht den
Vorgänger-Tag in Versionsreihenfolge:

```bash
previous_tag=$(git tag --list 'v*' --sort=version:refname | awk ...)
changed=$(git diff --name-only "$previous_tag".."$tag")
```

Dieses Vorgehen hat eine eingebaute Annahme, die bisher stimmte und ab jetzt
falsch ist: *jeder Release geht in jede Umgebung, also ist der Vorgänger-Tag
das, was dort läuft.* Sobald ein Release abgelehnt werden kann, ist der
Vorgänger-Tag nur noch ein Tag – nicht mehr der Zustand einer Umgebung. Das
Skript weiss überhaupt nicht, in welche Umgebung es deployt; es bekommt die
Zielumgebung nicht einmal als Parameter.

**Verglichen werden muss künftig mit der Version, die in der Zielumgebung
tatsächlich läuft.** Also nicht `previous_tag..tag`, sondern
`v<läuft dort>..tag`, pro Umgebung einzeln bestimmt:

| Woher die laufende Version kommt | Bewertung |
| --- | --- |
| `curl $VERSION_URL` – das Backend sagt selbst, was es ist | Direkt, braucht keinen zusätzlichen Zustand, und misst die *Wirklichkeit* statt einer Aufzeichnung. Für das Frontend analog `version.json`. Nachteil: zwei Quellen, die auseinanderlaufen können – was hier aber genau das ist, was man wissen will |
| GitHub *Deployments*-API bzw. ein SSM-Parameter pro Umgebung | Saubere, abfragbare Historie („wer hat wann was wohin"), unabhängig davon, ob die Umgebung gerade erreichbar ist. Nachteil: eine zweite Wahrheit, die falsch sein kann, wenn ein Deployment halb durchläuft |

Gewählt: **`/version` und `version.json` als Quelle, pro Hälfte getrennt** – die
Endpunkte existieren bereits und werden nach jedem Deployment ohnehin geprüft.
Dazu zwei Regeln, die den Rest absichern:

1. **Ist die laufende Version nicht ermittelbar, werden beide Hälften
   deployt.** Das ist genau das Verhalten, das der manuelle Pfad heute schon hat
   (`IS_MANUAL=true` → „deploying both halves"). Ein überflüssiger Neustart
   kostet Sekunden, eine übersprungene Hälfte kostet einen Vorfall.
2. **Nach prod wird im Zweifel immer beides deployt.** Die Erkennung ist eine
   Optimierung; auf prod ist Richtigkeit mehr wert als die eingesparte Minute.

Nebenbefund: dieselbe Annahme bricht auch in Szenario D (nach einem Rollback)
und bei einem Hotfix-Tag in Szenario C. Es ist also *eine* Ursache mit drei
Symptomen – und deshalb ein Thema für Auftrag 324-3, nicht drei Einzelfixes.

---

### Szenario C – Hotfix

Auf prod läuft `v1.2.0` und stürzt bei einer bestimmten Eingabe ab. Gleichzeitig
liegt `v1.3.0` auf staging in der Abnahme, und `main` hat unfertige Commits für
`v1.4.0`. Weder `v1.3.0` noch `main` dürfen jetzt nach prod.

#### Vorgehen: zwei Varianten verglichen

| | **A: Fix forward auf main** (trunk-based) | **B: Hotfix-Branch vom Tag** (+ cherry-pick zurück) |
| --- | --- | --- |
| Ablauf | Fix auf `main`, sofort `v1.4.0` taggen und nach prod | `hotfix/1.2.x` von Tag `v1.2.0`, Fix drauf, `v1.2.1` taggen, nach prod; Fix per cherry-pick zurück nach `main` |
| Was landet auf prod | der Fix **plus alle unfertigen `v1.4.0`-Commits** | **nur der Fix**, auf einem Stand, der auf prod bereits läuft |
| Risiko | hoch – man veröffentlicht unter Zeitdruck Code, der bewusst noch nicht fertig ist. Verstösst gegen die eigene Regel, dass nur Abgenommenes nach prod geht | klein – die Änderungsmenge gegenüber prod ist ein Commit, und der ist überschaubar |
| Aufwand | minimal, ein Branch weniger | ein Branch, ein cherry-pick, ein zweiter Changelog-Eintrag |
| Wann richtig | wenn `main` **immer** veröffentlichungsreif ist (echtes trunk-based mit Feature-Flags) | wenn `main` unfertige Arbeit enthalten darf – unser Fall |
| Dauerhafte Pflege | keine | `hotfix/1.2.x` kann als `release/1.2.x` weiterleben (GitFlow-nah). Für ein Projekt dieser Grösse unnötig: Branch nach dem Merge löschen |

**Entscheidung: Variante B.** Der Grund ist nicht Geschmack, sondern die
Ausgangslage: `main` enthält laut Szenario unfertige `v1.4.0`-Arbeit, und
`v1.3.0` ist noch nicht abgenommen. Fix forward würde beides nach prod bringen
und damit genau die Regel brechen, die mehrere Umgebungen überhaupt
rechtfertigt. Vom vollen GitFlow übernehmen wir dabei nur den Hotfix-Branch –
kein `develop`, keine dauerhaften Release-Branches, weil es hier einen
einzigen Entwickler und einen kurzen `main` gibt.

#### Versionsnummer und Tag

`v1.2.1` – **PATCH**, weil nur ein Fehler behoben wird und sich der
Funktionsumfang nicht ändert (Regel aus RELEASE.md). Der Tag wird **auf
`hotfix/1.2.x` gesetzt, nicht auf `main`** – `main` enthält diesen Stand nicht
und soll ihn auch nicht enthalten. `v1.3.0` wäre falsch (es gibt keine neue
Funktion und der Tag ist vergeben), `v1.4.0` wäre falsch (das ist die unfertige
Arbeit).

#### Git-Graph

```mermaid
gitGraph
   commit id: "a1"
   commit id: "a2" tag: "v1.2.0"
   branch hotfix/1.2.x
   checkout main
   commit id: "b1"
   commit id: "b2" tag: "v1.3.0"
   commit id: "c1 (v1.4.0, unfertig)"
   commit id: "c2 (v1.4.0, unfertig)"
   checkout hotfix/1.2.x
   commit id: "fix" tag: "v1.2.1"
   checkout main
   cherry-pick id: "fix"
   commit id: "changelog 1.3.1" tag: "v1.3.1"
```

Zu lesen: der Hotfix-Branch hängt an `v1.2.0` – also an dem Stand, der auf prod
läuft – und **nicht** an der Spitze von `main`. Deshalb enthält `v1.2.1` genau
einen Commit mehr als prod. Der Fix kommt anschliessend per cherry-pick nach
`main` und von dort in `v1.3.1`.

#### Versionstabelle

| Schritt | main | dev | staging | prod |
| --- | --- | --- | --- | --- |
| 0 Ausgangslage | `v1.3.0` + 2 Commits (unfertig) | lokaler Build | `v1.3.0` *(in Abnahme)* | `v1.2.0` |
| 1 Fehlermeldung von Spielenden | unverändert | lokaler Build | `v1.3.0` | `v1.2.0` ⚠ **fehlerhaft** |
| 2 `hotfix/1.2.x` von Tag `v1.2.0`, Fehler lokal reproduziert und behoben | unverändert | **Fix lokal** | `v1.3.0` | `v1.2.0` ⚠ |
| 3 CHANGELOG-Abschnitt `1.2.1` auf dem Hotfix-Branch, Tag `v1.2.1` gepusht | unverändert | Fix lokal | `v1.3.0` | `v1.2.0` ⚠ |
| 4 Hotfix geprüft – Variante (b): eigene Wegwerf-Umgebung | unverändert | Fix lokal | `v1.3.0` *(unberührt)* | `v1.2.0` ⚠ |
| 4′ Variante (a): `v1.2.1` auf staging deployt | unverändert | Fix lokal | **`v1.2.1`** *(`v1.3.0` verdrängt)* | `v1.2.0` ⚠ |
| 5 Freigabe, Promotion `v1.2.1` → prod | unverändert | Fix lokal | s. o. | **`v1.2.1`** ✅ |
| 6 staging wiederhergestellt: `workflow_dispatch` mit `1.3.0` | unverändert | Fix lokal | **`v1.3.0`** *(Abnahme beginnt neu)* | `v1.2.1` |
| 7 cherry-pick des Fixes nach `main` (über PR) | **`v1.3.0` + 2 Commits + Fix** | lokaler Build | `v1.3.0` | `v1.2.1` |
| 8 `v1.3.1` von `main` getaggt – enthält Fix **und** `v1.3.0`-Inhalt | **`v1.3.1`** | lokaler Build | **`v1.3.1`** | `v1.2.1` |
| 9 Abnahme, Promotion | `v1.3.1` | lokaler Build | `v1.3.1` | **`v1.3.1`** ✅ |

#### Wo wird der Hotfix getestet? staging ist mit `v1.3.0` belegt

| Variante | Vorteil | Nachteil |
| --- | --- | --- |
| **(a) `v1.2.1` auf staging deployen** | kostet nichts, geht sofort, prüft in einer prod-nahen Umgebung | **zerstört die laufende Abnahme von `v1.3.0`**. staging muss danach zurückgesetzt werden, und die Abnahme von `v1.3.0` beginnt von vorn – sie fand auf einer Umgebung statt, die es nicht mehr gibt |
| **(b) kurzlebige vierte Umgebung** aus demselben Terraform-Modul | volle Isolation, `v1.3.0` bleibt unberührt, prod-nah | braucht ein parametrisiertes Modul und ein `terraform apply` (Minuten) plus eigene GitHub-Variablen. Im Learner Lab zusätzlich von der Session-Dauer abhängig |
| **(c) nur lokal in dev prüfen** | am schnellsten | prüft nicht in einer prod-nahen Umgebung. Für einen Absturz, der von einer *Eingabe* ausgelöst wird, ist das zwar meist ausreichend reproduzierbar – aber die Aussage „auf prod geht es dann auch" ist nicht gedeckt |

**Entscheidung: (b), wenn das Modul aus Auftrag 324-2 steht; sonst (a).** Bei (a)
gilt verbindlich: nach der Promotion wird staging per `workflow_dispatch`
(Version `1.3.0`) wiederhergestellt – was praktischerweise beide Hälften
deployt – und die Abnahme von `v1.3.0` wird neu gestartet. Dass (c) als
Rückfallebene dasteht, ist Absicht: wenn prod gerade abstürzt, ist „lokal
reproduziert und behoben" mehr wert als eine perfekte Prüfung in einer halben
Stunde.

**Was danach mit staging passiert:** staging gehört `v1.3.0` – der Hotfix ist
dort nur Gast. Zustand nach Schritt 6 ist wieder `v1.3.0`, und zwar
ausdrücklich, damit die nächste Promotion nicht von einer Umgebung ausgeht, die
in Wahrheit etwas anderes bedient.

#### Wie kommt der Fix zurück nach main?

Per **cherry-pick** des Fix-Commits auf `main`, über einen Pull Request – nicht
per Merge des Hotfix-Branches, weil `hotfix/1.2.x` auf einem alten Stand sitzt
und ein Merge dessen gesamte Vorgeschichte als Merge-Basis in `main` einträgt.
Mitzunehmen ist auch der CHANGELOG-Eintrag; dort ist ein Konflikt zu erwarten,
weil beide Seiten oben in der Datei schreiben.

**Wenn man es vergisst, ist das der gefährlichste Fall des ganzen Szenarios.**
`main` kennt den Fix dann nicht, der nächste Release aus `main` enthält ihn also
nicht – und die nächste Promotion **macht den Hotfix auf prod wieder
rückgängig**. Die Pipeline merkt davon nichts: die Änderungserkennung sieht
korrekt, dass sich `src/main/` geändert hat, deployt das Backend, `/version`
meldet die erwartete neue Version, alles grün. Der Fehler ist wieder da, und
nichts im Deployment-Log deutet darauf hin. Eine stille Regression ist deutlich
teurer als ein roter Build.

Deshalb als Regel – und als prüfbare Bedingung für die Promotion:

> Ein Release darf nur nach prod, wenn der Stand, der auf prod läuft, ein
> Vorfahre des zu befördernden Commits ist.

```bash
git merge-base --is-ancestor "v$(curl -fsS "$VERSION_URL")" "$CANDIDATE_TAG"
```

Das ist ein Einzeiler, er läuft ohne Infrastruktur, und er hätte genau diesen
Fehler verhindert.

#### Wie kommt der Fix in `v1.3.0`? Darf `v1.3.0` ohne den Fix nach prod?

**Nein.** Ein Tag ist unveränderlich – `v1.3.0` kann den Fix nicht mehr
bekommen, und ein Verschieben des Tags ist nach RELEASE.md ausdrücklich nicht
erlaubt. `v1.3.0` nach prod zu befördern würde den Hotfix entfernen und den
Absturz zurückbringen; nach der Regel oben scheitert die Promotion schon an der
Vorfahren-Prüfung, weil `v1.2.1` kein Vorfahre von `v1.3.0` ist.

Der Weg ist stattdessen: Fix per cherry-pick nach `main` (Schritt 7), dann
**`v1.3.1` von `main` taggen** (Schritt 8). `v1.3.1` enthält den
`v1.3.0`-Funktionsumfang *und* den Hotfix und wird normal abgenommen und
befördert. `v1.3.0` wird damit zu einem Release, das nie auf prod lief – das ist
in Ordnung und soll so sein.

#### Was setzt heute voraus, dass jeder Release-Tag auf `main` liegt?

Vermutungen, zu prüfen in Auftrag 324-3:

| Stelle | Annahme und vermutete Folge |
| --- | --- |
| **RELEASE.md** | Sagt es wörtlich: der Tag wird „auf einen Commit auf `main`" gesetzt, und bei einem Fehlschlag soll man „auf `main` beheben und neu taggen". Rein dokumentarisch, aber es ist die Regel, die wir gerade brechen – sie braucht einen Hotfix-Absatz |
| **`release-notes.sh`** | Liest den CHANGELOG-Abschnitt aus dem **getaggten** Commit und bricht ab, wenn es keinen gibt. Auf einem Branch von `v1.2.0` existiert kein Abschnitt `1.2.1` → der Release-Workflow scheitert, wenn der Eintrag nicht auf dem Hotfix-Branch ergänzt wird. Funktioniert also, erzwingt aber einen zweiten Changelog-Eintrag und damit den Konflikt beim cherry-pick |
| **`detect-changes.sh`, Vorgänger-Tag** | Sortiert alle `v*`-Tags nach Version. Für `v1.2.1` ergibt das `v1.2.0` – zufällig genau richtig, weil prod darauf lief. Aber: die Tag-Liste ist **branch-übergreifend**, deshalb vergleicht eine späte Promotion von `v1.3.0` gegen `v1.2.1` und sieht den Hotfix als *zurückgenommen* |
| **`detect-changes.sh`, Vergleichsbasis** | Dieselbe Ursache wie in Szenario B: verglichen wird mit einem Tag, nicht mit der laufenden Version der Zielumgebung |
| **„Latest release" auf GitHub** | `softprops/action-gh-release` wird ohne `make_latest` aufgerufen. `v1.2.1` entsteht **nach** `v1.3.0` und würde deshalb vermutlich als *Latest* markiert, obwohl `v1.3.0` die neuere Version ist. Alles, was „latest" liest, bekäme dann den Hotfix – zu prüfen und wohl explizit zu setzen |
| **`concurrency: deploy-production`** | Eine einzige globale Gruppe. Mit mehreren Umgebungen blockieren sich unabhängige Deployments gegenseitig – die Gruppe müsste die Umgebung im Namen tragen |
| **CI** | Läuft auf `push` für alle Branches außer `gh-pages`, also auch auf `hotfix/*`. Hier ist **keine** Anpassung nötig |

---

### Szenario D – Rollback oder Hotfix?

Nach der Promotion von `v1.4.0` auf prod tritt ein Fehler auf.

| Schritt | main | dev | staging | prod |
| --- | --- | --- | --- | --- |
| 0 Ausgangslage, Fehler auf prod bemerkt | `v1.4.0` | lokaler Build | `v1.4.0` | `v1.4.0` ⚠ |
| 1 Entscheid: Rollback (kein Datenformat berührt) | `v1.4.0` | lokaler Build | `v1.4.0` | `v1.4.0` ⚠ |
| 2 `Deploy` per `workflow_dispatch`, Version `1.3.1` | `v1.4.0` | lokaler Build | `v1.4.0` | **`v1.3.1`** ✅ |
| 3 Ursache analysieren – staging bleibt bewusst auf `v1.4.0` | `v1.4.0` | **Fehler reproduziert** | `v1.4.0` *(der fehlerhafte Stand, zum Untersuchen)* | `v1.3.1` |
| 4 Fix auf `main`, Tag `v1.4.1` | **`v1.4.1`** | lokaler Build | **`v1.4.1`** | `v1.3.1` |
| 5 ⚠ Erkennung vergleicht `v1.4.0..v1.4.1`, prod läuft aber `v1.3.1` | `v1.4.1` | lokaler Build | `v1.4.1` | `v1.3.1` |
| 6 Promotion mit Basis „laufende Version" → beide Hälften | `v1.4.1` | lokaler Build | `v1.4.1` | **`v1.4.1`** ✅ |

#### Wann genügt ein Rollback, wann braucht es einen Hotfix?

| Rollback genügt | Hotfix nötig |
| --- | --- |
| Die Vorgängerversion ist nachweislich in Ordnung und lief eben noch | Der Fehler steckt **auch** in `v1.3.x` – zurück hilft nicht, er ist nur jetzt erst aufgefallen |
| Der Fehler kam mit `v1.4.0` | `v1.4.0` enthält etwas, das bleiben **muss** (z. B. einen Sicherheitsfix) – zurück wäre ein anderes Problem |
| Es gibt keinen Zustand, der sich nicht zurückdrehen lässt | `v1.4.0` hat Daten irreversibel verändert (siehe unten) |
| Der Funktionsumfang von `v1.4.0` kann warten | Der Fehler ist trivial und der Fix in Minuten sicher zu haben |

#### Was ist schneller, was riskanter?

**Schneller ist der Rollback**, und zwar deutlich: ein
`workflow_dispatch` auf `Deploy` mit Version `1.3.1`. Es wird nichts gebaut,
nichts entschieden und nichts geschrieben – das Artefakt existiert, hat alle
Gates von damals bestanden und lief in dieser Umgebung bereits.

**Riskanter ist der Hotfix**, weil er neuen, kaum geprüften Code unter
Zeitdruck auf prod bringt – also genau in dem Moment, in dem die Urteilskraft am
schlechtesten ist. Mit einer Einschränkung, die wichtiger ist als die Regel
selbst: *sobald Zustand im Spiel ist, kippt das.* Dann ist der Rollback der
riskantere Weg, weil er Code auf Daten loslässt, die er nicht kennt. Deshalb
ist „Rollback zuerst" eine gute Voreinstellung, aber keine Regel ohne
Vorbedingung.

#### Wie läuft ein Rollback technisch ab?

*Actions → Deploy → Run workflow → `1.3.1`.* Danach:

1. `IS_MANUAL=true`, deshalb **keine Änderungserkennung** – beide Hälften werden
   deployt. Für einen Rollback ist das genau richtig: die Erkennung würde gegen
   den falschen Vorgänger vergleichen und könnte eine Hälfte überspringen.
2. **Backend** (`deploy-backend.sh`): das alte Jar wird aus Release `v1.3.1`
   geladen, nach `s3://<artifacts>/backend/` gelegt, per SSM
   `/etc/tictactest/version` auf `1.3.1` geschrieben, `tictactest-fetch`
   ausgeführt und der Dienst neu gestartet. Dann muss `/version` innerhalb von
   120 s `1.3.1` melden, sonst schlägt der Job fehl.
3. **Frontend** (`deploy-frontend.sh`): das alte Zip wird entpackt und mit
   `aws s3 sync --delete --exclude config.js` in den Bucket gespiegelt;
   `version.json` wird mit `no-store` nachgelegt und muss `1.3.1` melden.
4. **Die Infrastruktur wird nicht angefasst.** Kein `terraform apply`, keine
   neue Instanz, dieselbe Elastic IP, `config.js` bleibt. Ein Rollback ist ein
   Dateischreibvorgang und ein Dienstneustart – deshalb ist er so schnell.

**Und was passiert mit der Änderungserkennung?** Sie wird falsch, und zwar
leise. Der Tag `v1.4.0` existiert weiter und ist der höchste; prod läuft aber
`v1.3.1`. Der nächste Release `v1.4.1` vergleicht deshalb `v1.4.0..v1.4.1`,
sieht nur den Fix und deployt nur dessen Hälfte – die andere bleibt auf dem
Stand von `v1.3.1`, obwohl prod sie aus `v1.4.0` nie bekommen hat. Das ist
dieselbe Ursache wie in Szenario B, und es ist auch dieselbe Lösung: **Basis ist
die laufende Version der Zielumgebung, nicht der Vorgänger-Tag.** Immerhin: der
Rollback selbst ist korrekt, weil der Vorgänger in *Versionsreihenfolge* gesucht
wird – das Skript hält diesen Fall ausdrücklich fest.

#### Und wenn TicTacTest Spielstände speichern würde und `v1.4.0` das Format geändert hätte?

Dann ist der Rollback **kein Deployment-Problem mehr, sondern ein
Datenproblem** – und die Antwort auf Frage 1 kippt. `v1.3.1` kennt das neue
Format nicht: im besten Fall startet es nicht, im schlechteren liest es Unsinn,
im schlechtesten überschreibt es Daten. Alles, was zwischen Promotion und
Rollback entstanden ist, liegt in einem Format, das die zurückgerollte Version
nicht lesen kann. Ein Rollback des *Codes* ohne Rollback der *Daten* ist dann
keine Rückkehr in einen bekannten Zustand, sondern ein neuer, unbekannter.

Drei Regeln, die das vorher entschärfen:

1. **Migrationen in zwei Schritten (expand/contract).** Eine Version fügt nur
   hinzu und liest beide Formate; erst eine spätere entfernt das alte. Dann ist
   der Rollback um genau eine Version immer möglich – das ist der Preis dafür,
   überhaupt zurückkönnen zu wollen.
2. **Backup unmittelbar vor der Promotion**, mit geprüfter Wiederherstellung.
   Ein Backup, das nie zurückgespielt wurde, ist eine Vermutung.
3. **Ist die Migration unumkehrbar, gibt es keinen Rollback** – dann bleibt nur
   *fix forward*. Das muss man **vor** der Promotion wissen, nicht während des
   Vorfalls. Ein Release, der das Datenformat ändert, ist deshalb ein eigener
   Fall mit eigener Freigabe.

Für TicTacTest heute ist das alles gegenstandslos: der Spielstand lebt im
Prozess und ist mit der Partie vorbei. Genau deshalb ist ein Rollback hier
*wirklich* der billige, sichere Weg – eine Eigenschaft der Anwendung, nicht des
Deployments. Sobald es eine Rangliste gibt, gilt dieser Abschnitt.

---

# Auftrag 324-2 – Aus einer Umgebung werden zwei

Teil 1 bis 3 von Auftrag 324-2. Das Umgebungskonzept oben sagt, *welche*
Umgebungen es gibt und wie sie sich unterscheiden sollen; dieser Abschnitt sagt,
*wie* die Konfiguration das umsetzt.

> **Werkzeug:** Das Projekt verwendet **Terraform**, nicht OpenTofu. Die
> Kommandos im Auftrag (`tofu plan`, `tofu state mv`, …) heissen hier überall
> `terraform plan`, `terraform state mv` und so weiter – identische Semantik,
> identische Dateiformate.

## Teil 1 – Ansatz wählen

### Die drei Kandidaten

| | Wie es aussieht | State |
| --- | --- | --- |
| **A – Modul + ein Verzeichnis pro Umgebung** | `infra/modules/tictactest/` beschreibt die Ressourcen, `infra/envs/staging/` und `infra/envs/prod/` instanzieren sie | eine State-Datei **pro Verzeichnis** |
| **B – Ein Root-Modul + `.tfvars` pro Umgebung** | `infra/*.tf` wie bisher, dazu `staging.tfvars` und `prod.tfvars`, aufgerufen mit `-var-file=` | **eine** State-Datei, sofern man nichts weiter tut |
| **C – Workspaces** | derselbe Code, `terraform workspace new prod` | eine State-Datei pro Workspace, von Terraform verwaltet |

### Die beiden Fragen aus dem Auftrag

**Was passiert bei einem versehentlichen `destroy` in der falschen Umgebung?**

| | Was schiefgehen kann |
| --- | --- |
| **A** | Man muss sich in `infra/envs/prod/` befinden bzw. `-chdir=infra/envs/prod` schreiben, um prod zu zerstören. Der Pfad steht im Kommando und im Shell-Prompt. Ein `terraform destroy` in `envs/staging` **kann** prod nicht anfassen: der prod-State wird dabei nie geladen. Die Verwechslung ist nicht unmöglich, aber sie ist **sichtbar**. |
| **B** | Das gefährlichste. `terraform destroy` ohne `-var-file` ist ein gültiges Kommando – es nimmt die Defaults und arbeitet auf dem *einen* State. Ein vergessenes Flag ist kein Fehler, den Terraform melden kann, weil nichts daran syntaktisch falsch ist. Bei gemeinsamem State zerstört ein einziger Lauf ausserdem beide Umgebungen. |
| **C** | Dazwischen, aber tückisch: der aktive Workspace ist **unsichtbarer Zustand in der Shell**. Ein `terraform workspace select prod` von gestern wirkt heute noch. Das Kommando `terraform destroy` sieht in beiden Umgebungen zeichengleich aus – der Unterschied steckt in einer Datei unter `.terraform/`. Genau die Art Unterschied, den man beim Debuggen um 23 Uhr nicht bemerkt. |

**Wie aufwendig ist die Übernahme der bestehenden Umgebung (Teil 2)?**

| | Aufwand |
| --- | --- |
| **A** | State-Datei einmal verschieben, 15 `moved`-Blöcke schreiben (die Adressen bekommen ein `module.tictactest.`-Präfix). Die Blöcke stehen im Repository und werden im Pull Request mitreviewt. |
| **B** | Am wenigsten Arbeit – die Adressen ändern sich nicht. Dafür muss man den State nachträglich trennen, sonst liegen beide Umgebungen in einer Datei und das Isolationsziel ist verfehlt. Diese Trennung ist genau die Arbeit, die man hier gespart hat, nur später und unter Zeitdruck. |
| **C** | `terraform workspace new staging` legt einen **leeren** State an. Die bestehenden Ressourcen liegen im `default`-Workspace und müssen mit `state mv`/`state push` umgezogen werden – von Hand, ohne Spur im Repository. |

### Entscheid: Ansatz A

Drei Gründe, in dieser Reihenfolge:

1. **Die Umgebung steht im Pfad.** Bei B und C entscheidet ein Flag oder
   unsichtbarer Shell-Zustand darüber, welche Umgebung ein Kommando trifft. Bei
   A entscheidet das Verzeichnis. Für einen Auftrag, dessen erklärtes Ziel
   *Isolation* ist, darf die Isolation nicht an einem Flag hängen, das man
   vergessen kann.
2. **Unterschiede sind lesbar.** `infra/envs/prod/main.tf` ist zwanzig Zeilen
   lang, und diese zwanzig Zeilen *sind* der vollständige Unterschied zu
   staging. Bei Workspaces verteilen sich Unterschiede über
   `terraform.workspace == "prod" ? … : …`-Ausdrücke quer durch die
   Konfiguration.
3. **Es ist der Ansatz, den HashiCorp für getrennte Umgebungen empfiehlt.**
   Workspaces sind für *mehrere Instanzen derselben Umgebung* gedacht (ein
   Feature-Branch, ein Kunde), nicht für staging/prod mit unterschiedlichen
   Schutzregeln.

**Was A kostet, ehrlich benannt:** etwas Zeremonie. Eine neue Variable muss an
drei Stellen eingetragen werden (Modul, `envs/staging`, `envs/prod`), und jede
Umgebung hat ihr eigenes `.terraform/`-Verzeichnis und ihre eigene Lock-Datei.
Das ist der Preis für die Lesbarkeit, und er ist akzeptiert.

### Warum der State lokal bleibt

Ein Remote-Backend (S3 + DynamoDB) wäre für ein Team die richtige Antwort:
gemeinsamer State, Locking, kein „wer hat die aktuelle Datei?". Hier nicht:

- Das Learner Lab hat keinen langlebigen Bucket, der das überdauern würde – er
  müsste selbst von Terraform verwaltet werden (Henne/Ei).
- Die Lab-Credentials laufen nach wenigen Stunden ab. Ein Backend, das beim
  `init` nicht erreichbar ist, blockiert jede Arbeit, auch die rein lokale.
- Es gibt genau eine Person, die `apply` ausführt. Das Problem, das ein
  Remote-Backend löst, existiert hier nicht.

Entscheidend für diesen Auftrag ist etwas anderes, und das ist erfüllt:
**ein State pro Umgebung**. Ob diese Datei auf der Platte oder in S3 liegt,
ändert an der Isolation nichts.

---

## Teil 2 – Die bestehende Umgebung wird staging

### Was sich geändert hat

| Vorher | Nachher |
| --- | --- |
| `infra/*.tf` (Root-Modul) | `infra/modules/tictactest/*.tf` |
| – | `infra/envs/staging/` (Provider, Modulaufruf, `moved.tf`) |
| – | `infra/envs/prod/` |
| `infra/terraform.tfstate` | `infra/envs/staging/terraform.tfstate` |
| `provider` im selben Verzeichnis wie die Ressourcen | `provider` pro Umgebung, mit `Environment`-Tag |

Die Ressourcen selbst sind unverändert – es sind dieselben Dateien, mit
`git mv` verschoben, damit die Historie erhalten bleibt.

### Vorgehen

> **Zuerst sichern.** Ein verlorener State bedeutet, dass Terraform die
> laufenden Ressourcen nicht mehr kennt. Sie laufen weiter, kosten Geld und
> sind nur noch von Hand aus der AWS-Konsole zu entfernen.

```bash
# 0. Sicherung, ausserhalb des Repositories
cp infra/terraform.tfstate ~/tictactest-state-$(date +%F).json

# 1. State an den neuen Ort. Terraform sucht ihn im Verzeichnis des
#    Root-Moduls, und das ist jetzt infra/envs/staging.
mv infra/terraform.tfstate        infra/envs/staging/terraform.tfstate
mv infra/terraform.tfstate.backup infra/envs/staging/terraform.tfstate.backup

# 2. Provider für das neue Root-Modul laden
terraform -chdir=infra/envs/staging init

# 3. ANSCHAUEN, nicht anwenden.
#    -refresh=false ist hier Pflicht, nicht Geschmackssache - siehe unten.
terraform -chdir=infra/envs/staging plan -refresh=false -out=tfplan
```

> **Warum `-refresh=false` und nicht `-minimal-refresh`?**
> Abschnitt 3.1 in [docs/deployment.md](./deployment.md) erklärt, dass die SCP
> des Learner Lab `s3:GetBucketObjectLockConfiguration` verbietet und
> `-minimal-refresh` diesen Aufruf normalerweise überspringt. Für **diese**
> Migration genügt das nicht: `-minimal-refresh` überspringt das Refresh nur
> für Objekte, deren Konfiguration sich seit dem letzten Apply nicht geändert
> hat. Der Umbau fügt über `default_tags` aber `Environment = staging` hinzu –
> und das ändert die Konfiguration **jeder** Ressource, die Buckets
> eingeschlossen. Terraform liest sie deshalb doch, und der Plan bricht ab:
>
> ```
> Error: reading S3 Bucket (tictactest-artifacts-…) object lock configuration:
>     api error AccessDenied: … s3:GetBucketObjectLockConfiguration …
> ```
>
> `-refresh=false` schaltet das Refresh ganz ab und vergleicht Konfiguration
> gegen State. Genau das will man bei einer Migration ohnehin: es geht um
> Adressen im State, nicht um Drift in AWS. Nach dem Apply stimmen
> Konfiguration und State wieder überein, und der Alltag läuft weiter mit
> `-minimal-refresh`.

### Was `terraform plan` zeigt – und warum

Der Plan zerfällt in drei Gruppen. Die erste ist die wichtige.

**1. Fünfzehn Umbenennungen, keine Änderung.** Terraform meldet pro Ressource
eine Zeile der Form

```
  # aws_instance.console has moved to module.tictactest.aws_instance.console
```

Das ist die Wirkung der `moved`-Blöcke in
[`infra/envs/staging/moved.tf`](../infra/envs/staging/moved.tf). **Ohne sie**
sähe derselbe Plan so aus: 15 Ressourcen zerstören, 15 neu anlegen – neue
Elastic IP, neue Bucket-Namen, neue Spiel-URL. Genau das, was Teil 2 verbietet.

`moved`-Blöcke statt `terraform state mv`: beides funktioniert, aber die Blöcke
stehen im Repository, laufen auf jeder Maschine gleich und werden im Pull
Request mitgelesen. `terraform state mv` ist ein Kommando auf einem Laptop, das
hinterher niemand mehr nachvollziehen kann.

**2. Fünf Neuerstellungen, bewusst in Kauf genommen.**

Gemessener Plan vom 2026-12-16: **5 to add, 4 to change, 5 to destroy.** Zwei
Ressourcen werden aus eigenem Antrieb ersetzt, drei weitere nur, weil sie an
den ersetzten hängen.

| Ressource | Warum ersetzt | Warum vertretbar |
| --- | --- | --- |
| `aws_security_group.console` | `name_prefix` wird von `tictactest-console-` zu `tictactest-staging-console-`. Der Name einer Security Group ist unveränderlich. | `create_before_destroy = true` ist gesetzt: die neue Gruppe existiert, bevor die alte verschwindet. Keine Lücke, keine Adressänderung. |
| `aws_instance.console` | **Zwei** Gründe, beide unabhängig hinreichend: `user_data` hat sich geändert (neuer `/env`-Endpunkt, `server_tokens off`) bei `user_data_replace_on_change = true`, **und** `data.aws_ami.al2023` löst inzwischen auf ein neueres Amazon Linux 2023 auf (`ami-062caee4b7b602eb0` → `ami-0590dd8431f7aba1d`). | Die **Elastic IP bleibt** – Konsolen-URL und `config.js` ändern sich nicht. Die Instanz ist absichtlich zustandslos: welche Version läuft, steht im Artefakt-Bucket und wird vom Deployment gesetzt, nicht von der Infrastruktur. |
| `aws_vpc_security_group_ingress_rule.http` | Hängt an der Security Group: deren neue `id` ist `forces replacement`. | Eine Regel ist reine Konfiguration, es geht nichts verloren. |
| `aws_vpc_security_group_egress_rule.all` | Dito. | Dito. |
| `aws_eip_association.console` | Hängt an der Instanz: deren neue `instance_id` ist `forces replacement`. | Die **Allocation** (`aws_eip.console`) wird nur in-place aktualisiert. Die Adresse `100.57.214.23` bleibt, nur die Zuordnung wird neu geknüpft. |

> **Der AMI-Wechsel ist eine eigene Lehre.** `data.aws_ami` mit
> `most_recent = true` ist eine bewegliche Quelle: dieselbe Konfiguration
> plant an verschiedenen Tagen verschieden. Hier war das harmlos, weil die
> Instanz ohnehin ersetzt wurde. Wer das nicht will, pinnt die AMI-ID über eine
> Variable – um den Preis, Sicherheitsupdates von Hand nachziehen zu müssen.

**Folge, die man kennen muss:** die ersetzte Instanz startet **ohne
Applikation** (`initial_version` ist `null`). `/version` liefert bis zum
nächsten Deployment 404. Direkt nach dem Apply deshalb:

```bash
gh workflow run deploy.yaml -f environment=staging -f version=<laufende Version>
```

Dass das genügt – und dass es kein Datenverlust ist – ist kein Zufall, sondern
die Eigenschaft, auf die die Infrastruktur ausgelegt wurde: *die Instanz hält
nichts, was nicht wiederbeschaffbar ist.*

**3. Änderungen an Ort und Stelle.** Alle `Name`-Tags bekommen das
`-staging`-Suffix, und `default_tags` fügt `Environment = staging` hinzu. Tags
sind in-place änderbar; dafür wird nichts ersetzt.

### Was ausdrücklich *nicht* umbenannt wurde: die beiden S3-Buckets

Ein S3-Bucket-Name lässt sich nicht ändern. Aus
`tictactest-frontend-1dead7af…` würde `tictactest-staging-frontend-<neu>`, und
weil der Website-Endpunkt den Bucket-Namen enthält, wäre das eine **neue
Spiel-URL** – Teil 2 verlangt ausdrücklich das Gegenteil.

Deshalb behält staging sein historisches Präfix (`bucket_name_prefix =
"tictactest"` in `envs/staging/main.tf`) und wird über das Tag
`Environment = staging` zugeordnet. prod wird neu gebaut und bekommt von Anfang
an saubere Namen: `tictactest-prod-artifacts-*`, `tictactest-prod-frontend-*`.

Das ist die Stelle, an der „eindeutige Namen" und „URL bleibt gleich" sich
widersprechen. Hier gewinnt die URL, und die Eindeutigkeit kommt aus dem Tag.
Dokumentiert statt stillschweigend gelöst.

### Anwenden

```bash
terraform -chdir=infra/envs/staging apply tfplan          # den gelesenen Plan
terraform -chdir=infra/envs/staging plan -minimal-refresh # muss "No changes" sagen
ops/sync-github-env.sh staging                            # Outputs -> Environment
```

Die `moved`-Blöcke sind nach dem ersten erfolgreichen Apply wirkungslos. Sie
bleiben trotzdem stehen: sie kosten nichts und dokumentieren, woher die
Ressourcen kommen.

> ### Was beim echten Apply passiert ist – und was man daraus lernt
>
> Das Apply am 2026-12-16 ist **mittendrin abgebrochen**, und der Zustand
> danach war schlechter als „nichts passiert":
>
> ```
> module.tictactest.aws_instance.console: Destruction complete after 31s
> Error: reading S3 Bucket (tictactest-artifacts-…) object lock configuration:
>     api error AccessDenied: … s3:GetBucketObjectLockConfiguration …
> ```
>
> Die alte Instanz war **gelöscht**, die neue noch **nicht angelegt** – staging
> war down. Ursache ist derselbe verbotene Aufruf wie oben, diesmal aber nicht
> beim Refresh, sondern **nach** dem Update: Der Provider schreibt die Tags
> (`PutBucketTagging` ist erlaubt und hat funktioniert) und liest die Ressource
> danach zurück. Dieser Read ist verboten, Terraform wertet ihn als Fehler und
> startet keine weiteren Operationen mehr – die Instanz-Erstellung kam nie dran.
>
> **Wichtig und nicht offensichtlich:** der Fehler bedeutet *nicht*, dass die
> Änderung nicht angekommen ist. In AWS trugen beide Buckets danach
> `Environment = staging`, und Terraform hatte die neuen Attribute auch in den
> State geschrieben. Es gibt also nichts zu reparieren – nur weiterzumachen.
>
> **Vorgehen nach so einem Abbruch:** nicht in Panik den State anfassen, sondern
> erst nachsehen, dann erneut planen.
>
> ```bash
> aws s3api get-bucket-tagging --bucket <bucket>   # kam die Änderung an? (ja)
> terraform -chdir=infra/envs/staging plan -refresh=false -out=tfplan
> #   -> "Plan: 2 to add, 1 to change, 0 to destroy" - nur noch Instanz + Assoc
> terraform -chdir=infra/envs/staging apply tfplan
> ```
>
> Dass das genügt, ist wieder die Eigenschaft von oben: die Instanz hält nichts,
> was nicht wiederbeschaffbar ist. Ein zweites `apply` stellt sie her, und das
> anschliessende Deployment bringt die Applikation zurück.

---

## Teil 3 – prod aufbauen

prod wird neu gebaut, hat also keine Buckets, die Terraform lesen dürfte, bevor
es sie anlegt. Damit greift die **dreistufige** Erstanlage aus
[docs/deployment.md](./deployment.md) Abschnitt 3.1 – hier mit den
modul-qualifizierten Adressen, die der Umbau mit sich gebracht hat:

```bash
cd infra/envs/prod
cp terraform.tfvars.example terraform.tfvars
terraform init

# 1. Erstanlage. Bricht an den beiden Buckets ab - erwartet, kein Fehler
#    im Sinne von "etwas ist kaputt".
terraform plan -out=tfplan && terraform apply tfplan

# 2. Die Buckets sind angelegt und im State, Terraform hält sie aber für
#    kaputt, weil der Read danach verboten ist.
terraform untaint module.tictactest.aws_s3_bucket.artifacts
terraform untaint module.tictactest.aws_s3_bucket.frontend

# 3. Der Rest, jetzt ohne den verbotenen Aufruf.
terraform plan -minimal-refresh -out=tfplan && terraform apply tfplan

ops/sync-github-env.sh prod
```

Gemessener Ablauf vom 2026-12-16: Schritt 1 legte 6 von 16 Ressourcen an und
brach an den Buckets ab, Schritt 3 ergänzte die übrigen 10
(`Apply complete! Resources: 10 added, 0 changed, 0 destroyed`). Danach meldet
`terraform plan -minimal-refresh` in **beiden** Umgebungen
`No changes. Your infrastructure matches the configuration.`

Das Ergebnis, zum Vergleich mit staging:

| | staging | prod |
| --- | --- | --- |
| Elastic IP | `100.57.214.23` (aus der Zeit davor übernommen) | `3.222.138.182` (neu) |
| Instanz | `i-030e11562e545d167` | `i-077a7558e6b713294` |
| Artefakt-Bucket | `tictactest-artifacts-f07d…` (historisches Präfix) | `tictactest-prod-artifacts-034b…` |
| Frontend-Bucket | `tictactest-frontend-1dea…` (historisches Präfix) | `tictactest-prod-frontend-0c5b…` |
| Versionierung Frontend | aus | **an** |
| `disable_api_termination` | aus | **an** |
| SSH | möglich, standardmässig zu | im Modul **unmöglich** |

prod startet leer. Das erste Deployment ist ein manuelles – dieselbe Version,
die auf staging läuft:

```bash
gh workflow run deploy.yaml -f environment=prod -f version=<version>
```

### Wie die Isolation zustande kommt

| Forderung | Wodurch erfüllt |
| --- | --- |
| Getrennter State | Zwei Verzeichnisse, zwei `terraform.tfstate`. `terraform -chdir=infra/envs/staging destroy` lädt den prod-State nie. |
| Eindeutige Namen und Tags | `local.name_prefix = "<project>-<environment>"` plus `Environment` in `default_tags`. Ausnahme Buckets staging, oben begründet. |
| Keine Copy-Paste-Infrastruktur | Die Ressourcen stehen genau einmal, in `infra/modules/tictactest/`. Die beiden `envs/`-Verzeichnisse enthalten keine einzige `resource`. |
| Ein Deployment erstellt keine Infrastruktur | `deploy.yaml` ruft kein Terraform auf. Es legt ein Jar in einen Bucket, schickt ein SSM-Kommando und synchronisiert einen zweiten Bucket. |

### Nachweis der Isolation

```bash
terraform -chdir=infra/envs/staging destroy
curl http://<prod-ip>/version       # muss weiterhin antworten
curl http://<prod-ip>/env           # prod
terraform -chdir=infra/envs/staging apply
ops/sync-github-env.sh staging      # neue IP, neue Bucket-Namen
gh workflow run deploy.yaml -f environment=staging -f version=<version>
```

> **Nach jedem destroy/apply ändern sich alle neun Variablen der Umgebung** –
> Elastic IP, beide Bucket-Namen und die Instanz-ID sind neu, und sämtliche
> URLs leiten sich daraus ab. Vergessen kann man keine, weil
> `sync-github-env.sh` alle aus demselben Terraform-Output `github_variables`
> liest. Verwechseln könnte man die Umgebung – deshalb ist sie ein
> Pflichtargument, und das Skript bricht ab, wenn der State eine andere
> Umgebung meldet als die Kommandozeile.

---

## Teil 5 – Unterschiede zwischen staging und prod

| Anforderung aus der Matrix | Umsetzung | Wo |
| --- | --- | --- |
| Auf prod ist kein SSH-Zugang offen | `ssh_ingress_cidrs` ist leer **und** eine `validation` lässt für `environment = "prod"` gar keinen anderen Wert zu. Ein Versehen scheitert beim `plan`, nicht erst im Review. | `modules/tictactest/variables.tf` |
| Das Frontend zeigt auf staging „STAGING" | `config.js` – von Terraform geschrieben – enthält `environment` und `showEnvironmentBanner`; `app.js` rendert daraus ein gelbes Band. Der Unterschied kommt aus der **Konfiguration**, nicht aus dem Artefakt: dasselbe Frontend-Zip zeigt auf staging ein Band und auf prod keines. | `modules/tictactest/storage.tf`, `frontend/app.js` |
| Keine internen Informationen nach aussen | `server_tokens off` in nginx; die Umgebungsprüfung testet, dass eine 404 weder nginx-Version noch Stacktrace enthält. | `user_data.sh.tftpl`, `.github/scripts/environment-checks.sh` |
| Die prod-Instanz kann nicht versehentlich gelöscht werden | `disable_api_termination = true`, `force_destroy = false` auf beiden Buckets. | `deletion_protection`-Variable |
| Gelöschte Frontend-Dateien auf prod wiederherstellbar | Versionierung auf dem Frontend-Bucket, nur auf prod. | `frontend_versioning`-Variable |
| Die Instanzgrösse ist pro Umgebung konfigurierbar | `instance_type` als Variable in beiden `envs/`. | `envs/*/variables.tf` |

### Nachgemessen am 2026-12-16

Nicht „so ist es konfiguriert", sondern „so verhält es sich". Alle Werte direkt
aus dem Konto abgefragt, nicht aus dem State:

```bash
aws s3api get-bucket-versioning --bucket <frontend-bucket>
#   staging -> {}                 (aus)
#   prod    -> {"Status":"Enabled"}

aws ec2 describe-instance-attribute --instance-id <id> --attribute disableApiTermination
#   staging -> False
#   prod    -> True

aws ec2 describe-security-groups --filters "Name=tag:Environment,Values=prod" \
    --query 'SecurityGroups[].IpPermissions[].{Port:FromPort,Cidr:IpRanges[0].CidrIp}'
#   prod    -> genau eine Regel: Port 80 aus 0.0.0.0/0. Kein Port 22.
```

Und der Unterschied, der am ehesten „aus dem Artefakt" kommen könnte, kommt
nachweislich aus der Konfiguration – dieselbe `app.js` aus demselben Archiv
liest zwei verschiedene, von Terraform geschriebene `config.js`:

```js
// s3://tictactest-frontend-1dea…/config.js   (staging)
environment: 'staging',  showEnvironmentBanner: true

// s3://tictactest-prod-frontend-0c5b…/config.js   (prod)
environment: 'prod',     showEnvironmentBanner: false
```
| `/env` sagt, welche Umgebung man vor sich hat | Neuer nginx-Endpunkt, von der Infrastruktur geschrieben. Schliesst die 🧩-Zeile „Woran erkennt man, in welcher Umgebung man ist?". | `user_data.sh.tftpl` |

### Die Frage aus dem Auftrag: funktioniert `prevent_destroy` nur für prod?

**Nein – und das liegt nicht an Ansatz A, sondern an Terraform.**
`lifecycle { prevent_destroy = … }` akzeptiert ausschliesslich ein Literal.
Weder Variable noch Ausdruck ist erlaubt, weil `lifecycle` ausgewertet wird,
bevor Variablen aufgelöst sind. In einem gemeinsamen Modul gälte die
Einstellung deshalb zwangsläufig für **beide** Umgebungen – und staging zu
schützen würde genau den Nachweis verhindern, den Teil 3 verlangt.

Die drei Auswege, und warum der dritte gewählt wurde:

1. *Die Ressource zweimal beschreiben, mit `count`, einmal mit und einmal ohne
   `prevent_destroy`.* Verstösst gegen „keine Copy-Paste-Infrastruktur" und
   verdoppelt die Instanz-Definition.
2. *`prevent_destroy` in beiden Umgebungen.* staging wäre nicht mehr
   zerstörbar; der Isolationsnachweis fiele weg.
3. **Den Schutz über Argumente ausdrücken, die Variablen akzeptieren.**
   `disable_api_termination` und `force_destroy` sind genau das. Sie sind sogar
   *stärker* als `prevent_destroy`: AWS selbst weist den Aufruf zurück, also
   schützen sie auch gegen einen Klick in der AWS-Konsole oder ein
   `aws ec2 terminate-instances` – wogegen `prevent_destroy` nichts ausrichtet,
   weil es nur Terraform betrifft.

Was Variante 3 fehlt, ist die Weigerung bereits zur Plan-Zeit. Das wird
organisatorisch abgedeckt: prod wird nur über die Pipeline verändert, und das
GitHub Environment `prod` verlangt eine Freigabe.
