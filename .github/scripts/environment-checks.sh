#!/usr/bin/env bash
# Environment checks - the integration point for Auftrag 450-2.
#
# Difference to smoke-test.sh, which runs just before it:
#
#   smoke-test.sh        "is this environment serving the version we just
#                        deployed?" - a deployment check. A failure means the
#                        deployment did not work.
#
#   environment-checks.sh  "does this environment have the properties its row
#                        in the environment matrix promises?" - an acceptance
#                        check. A failure means the environment is wrong, even
#                        if the deployment worked perfectly.
#
# This is the first version and it covers the matrix rows that are observable
# from outside, without credentials. Auftrag 450-2 extends it; the workflow
# already uploads the report below as an artefact, so adding a check here
# automatically adds it to every deployment's evidence.
#
# It is read-only: every request is a GET, nothing is written anywhere.
#
# It assumes the environment is UP, and deliberately does not re-check that:
# three of the checks below are phrased as "X must not answer" and would pass
# vacuously against a dead host. That is safe only because smoke-test.sh runs
# immediately before this script in the same job and fails the job if the
# environment is unreachable. Do not run this one on its own and believe a
# green result - run the smoke tests first, as the pipeline does.
#
# Required environment:
#   ENVIRONMENT  staging | prod
#   VERSION      the version that should be running
#   ENV_URL, VERSION_URL, CONSOLE_URL, PLAY_URL
# Optional:
#   REPORT       path of the markdown report (default environment-checks.md)
set -uo pipefail

: "${ENVIRONMENT:?ENVIRONMENT is required}"
: "${VERSION:?VERSION is required}"
: "${ENV_URL:?ENV_URL is required}"
: "${VERSION_URL:?VERSION_URL is required}"
: "${CONSOLE_URL:?CONSOLE_URL is required}"
: "${PLAY_URL:?PLAY_URL is required}"

REPORT="${REPORT:-environment-checks.md}"
VERSION="${VERSION#v}"

failures=0
rows=()

record() { # <symbol> <requirement> <expectation> <observation>
	rows+=("| $1 | $2 | $3 | $4 |")
}

ok()   { printf '\033[1;32mOK  \033[0m %s\n' "$2"; record "✅" "$1" "$2" "$3"; }
bad()  { printf '\033[1;31mFAIL\033[0m %s\n' "$2"; record "❌" "$1" "$2" "$3"
         echo "::error title=Environment check failed::$1 - $3"; failures=$((failures + 1)); }
skip() { printf '\033[1;33mSKIP\033[0m %s\n' "$2"; record "➖" "$1" "$2" "$3"; }

body()    { curl -sS  --max-time 10 "$1" 2>/dev/null; }
headers() { curl -sSI --max-time 10 "$1" 2>/dev/null; }

echo "=== Environment checks: $ENVIRONMENT ==="

# --- Zeile "Woran erkennt man, in welcher Umgebung man ist?" ----------------

actual_env=$(body "$ENV_URL" | tr -d '[:space:]')
if [ "$actual_env" = "$ENVIRONMENT" ]; then
	ok "Umgebung identifiziert sich" "/env = $ENVIRONMENT" "$actual_env"
else
	bad "Umgebung identifiziert sich" "/env = $ENVIRONMENT" "'${actual_env:-<nichts>}'"
fi

config=$(body "$PLAY_URL/config.js")
banner=$(printf '%s' "$config" | tr -d ' \n\t' | sed -n 's/.*showEnvironmentBanner:\([a-z]*\).*/\1/p')
case "$ENVIRONMENT" in
	prod)
		# prod ist der Normalfall und trägt kein Band.
		if [ "$banner" = "false" ]; then
			ok "Kein Umgebungs-Band auf prod" "showEnvironmentBanner = false" "false"
		else
			bad "Kein Umgebungs-Band auf prod" "showEnvironmentBanner = false" "'${banner:-<nichts>}'"
		fi ;;
	*)
		if [ "$banner" = "true" ]; then
			ok "Sichtbares Umgebungs-Band" "showEnvironmentBanner = true" "true"
		else
			bad "Sichtbares Umgebungs-Band" "showEnvironmentBanner = true" "'${banner:-<nichts>}'"
		fi ;;
esac

# --- Zeile "Netzwerk-Exposition" -------------------------------------------
# 7681 ist ttyd selbst. Es hört auf 127.0.0.1 und darf von aussen nicht
# erreichbar sein - sonst gäbe es einen zweiten Weg hinein, an nginx vorbei,
# ohne /version und ohne CORS-Header.
host=$(printf '%s' "$CONSOLE_URL" | sed -e 's#^https\?://##' -e 's#[:/].*$##')
if curl -sS --max-time 5 --connect-timeout 5 "http://$host:7681/" >/dev/null 2>&1; then
	bad "ttyd nicht direkt erreichbar" "Port 7681 geschlossen" "Port 7681 antwortet"
else
	ok "ttyd nicht direkt erreichbar" "Port 7681 geschlossen" "keine Verbindung"
fi

# --- Zeile "Debug-Ausgaben, Fehlermeldungen" -------------------------------
# Eine 404 darf die Serverversion nicht ausplaudern (server_tokens off).
notfound=$(body "$CONSOLE_URL/does-not-exist-$RANDOM")
if printf '%s' "$notfound" | grep -qiE 'nginx/[0-9]'; then
	bad "Keine Serverversion nach aussen" "server_tokens off" "Fehlerseite nennt die nginx-Version"
else
	ok "Keine Serverversion nach aussen" "server_tokens off" "keine Version in der Fehlerseite"
fi

# Ein Stacktrace im Browser wäre eine Informationspreisgabe, kein Komfort.
if printf '%s' "$notfound" | grep -qiE 'Exception|\bat [a-z]+\.[a-z]+\.'; then
	bad "Keine Stacktraces nach aussen" "keine Java-Ausnahmen im HTTP-Body" "Stacktrace in der Antwort"
else
	ok "Keine Stacktraces nach aussen" "keine Java-Ausnahmen im HTTP-Body" "sauber"
fi

# --- Zeile "Daten / Wiederherstellbarkeit" ---------------------------------
# version.json darf nicht gecacht werden, sonst zeigen Browser und Prüfung nach
# einem Deployment weiter die alte Version an.
if headers "$PLAY_URL/version.json" | grep -qi 'cache-control:.*no-store'; then
	ok "version.json ungecacht" "Cache-Control: no-store" "gesetzt"
else
	bad "version.json ungecacht" "Cache-Control: no-store" "Header fehlt"
fi

# --- Zeile "Zweck / laufende Version" --------------------------------------
running=$(body "$VERSION_URL" | tr -d '[:space:]')
if [ "$running" = "$VERSION" ]; then
	ok "Laufende Version" "$VERSION" "$running"
else
	bad "Laufende Version" "$VERSION" "'${running:-<nichts>}'"
fi

# --- noch offen -------------------------------------------------------------
# Was ohne AWS-Zugangsdaten von aussen nicht prüfbar ist, wird als offen
# ausgewiesen statt stillschweigend weggelassen. Auftrag 450-2 holt das nach.
skip "SSH auf prod geschlossen" "Security Group ohne Port 22" "braucht AWS-Zugriff – Auftrag 450-2"
skip "IMDSv2 erzwungen"         "http_tokens = required"      "braucht AWS-Zugriff – Auftrag 450-2"
skip "Root-Volume verschlüsselt" "encrypted = true"           "braucht AWS-Zugriff – Auftrag 450-2"
skip "Backup wiederherstellbar" "Restore-Übung bestanden"     "noch nicht umgesetzt – Auftrag 324-3 Teil 5"

# --- report -----------------------------------------------------------------
{
	echo "# Umgebungsprüfung – \`$ENVIRONMENT\`"
	echo ""
	echo "| Feld | Wert |"
	echo "| --- | --- |"
	echo "| Umgebung | \`$ENVIRONMENT\` |"
	echo "| Geprüfte Version | \`$VERSION\` |"
	echo "| Zeitpunkt (UTC) | $(date -u +%Y-%m-%dT%H:%M:%SZ) |"
	echo "| Workflow-Lauf | ${GITHUB_SERVER_URL:-https://github.com}/${GITHUB_REPOSITORY:-?}/actions/runs/${GITHUB_RUN_ID:-lokal} |"
	echo ""
	echo "| | Anforderung | Erwartet | Beobachtet |"
	echo "| --- | --- | --- | --- |"
	printf '%s\n' "${rows[@]}"
	echo ""
	if [ "$failures" -gt 0 ]; then
		echo "**Ergebnis: $failures von ${#rows[@]} Prüfungen fehlgeschlagen.**"
	else
		echo "**Ergebnis: alle geprüften Punkte erfüllt** (➖ = noch nicht prüfbar, siehe Auftrag 450-2)."
	fi
} > "$REPORT"

cat "$REPORT"
[ -n "${GITHUB_STEP_SUMMARY:-}" ] && cat "$REPORT" >> "$GITHUB_STEP_SUMMARY"

[ "$failures" -eq 0 ] || exit 1
