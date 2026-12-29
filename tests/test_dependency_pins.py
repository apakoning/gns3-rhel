"""Execute installer dependency expressions with a recording Python command."""
import os
from pathlib import Path
import re
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
SCRIPT = (ROOT / 'install.sh').read_text()
PINS = {
    'ubridge': ('UBRIDGE_REF', 'a0ceba278173a629f299fd48424310d2b27c51a3'),
    'dynamips': ('DYNAMIPS_REF', '240add2841957240133df4dfc06f6a30eb1d36b6'),
    'vpcs': ('VPCS_REF', '489fcdb3ae4918b02f7dbd2e5c8c911fe39ad111'),
}


class DependencyPins(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.root = Path(self.temp.name)
        python = self.root / 'bin/python'
        python.parent.mkdir()
        python.write_text('#!/bin/sh\nprintf "%s\\n" "$@"\n')
        python.chmod(0o755)
        names = ('GNS3_VERSION', 'PYQT6_VERSION', 'PYQT6_QT6_VERSION', 'PYQT6_SIP_VERSION',
                 'UBRIDGE_REF', 'DYNAMIPS_REF', 'VPCS_REF')
        self.env = {k: v for k, v in os.environ.items() if k not in names}

    def tearDown(self):
        self.temp.cleanup()

    def pip_args(self, overrides=None):
        variables = '\n'.join(line for line in SCRIPT.splitlines()
                              if line.startswith(('version=${', 'pyqt_version=${',
                                                  'pyqt_qt_version=${', 'pyqt_sip_version=${')))
        command = re.search(r'^"\$venv/bin/python" -m pip install .*?(?=\n"\$venv/bin/python" -m pip check)',
                            SCRIPT, re.M | re.S).group(0)
        env = {**self.env, **(overrides or {})}
        result = subprocess.run(['bash', '-c', 'set -euo pipefail\nvenv=$1\n' + variables +
                                 '\n' + command, 'test', str(self.root)],
                                env=env, text=True, capture_output=True)
        self.assertEqual(result.returncode, 0, result.stderr)
        return result.stdout.splitlines()

    def test_all_gui_stack_defaults_are_exact(self):
        self.assertEqual(self.pip_args(), ['-m', 'pip', 'install', 'gns3-gui==3.0.6',
                         'gns3-server==3.0.6', 'PyQt6==6.12.2',
                         'PyQt6-Qt6==6.12.1', 'PyQt6-sip==13.13.2'])

    def test_gui_stack_overrides_are_preserved(self):
        args = self.pip_args({'GNS3_VERSION': '3.0.7', 'PYQT6_VERSION': '6.13.0',
                              'PYQT6_QT6_VERSION': '6.13.1', 'PYQT6_SIP_VERSION': '13.14.0'})
        self.assertEqual(args[3:], ['gns3-gui==3.0.7', 'gns3-server==3.0.7',
                                   'PyQt6==6.13.0', 'PyQt6-Qt6==6.13.1', 'PyQt6-sip==13.14.0'])

    def test_empty_gui_overrides_use_defaults(self):
        self.assertEqual(self.pip_args({'PYQT6_VERSION': '', 'PYQT6_QT6_VERSION': '',
                                       'PYQT6_SIP_VERSION': ''}), self.pip_args())

    def test_source_calls_use_recorded_commits_and_allow_overrides(self):
        for name, (variable, default) in PINS.items():
            with self.subTest(name=name):
                line = next(line.strip() for line in SCRIPT.splitlines()
                            if line.strip().startswith('checkout ' + name + ' '))
                command = 'checkout() { printf "%s\\n" "$@"; }\n' + line
                for override, expected in ((None, default), ('', default), ('tested-tag', 'tested-tag')):
                    env = dict(self.env)
                    if override is not None: env[variable] = override
                    result = subprocess.run(['bash', '-c', command], env=env,
                                            capture_output=True, text=True)
                    self.assertEqual(result.returncode, 0, result.stderr)
                    self.assertEqual(result.stdout.splitlines(), [name, expected])

    def test_help_reports_defaults_and_override_names(self):
        help_text = subprocess.check_output(['bash', str(ROOT / 'install.sh'), '--help'], text=True)
        for _, (variable, commit) in PINS.items():
            self.assertIn(variable, help_text)
            self.assertIn(commit, help_text)
        for value in ('PYQT6_VERSION', 'PYQT6_QT6_VERSION', 'PYQT6_SIP_VERSION', '6.12.2', '6.12.1', '13.13.2'):
            self.assertIn(value, help_text)
        self.assertNotIn('default to upstream default branches', help_text)


if __name__ == '__main__':
    unittest.main()
