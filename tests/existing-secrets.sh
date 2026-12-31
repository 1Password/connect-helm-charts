#!/usr/bin/env bash
set -euo pipefail

chart=${1:-charts/connect}

check_existing_secrets() {
    local rendered
    rendered=$(helm template connect "$chart" "$@" \
        --set connect.credentialsName=my-connect-credentials \
        --set connect.credentialsKey=credentials.json \
        --set operator.create=true \
        --set operator.token.name=my-connect-token \
        --set operator.token.key=access-token)

    yq eval-all -e '[select(.kind == "Secret")] | length == 0' <<< "$rendered" >/dev/null
    yq -e '
        select(.kind == "Deployment" and .metadata.labels."app.kubernetes.io/component" == "connect") |
        .spec.template.spec.volumes[] | select(.name == "credentials") |
        (.secret.secretName == "my-connect-credentials" and
         .secret.items[0].key == "credentials.json" and
         .secret.items[0].path == "1password-credentials.json")
    ' <<< "$rendered" >/dev/null
    yq -e '
        select(.kind == "Deployment" and .metadata.labels."app.kubernetes.io/component" == "operator") |
        .spec.template.spec.containers[].env[] | select(.name == "OP_CONNECT_TOKEN") |
        (.valueFrom.secretKeyRef.name == "my-connect-token" and
         .valueFrom.secretKeyRef.key == "access-token")
    ' <<< "$rendered" >/dev/null
}

check_existing_secrets
check_existing_secrets --is-upgrade
echo "Existing Secret checks passed for install and upgrade"
