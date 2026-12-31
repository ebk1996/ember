# Ember

Ember is an AlmaLinux 10-based hardened Linux installer project. This repository preserves the build scripts and supporting Emberdeck single-node OKD deployment tooling.

## Files
- `build-ember.sh` — downloads and checksum-verifies the AlmaLinux 10 boot ISO, writes a Kickstart configuration, and builds a customized installer ISO using `mkksiso` in a privileged container.
- `build-emberdeck.sh` — creates a single-node OKD bootstrap-in-place installation ISO.
- `emberdeck-addons.sh` — applies project network policies, default resource limits, and a console banner after Emberdeck installation.

## Important safety notes
- Review scripts and upstream release artifacts before execution.
- `build-emberdeck.sh` requires explicit `BASE_DOMAIN`, `MACHINE_CIDR`, and `INSTALL_DISK` values. The target installation disk is erased by the OS installer.
- The Ember ISO build uses a privileged container and should be run only on a trusted build host.
- The scripts build installation media; they do not provision or modify a host until the resulting media is booted and installation is explicitly started.