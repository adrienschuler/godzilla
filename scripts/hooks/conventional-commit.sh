#!/usr/bin/env bash
set -euo pipefail

readonly types='build|chore|ci|docs|feat|fix|perf|refactor|revert|style|test'

conventional() { [[ $1 =~ ^($types)(\([a-z0-9-]+\))?!?:\ [^\ ] ]]; }

generated() { [[ $1 =~ ^(Merge|Revert|fixup!|squash!|amend!)\  ]]; }

main() {
    local subject
    subject=$(head -1 "$1")
    conventional "$subject" || generated "$subject" || {
        echo "Not a Conventional Commits subject: $subject" >&2
        exit 1
    }
}

main "$@"
