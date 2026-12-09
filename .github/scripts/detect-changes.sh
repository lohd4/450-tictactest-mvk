#!/usr/bin/env bash
# Decides what a deployment has to do: backend, frontend, both or nothing.
#
# The comparison is against THE VERSION THAT IS RUNNING IN THE TARGET
# ENVIRONMENT, not against the previous release tag.
#
# That distinction is the whole point of this rewrite (Auftrag 324-3, Teil 3;
# the failure mode is Szenario B in docs/environments.md). With two environments
# the previous tag is simply the wrong question:
#
#   * staging runs v1.3.0 and prod still runs v1.2.0 because v1.3.0 was
#     rejected. Promoting v1.4.0 to prod must carry everything since v1.2.0 -
#     comparing against the previous tag v1.3.0 would skip the backend if only
#     the frontend changed in v1.4.0, and prod would never receive the backend
#     change from v1.3.0.
#   * a hotfix v1.2.1 is tagged off v1.2.0 while v1.3.0 already exists. Sorted
#     by version, the tag before v1.2.1 is v1.2.0 - right by luck. Sorted by
#     date it would be v1.3.0, and the diff would show the hotfix as a
#     *revert* of everything in v1.3.0.
#
# Asking the environment what it runs removes both problems: there is exactly
# one correct answer and the environment is the one that knows it.
#
# Usage: detect-changes.sh <tag> [running-version]
#   <tag>              version being deployed, e.g. v1.3.0
#   [running-version]  what the environment reports at /version, e.g. 1.2.0.
#                      Empty or unknown means "nothing deployed there yet".
#
# Writes backend=/frontend=/compared_with= to $GITHUB_OUTPUT (and stdout).
set -euo pipefail

tag="${1:?usage: detect-changes.sh <tag> [running-version]}"
running="${2:-}"
running="${running#v}"

emit() {
	echo "$1"
	[ -n "${GITHUB_OUTPUT:-}" ] && echo "$1" >> "$GITHUB_OUTPUT"
	return 0
}

deploy_everything() {
	echo "$1"
	emit "compared_with="
	emit "backend=true"
	emit "frontend=true"
	exit 0
}

# --- does the version we are deploying even exist? --------------------------
# Without this, a missing tag surfaces as a raw "fatal: ambiguous argument"
# from git diff further down, which says nothing about what to do about it.
# Usually a shallow checkout (fetch-depth is not 0) or a deleted tag.
if ! git rev-parse --verify --quiet "refs/tags/$tag" >/dev/null; then
	echo "::error::no tag '$tag' in this checkout - is the tag pushed, and does the job check out with fetch-depth: 0?"
	exit 1
fi

# --- what is the environment running right now? -----------------------------

if [ -z "$running" ]; then
	deploy_everything "the environment reports no version: nothing deployed there yet, deploying everything"
fi

running_tag="v$running"

if [ "$running_tag" = "$tag" ]; then
	echo "the environment already runs $tag"
	emit "compared_with=$running_tag"
	emit "backend=false"
	emit "frontend=false"
	exit 0
fi

# The running version must be a tag we can diff against. It will not be if the
# environment was seeded by hand, or if the tag was deleted. Guessing would be
# worse than redeploying both halves.
if ! git rev-parse --verify --quiet "refs/tags/$running_tag" >/dev/null; then
	deploy_everything "no tag '$running_tag' in this checkout (environment seeded outside the pipeline?) - deploying everything"
fi

# Going backwards is a rollback: an explicit "put that version there", where the
# environment may be in any state. Never skip a half.
newer=$(printf '%s\n%s\n' "$running_tag" "$tag" | sort -V | tail -1)
if [ "$newer" = "$running_tag" ]; then
	deploy_everything "rollback: $tag is older than the running $running_tag - deploying everything"
fi

# --- what changed between there and here? -----------------------------------

echo "environment runs $running_tag, deploying $tag - comparing $running_tag..$tag"
changed=$(git diff --name-only "$running_tag".."$tag")

if [ -z "$changed" ]; then
	echo "no file changes between $running_tag and $tag"
	emit "compared_with=$running_tag"
	emit "backend=false"
	emit "frontend=false"
	exit 0
fi

echo "--- changed files ---"
echo "$changed" | sed 's/^/  /'
echo "---------------------"

backend=false
frontend=false

while IFS= read -r file; do
	[ -n "$file" ] || continue
	case "$file" in
		# --- frontend ---------------------------------------------------
		frontend/*)
			frontend=true ;;
		.github/scripts/package-frontend.sh)
			# Changes how the frontend archive is produced.
			frontend=true ;;

		# --- backend ----------------------------------------------------
		# Only main sources: a test-only change produces a byte-identical jar,
		# so there is nothing to deploy.
		src/main/*)
			backend=true ;;
		build.gradle|settings.gradle|gradle.properties|gradlew|gradlew.bat|gradle/*)
			# Build configuration decides what ends up in the jar.
			backend=true ;;

		# --- both -------------------------------------------------------
		.github/workflows/release.yaml)
			# Produces both artefacts; a change here can alter either one.
			backend=true; frontend=true ;;

		# --- neither ----------------------------------------------------
		# Documentation, tests, the dev container, the infrastructure and the
		# local ops helpers never change a released artefact. Infrastructure in
		# particular is applied with `terraform apply`, deliberately not from here.
		src/test/*|doc/*|docs/*|*.md|.devcontainer/*|infra/*|ops/*|.github/*|.vscode/*|.idea/*|.editorconfig|.gitattributes|.gitignore)
			;;
		*)
			# Unknown path: deploy both rather than silently skipping something.
			echo "  note: '$file' matches no rule - deploying both to be safe"
			backend=true; frontend=true ;;
	esac
done <<< "$changed"

emit "compared_with=$running_tag"
emit "backend=$backend"
emit "frontend=$frontend"
