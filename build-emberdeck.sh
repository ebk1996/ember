#!/usr/bin/env bash
# Emberdeck: build a single-node OKD bootstrap-in-place installer ISO.
# This script builds media only. The selected INSTALL_DISK is erased only
# when the resulting ISO is booted and installation is explicitly started.
set -euo pipefail

: "${BASE_DOMAIN:?Set BASE_DOMAIN (for example lab.home.arpa)}"
: "${MACHINE_CIDR:?Set MACHINE_CIDR (for example 192.168.1.0/24)}"
: "${INSTALL_DISK:?Set INSTALL_DISK to the target host disk, for example /dev/sda}"
: "${OKD_VERSION:?Set an explicit, tested OKD release tag}"
: "${PULL_SECRET_FILE:?Set PULL_SECRET_FILE to a real OKD pull-secret JSON file}"
: "${OPENSHIFT_INSTALL_SHA256:?Set SHA-256 for openshift-install-linux archive}"
: "${OPENSHIFT_CLIENT_SHA256:?Set SHA-256 for openshift-client-linux archive}"
: "${COREOS_INSTALLER_IMAGE:?Set a CoreOS installer image pinned by @sha256 digest}"

[[ "$INSTALL_DISK" == /dev/* ]] || { echo "INSTALL_DISK must be an explicit /dev/... target path." >&2; exit 2; }
[[ -b "$INSTALL_DISK" ]] || { echo "Warning: $INSTALL_DISK is not a block device on this build host; it must exist on the target host when installing." >&2; }
[[ "$OKD_VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+-okd-[0-9]+-[0-9a-f]+$ ]] || {
  echo "OKD_VERSION must be an explicit OKD release tag (no latest lookup)." >&2; exit 2;
}
[[ "$COREOS_INSTALLER_IMAGE" =~ @sha256:[0-9a-f]{64}$ ]] || {
  echo "COREOS_INSTALLER_IMAGE must be pinned to an immutable sha256 digest." >&2; exit 2;
}
[[ "$OPENSHIFT_INSTALL_SHA256" =~ ^[0-9a-f]{64}$ && "$OPENSHIFT_CLIENT_SHA256" =~ ^[0-9a-f]{64}$ ]] || {
  echo "Installer and client SHA-256 values must be 64 lowercase hexadecimal characters." >&2; exit 2;
}
[[ -s "$PULL_SECRET_FILE" ]] || { echo "Pull-secret file is missing or empty." >&2; exit 2; }
jq -e '.auths | type == "object" and length > 0' "$PULL_SECRET_FILE" >/dev/null || {
  echo "Pull-secret JSON must contain a non-empty auths object." >&2; exit 2;
}
command -v curl >/dev/null
command -v jq >/dev/null
command -v podman >/dev/null
command -v ssh-keygen >/dev/null

ROOT_DIR="$(pwd)"
BUILD_DIR="$ROOT_DIR/emberdeck-build"
mkdir -p "$BUILD_DIR/cluster"
cd "$BUILD_DIR"
[[ ! -f cluster/auth/kubeconfig ]] || { echo "A cluster already exists here. Move emberdeck-build before rebuilding." >&2; exit 2; }

REL="https://github.com/okd-project/okd/releases/download/$OKD_VERSION"
INSTALL_ARCHIVE="openshift-install-linux-$OKD_VERSION.tar.gz"
CLIENT_ARCHIVE="openshift-client-linux-$OKD_VERSION.tar.gz"

curl --fail --location --retry 3 --output "$INSTALL_ARCHIVE" "$REL/$INSTALL_ARCHIVE"
curl --fail --location --retry 3 --output "$CLIENT_ARCHIVE" "$REL/$CLIENT_ARCHIVE"
printf '%s  %s\n' "$OPENSHIFT_INSTALL_SHA256" "$INSTALL_ARCHIVE" | sha256sum --check -
printf '%s  %s\n' "$OPENSHIFT_CLIENT_SHA256" "$CLIENT_ARCHIVE" | sha256sum --check -

mkdir -p bin
tar -xzf "$INSTALL_ARCHIVE" -C bin openshift-install
tar -xzf "$CLIENT_ARCHIVE" -C bin oc
chmod 0755 bin/openshift-install bin/oc

STREAM_JSON="$(bin/openshift-install coreos print-stream-json)"
ISO_URL="$(jq -er '.architectures.x86_64.artifacts.metal.formats.iso.disk.location' <<<"$STREAM_JSON")"
ISO_SHA256="$(jq -er '.architectures.x86_64.artifacts.metal.formats.iso.disk.sha256' <<<"$STREAM_JSON")"
[[ "$ISO_SHA256" =~ ^[0-9a-f]{64}$ ]] || { echo "CoreOS stream metadata did not provide a valid ISO SHA-256." >&2; exit 2; }
curl --fail --location --retry 3 --output live.iso "$ISO_URL"
printf '%s  %s\n' "$ISO_SHA256" live.iso | sha256sum --check -

[[ -f id_ed25519 ]] || ssh-keygen -t ed25519 -N '' -f id_ed25519

# Encode the entire JSON document as a YAML-compatible quoted scalar. This
# avoids breaking YAML when credentials contain punctuation or quote marks.
PULL_SECRET_YAML="$(jq -Rs . < "$PULL_SECRET_FILE")"
SSH_KEY="$(cat id_ed25519.pub)"
cat > cluster/install-config.yaml <<EOF
apiVersion: v1
baseDomain: "$BASE_DOMAIN"
metadata:
  name: emberdeck
compute:
- name: worker
  replicas: 0
controlPlane:
  name: master
  replicas: 1
networking:
  networkType: OVNKubernetes
  clusterNetwork:
  - cidr: 10.128.0.0/14
    hostPrefix: 23
  serviceNetwork:
  - 172.30.0.0/16
  machineNetwork:
  - cidr: "$MACHINE_CIDR"
platform:
  none: {}
bootstrapInPlace:
  installationDisk: "$INSTALL_DISK"
pullSecret: $PULL_SECRET_YAML
sshKey: "$SSH_KEY"
EOF
cp cluster/install-config.yaml install-config.backup.yaml

bin/openshift-install create single-node-ignition-config --dir=cluster
podman run --rm --privileged -v "$PWD":/data -w /data "$COREOS_INSTALLER_IMAGE" \
  iso ignition embed -fi cluster/bootstrap-in-place-for-live-iso.ign live.iso
mv live.iso emberdeck.iso

cat > BUILD-INFO.txt <<EOF
Product: Emberdeck
OKD release: $OKD_VERSION
CoreOS ISO SHA-256: $ISO_SHA256
Installer image: $COREOS_INSTALLER_IMAGE
Target disk configured: $INSTALL_DISK
EOF
sha256sum emberdeck.iso > SHA256SUMS
echo "Build complete: $BUILD_DIR/emberdeck.iso"
echo "Verify with: cd $BUILD_DIR && sha256sum -c SHA256SUMS"
echo "SAFETY: Booting this ISO and proceeding with installation erases the configured target disk: $INSTALL_DISK"
