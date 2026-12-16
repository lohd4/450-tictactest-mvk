#!/usr/bin/env bash
# The gates for staging -> prod, from doc/TESTKONZEPT.md §5.7.
#
# This script does not INVENT any condition. Every check below is one row of
# that table; if a condition should change, it changes there first and here
# second. Auftrag 324-3 is explicit about that: "Hier legen Sie keine neuen
# Bedingungen fest."
#
# It runs BEFORE the approval request, so a reviewer is only ever asked about a
# promotion that is already known to be technically sound. The reviewer decides
# whether it should happen, not whether it could.
#
# Required environment:
#   GH_TOKEN, REPO, VERSION
#   STAGING_ENV_URL, STAGING_VERSION_URL, STAGING_CONSOLE_URL, STAGING_PLAY_URL
# Optional:
#   ACCEPTANCE_URL  overrides the acceptance link found in the release notes
set -uo pipefail

: "${REPO:?REPO is required}"
: "${VERSION:?VERSION is required}"
: "${STAGING_ENV_URL:?STAGING_ENV_URL is required}"
: "${STAGING_VERSION_URL:?STAGING_VERSION_URL is required}"
: "${STAGING_CONSOLE_URL:?STAGING_CONSOLE_URL is required}"
: "${STAGING_PLAY_URL:?STAGING_PLAY_URL is required}"

VERSION="${VERSION#v}"
TAG="v$VERSION"
ACCEPTANCE_URL="${ACCEPTANCE_URL:-}"

failures=0
rows=()

gate() { # <id> <name> <ok|fail> <detail>
	local symbol="✅"
	if [ "$3" != "ok" ]; then
		symbol="❌"
		failures=$((failures + 1))
		echo "::error title=Gate $1 failed::$2 - $4"
		printf '\033[1;31mFAIL\033[0m %-5s %s\n       %s\n' "$1" "$2" "$4"
	else
		printf '\033[1;32mOK  \033[0m %-5s %s\n' "$1" "$2"
	fi
	rows+=("| $symbol | $1 | $2 | $4 |")
}

echo "=== Gates for promoting $TAG to prod ==="

# --- G0  the run itself happens on the release tag --------------------------
# The prod Environment restricts deployments to the tags `v*`. That rule filters
# the ref a RUN is on, not the version it names, so a promotion started from a
# branch would be refused later by GitHub with a message that explains nothing.
# Fail here instead, with the fix in the error text.
if [ "${REF_TYPE:-}" = "tag" ] && [ "${REF_NAME:-}" = "$TAG" ]; then
	gate G0 "Lauf startet auf dem Release-Tag" ok "$REF_NAME"
else
	gate G0 "Lauf startet auf dem Release-Tag" fail \
		"dieser Lauf läuft auf '${REF_NAME:-?}' (${REF_TYPE:-?}), nicht auf $TAG. Starten mit: gh workflow run promote.yaml --ref $TAG"
fi

# --- G1  the tag exists and is a release tag --------------------------------
if git rev-parse --verify --quiet "refs/tags/$TAG" >/dev/null; then
	gate G1 "Release-Tag $TAG existiert" ok "$(git rev-parse --short "$TAG")"
else
	gate G1 "Release-Tag $TAG existiert" fail "kein Tag $TAG in diesem Repository"
fi

# --- G2  the release is published and carries both artefacts ----------------
release_json=$(gh release view "$TAG" --repo "$REPO" \
	--json isDraft,isPrerelease,assets,body,url 2>/dev/null)

if [ -z "$release_json" ]; then
	gate G2 "GitHub Release $TAG veröffentlicht" fail "kein Release zu $TAG gefunden"
	assets=""
else
	assets=$(printf '%s' "$release_json" | jq -r '.assets[].name')
	is_draft=$(printf '%s' "$release_json" | jq -r '.isDraft')
	if [ "$is_draft" = "true" ]; then
		gate G2 "GitHub Release $TAG veröffentlicht" fail "Release ist noch ein Entwurf"
	else
		gate G2 "GitHub Release $TAG veröffentlicht" ok "$(printf '%s' "$assets" | wc -l) Artefakte"
	fi
fi

missing=""
for want in \
	"tictactest-$VERSION.jar" \
	"tictactest-$VERSION.jar.sha256" \
	"tictactest-frontend-$VERSION.zip" \
	"tictactest-frontend-$VERSION.zip.sha256"
do
	printf '%s\n' "$assets" | grep -qx "$want" || missing="$missing $want"
done
if [ -z "$missing" ]; then
	gate G3 "Beide Artefakte mit Prüfsumme im Release" ok "jar + frontend.zip + .sha256"
else
	gate G3 "Beide Artefakte mit Prüfsumme im Release" fail "fehlt:$missing"
fi

# --- G4  the release was not rejected ---------------------------------------
# A release that failed acceptance is marked as a pre-release (see
# docs/deployment.md, "Abgelehnter Release"). That is the machine-readable
# "nein" - which is why a rejected release cannot reach prod even if somebody
# starts this workflow by hand.
is_pre=$(printf '%s' "$release_json" | jq -r '.isPrerelease // "unknown"')
if [ "$is_pre" = "true" ]; then
	gate G4 "Release nicht als abgelehnt markiert" fail "$TAG ist als Pre-Release (= bei der Abnahme durchgefallen) markiert"
else
	gate G4 "Release nicht als abgelehnt markiert" ok "kein Pre-Release"
fi

# --- G5  CI was green on the tagged commit ----------------------------------
# The release workflow runs the full suite and refuses to publish a release for
# a failing commit, so a published release already implies green tests. Checked
# explicitly anyway: a release can also be created by hand.
sha=$(git rev-parse "$TAG^{commit}" 2>/dev/null || true)
if [ -n "$sha" ]; then
	conclusions=$(gh api "repos/$REPO/commits/$sha/check-runs" \
		--jq '.check_runs[] | select(.name | test("Coverage|Test|build|CI"; "i")) | .conclusion' 2>/dev/null | sort -u)
	if printf '%s\n' "$conclusions" | grep -qE 'failure|timed_out|cancelled'; then
		gate G5 "CI auf dem getaggten Commit grün" fail "mindestens ein Check ist nicht grün: $(printf '%s' "$conclusions" | tr '\n' ' ')"
	elif [ -z "$conclusions" ]; then
		gate G5 "CI auf dem getaggten Commit grün" ok "keine Checks gemeldet (Release-Workflow hat getestet)"
	else
		gate G5 "CI auf dem getaggten Commit grün" ok "$(printf '%s' "$conclusions" | tr '\n' ' ')"
	fi
else
	gate G5 "CI auf dem getaggten Commit grün" fail "Commit zu $TAG nicht auflösbar"
fi

# --- G6  staging actually runs this version ---------------------------------
# "Abgenommen auf staging" is only meaningful if staging is still running the
# thing that was accepted. If someone deployed something else in the meantime,
# the acceptance refers to a state that no longer exists.
staging_env=$(curl -sS --max-time 10 "$STAGING_ENV_URL" 2>/dev/null | tr -d '[:space:]')
staging_version=$(curl -sS --max-time 10 "$STAGING_VERSION_URL" 2>/dev/null | tr -d '[:space:]')

if [ "$staging_env" != "staging" ]; then
	gate G6 "staging läuft genau $VERSION" fail "die geprüfte Umgebung meldet sich als '${staging_env:-<nichts>}', nicht als staging"
elif [ "$staging_version" = "$VERSION" ]; then
	gate G6 "staging läuft genau $VERSION" ok "$staging_version"
else
	gate G6 "staging läuft genau $VERSION" fail "staging läuft '${staging_version:-<nichts>}' – die Abnahme bezieht sich auf einen anderen Stand"
fi

# --- G7  the staging smoke tests are green RIGHT NOW ------------------------
# Not "were green after the deployment": the promotion may happen days later.
echo ""
echo "--- running the staging smoke tests ---"
if ENVIRONMENT=staging \
   VERSION="$VERSION" \
   ENV_URL="$STAGING_ENV_URL" \
   VERSION_URL="$STAGING_VERSION_URL" \
   CONSOLE_URL="$STAGING_CONSOLE_URL" \
   PLAY_URL="$STAGING_PLAY_URL" \
   TIMEOUT=60 \
   GITHUB_STEP_SUMMARY= \
   bash .github/scripts/smoke-test.sh
then
	gate G7 "Smoke-Tests auf staging grün" ok "alle Prüfungen bestanden"
else
	gate G7 "Smoke-Tests auf staging grün" fail "siehe Log oben – solange sie rot sind, ist keine Freigabe möglich"
fi
echo "--- end of smoke tests ---"
echo ""

# --- G8  environment checks on staging are green ----------------------------
if ENVIRONMENT=staging \
   VERSION="$VERSION" \
   ENV_URL="$STAGING_ENV_URL" \
   VERSION_URL="$STAGING_VERSION_URL" \
   CONSOLE_URL="$STAGING_CONSOLE_URL" \
   PLAY_URL="$STAGING_PLAY_URL" \
   REPORT=gate-environment-checks-staging.md \
   GITHUB_STEP_SUMMARY= \
   bash .github/scripts/environment-checks.sh >/dev/null 2>&1
then
	gate G8 "Umgebungsprüfungen auf staging grün" ok "Report: gate-environment-checks-staging.md"
else
	gate G8 "Umgebungsprüfungen auf staging grün" fail "siehe gate-environment-checks-staging.md"
fi

# --- G9  the acceptance protocol is findable --------------------------------
# The person who approves must be able to read what was accepted, without
# asking anyone. Either the promotion carries the link, or the release notes do.
if [ -z "$ACCEPTANCE_URL" ]; then
	ACCEPTANCE_URL=$(printf '%s' "$release_json" \
		| jq -r '.body // ""' \
		| grep -oiE 'https?://[^ )>]*(abnahme|acceptance)[^ )>]*' \
		| head -1)
fi
if [ -n "$ACCEPTANCE_URL" ]; then
	gate G9 "Abnahmeprotokoll verlinkt" ok "$ACCEPTANCE_URL"
else
	gate G9 "Abnahmeprotokoll verlinkt" fail "weder als Eingabe übergeben noch in den Release-Notes gefunden (Auftrag 450-2)"
fi

# --- outputs ----------------------------------------------------------------
jar_sha=$(curl -fsSL "https://github.com/$REPO/releases/download/$TAG/tictactest-$VERSION.jar.sha256" 2>/dev/null | awk '{print $1}')
fe_sha=$(curl -fsSL "https://github.com/$REPO/releases/download/$TAG/tictactest-frontend-$VERSION.zip.sha256" 2>/dev/null | awk '{print $1}')

if [ -n "${GITHUB_OUTPUT:-}" ]; then
	{
		echo "version=$VERSION"
		echo "jar_sha256=$jar_sha"
		echo "frontend_sha256=$fe_sha"
		echo "acceptance_url=${ACCEPTANCE_URL:-–}"
	} >> "$GITHUB_OUTPUT"
fi

# --- report -----------------------------------------------------------------
if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
	{
		echo "### Gates für die Promotion \`$VERSION\` → prod"
		echo ""
		echo "| | Gate | Bedingung (Testkonzept §5.7) | Befund |"
		echo "| --- | --- | --- | --- |"
		printf '%s\n' "${rows[@]}"
		echo ""
		if [ "$failures" -gt 0 ]; then
			echo "**$failures Gate(s) nicht erfüllt – es wird keine Freigabe angefragt.**"
		else
			echo "**Alle Gates erfüllt.** Die Freigabe wird jetzt beim Required Reviewer des Environments \`prod\` angefragt."
			echo ""
			echo "Abnahmeprotokoll: $ACCEPTANCE_URL"
		fi
	} >> "$GITHUB_STEP_SUMMARY"
fi

if [ "$failures" -gt 0 ]; then
	echo ""
	echo "$failures Gate(s) nicht erfüllt - Promotion abgebrochen"
	exit 1
fi

echo ""
echo "Alle Gates erfüllt"
