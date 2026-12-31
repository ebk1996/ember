#!/usr/bin/env bash
# Emberdeck: builds a single-node OKD (upstream OpenShift) install ISO.
# Example:
#   BASE_DOMAIN=lab.home.arpa MACHINE_CIDR=192.168.1.0/24 INSTALL_DISK=/dev/sda ./build-emberdeck.sh
# Needs: curl, jq, podman, ssh-keygen.  Run with sudo.
set -euo pipefail
: "${BASE_DOMAIN:?set BASE_DOMAIN}"
: "${MACHINE_CIDR:?set MACHINE_CIDR to your network, e.g. 192.168.1.0/24}"
: "${INSTALL_DISK:?set INSTALL_DISK. This disk on the TARGET machine gets erased}"

mkdir -p emberdeck-build/cluster
cd emberdeck-build
[[ ! -f cluster/auth/kubeconfig ]] || { echo "A cluster already exists here. Move emberdeck-build first."; exit 1; }

VER="${OKD_VERSION:-$(curl -fsSL https://api.github.com/repos/okd-project/okd/releases/latest | jq -r .tag_name)}"
echo "Using OKD $VER"
REL="https://github.com/okd-project/okd/releases/download/$VER"
curl -fL "$REL/openshift-install-linux-$VER.tar.gz" | tar xz openshift-install
curl -fL "$REL/openshift-client-linux-$VER.tar.gz" | tar xz oc

ISO_URL=$(./openshift-install coreos print-stream-json |
  jq -r '.architectures.x86_64.artifacts.metal.formats.iso.disk.location')
curl -fL -o live.iso "$ISO_URL"

[[ -f id_ed25519 ]] || ssh-keygen -t ed25519 -N '' -f id_ed25519

cat > cluster/install-config.yaml <<EOF
apiVersion: v1
baseDomain: $BASE_DOMAIN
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
  - cidr: $MACHINE_CIDR
platform:
  none: {}
bootstrapInPlace:
  installationDisk: $INSTALL_DISK
pullSecret: '{"auths":{"fake":{"auth":"aWQ6cGFzcwo="}}}'
sshKey: '$(cat id_ed25519.pub)'
EOF
cp cluster/install-config.yaml install-config.backup.yaml

./openshift-install create single-node-ignition-config --dir=cluster
podman run --rm --privileged -v "$PWD":/data -w /data quay.io/coreos/coreos-installer:release \
  iso ignition embed -fi cluster/bootstrap-in-place-for-live-iso.ign live.iso
mv live.iso emberdeck.iso

echo "Boot the target machine from $(pwd)/emberdeck.iso, then run:"
echo "  cd $(pwd) && sudo ./openshift-install wait-for install-complete --dir=cluster"
