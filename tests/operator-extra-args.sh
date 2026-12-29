#!/usr/bin/env bash
set -euo pipefail

chart=${1:-charts/connect}

operator_args() {
    helm template connect "$chart" --show-only templates/operator-deployment.yaml \
        --set operator.create=true "$@" |
        yq -o=json -I=0 '.spec.template.spec.containers[0].args'
}

baseline=$(operator_args)
test "$baseline" = "$(operator_args --set-json 'operator.extraArgs=[]')"

# Check order and quoting, including strings YAML might otherwise reinterpret.
flags='["--metrics-secure=false","--metrics-bind-address=:9090","--example=a: b # literal","007"]'
expected=$(echo "$baseline" | yq -o=json -I=0 ". + [\"--enable-annotations\", \"--allow-empty-values\"] + $flags")
actual=$(operator_args --set operator.enableAnnotations=true --set operator.allowEmptyValues=true \
    --set-json "operator.extraArgs=$flags")
if [[ "$actual" != "$expected" ]]; then
    echo "Expected $expected, got $actual" >&2
    exit 1
fi

for invalid in '{"metrics-secure":false}' '[null]' '[true]' '[{"nested":1}]' '"--one-flag"'; do
    if operator_args --set-json "operator.extraArgs=$invalid" >/dev/null 2>&1; then
        echo "Unexpectedly accepted operator.extraArgs=$invalid" >&2
        exit 1
    fi
done
echo "Operator extra argument checks passed"
