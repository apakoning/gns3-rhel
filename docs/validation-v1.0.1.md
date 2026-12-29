# v1.0.1 candidate: dependency pins and validation

Status: **not released; clean-install validation is pending on both RHEL versions**.
The v1.0.0 release and tag are unchanged. Its historical results remain in
[validation-2026-12-28.md](validation-2026-12-28.md).

## Recorded inputs

The maintainer supplied screenshots from the working RHEL 9.9 VM on 2026-12-28,
showing `/etc/redhat-release`, `git rev-parse HEAD` for each source checkout and
`pip show` from the Python 3.11 GNS3 venv. These supply the candidate defaults:

| Component | Recorded revision/version |
| --- | --- |
| RHEL | Red Hat Enterprise Linux 9.9 (Plow) |
| uBridge | `a0ceba278173a629f299fd48424310d2b27c51a3` |
| Dynamips | `240add2841957240133df4dfc06f6a30eb1d36b6` |
| VPCS | `489fcdb3ae4918b02f7dbd2e5c8c911fe39ad111` |
| PyQt6 | `6.12.2` |
| PyQt6-Qt6 | `6.12.1` |
| PyQt6-sip | `13.13.2` |

All three full source SHAs were independently verified against their official
GNS3 GitHub repositories. The corresponding commit messages identify releases
uBridge v1.3.3, Dynamips v0.2.26 and VPCS v0.8.6. Defaults use full commit IDs,
not mutable release tags. The screenshots record checkout/package state; they
are not a new clean-install test of this candidate or proof of every installed
helper binary's provenance. No corresponding RHEL 10.3 version inventory has
been supplied for this change yet.

## Candidate changes

- Missing helpers build from fixed source commits; environment refs still override.
- Existing matching source trees are reused without pulling. Tracked edits or ref
  mismatches fail instead of being silently reset; untracked build outputs are allowed.
- Existing helper executables are still reused, regardless of source-ref settings.
- GNS3 GUI/server remain 3.0.6 by default. PyQt6, its Qt runtime and sip have
  independent exact defaults and explicit environment overrides.
- Other Python dependencies and RPM packages are not fully locked.

## Automated checks

Local checks passed: Bash syntax, read-only smoke/argument checks, capture-config
preservation tests, six local-Git checkout tests and five dependency-pin tests.
ShellCheck and the same tests are included in CI. Checkout fixtures create a local
upstream with a validated commit followed by a newer default-branch commit. They
verify exact checkout, tag override, reuse without network access, ref-mismatch
rejection, dirty tracked-file rejection and acceptance of untracked build outputs.
Dependency tests execute the actual installer expressions to verify pinned defaults,
empty-variable fallback, environment overrides and help text.

These checks do **not** compile the helpers on RHEL, install RPMs, validate Qt
loading, or replace the interactive clean-install tests below.

## Required before publishing v1.0.1

| Check | Fresh RHEL 9.9 | Fresh RHEL 10.3 |
| --- | --- | --- |
| Clean baseline; no pre-existing helpers reused | Pending | Pending |
| Installation with default pins; exit 0 | Pending | Pending |
| Source SHAs and installed Qt versions match the table | Pending | Pending |
| `pip check` | Pending | Pending |
| Rerun preserves configuration; exit 0 | Pending | Pending |
| GUI and local controller startup | Pending | Pending |
| Two VPCS nodes link and ping | Pending | Pending |
| Live ICMP capture in Wireshark | Pending | Pending |
| Alpine serial console boots and QEMU uses KVM | Pending | Pending |
| SELinux enforcing | Pending | Pending |

Use fresh Workstation VMs or snapshots taken before GNS3/helpers were installed.
A new venv alone does not force helper builds if system executables are already
present. Do not remove shared binaries on a production host just to force a test.
Follow the README's clean-install procedure using the candidate branch's exact
commit, run with no version/ref overrides, and record `--check` before installation.
Reboot to activate groups; keep the documented separate EL10 Wireshark setup.

Run the following from the candidate installer repository on each test VM. Record
its commit **before** running the installer, then record the helper commits and
complete `pip freeze` output after installation (use the same candidate checkout
throughout the run):

```bash
# Before installation, from the installer repository:
git rev-parse HEAD
# After installation:
cat /etc/redhat-release
for name in ubridge dynamips vpcs; do
  printf '%s: ' "$name"
  git -C "$HOME/src/gns3-rhel/$name" rev-parse HEAD
  git -C "$HOME/src/gns3-rhel/$name" status --porcelain --untracked-files=no
done
"$HOME/venvs/gns3/bin/python" -m pip show PyQt6 PyQt6-Qt6 PyQt6-sip
"$HOME/venvs/gns3/bin/python" -m pip check
"$HOME/venvs/gns3/bin/python" -m pip freeze
```

Adjust paths only if explicit location overrides were used, and record them.
Save the candidate installer commit, all three helper commits, complete `pip freeze`
output and runtime results separately for each RHEL version. If `install.sh` changes
after those tests, repeat clean-install and runtime validation on both versions
before tagging. Record the exact final commit to be tagged; any documentation-only
commits after testing must preserve the tested installer bytes and keep the tested
installer commit identifiable.

Publish a new v1.0.1 only after both clean installations and runtime checks pass
for the final installer. Do not move, delete or retag v1.0.0.
