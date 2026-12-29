#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
set -Eeuo pipefail
trap 'printf "Failed at line %s. Resolve the error above and rerun.\n" "$LINENO" >&2' ERR
usage() {
  cat <<'HELP'
Usage: bash install.sh [--check | --install] [--capture-permissions]
Run as your desktop user, NOT with sudo. Default: read-only discovery.
--install              Install dependencies, GNS3 3.0.6 and missing helpers.
--capture-permissions  With --install: enable group-restricted network capabilities.
Environment: GNS3_VENV, GNS3_VERSION, GNS3_SOURCE_DIR, UBRIDGE_REF,
DYNAMIPS_REF, VPCS_REF, PYQT6_VERSION, PYQT6_QT6_VERSION, PYQT6_SIP_VERSION.
Defaults (recorded from the working RHEL 9.9 build):
  UBRIDGE_REF=a0ceba278173a629f299fd48424310d2b27c51a3
  DYNAMIPS_REF=240add2841957240133df4dfc06f6a30eb1d36b6
  VPCS_REF=489fcdb3ae4918b02f7dbd2e5c8c911fe39ad111
  PYQT6_VERSION=6.12.2, PYQT6_QT6_VERSION=6.12.1, PYQT6_SIP_VERSION=13.13.2
Overrides select other versions. Matching clean checkouts are reused without
pulling; existing executable helpers are reused regardless of source refs.
The v1.0.1 candidate still requires fresh RHEL 9.9 and 10.3 validation.
HELP
}
mode=check
capture=false
for arg in "$@"; do
  case "$arg" in
    --check) mode=check ;;
    --install) mode=install ;;
    --capture-permissions) capture=true ;;
    -h|--help) usage; exit 0 ;;
    *) usage >&2; exit 2 ;;
  esac
done
venv=${GNS3_VENV:-$HOME/venvs/gns3}
sources=${GNS3_SOURCE_DIR:-$HOME/src/gns3-rhel}
version=${GNS3_VERSION:-3.0.6}
pyqt_version=${PYQT6_VERSION:-6.12.2}
pyqt_qt_version=${PYQT6_QT6_VERSION:-6.12.1}
pyqt_sip_version=${PYQT6_SIP_VERSION:-13.13.2}
export PATH="$venv/bin:$HOME/.local/bin:/usr/local/bin:/usr/bin:/usr/sbin:$PATH"
locate_bin() {
  local name=$1 p
  shift
  for p in "$@"; do if [[ -x "$p" && ! -d "$p" ]]; then printf '%s\n' "$p"; return; fi; done
  command -v "$name" || return 1
}
report() {
  local name p
  printf 'OS: '; cat /etc/redhat-release 2>/dev/null || uname -s
  for name in gns3 gns3server ubridge dynamips vpcs wireshark dumpcap qemu-img; do
    p=$(locate_bin "$name" 2>/dev/null || true)
    printf '%-16s %s\n' "$name" "${p:-MISSING}"
  done
  p=$(locate_bin qemu-system-x86_64 /usr/libexec/qemu-kvm || true)
  printf '%-16s %s\n' QEMU "${p:-MISSING}"
  printf 'Groups: '; id -nG
  printf 'KVM: '; ls -l /dev/kvm 2>/dev/null || true
  if command -v getenforce >/dev/null; then getenforce; fi
  for name in ubridge dumpcap; do
    p=$(locate_bin "$name" || true)
    if [[ -n "$p" ]] && command -v getcap >/dev/null; then getcap "$p"; fi
  done
  printf '\nExisting configuration and candidate executables (bounded search):\n'
  for p in "$HOME/venvs" "$HOME/.local" "$HOME/src/gns3" /opt /usr/local /usr/libexec; do
    if [[ -d "$p" ]]; then
      find "$p" -maxdepth 5 \( -name gns3 -o -name gns3server -o -name ubridge -o -name dynamips -o -name vpcs -o -name qemu-kvm \) -type f -print 2>/dev/null || true
    fi
  done
  if [[ -d "$HOME/.config/GNS3" ]]; then
    find "$HOME/.config/GNS3" -maxdepth 3 -type f \( -name '*.conf' -o -name '*.ini' \)
  fi
}
if [[ "$mode" == check ]]; then report; exit 0; fi
[[ $EUID -ne 0 ]] || { echo 'Run as your normal desktop user; the script uses sudo when needed.' >&2; exit 1; }
# shellcheck source=/dev/null
source /etc/os-release
[[ "$ID" == rhel && ( "$VERSION_ID" == 9.* || "$VERSION_ID" == 10.* ) && $(uname -m) == x86_64 ]] || {
  echo 'Installer targets x86_64 RHEL 9 or 10. Discovery works on other systems.' >&2; exit 1;
}
major=${VERSION_ID%%.*}
python=python3.11
desktop_packages=(wireshark wireshark-cli tigervnc)
capture_pairs=('ubridge ubridge' 'dumpcap wireshark')
if [[ "$major" == 10 ]]; then
  python=python3
  desktop_packages=()
  capture_pairs=('ubridge ubridge')
  if ! command -v wireshark >/dev/null; then
    echo 'Wireshark is not installed; install a compatible build separately for live capture.' >&2
  fi
fi
sudo -v
# libpcap-devel is in Red Hat's CodeReady Linux Builder repository.
# Leave existing repo configuration alone when the package is already accessible.
if ! rpm -q libpcap-devel >/dev/null 2>&1 &&
   ! sudo dnf -q list --available libpcap-devel >/dev/null 2>&1; then
  if ! command -v subscription-manager >/dev/null; then
    echo 'libpcap-devel is unavailable. Enable CodeReady Linux Builder through your repository administrator.' >&2
    exit 1
  fi
  echo 'Enabling Red Hat CodeReady Linux Builder for the required build headers.'
  sudo subscription-manager repos --enable "codeready-builder-for-rhel-$major-x86_64-rpms"
fi
# No third-party repositories are added.
sudo dnf install -y "$python" "$python-pip" "$python-devel" gcc gcc-c++ make cmake git \
  libpcap-devel elfutils-libelf-devel qemu-kvm qemu-img "${desktop_packages[@]}" \
  libcap xterm telnet libxkbcommon-x11 xcb-util-cursor mesa-libGL
mkdir -p "$(dirname "$venv")" "$sources"
if [[ ! -e "$venv" ]]; then "$python" -m venv "$venv"; fi
[[ -x "$venv/bin/python" ]] || { echo "Not a Python venv: $venv" >&2; exit 1; }
expected=3.11
if [[ "$major" == 10 ]]; then expected=3.12; fi
if [[ $("$venv/bin/python" -c 'import sys; print("%d.%d" % sys.version_info[:2])') != "$expected" ]]; then
  echo "Existing venv uses a different Python version; choose a new GNS3_VENV." >&2
  exit 1
fi
"$venv/bin/python" -m pip install "gns3-gui==$version" "gns3-server==$version" \
  "PyQt6==$pyqt_version" "PyQt6-Qt6==$pyqt_qt_version" "PyQt6-sip==$pyqt_sip_version"
"$venv/bin/python" -m pip check
checkout() {
  local name=$1 ref=$2 dir="$sources/$1"
  if [[ ! -d "$dir" ]]; then
    git clone "https://github.com/GNS3/$name.git" "$dir"
    if [[ -n "$ref" ]]; then git -C "$dir" checkout --detach "$ref"; fi
  elif [[ -n "$ref" && $(git -C "$dir" rev-parse HEAD) != $(git -C "$dir" rev-parse "$ref^{commit}") ]]; then
    echo "Existing $dir does not match requested ref. Use a fresh GNS3_SOURCE_DIR." >&2; exit 1
  fi
  if [[ -n $(git -C "$dir" status --porcelain --untracked-files=no) ]]; then
    echo "Existing $dir has tracked changes. Use a fresh GNS3_SOURCE_DIR." >&2; exit 1
  fi
  git -C "$dir" rev-parse HEAD
}
if ! locate_bin ubridge >/dev/null; then
  checkout ubridge "${UBRIDGE_REF:-a0ceba278173a629f299fd48424310d2b27c51a3}"
  make -C "$sources/ubridge" -j"$(nproc)"
  sudo install -m 0755 "$sources/ubridge/ubridge" /usr/local/bin/ubridge
fi
if ! locate_bin dynamips >/dev/null; then
  checkout dynamips "${DYNAMIPS_REF:-240add2841957240133df4dfc06f6a30eb1d36b6}"
  cmake -S "$sources/dynamips" -B "$sources/dynamips/build"
  cmake --build "$sources/dynamips/build" --parallel "$(nproc)"
  # Let upstream CMake install from its actual target output directory.
  sudo cmake --install "$sources/dynamips/build" --prefix /usr/local
fi
if ! locate_bin vpcs >/dev/null; then
  checkout vpcs "${VPCS_REF:-489fcdb3ae4918b02f7dbd2e5c8c911fe39ad111}"
  (cd "$sources/vpcs/src"; bash mk.sh)
  sudo install -m 0755 "$sources/vpcs/src/vpcs" /usr/local/bin/vpcs
fi
# Local aliases keep qemu-img beside QEMU without changing /usr/libexec.
mkdir -p "$venv/gns3-tools"
qemu=$(locate_bin qemu-system-x86_64 /usr/libexec/qemu-kvm)
ln -sfn "$qemu" "$venv/gns3-tools/qemu-system-x86_64"
ln -sfn "$(locate_bin qemu-img)" "$venv/gns3-tools/qemu-img"
if getent group kvm >/dev/null; then sudo usermod -aG kvm "$(id -un)"; fi
if $capture; then
  for pair in "${capture_pairs[@]}"; do
    read -r binary group <<< "$pair"
    p=$(locate_bin "$binary")
    sudo groupadd -f "$group"
    sudo chown "root:$group" "$p"
    sudo chmod 0750 "$p"
    sudo setcap cap_net_admin,cap_net_raw+ep "$p"
    sudo usermod -aG "$group" "$(id -un)"
  done
fi
# Launcher wrapper also makes manually installed helpers visible to the server.
mkdir -p "$HOME/.local/bin" "$HOME/.local/share/applications"
launcher="$HOME/.local/bin/gns3-rhel"
if [[ -e "$launcher" ]]; then cp -p "$launcher" "$launcher.bak.$(date +%s)"; fi
{
  printf '#!/usr/bin/env bash\n'
  # shellcheck disable=SC2016
  printf 'export PATH=%q:"$PATH"\n' "$venv/gns3-tools:$venv/bin:/usr/local/bin:/usr/bin"
  if [[ "$major" == 10 ]]; then
    # Expand this setting when the generated launcher runs.
    # shellcheck disable=SC2016
    printf '%s\n' 'export QT_QPA_PLATFORM="${QT_QPA_PLATFORM:-xcb}"'
  fi
  printf 'exec %q "$@"\n' "$venv/bin/gns3"
} > "$launcher"
chmod 0755 "$launcher"
# Desktop Exec grammar needs double quotes, independently of shell quoting.
LAUNCHER="$launcher" "$python" - <<'PY'
import os
from pathlib import Path
p = Path.home()/'.local/share/applications/gns3-rhel.desktop'
if p.exists():
    import time
    p.rename(str(p)+f'.bak.{time.time_ns()}')
s = os.environ['LAUNCHER']
for c in ('\\', '"', '`', '$'):
    s = s.replace(c, '\\'+c)
s = s.replace('%', '%%')
p.write_text('[Desktop Entry]\nType=Application\nName=GNS3 (RHEL)\nExec="'+s+'"\nIcon=network-workgroup\nTerminal=false\nCategories=Network;Education;\n')
PY

# GNS3 3.x stores GUI preferences as JSON, not INI.
GNS3_CONFIG_VERSION="$version" "$venv/bin/python" - <<'CAPTURE_PY'
import json
import os
import shutil
import tempfile
import time
from pathlib import Path

version = os.environ["GNS3_CONFIG_VERSION"]
major_minor = ".".join(version.split(".")[:2])
base = Path(os.environ.get("XDG_CONFIG_HOME", str(Path.home() / ".config"))) / "GNS3"
target = base / major_minor / "gns3_gui.conf"
legacy = base / "gns3_gui.conf"
source = target if target.exists() else legacy if legacy.exists() else None
if target.is_symlink() or (source is not None and source.is_symlink()):
    raise SystemExit("Refusing to replace a symlinked GUI config; configure packet capture manually.")
data = json.loads(source.read_text(encoding="utf-8")) if source else {"version": version, "type": "settings"}
if not isinstance(data, dict) or not isinstance(data.get("PacketCapture", {}), dict):
    raise SystemExit("Unexpected GUI config structure; existing preferences were left intact.")
command = 'tail -f -c +0b "{pcap_file}" | /usr/bin/wireshark -k -i -'
section = data.setdefault("PacketCapture", {})
if source == target and section.get("packet_capture_reader_command") == command:
    print(f"Wireshark live capture already configured: {target}")
else:
    section["packet_capture_reader_command"] = command
    # Other capture options and every unrelated setting are preserved.
    target.parent.mkdir(parents=True, exist_ok=True)
    if source is not None:
        backup = source.with_name(source.name + f".bak.{time.time_ns()}")
        shutil.copy2(source, backup)
        backup.chmod(0o600)
        print(f"GUI preferences backup: {backup}")
    fd, name = tempfile.mkstemp(prefix=".gns3-capture-", dir=target.parent)
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as stream:
            json.dump(data, stream, indent=4, sort_keys=True)
            stream.write("\n")
        os.replace(name, target)
    finally:
        if os.path.exists(name):
            os.unlink(name)
    print(f"Configured Wireshark live capture: {target}")
CAPTURE_PY

printf '\nInstallation complete. Log out and back in for new groups.\n'
printf 'Launch: %s\nQEMU path for GNS3 preferences: %s\n' "$launcher" "$venv/gns3-tools/qemu-system-x86_64"
printf 'Live Wireshark capture command:\n'
printf '%s\n' 'tail -f -c +0b "{pcap_file}" | /usr/bin/wireshark -k -i -'
report
