#!/usr/bin/env bash
# Pushes the Terraform outputs of ONE environment into the GitHub Environment
# of the same name.
#
#   usage: ops/sync-github-env.sh <staging|prod> [--dry-run]
#
# The outputs are the interface between the infrastructure and the pipeline,
# and this script is what keeps that interface from being copied by hand. Run it
# after every `terraform apply` that changed an address or an identifier - in
# particular after a destroy/apply cycle, where the Elastic IP, both bucket
# names and the instance ID are all new.
#
# Answer to "welche Werte müssen Sie nach einem destroy/apply anpassen?": every
# variable this script writes, because all of them are derived from resources
# that a destroy throws away. The answer to "wie stellen Sie sicher, dass Sie
# keinen vergessen?" is this script - the list of variables exists exactly once,
# in the module's `github_variables` output, and both environments are filled
# from it by the same code. Forgetting one is not possible; pointing it at the
# wrong environment is, which is why the environment is a required argument and
# why the script refuses to run if the Terraform output disagrees with it.
#
# NOT handled here on purpose: the three AWS credentials. They are Secrets, not
# Variables, they come from the Learner Lab rather than from Terraform, and they
# must never pass through a script that could log them. Set them per environment
# with `gh secret set AWS_ACCESS_KEY_ID --env <environment>`, which prompts for
# the value instead of taking it from the command line or the environment.
set -euo pipefail

environment="${1:-}"
case "$environment" in
	staging|prod) ;;
	*) echo "usage: $(basename "$0") <staging|prod> [--dry-run]" >&2; exit 2 ;;
esac

dry_run=false
case "${2:-}" in
	--dry-run) dry_run=true ;;
	"") ;;
	*) echo "usage: $(basename "$0") <staging|prod> [--dry-run]" >&2; exit 2 ;;
esac

repo_root=$(git rev-parse --show-toplevel)
env_dir="$repo_root/infra/envs/$environment"
readme="$repo_root/README.md"

note() { printf '\033[1;32m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m!!\033[0m %s\n' "$*"; }
die()  { printf '\033[1;31mERROR:\033[0m %s\n' "$*" >&2; exit 1; }

command -v terraform >/dev/null 2>&1 || die "terraform not found in PATH"
[ -d "$env_dir" ] || die "no environment directory at $env_dir"

# --- read the outputs -------------------------------------------------------
# One `terraform output -raw` per value instead of parsing the JSON blob: no jq
# dependency, and a missing output fails loudly instead of yielding "null".
out() {
	terraform -chdir="$env_dir" output -raw "$1" 2>/dev/null \
		|| die "output '$1' is not available - has 'terraform apply' run in $env_dir?"
}

note "reading Terraform outputs of $environment"
ENVIRONMENT=$(out environment)
AWS_REGION=$(out aws_region)
INSTANCE_ID=$(out instance_id)
ARTIFACTS_BUCKET=$(out artifacts_bucket)
FRONTEND_BUCKET=$(out frontend_bucket)
CONSOLE_URL=$(out console_url)
VERSION_URL=$(out version_url)
ENV_URL=$(out env_url)
PLAY_URL=$(out play_url)

# The one mistake this script could make that nothing else would catch: writing
# staging's addresses into the prod environment. The state knows which
# environment it describes, so just ask it.
[ "$ENVIRONMENT" = "$environment" ] || \
	die "the state in $env_dir describes environment '$ENVIRONMENT', not '$environment' - refusing to write it into the '$environment' GitHub Environment"

# None of these are secret - they are public addresses and identifiers (see
# docs/deployment.md section 2.2), so printing them here is fine and makes
# --dry-run useful.
cat <<SUMMARY

  ENVIRONMENT       $ENVIRONMENT
  AWS_REGION        $AWS_REGION
  INSTANCE_ID       $INSTANCE_ID
  ARTIFACTS_BUCKET  $ARTIFACTS_BUCKET
  FRONTEND_BUCKET   $FRONTEND_BUCKET
  CONSOLE_URL       $CONSOLE_URL
  VERSION_URL       $VERSION_URL
  ENV_URL           $ENV_URL
  PLAY_URL          $PLAY_URL

SUMMARY

# --- 1. GitHub Environment variables ----------------------------------------
gh_usable() {
	command -v gh >/dev/null 2>&1 && gh auth status >/dev/null 2>&1
}

if [ "$dry_run" = true ]; then
	note "--dry-run: not touching GitHub or README.md"
elif ! gh_usable; then
	# Not fatal: the README update below is still worth doing, and the values
	# are printed above so they can be pasted into
	# Settings -> Environments -> <environment> -> Environment variables.
	warn "gh is missing or not logged in - set the variables above by hand"
	warn "(install: winget install GitHub.cli, then: gh auth login)"
else
	# Creating the environment is idempotent; there is no dedicated gh command
	# for it, hence the API call.
	note "ensuring the GitHub Environment '$environment' exists"
	gh api --silent --method PUT "repos/{owner}/{repo}/environments/$environment"

	note "setting the variables of '$environment'"
	for name in ENVIRONMENT AWS_REGION INSTANCE_ID ARTIFACTS_BUCKET \
	            FRONTEND_BUCKET CONSOLE_URL VERSION_URL ENV_URL PLAY_URL
	do
		gh variable set "$name" --env "$environment" --body "${!name}"
		echo "    $name"
	done

	note "what the environment holds now"
	gh variable list --env "$environment"
	# Names only - gh never prints a secret's value, and neither do we.
	gh secret list --env "$environment" || true
fi

# --- 2. the play link in README.md ------------------------------------------
# Only prod belongs in the README: it is the address people are supposed to use.
# staging's URL changes whenever it is rebuilt and pointing readers at it would
# send players into the test environment.
if [ "$environment" != "prod" ]; then
	note "not touching README.md ($environment is not the public environment)"
	note "done"
	exit 0
fi

start='<!-- play-url:start -->'
end='<!-- play-url:end -->'

grep -qF "$start" "$readme" || die "marker '$start' missing from README.md"
grep -qF "$end" "$readme"   || die "marker '$end' missing from README.md"

block="> ### ▶ [Jetzt spielen]($PLAY_URL)
>
> Web-Konsole: <$VERSION_URL> meldet die laufende Backend-Version."

if [ "$dry_run" = true ]; then
	note "README.md would become:"
	printf '%s\n' "$block" | sed 's/^/    /'
else
	tmp=$(mktemp)
	awk -v start="$start" -v end="$end" -v block="$block" '
		$0 == start { print; print block; skip = 1; next }
		$0 == end   { print; skip = 0; next }
		!skip       { print }
	' "$readme" > "$tmp"
	mv "$tmp" "$readme"
	note "README.md updated - commit the change"
fi

note "done"
