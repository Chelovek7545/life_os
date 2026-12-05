"""Exercise the startup check with actual short-lived and long-lived processes."""

import contextlib
import io
import json
import os
import sys
import tempfile
import time
import unittest
from pathlib import Path

from check_macos_startup import check_startup


class StartupCheckTest(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.root = Path(self.temporary.name).resolve()
        self.assertTrue(self.root.is_relative_to(Path(tempfile.gettempdir()).resolve()))
        self.addCleanup(self.temporary.cleanup)
        self.output = self.root / 'logs'

    def run_check(self, command, seconds=2, reports=()):
        with contextlib.redirect_stdout(io.StringIO()):
            status = check_startup(command, self.output, seconds, reports)
        result = json.loads((self.output / 'result.json').read_text(encoding='utf-8'))
        return status, result

    def test_running_process_passes_and_is_stopped(self):
        status, result = self.run_check(
            [sys.executable, '-c', "import time; print('started', flush=True); time.sleep(60)"],
            seconds=1,
        )
        self.assertEqual(status, 0)
        self.assertEqual(result['status'], 'passed')
        self.assertGreaterEqual(result['observed_seconds'], 1)
        self.assertIsNotNone(result['cleanup_exit_code'])
        self.assertIn('started', (self.output / 'app.log').read_text())

    def test_clean_early_exit_is_a_failure(self):
        status, result = self.run_check([sys.executable, '-c', 'pass'])
        self.assertEqual(status, 1)
        self.assertEqual(result['exit_code'], 0)

    def test_crash_keeps_output_and_only_recent_pulse_reports(self):
        reports = self.root / 'reports'
        reports.mkdir()
        (reports / 'Pulse-new.ips').write_text('crash report')
        old = reports / 'Pulse-old.crash'
        old.write_text('old report')
        os.utime(old, (time.time() - 600, time.time() - 600))
        (reports / 'OtherApp.ips').write_text('unrelated report')
        status, result = self.run_check(
            [sys.executable, '-c', "import sys; print('startup error', flush=True); sys.exit(7)"],
            reports=(reports,),
        )
        self.assertEqual(status, 1)
        self.assertEqual(result['exit_code'], 7)
        self.assertIn('startup error', (self.output / 'app.log').read_text())
        self.assertEqual(
            [path.name for path in (self.output / 'crash-reports').iterdir()],
            ['0-Pulse-new.ips'],
        )

    def test_missing_executable_still_writes_diagnostics(self):
        status, result = self.run_check([str(self.root / 'does-not-exist')])
        self.assertEqual(status, 1)
        self.assertEqual(result['status'], 'failed')
        self.assertIn('error', result)
        self.assertTrue((self.output / 'app.log').is_file())


if __name__ == '__main__':
    unittest.main()
