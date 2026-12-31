# Ember

Ember is an AlmaLinux 10-based hardened Linux installer project. This repository preserves the build scripts and supporting Emberdeck single-node OKD deployment tooling.

## Files
- `build-ember.sh` — downloads and checksum-verifies the AlmaLinux 10 boot ISO, writes a Kickstart configuration, and builds a customized installer ISO using `mkksiso` in a privileged container.
- `build-emberdeck.sh` — creates a single-node OKD bootstrap-in-place installation ISO. It requires an explicit OKD release tag, real pull-secret JSON, SHA-256 values for the OKD installer/client archives, and a digest-pinned CoreOS installer image.
- `emberdeck-addons.sh` — applies project network policies, default resource limits, and a console banner after Emberdeck installation.

## Emberdeck build prerequisites

Run from a trusted Linux build host with Bash, curl, jq, sha256sum, Podman and ssh-keygen installed. Set the following environment variables before running `./build-emberdeck.sh`:

- `BASE_DOMAIN` — lab DNS base domain.
- `MACHINE_CIDR` — machine network CIDR.
- `INSTALL_DISK` — explicit target-host disk path such as `/dev/sda`. The disk is erased only when the ISO is booted and installation is started.
- `OKD_VERSION` — exact tested OKD release tag; the script does not silently select latest.
- `PULL_SECRET_FILE` — path to your genuine OKD pull-secret JSON. It must contain a non-empty `auths` object. Never commit this file.
- `OPENSHIFT_INSTALL_SHA256` and `OPENSHIFT_CLIENT_SHA256` — independently verified SHA-256 checksums for the exact release archives.
- `COREOS_INSTALLER_IMAGE` — CoreOS installer container image pinned with an immutable `@sha256:<64-hex-digest>` reference.

The script verifies the two OKD archives, obtains the CoreOS ISO URL and checksum from the selected OKD release's stream metadata, and verifies the downloaded ISO before embedding ignition. It refuses a fake or empty pull secret, an implicit latest release, or a mutable installer image tag.

## Important safety notes
- Review scripts and upstream release artifacts before execution.
- `build-emberdeck.sh` builds media; it does not erase a disk on the build host. The target disk is erased if the resulting ISO is booted and the installation is confirmed.
- The Ember ISO build uses a privileged container and should be run only on a trusted build host.
- The scripts build installation media; they do not provision or modify a host until the resulting media is booted and installation is explicitly started.
- A successful media build is not proof of a successful clean installation. Validate the ISO in a disposable VM and confirm DNS, network, CPU, memory, storage and single-node OKD readiness before production use.
