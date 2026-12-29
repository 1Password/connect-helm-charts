#!/usr/bin/env bash
set -euo pipefail

chart=${1:-charts/connect}
pvc=(--set connect.dataVolume.type=persistentVolumeClaim --set connect.dataVolume.values.claimName=cache)

connect_pod() {
    helm template connect "$chart" --show-only templates/connect-deployment.yaml "$@" |
        yq '.spec.template.spec'
}

# Keep the shared group, including when using the default ephemeral volume.
connect_pod | yq -e '
    .securityContext.fsGroup == 999 and
    .securityContext.fsGroupChangePolicy == "OnRootMismatch" and
    (.volumes[] | select(.name == "shared-data") | has("emptyDir"))
' >/dev/null

connect_pod "${pvc[@]}" | yq -e '
    .securityContext.fsGroup == 999 and
    .securityContext.fsGroupChangePolicy == "OnRootMismatch" and
    (.volumes[] | select(.name == "shared-data") | .persistentVolumeClaim.claimName == "cache")
' >/dev/null

connect_pod "${pvc[@]}" --set connect.podSecurityContext.fsGroup=2222 |
    yq -e '.securityContext.fsGroup == 2222 and .securityContext.fsGroupChangePolicy == "OnRootMismatch"' >/dev/null
connect_pod "${pvc[@]}" --set connect.podSecurityContext.fsGroupChangePolicy=Always |
    yq -e '.securityContext.fsGroupChangePolicy == "Always"' >/dev/null

echo "Connect volume permission checks passed"
