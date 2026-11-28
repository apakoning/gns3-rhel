# GNS3 on RHEL 9

Discover and install a local GNS3 desktop lab on x86_64 Red Hat Enterprise Linux 9.
Default GNS3 version: **3.0.6**, matching the original working RHEL 9.9 setup.

**Status:** initial installer; syntax and discovery smoke checks only. The original
installation was assembled manually; this automated version still needs an
end-to-end run on a fresh RHEL 9.9 machine. This is a community project, not an
official Red Hat or GNS3 installer.

## Quick start

Download or clone this repository, then run as your normal desktop user:

```bash
bash install.sh --check
bash install.sh --install
```

To also grant group-restricted packet capture and uBridge network permissions:

```bash
bash install.sh --install --capture-permissions
```

Read the script before running it. Installation uses sudo for RPM installation,
helper installation in `/usr/local/bin`, and group membership changes. Python
packages and source builds run as your normal user. Log out and back in afterward.

## What it does

- Reports executable paths, candidate files, configuration filenames, KVM access,
  groups, SELinux mode and existing file capabilities. Check mode makes no changes.
- Installs Python 3.11, QEMU/KVM, Wireshark, Qt runtime libraries and build dependencies
  from your currently enabled repositories.
- Installs matching GNS3 GUI/server versions and PyQt6 in `~/venvs/gns3`.
- Reuses helpers already on PATH. Builds missing uBridge, Dynamips and VPCS from
  their official GNS3 repositories and installs them in `/usr/local/bin`.
- Finds RHEL's `/usr/libexec/qemu-kvm`. Places QEMU and qemu-img aliases together in
  the venv's `gns3-tools` directory, avoiding changes to RPM-owned directories.
- Creates `~/.local/bin/gns3-rhel` and a GNOME application entry; preserves existing
  versions of these two generated files as timestamped backups.
- Adds the user to the existing `kvm` group. With the capture flag, grants
  `cap_net_admin,cap_net_raw` to group-restricted uBridge/dumpcap executables.

It leaves existing GNS3 preferences, projects, appliances, firewall and SELinux
policy intact. It does not start a server, install Docker, configure cloud/TAP
networking, distribute Cisco images or create an Alpine appliance.

## Prerequisites and repositories

Use an x86_64 RHEL 9 desktop, internet access, sudo and a working Red Hat
subscription/repository configuration. Hardware virtualization must be enabled
in firmware for KVM acceleration. A nested VM also needs nested virtualization.

The installer checks whether `libpcap-devel` is installed or available through
enabled repositories. If it is missing, it enables Red Hat's
`codeready-builder-for-rhel-9-x86_64-rpms` repository through
`subscription-manager` before installing dependencies. This targets systems
registered directly with Red Hat; Satellite/RHUI-managed systems may need their
administrator to expose the corresponding repository. No third-party repositories
are added. Missing dependencies stop installation; they are not silently skipped.

## First launch and existing installations

Close GNS3 and its local server before installation. Run **GNS3 (RHEL)** from the
application menu or `~/.local/bin/gns3-rhel`. In the local-server setup/preferences,
select `~/venvs/gns3/bin/gns3server` (expand `~` to your full home path).

Set the QEMU executable in the appliance template to the full path printed at the
end of installation: `~/venvs/gns3/gns3-tools/qemu-system-x86_64`.
The same directory contains a qemu-img alias for sibling-path lookup.
Use the discovered full paths for uBridge, Dynamips and VPCS if your preferences
contain old values. Existing templates may retain their own QEMU paths.

The installer preserves existing preferences rather than rewriting a versioned
GUI configuration schema. Discovery searches common executable locations and
bounded subdirectories; it is not an exhaustive search of every mounted disk.
If a helper exists elsewhere, add its directory to PATH before running.

## Wireshark live captures

In GNS3's packet-capture preferences, use this command if direct opening closes
Wireshark or does not follow a growing capture:

```text
tail -f -c +0b "{pcap_file}" | /usr/bin/wireshark -k -i -
```

This reads a GNS3 capture file through standard input. It does not itself require
Wireshark to capture a physical interface. The optional dumpcap capabilities
allow physical-interface captures by members of `wireshark`. uBridge capabilities
allow network operations by members of `ubridge`. Only grant these groups to
trusted lab users. Package upgrades can reset capabilities; rerun the capture
option if needed. No SELinux disablement or permissive mode is required by this script.

If access fails, inspect actual denials first:

```bash
sudo ausearch -m AVC,USER_AVC -ts recent
ls -lZ /usr/local/bin/ubridge /usr/bin/dumpcap /dev/kvm
getcap /usr/local/bin/ubridge /usr/bin/dumpcap
```

Do not generate a blanket allow policy from unrelated audit events.

## Version and location overrides

```bash
GNS3_VENV="$HOME/venvs/gns3-test" \
GNS3_SOURCE_DIR="$HOME/src/gns3-test" \
GNS3_VERSION=3.0.6 \
bash install.sh --install
```

`UBRIDGE_REF`, `DYNAMIPS_REF` and `VPCS_REF` accept upstream tags or commit IDs.
By default a missing checkout uses upstream's default branch at clone time;
source installs are therefore **not fully reproducible**. Existing checkouts
are reused without automatic pulls. Pin reviewed commits for reproducible builds.
A requested ref mismatch on an existing checkout stops the script.
Existing executable helpers are reused regardless of requested source refs.

Record the resolved source commits with:

```bash
for repo in "$HOME/src/gns3-rhel"/*; do
  [ ! -d "$repo/.git" ] || git -C "$repo" rev-parse HEAD
done
"$HOME/venvs/gns3/bin/python" -m pip freeze
```

Reruns repeat DNF/pip dependency resolution but skip existing helper binaries.
A partial installation is retained if a later step fails. After fixing the error,
rerun; this script does not provide transaction rollback or automatic uninstall.
Do not delete a preexisting venv or shared helper binaries to undo an installation.

## Development

```bash
bash -n install.sh
bash tests/smoke.sh
shellcheck install.sh tests/smoke.sh
```

CI validates shell syntax, ShellCheck and read-only smoke behavior on Ubuntu.
It does **not** claim RHEL integration coverage. Before marking a release tested,
verify a clean RHEL 9.9 install, a second run, QEMU boot/KVM access, VPCS links and
ping, Wireshark live capture, and logout/login group activation.

## Upstream references

- [GNS3 Linux installation](https://docs.gns3.com/docs/getting-started/installation/linux)
- [GNS3 GUI](https://github.com/GNS3/gns3-gui)
- [GNS3 server](https://github.com/GNS3/gns3-server)
- [uBridge](https://github.com/GNS3/ubridge)
- [Dynamips](https://github.com/GNS3/dynamips)
- [VPCS](https://github.com/GNS3/vpcs)

MIT license covers the installer and documentation only. Downloaded upstream
software retains its own licenses. Maintained by [apakoning](https://github.com/apakoning).
