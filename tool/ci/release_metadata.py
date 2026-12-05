"""Expose the app version to GitHub Actions and reject mismatched release tags."""

import os
import re
from pathlib import Path


def main():
    pubspec = Path('pubspec.yaml').read_text(encoding='utf-8')
    match = re.search(r'^version:\s*(\d+\.\d+\.\d+)\+(\d+)\s*$', pubspec, re.MULTILINE)
    if match is None:
        raise SystemExit('Expected version: major.minor.patch+build in pubspec.yaml.')
    version, build_number = match.groups()
    if os.environ.get('GITHUB_REF_TYPE') == 'tag':
        tag = os.environ.get('GITHUB_REF_NAME', '')
        if tag != f'v{version}':
            raise SystemExit(f'Tag {tag!r} does not match pubspec version v{version}.')
    output_path = os.environ.get('GITHUB_OUTPUT')
    if output_path:
        with open(output_path, 'a', encoding='utf-8') as output:
            output.write(f'version={version}\nbuild_number={build_number}\n')
    print(f'Building Pulse {version}+{build_number}')


if __name__ == '__main__':
    main()
