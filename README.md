# GNS3 on RHEL 9 and 10

GNS3 (Graphical Network Simulator 3) is a free, open-source network simulation and emulation platform. It lets you design and test virtual networks using routers, switches, firewalls, and virtual machines, so you can practice realistic network setups without needing physical networking equipment.

Discover and install a local GNS3 desktop lab on x86_64 Red Hat Enterprise Linux 9 and 10.
Default GNS3 version: **3.0.6**, matching the original working RHEL 9.9 setup.

**Status:** manually tested on x86_64 RHEL 9.9 Workstation on 2026-11-28.
The final installer completed on a second, fresh RHEL VM after Red Hat
registration/repository access was configured. After reboot, the GUI/controller,
two VPCS nodes, five successful ping replies and live ICMP capture in Wireshark
were verified without manually editing the capture command.

A rerun on the first test VM completed successfully and preserved the project,
saved VPCS addresses, bidirectional ping and live capture. That VM also verified
Alpine ISO boot, the running QEMU command with `-enable-kvm`, and VNC console
access. Alpine/KVM was not repeated on the second fresh VM.
Installer code tested: commit `0470064c34fed02a83b65486c0ad2d0d917856ee`
(also present unchanged at repository revision
`fff5858ca4f2fa6edfcbefbda4d536fcf420fc70`).
These are interactive test results, not automated RHEL integration coverage.
This is a community project, not an official Red Hat or GNS3 installer.

## RHEL 10.3 compatibility (preview)

GNS3 3.0.6, Python 3.12, QEMU/KVM and the helper tools were used successfully
in an interactive RHEL 10.3 setup on 2026-12-13. The updated unified installer
has not yet undergone a fresh RHEL 10.3 integration test.

On RHEL 10 the installer uses the system Python 3.12 package suite, selects
the EL10 CodeReady Builder repository, and defaults the Qt launcher to XCB.
It does not install or replace Wireshark, change dumpcap permissions, or
require TigerVNC on EL10. Install a compatible Wireshark build separately
at /usr/bin/wireshark if live capture is needed; use a separately installed
VNC viewer or a serial-console appliance. Existing Python 3.11 venvs must
not be reused on EL10; select a new GNS3_VENV if necessary.

Alpine installation and image registration are manual smoke-test steps,
not part of the installer. Do not disable SELinux to work around capture errors.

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
- Installs Python 3.11 on EL9 or Python 3.12 on EL10, QEMU/KVM, Telnet, Qt runtime libraries and build dependencies (Wireshark and TigerVNC on EL9 only)
  from your currently enabled repositories.
- Installs matching GNS3 GUI/server versions and PyQt6 in `~/venvs/gns3`.
- Reuses helpers already on PATH. Builds missing uBridge, Dynamips and VPCS from
  their official GNS3 repositories and installs them in `/usr/local/bin`.
- Finds RHEL's `/usr/libexec/qemu-kvm`. Places QEMU and qemu-img aliases together in
  the venv's `gns3-tools` directory, avoiding changes to RPM-owned directories.
- Creates `~/.local/bin/gns3-rhel` and a GNOME application entry; preserves existing
  versions of these two generated files as timestamped backups.
- Adds the user to the existing `kvm` group. With the capture flag, grants
  `cap_net_admin,cap_net_raw` to group-restricted uBridge executables (and dumpcap on EL9 only).

It configures the standard GUI profile's Wireshark reader command automatically,
backing up existing preferences first and preserving other settings. It leaves
projects, appliances, firewall and SELinux policy intact. It does not start a server, install Docker, configure cloud/TAP
networking, distribute Cisco images or create an Alpine appliance.

## Prerequisites and repositories

Use an x86_64 RHEL 9 (9.2 or later) or RHEL 10 desktop, internet access, sudo and a working Red Hat
subscription/repository configuration. Hardware virtualization must be enabled
in firmware for KVM acceleration. A nested VM also needs nested virtualization.

The installer checks whether `libpcap-devel` is installed or available through
enabled repositories. If it is missing, it enables Red Hat's
matching major-version CodeReady Builder repository (`codeready-builder-for-rhel-9-x86_64-rpms` or `codeready-builder-for-rhel-10-x86_64-rpms`) through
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

The installer only changes the packet-capture reader command in GUI preferences;
it does not rewrite emulator templates or controller connection settings. Discovery searches common executable locations and
bounded subdirectories; it is not an exhaustive search of every mounted disk.
If a helper exists elsewhere, add its directory to PATH before running.

## Wireshark live captures

The installer sets the following command in the standard profile's packet-capture
preferences. Existing JSON preferences are backed up as `gns3_gui.conf.bak.*`.
The file is in `$XDG_CONFIG_HOME/GNS3/3.0/`, or `~/.config/GNS3/3.0/`
by default. Close GNS3 before running the installer so it cannot overwrite the
new setting on exit. Named profiles or a GUI config in the working directory
need this setting applied manually:

```text
tail -f -c +0b "{pcap_file}" | /usr/bin/wireshark -k -i -
```

This reads a GNS3 capture file through standard input. It does not itself require
Wireshark to capture a physical interface. The optional dumpcap capabilities
allow physical-interface captures by members of `wireshark`. uBridge capabilities
allow network operations by members of `ubridge`. Only grant these groups to
trusted lab users. Package upgrades can reset capabilities; rerun the capture
option if needed (EL10 dumpcap is managed separately). No SELinux disablement or permissive mode is required by this script.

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

## Alpine QEMU smoke test

Download the 'VIRTUAL' x86-64 ISO from [https://alpinelinux.org/downloads/](https://alpinelinux.org/downloads/). Copy it into the RHEL machine
running GNS3. To create a test disk, choose a new filename and run:

```bash
qemu-img create -f qcow2 "$HOME/Alpine-test.qcow2" 2G
```

Do not run this over a disk you want to preserve. In **File → Image management**,
upload the qcow2 disk and Alpine ISO as QEMU images. Merely copying files over
SSH or typing absolute paths into a template can produce “image could not be
found in the controller database” with GNS3 3.0.6. Select the registered images
through the image selector afterward.

Create a local QEMU template using the executable path printed by the installer,
512 MB RAM, one CPU, and a **VNC** console. Attach the registered disk under HDD (select VirtIO),
the downloaded Alpine ISO under CD/DVD, then save. Drag a new instance onto the project canvas.
Template changes do not necessarily update nodes already placed on the canvas;
stop and configure the existing node or use a fresh instance.

Start the node and open its console. TigerVNC is installed by this script on EL9 only. On EL10 install a compatible viewer separately.
The Alpine live ISO should reach its login prompt; log in as `root`.
A “No bootable device” screen means the ISO attachment/boot configuration
still needs attention; a green node alone does not prove it booted.

For nested testing, expose hardware virtualization to the RHEL guest and
ensure its user can access `/dev/kvm`. After Alpine boots, run this **in RHEL**:

```bash
pgrep -af qemu
```

The running Alpine QEMU command should include `-enable-kvm` or an explicit
KVM accelerator option. QEMU boot by itself does not prove hardware acceleration.

## Repeating the clean-install test

1. Save any wanted projects outside the test VM before reverting its snapshot.
2. Restore a snapshot taken after RHEL Workstation installation and before GNS3,
   or use a separate fresh RHEL Workstation VM. Complete Red Hat registration and
   verify repository access before running the installer.
3. Download the current installer and run `--check`, then
   `--install --capture-permissions` as the normal desktop user.
4. Reboot the VM so all processes receive the new group memberships.
5. Launch **GNS3 (RHEL)** and finish the local-controller wizard.
6. Test two VPCS nodes, ping, and live capture without manually changing the
   capture command. Test Alpine boot, VNC and KVM as described above.
7. Close GNS3 and its server, rerun the installer, and confirm preferences,
   project files and the working topology remain usable.

Record the tested commit and failures before claiming the final revision passes.

## Development

```bash
bash -n install.sh
bash tests/smoke.sh
shellcheck install.sh tests/smoke.sh
python3 tests/test_capture.py
```

CI validates shell syntax, ShellCheck and read-only smoke behavior on Ubuntu.
It does **not** claim RHEL integration coverage. Before marking a release tested,
verify clean RHEL 9.9 and 10.3 installs, a second run, QEMU boot/KVM access, VPCS links and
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
