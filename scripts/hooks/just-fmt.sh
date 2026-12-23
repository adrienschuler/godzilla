#!/usr/bin/env bash
set -euo pipefail

main() {
    local f
    for f; do
        just --justfile "$f" --fmt --check --unstable
    done
}

main "$@"
