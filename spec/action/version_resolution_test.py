#!/usr/bin/env python3
"""Exercise the action's version resolution steps with simulated gh responses."""

import os
from pathlib import Path
import re
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
ACTION = (ROOT / 'action.yml').read_text()
SHA = 'abcdef0123456789abcdef0123456789abcdef01'


def run_step(name, inputs, response, status):
    step = ACTION.split(f'    - name: Resolve {name} version\n', 1)[1]
    script = step.split('      run: |\n', 1)[1].split('\n    - name:', 1)[0]
    script = '\n'.join(line[8:] for line in script.splitlines())
    script = re.sub(r'\$\{\{ inputs\.([\w-]+) \}\}',
                    lambda match: inputs.get(match.group(1), ''), script)
    with tempfile.TemporaryDirectory() as directory:
        path = Path(directory)
        gh = path / 'gh'
        gh.write_text('#!/bin/bash\nprintf "%s\\n" "$GH_RESPONSE"\nexit "$GH_STATUS"\n')
        gh.chmod(0o755)
        output = path / 'output'
        env = dict(os.environ, PATH=f'{directory}:{os.environ["PATH"]}',
                   GH_RESPONSE=response, GH_STATUS=str(status), GITHUB_OUTPUT=str(output))
        subprocess.run(['bash', '-e', '-o', 'pipefail', '-c', script],
                       env=env, check=True, capture_output=True, text=True)
        return dict(line.split('=', 1) for line in output.read_text().splitlines())


class VersionResolutionTest(unittest.TestCase):
    def test_latest_release_success_and_fallbacks(self):
        for name, fallback in [('rv', '0.7.0'), ('ore', '0.18.0')]:
            inputs = {f'{name}-version': 'latest'}
            for response, status, expected in [
                ('v1.2.3', 0, '1.2.3'),
                ('{"message":"Server Error"}\nmore details', 1, fallback),
                ('null', 0, fallback),
                ('v1.2.3\ninvalid', 0, fallback),
            ]:
                with self.subTest(name=name, response=response):
                    self.assertEqual(run_step(name, inputs, response, status)['version'], expected)

    def test_commit_success_and_fallbacks(self):
        for name in ['rv', 'ore']:
            inputs = {f'{name}-git-ref': 'owner:feature-branch'}
            if name == 'ore':
                inputs['gfgo-git-ref'] = 'fork:other-branch'
            for response, status, expected in [
                (SHA, 0, SHA[:12]),
                ('{"message":"Server Error"}\nmore details', 1, 'feature-bran'),
                ('null', 0, 'feature-bran'),
            ]:
                with self.subTest(name=name, response=response):
                    outputs = run_step(name, inputs, response, status)
                    self.assertEqual(outputs['version'], expected)
                    if name == 'ore':
                        self.assertEqual(outputs['gfgo-version'], SHA[:12] if response == SHA else 'fork:other-b')


if __name__ == '__main__':
    unittest.main()
