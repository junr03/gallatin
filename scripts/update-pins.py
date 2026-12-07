#!/usr/bin/env python3
"""Update independently sourced pins and report items needing manual review."""
import argparse
import json
import urllib.request
from pathlib import Path
import re
import subprocess
import sys
import os
import tempfile


def update_runner(source, release):
    tag = release.get('tag_name', '')
    if not re.fullmatch(r'v[0-9]+\.[0-9]+\.[0-9]+', tag) or release.get('draft') or release.get('prerelease'):
        raise ValueError('GitHub returned an invalid runner release')
    version = tag[1:]
    assets = {asset['name']: asset for asset in release.get('assets', [])}
    path = source / 'shared/runners/github-actions-runner.nix'
    text = path.read_text()
    for platform, asset_name in [('x86_64-linux', f'actions-runner-linux-x64-{version}.tar.gz'),
                                  ('aarch64-darwin', f'actions-runner-osx-arm64-{version}.tar.gz')]:
        asset = assets.get(asset_name, {})
        digest = asset.get('digest', '')
        url = asset.get('browser_download_url', '')
        expected_url = f'https://github.com/actions/runner/releases/download/{tag}/{asset_name}'
        if not re.fullmatch(r'sha256:[0-9a-f]{64}', digest) or url != expected_url:
            raise ValueError(f'runner release is missing a verified {platform} asset')
        pattern = r'("' + re.escape(platform) + r'" = \{\s*version = ")[^"]+(";\s*url = ")[^"]+(";\s*sha256 = ")[^"]+(";)'
        text, count = re.subn(pattern, lambda m: m.group(1) + version + m.group(2) + url + m.group(3) + digest[7:] + m.group(4), text)
        if count != 1:
            raise ValueError(f'runner {platform} pin format changed')
    path.write_text(text)
    print(f'Runner: {version} (GitHub release asset SHA-256 digests)')



def update_codex(source, release):
    tag = release.get('tag_name', '')
    if not re.fullmatch(r'rust-v[0-9]+\.[0-9]+\.[0-9]+', tag) or release.get('draft') or release.get('prerelease'):
        raise ValueError('GitHub returned an invalid Codex release')
    names = {
        'aarch64-darwin': 'codex-package-aarch64-apple-darwin.tar.gz',
        'x86_64-linux': 'codex-package-x86_64-unknown-linux-musl.tar.gz',
    }
    assets = {asset['name']: asset for asset in release.get('assets', [])}
    manifest = {'version': tag[len('rust-v'):], 'assets': {}}
    for platform, name in names.items():
        asset = assets.get(name, {})
        digest = asset.get('digest', '')
        expected_url = f'https://github.com/openai/codex/releases/download/{tag}/{name}'
        if not re.fullmatch(r'sha256:[0-9a-f]{64}', digest) or asset.get('browser_download_url') != expected_url:
            raise ValueError(f'Codex release is missing a verified {platform} asset')
        manifest['assets'][platform] = {'name': name, 'sha256': digest[7:]}
    path = source / 'shared/packages/codex-release.json'
    temporary = None
    try:
        with tempfile.NamedTemporaryFile(mode='w', encoding='utf-8', dir=path.parent, prefix='.codex-release.', delete=False) as output:
            temporary = Path(output.name)
            json.dump(manifest, output, indent=2)
            output.write('\n')
            output.flush()
            os.fsync(output.fileno())
        os.chmod(temporary, 0o644)
        os.replace(temporary, path)
    finally:
        if temporary is not None:
            temporary.unlink(missing_ok=True)
    print(f"Codex: {manifest['version']} (GitHub release asset SHA-256 digests)")

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source', type=Path)
    args = parser.parse_args()
    path = args.source / 'shared/skills/repositories.nix'
    text = path.read_text()
    old = re.search(r'rev = "([0-9a-f]{40})";', text)
    if not old or len(re.findall(r'rev = "[0-9a-f]{40}";', text)) != 1:
        raise ValueError('skills pin format changed; update it manually')
    result = subprocess.run(['git', 'ls-remote', 'https://github.com/junr03/skills.git', 'HEAD'],
                            check=True, stdout=subprocess.PIPE, text=True)
    revision = result.stdout.split()[0]
    if not re.fullmatch('[0-9a-f]{40}', revision):
        raise ValueError('skills remote returned an invalid revision')
    if revision != old.group(1):
        path.write_text(text[:old.start(1)] + revision + text[old.end(1):])
    print(f'Skills: {old.group(1)} -> {revision}')
    request = urllib.request.Request('https://api.github.com/repos/actions/runner/releases/latest', headers={'User-Agent': 'gallatin-update', 'Accept': 'application/vnd.github+json'})
    with urllib.request.urlopen(request, timeout=30) as response:
        release = json.load(response)
    update_runner(args.source, release)
    request = urllib.request.Request('https://api.github.com/repos/openai/codex/releases/latest', headers={'User-Agent': 'gallatin-update', 'Accept': 'application/vnd.github+json'})
    with urllib.request.urlopen(request, timeout=30) as response:
        release = json.load(response)
    update_codex(args.source, release)
    print('Manual update and verification required:')
    for item in [
        'shared/neovim/lazy-lock.json (plugin revisions; update with LazyVim and validate)',
        'blacktail/Casks/nuphy-io.rb (vendor release and installer checksum)',
        'blacktail/Casks/muse.rb (vendor download strategy; verify the moving release)',
        'electricpeak/packages/plaid-cli.nix (Plaid CLI revision and hash)',
        'electricpeak/users/person/files.nix (pinned source revision and hash)',
        'electricpeak/modules/postgres-mcp/default.nix (image digest)',
        'electricpeak/containers/source/ (tags and image digests; regenerate compose output)',
        'flake.nix System Manager and OpNix compatibility revisions (review before advancing)',
    ]:
        print(' - ' + item)
    image_sources = list((args.source / 'electricpeak/containers/source').rglob('*.nix'))
    image_sources += [args.source / 'electricpeak/modules/postgres-mcp/default.nix']
    for image_file in sorted(image_sources):
        if not image_file.is_file():
            continue
        for number, line in enumerate(image_file.read_text().splitlines(), 1):
            if re.search(r'\bimage\s*=\s*"', line) or ('default = "' in line and '@sha256:' in line):
                print(f'  {image_file.relative_to(args.source)}:{number}: {line.strip()}')
    return 0


if __name__ == '__main__':
    try:
        sys.exit(main())
    except (OSError, ValueError, subprocess.CalledProcessError) as error:
        print(f'update pins: {error}', file=sys.stderr)
        sys.exit(1)
