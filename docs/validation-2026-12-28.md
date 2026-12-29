# Interactive validation — 2026-12-28

Installer tested: `ebfcbb26d2dc5e638bbd59a366998230dae05a72`.
Tests were run by the maintainer on local QEMU/KVM VMs, with results reviewed
from screenshots and terminal output. Subsequent release changes are documentation only.

| Check | Fresh RHEL 9.9 | Fresh RHEL 10.3 |
| --- | --- | --- |
| Baseline | GNS3, helpers, Wireshark and QEMU absent | GNS3, helpers, Wireshark and QEMU absent |
| Source smoke and capture-config tests | Passed | Passed |
| Initial installation | Exit 0 | Exit 0 |
| Installer rerun | Exit 0 | Exit 0; pip reported no broken requirements |
| GUI and local controller | Passed; Python 3.11.13 | Passed; Python 3.12.16 |
| VPCS link and ping | Five replies; configuration saved | Five replies; configuration saved |
| Wireshark virtual-link capture | ICMP requests/replies visible | ICMP requests/replies visible after separate package/group setup |
| Alpine Virtual 3.25.1 x86_64 ISO | SHA256 check passed; serial login prompt reached | SHA256 check passed; serial login prompt reached |
| Hardware acceleration | Running QEMU command included -enable-kvm | Running QEMU command included -enable-kvm |
| SELinux | Enforcing in installer reports | Enforcing in installer reports |

## Findings

- RHEL 10.3 initially failed to start VPCS with a uBridge availability error.
  The executable ran successfully in a fresh shell, but the running gns3server
  process lacked the ubridge supplementary group. Rebooting resolved the failure.
  The Controller preference was also set to /usr/local/bin/ubridge during diagnosis;
  this run does not establish whether the original bare-name setting would have
  worked after reboot.
- On EL10, Wireshark and wireshark-cli were installed separately from RHEL AppStream
  (4.4.2-10.el10_3.8). Initial piped capture failed because dumpcap could not execute.
  Adding the user to the package's wireshark group and rebooting resolved it.
  No manual chmod/setcap change to EL10 dumpcap was required.
- An absolute ISO path in the template produced an image-not-in-controller-database
  error. Upload through File → Image management, confirm registration, then use
  the registered filename in CD/DVD. Template creation and boot priority are manual.
- Reboots were used to activate groups before desktop/runtime checks.
- Reruns occurred before the final runtime topology tests. No claim is made that
  a rerun against a running topology was tested.

## Scope and limits

This validates these two VM installations and the workflows above, not every RHEL
minor release, desktop, hardware configuration or appliance. No new VNC, physical
interface capture, Cisco image, Docker, cloud/TAP or SELinux policy tests were run.
Source helper refs and PyQt dependencies are not all pinned, so future installations
may resolve different upstream versions. The installer is not a complete appliance
provisioner. CI checks on Ubuntu complement, rather than replace, these manual tests.
