#!/usr/bin/env python3
"""Verify the mobile Flutter engine and the iOS motion usage description."""

import argparse
import hashlib
import pathlib
import plistlib
import subprocess
import sys
import zipfile


# Flutter framework 43150a886d38fe7febfdee16c9b6813f3cf69cb1.
ENGINE_REVISION = '0fb0ab6f8809de788680c204f42ecf3d012846a4'
ANDROID_SHA256 = {
    'arm64-v8a': '9f86cc0b85b8bcd1bc8d55be9c4f0ff2fe48afc0390c63db1ca5a90e70faa79c',
    'armeabi-v7a': '136eec60ee3443831ea13f75da90d9c4c3d9cc4c6eae3701f695f79230a8e4cf',
    'x86_64': '4d2bd37e5ec161bb66445a26cb0ae3a533981739eb1882fa9d7aae57f9ab50f9',
}
IOS_ARM64_UUID = '4C4C4468-5555-3144-A1D5-0C8BC9A61CDC'


def verify_android_engine(artifact):
    prefix = 'base/lib' if artifact.suffix.lower() == '.aab' else 'lib'
    expected = {f'{prefix}/{abi}/libflutter.so': digest for abi, digest in ANDROID_SHA256.items()}
    with zipfile.ZipFile(artifact) as bundle:
        entries = [name for name in bundle.namelist() if name.endswith('/libflutter.so')]
        if sorted(entries) != sorted(expected):
            raise RuntimeError('Unexpected Flutter libraries in Android artifact')
        for name, expected_digest in expected.items():
            actual_digest = hashlib.sha256(bundle.read(name)).hexdigest()
            if actual_digest != expected_digest:
                raise RuntimeError(f'Unexpected Flutter engine at {name}. Expected SDK engine {ENGINE_REVISION}')


def verify_ios_engine(archive):
    binary = archive / 'Products/Applications/Runner.app/Frameworks/Flutter.framework/Flutter'
    if not binary.is_file():
        raise RuntimeError('Flutter.framework binary missing from iOS archive')
    result = subprocess.run(
        ['xcrun', 'dwarfdump', '--uuid', str(binary)],
        check=True,
        capture_output=True,
        text=True,
    )
    expected = f'UUID: {IOS_ARM64_UUID} (arm64) '
    if not any(line.startswith(expected) for line in result.stdout.splitlines()):
        raise RuntimeError(f'Unexpected iOS Flutter engine. Expected SDK engine {ENGINE_REVISION}')


def verify_ios_usage_descriptions(archive):
    # Release may select a different plist when live screen translation is on.
    info = archive / 'Products/Applications/Runner.app/Info.plist'
    with info.open('rb') as stream:
        values = plistlib.load(stream)
    for key in ('NSMotionUsageDescription', 'NSLocationWhenInUseUsageDescription'):
        description = values.get(key)
        if not isinstance(description, str) or not description.strip():
            raise RuntimeError(f'Missing {key} in archived Runner.app')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('artifact', type=pathlib.Path)
    artifact = parser.parse_args().artifact
    try:
        if artifact.suffix.lower() in ('.apk', '.aab'):
            verify_android_engine(artifact)
        elif artifact.suffix.lower() == '.xcarchive':
            verify_ios_engine(artifact)
            verify_ios_usage_descriptions(artifact)
        else:
            parser.error('Expected an .apk, .aab or .xcarchive')
    except (OSError, RuntimeError, plistlib.InvalidFileException, subprocess.CalledProcessError, zipfile.BadZipFile) as error:
        print(f'Mobile release check failed: {error}', file=sys.stderr)
        return 1
    print(f'Flutter engine {ENGINE_REVISION} verified in {artifact.name}')
    return 0


if __name__ == '__main__':
    sys.exit(main())
