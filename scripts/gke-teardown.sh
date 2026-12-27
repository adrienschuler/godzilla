#!/usr/bin/env bash
set -euo pipefail

record_gone() {
    local answer
    answer=$(dig "@$1" "$2" A) || return 1
    grep -qE 'status: (NOERROR|NXDOMAIN)' <<<"$answer" && grep -q 'ANSWER: 0,' <<<"$answer"
}

main() {
    local context host zone nameserver deadline=$((SECONDS + 300))
    context=$(tofu -chdir=terraform output -raw kube_context)
    host=$(awk '/- host:/ {print $3}' k8s/gke/ingress.yaml)
    zone=$(sed -n 's/.*--domain-filter=//p' k8s/gke/external-dns.yaml)
    # Resolvers cache the record for up to an hour: ask the zone's own name server.
    nameserver=$(dig +short NS "$zone" | head -n 1)
    [[ $nameserver == *. ]] || {
        echo "no name server found for $zone" >&2
        exit 1
    }

    kubectl --context "$context" -n godzilla delete ingress godzilla-ingress --ignore-not-found
    echo "waiting for external-dns to delete $host"
    until record_gone "$nameserver" "$host"; do
        if ((SECONDS >= deadline)); then
            echo "could not confirm that $host is gone: delete its records by hand, then run tofu -chdir=terraform destroy" >&2
            exit 1
        fi
        sleep 10
    done

    tofu -chdir=terraform destroy
}

main "$@"
