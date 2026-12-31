#!/usr/bin/env bash
set -euo pipefail
script="build-emberdeck.sh"
test -s "$script"
bash -n "$script"
if grep -Fqi 'fake' "$script"; then
  echo "::error::Fake credential/default text found in build script"
  exit 1
fi
if grep -Eqi 'OKD_VERSION:-.*latest|coreos-installer:release([[:space:]]|$)' "$script"; then
  echo "::error::Mutable latest release or installer image default found"
  exit 1
fi
for token in PULL_SECRET_FILE INSTALL_DISK OKD_VERSION OPENSHIFT_INSTALL_SHA256 OPENSHIFT_CLIENT_SHA256 COREOS_INSTALLER_IMAGE; do
  grep -Fq "$token" "$script" || { echo "::error::Missing required input: $token"; exit 1; }
done
grep -Fq 'jq -e' "$script"
grep -Fq 'sha256sum --check' "$script"
grep -Fq '@sha256:' "$script"
grep -Fq 'create single-node-ignition-config' "$script"
grep -Fq 'bootstrapInPlace:' "$script"
echo "Emberdeck static safety and single-node configuration checks passed."
