"""Test the real checkout function against a local upstream with two revisions."""
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

SCRIPT = (Path(__file__).resolve().parents[1] / 'install.sh').read_text()
CHECKOUT = 'checkout() {' + SCRIPT.split('checkout() {', 1)[1].split('\n}\n', 1)[0] + '\n}\n'


class SourceRefs(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.root = Path(self.temp.name)
        self.upstream = self.root / 'upstream'
        self.upstream.mkdir()
        self.repo = self.upstream / 'ubridge.git'
        self.git('init', '-q', str(self.repo))
        (self.repo / 'source.c').write_text('validated revision\n')
        self.old = self.commit('validated')
        self.git('-C', str(self.repo), 'tag', 'tested-tag')
        (self.repo / 'source.c').write_text('later unvalidated revision\n')
        self.new = self.commit('later')
        self.config = self.root / 'gitconfig'
        self.config.write_text('[url "' + self.upstream.as_uri() + '/"]\n'
                               '    insteadOf = https://github.com/GNS3/\n')
        self.env = {**os.environ, 'GIT_CONFIG_GLOBAL': str(self.config), 'GIT_CONFIG_NOSYSTEM': '1'}
        self.sources = self.root / 'sources'

    def tearDown(self):
        self.temp.cleanup()

    def git(self, *args):
        return subprocess.check_output(['git', *args], text=True, stderr=subprocess.PIPE).strip()

    def commit(self, message):
        self.git('-C', str(self.repo), 'add', '.')
        self.git('-C', str(self.repo), '-c', 'user.name=Fixture', '-c',
                 'user.email=fixture@example.invalid', 'commit', '-qm', message)
        return self.git('-C', str(self.repo), 'rev-parse', 'HEAD')

    def checkout(self, ref):
        return subprocess.run(['bash', '-c', 'set -euo pipefail\nsources=$1\n' + CHECKOUT +
                               '\ncheckout ubridge "$2"', 'test', str(self.sources), ref],
                              env=self.env, capture_output=True, text=True)

    def test_pin_does_not_follow_newer_default_branch(self):
        result = self.checkout(self.old)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.git('-C', str(self.sources / 'ubridge'), 'rev-parse', 'HEAD'), self.old)
        self.assertNotEqual(self.old, self.new)
        self.assertEqual((self.sources / 'ubridge/source.c').read_text(), 'validated revision\n')

    def test_tag_override_is_resolved(self):
        result = self.checkout('tested-tag')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn(self.old, result.stdout)

    def test_matching_checkout_is_reused_without_pull(self):
        self.assertEqual(self.checkout(self.old).returncode, 0)
        # No upstream can be contacted on this rerun.
        self.repo.rename(self.upstream / 'offline')
        result = self.checkout(self.old)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn(self.old, result.stdout)

    def test_mismatched_checkout_is_rejected_without_switching(self):
        self.assertEqual(self.checkout(self.old).returncode, 0)
        result = self.checkout(self.new)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn('does not match requested ref', result.stderr)
        self.assertEqual(self.git('-C', str(self.sources / 'ubridge'), 'rev-parse', 'HEAD'), self.old)

    def test_tracked_edits_are_rejected(self):
        self.assertEqual(self.checkout(self.old).returncode, 0)
        (self.sources / 'ubridge/source.c').write_text('edited after validation\n')
        result = self.checkout(self.old)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn('tracked changes', result.stderr)

    def test_untracked_build_output_is_allowed(self):
        self.assertEqual(self.checkout(self.old).returncode, 0)
        (self.sources / 'ubridge/build-output').write_text('build artifact\n')
        self.assertEqual(self.checkout(self.old).returncode, 0)


if __name__ == '__main__':
    unittest.main()
