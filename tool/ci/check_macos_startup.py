"""Check that the packaged Pulse process survives startup, without testing its UI."""

import argparse
import json
import math
import shutil
import subprocess
import time
from pathlib import Path


def check_startup(command, output_directory, seconds, report_directories=()):
    if not math.isfinite(seconds) or seconds <= 0:
        raise ValueError('Startup observation time must be positive and finite.')
    output = Path(output_directory)
    output.mkdir(parents=True, exist_ok=True)
    started_at = time.time()
    started = time.monotonic()
    result = {'command': command, 'seconds': seconds, 'status': 'failed'}
    process = None
    with (output / 'app.log').open('wb') as log:
        try:
            process = subprocess.Popen(command, stdout=log, stderr=subprocess.STDOUT)
            result['pid'] = process.pid
            deadline = started + seconds
            while True:
                exit_code = process.poll()
                if exit_code is not None:
                    result['exit_code'] = exit_code
                    result['error'] = f'Process exited before the observation ended (code {exit_code}).'
                    break
                remaining = deadline - time.monotonic()
                if remaining <= 0:
                    result['status'] = 'passed'
                    break
                time.sleep(min(0.2, remaining))
        except OSError as error:
            result['error'] = str(error)
        finally:
            result['observed_seconds'] = round(time.monotonic() - started, 3)
            if process is not None:
                try:
                    if process.poll() is None:
                        process.terminate()
                        try:
                            process.wait(timeout=5)
                        except subprocess.TimeoutExpired:
                            process.kill()
                            process.wait(timeout=5)
                    result['cleanup_exit_code'] = process.returncode
                except (OSError, subprocess.TimeoutExpired) as error:
                    result['status'] = 'failed'
                    result['cleanup_error'] = str(error)

    # macOS can write the crash report shortly after the process has exited.
    if result['status'] == 'failed' and report_directories:
        time.sleep(2)
    report_errors = []
    for index, directory in enumerate(report_directories):
        try:
            for report in Path(directory).glob('Pulse*'):
                if report.suffix not in ('.ips', '.crash') or report.stat().st_mtime < started_at - 2:
                    continue
                destination = output / 'crash-reports'
                destination.mkdir(exist_ok=True)
                shutil.copy2(report, destination / f'{index}-{report.name}')
        except OSError as error:
            report_errors.append(str(error))
    if report_errors:
        result['crash_report_errors'] = report_errors
    (output / 'result.json').write_text(
        json.dumps(result, indent=2) + '\n', encoding='utf-8'
    )
    print(json.dumps(result, indent=2), flush=True)
    return 0 if result['status'] == 'passed' else 1


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--app', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--seconds', type=float, default=30)
    args = parser.parse_args()
    command = [str((args.app / 'Contents/MacOS/Pulse').resolve())]
    return check_startup(
        command, args.output, args.seconds,
        report_directories=(
            Path.home() / 'Library/Logs/DiagnosticReports',
            Path('/Library/Logs/DiagnosticReports'),
        ),
    )


if __name__ == '__main__':
    raise SystemExit(main())
