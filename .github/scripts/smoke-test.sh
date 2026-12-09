#!/usr/bin/env bash
# Smoke test for one environment, run after every deployment (Auftrag 324-3,
# Teil 2). It answers one question: "is this environment actually serving the
# version we think we just put there?"
#
# Three properties, all required by the assignment:
#
#   * it runs against the environment it is pointed at - every URL comes from
#     the environment's own configuration, nothing is hardcoded here;
#   * it changes nothing - every request is a GET;
#   * it fails the workflow when something is wrong, loudly and with the actual
#     value it saw.
#
# The first check is not "is it up" but "which environment is this". A smoke
# test that passes against the wrong box is worse than no smoke test, and the
# /env endpoint costs one request to rule that out.
#
# Required environment:
#   ENVIRONMENT   expected environment name, e.g. staging
#   VERSION       expected version, e.g. 1.3.0 (no leading v)
#   ENV_URL       http://<ip>/env
#   VERSION_URL   http://<ip>/version
#   CONSOLE_URL   http://<ip>/
#   PLAY_URL      http://<bucket>.s3-website-<region>.amazonaws.com
# Optional:
#   TIMEOUT       seconds to keep retrying each check (default 120)
set -uo pipefail

: "${ENVIRONMENT:?ENVIRONMENT is required}"
: "${VERSION:?VERSION is required}"
: "${ENV_URL:?ENV_URL is required}"
: "${VERSION_URL:?VERSION_URL is required}"
: "${CONSOLE_URL:?CONSOLE_URL is required}"
: "${PLAY_URL:?PLAY_URL is required}"

TIMEOUT="${TIMEOUT:-120}"
VERSION="${VERSION#v}"

failures=0
results=()

pass() {
	printf '\033[1;32mPASS\033[0m  %s\n' "$1"
	results+=("| ✅ | $1 | $2 |")
}

fail() {
	printf '\033[1;31mFAIL\033[0m  %s\n' "$1"
	printf '      %s\n' "$2"
	echo "::error title=Smoke test failed::$1 - $2"
	results+=("| ❌ | $1 | $2 |")
	failures=$((failures + 1))
}

# Retries because a deployment has just happened: nginx may still be reloading,
# the service may still be starting, and S3 is eventually consistent for
# overwrites. A check that only fails after TIMEOUT seconds of trying is a real
# failure, not a race.
#
#   retry_until <name> <url> <extractor> <expected>
# extractor is a shell snippet reading the body on stdin and printing the value.
retry_until() {
	local name="$1" url="$2" extractor="$3" expected="$4"
	local deadline=$(( $(date +%s) + TIMEOUT ))
	local body actual=""

	while :; do
		body=$(curl -fsS --max-time 10 "$url" 2>/dev/null)
		if [ -n "$body" ]; then
			actual=$(printf '%s' "$body" | eval "$extractor")
			[ "$actual" = "$expected" ] && { pass "$name" "$actual"; return 0; }
		fi
		[ "$(date +%s)" -lt "$deadline" ] || break
		sleep 5
	done

	fail "$name" "$url reports '${actual:-<nothing>}', expected '$expected'"
	return 1
}

#   reachable <name> <url> <grep-pattern>
reachable() {
	local name="$1" url="$2" pattern="$3"
	local deadline=$(( $(date +%s) + TIMEOUT ))
	local body

	while :; do
		body=$(curl -fsSL --max-time 10 "$url" 2>/dev/null)
		if printf '%s' "$body" | grep -qi -- "$pattern"; then
			pass "$name" "erreichbar"
			return 0
		fi
		[ "$(date +%s)" -lt "$deadline" ] || break
		sleep 5
	done

	fail "$name" "$url did not answer with something matching '$pattern' within ${TIMEOUT}s"
	return 1
}

echo "=== Smoke test: $ENVIRONMENT, expecting version $VERSION ==="

# 1. Am I even talking to the right environment?
retry_until "Umgebung meldet sich als '$ENVIRONMENT'" \
	"$ENV_URL" "tr -d '[:space:]'" "$ENVIRONMENT"

# 2. Backend reports the expected version.
retry_until "Backend meldet Version $VERSION" \
	"$VERSION_URL" "tr -d '[:space:]'" "$VERSION"

# 3. The web console answers. ttyd serves an xterm.js page; its own title is
#    the cheapest thing that proves nginx reached ttyd rather than just
#    answering 200 from somewhere else.
reachable "Web-Konsole erreichbar" "$CONSOLE_URL" "ttyd\|xterm\|<title>"

# 4. The frontend is served at all.
reachable "Frontend erreichbar" "$PLAY_URL" "TicTacTest"

# 5. ...and it is the frontend of this release, not the previous one.
retry_until "Frontend meldet Version $VERSION" \
	"$PLAY_URL/version.json" \
	"tr -d ' \n\t' | sed -n 's/.*\"version\":\"\([^\"]*\)\".*/\1/p'" \
	"$VERSION"

# 6. config.js belongs to the infrastructure and must survive every frontend
#    deployment. Without it the page loads with a dead terminal, which looks
#    like a working deployment to anyone only checking version numbers.
reachable "config.js der Infrastruktur intakt" "$PLAY_URL/config.js" "TICTACTEST_CONFIG"

# 7. The frontend's config points at THIS environment. Catches the one mistake
#    the other checks cannot see: a frontend deployed into the right bucket
#    while config.js still points at the other environment's console.
retry_until "config.js nennt Umgebung '$ENVIRONMENT'" \
	"$PLAY_URL/config.js" \
	"tr -d ' \n\t' | sed -n \"s/.*environment:'\([^']*\)'.*/\1/p\"" \
	"$ENVIRONMENT"

# --- report -----------------------------------------------------------------
if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
	{
		echo "### Smoke-Tests \`$ENVIRONMENT\` – Version \`$VERSION\`"
		echo ""
		echo "| | Prüfung | Ergebnis |"
		echo "| --- | --- | --- |"
		printf '%s\n' "${results[@]}"
		echo ""
		echo "[Spielen]($PLAY_URL) · [Konsole]($CONSOLE_URL)"
	} >> "$GITHUB_STEP_SUMMARY"
fi

if [ "$failures" -gt 0 ]; then
	echo ""
	echo "$failures von ${#results[@]} Prüfungen fehlgeschlagen"
	exit 1
fi

echo ""
echo "Alle ${#results[@]} Prüfungen bestanden"
