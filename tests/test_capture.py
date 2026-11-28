"""Exercise the installer's actual capture configuration code in temporary homes."""
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile

script = (Path(__file__).resolve().parents[1] / 'install.sh').read_text()
code = script.split("<<'CAPTURE_PY'\n", 1)[1].split('\nCAPTURE_PY', 1)[0]
command = 'tail -f -c +0b "{pcap_file}" | /usr/bin/wireshark -k -i -'
with tempfile.TemporaryDirectory() as directory:
    base = Path(directory)
    config = base / 'xdg/GNS3/3.0/gns3_gui.conf'
    env = dict(os.environ, HOME=directory, XDG_CONFIG_HOME=str(base/'xdg'), GNS3_CONFIG_VERSION='3.0.6')

    def run(ok=True):
        result = subprocess.run([sys.executable, '-c', code], env=env, capture_output=True, text=True)
        assert (result.returncode == 0) == ok, result.stderr

    run()
    assert json.loads(config.read_text())['PacketCapture']['packet_capture_reader_command'] == command
    assert config.stat().st_mode & 0o777 == 0o600
    original = {'version': '3.0.6', 'type': 'settings', 'General': {'style': 'Classic'},
                'PacketCapture': {'command_auto_start': False, 'packet_capture_reader_command': 'custom-command'}}
    config.write_text(json.dumps(original))
    run()
    changed = json.loads(config.read_text())
    assert changed['General'] == original['General']
    assert changed['PacketCapture']['command_auto_start'] is False
    backups = list(config.parent.glob('gns3_gui.conf.bak.*'))
    assert len(backups) == 1 and json.loads(backups[0].read_text()) == original
    before = config.read_bytes()
    run()
    assert config.read_bytes() == before
    assert len(list(config.parent.glob('gns3_gui.conf.bak.*'))) == 1
    config.write_text('{broken-json')
    run(ok=False)
    assert config.read_text() == '{broken-json'
    config.unlink()
    legacy = config.parents[1] / 'gns3_gui.conf'
    legacy.write_text(json.dumps(original))
    run()
    assert json.loads(config.read_text())['General'] == original['General']
    assert json.loads(legacy.read_text()) == original
print('Capture config: fresh profile, preservation, backup, rerun, malformed input and legacy migration passed.')
