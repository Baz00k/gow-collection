#!/usr/bin/env bash
# Shared helper: GET a GitHub REST API path and print the JSON response.
#
# Uses GITHUB_TOKEN when set. Anonymous requests share 60 per hour per IP, which
# hosted runners often find already used up by other jobs. The host is fixed so
# the token only goes to GitHub's API; fetch other URLs with plain curl.
#
# Usage:
#   source .github/scripts/lib/github-api.sh
#   github_api "repos/OWNER/REPO/releases/latest"

github_api() {
    local path="$1" body auth=""
    body=$(mktemp)
    if [[ -n "${GITHUB_TOKEN:-}" ]]; then
        auth="Authorization: Bearer ${GITHUB_TOKEN}"
    fi

    # The header goes through stdin to keep the token out of the process list.
    if ! curl -sSL --fail-with-body --retry 3 -H @- -o "$body" \
        "https://api.github.com/${path}" <<< "$auth"; then
        echo "ERROR: GitHub API request failed: ${path}" >&2
        # The body says why, e.g. "API rate limit exceeded".
        jq -r '.message // empty' "$body" >&2 2>/dev/null || true
        rm -f "$body"
        return 1
    fi
    cat "$body"
    rm -f "$body"
}
