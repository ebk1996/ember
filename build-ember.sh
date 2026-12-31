#!/usr/bin/env bash
# Ember Linux: an enhanced AlmaLinux 10 (RHEL-compatible) installer ISO.
# On Kali:  sudo apt install -y docker.io && sudo ./build-ember.sh
set -euo pipefail
mkdir -p ember-build
cd ember-build

cat > ember.ks <<'EOF'
# Disk, root password and user are left for you to choose in the installer.
url --url=https://repo.almalinux.org/almalinux/10/BaseOS/x86_64/os/
repo --name=AppStream --baseurl=https://repo.almalinux.org/almalinux/10/AppStream/x86_64/os/
selinux --enforcing
firewall --enabled --service=ssh,cockpit
services --enabled=sshd,chronyd,auditd

%packages
@^minimal-environment
cockpit
cockpit-podman
podman
git
vim-enhanced
tmux
audit
aide
openscap-scanner
scap-security-guide
dnf-automatic
%end

%post
cat > /etc/sysctl.d/99-ember.conf <<'SYS'
kernel.kptr_restrict = 2
kernel.dmesg_restrict = 1
kernel.yama.ptrace_scope = 1
net.ipv4.conf.all.accept_redirects = 0
net.ipv6.conf.all.accept_redirects = 0
net.ipv4.conf.all.send_redirects = 0
SYS
systemctl enable cockpit.socket dnf-automatic-install.timer
echo "Ember Linux (based on AlmaLinux 10)" > /etc/motd
%end
EOF

ISO=AlmaLinux-10-latest-x86_64-boot.iso
BASE=https://repo.almalinux.org/almalinux/10/isos/x86_64
[[ -f $ISO ]] || curl -fL -o "$ISO" "$BASE/$ISO"
curl -fsSL -o CHECKSUM "$BASE/CHECKSUM"
sha256sum -c --ignore-missing CHECKSUM

rm -f ember-10-x86_64.iso
docker run --rm --privileged -v "$PWD":/work -w /work almalinux:10 \
  sh -c "dnf install -y lorax && mkksiso --ks ember.ks $ISO ember-10-x86_64.iso"

ls -lh ember-10-x86_64.iso
