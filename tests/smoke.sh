#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
bash -n install.sh
bash install.sh --help >/dev/null
if bash install.sh --invalid-option >/dev/null 2>&1; then
  echo 'Invalid option incorrectly succeeded' >&2; exit 1
fi
# Check mode must not invoke sudo, pip, or a package manager.
fixture=$(mktemp -d)
trap 'rm -rf "$fixture"' EXIT
mkdir -p "$fixture/.local/bin"
for name in sudo dnf pip pip3; do
  printf '#!/bin/sh\necho "Unexpected mutation command" >&2\nexit 99\n' > "$fixture/.local/bin/$name"
  chmod +x "$fixture/.local/bin/$name"
done
HOME="$fixture" bash install.sh --check > "$fixture/report"
rg_check() { [[ $(<"$fixture/report") == *"$1"* ]]; }
rg_check 'QEMU'
rg_check 'Groups:'
rg_check 'Existing configuration'
echo 'Syntax, argument and discovery smoke checks passed.'
