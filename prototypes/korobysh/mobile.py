"""Generate or refresh the standalone Flutter game without building or launching it."""

import argparse
import plistlib
import re
import shutil
import subprocess
from pathlib import Path


HERE = Path(__file__).resolve().parent
CLIENT = HERE.parents[1]
GAME = Path("lib/src/features/korobysh/game")
DISPLAY_NAME = "Коробыш"
MODELS = (
    "core/utils/locale_text.dart",
    "core/models/status_timeline_entry.dart",
    "features/tracks/domain/track_item.dart",
    "features/assemblies/domain/box.dart",
    "features/sp_finance/data/sp_models.dart",
    "features/korobysh/freight_badges.dart",
    "features/korobysh/freight_progress.dart",
    "features/korobysh/freight_album.dart",
    "features/korobysh/freight_medal.dart",
)


def create_shell(root):
    if root == CLIENT or CLIENT in root.parents:
        raise SystemExit("Choose a demo directory outside 2a-user.")
    marker = root / ".korobysh-demo"
    if root.exists() and any(root.iterdir()):
        if not marker.is_file() or marker.read_text() != "korobysh_demo\n":
            raise SystemExit("Choose an empty directory or an existing Korobysh demo.")
        return

    root.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run(
        [
            "flutter", "create", "--no-pub", "--empty", "--platforms=android,ios",
            "--project-name", "korobysh_demo", "--org", "com.twoalogistic.prototype",
            str(root),
        ],
        cwd=root.parent,
        check=True,
    )
    marker.write_text("korobysh_demo\n")


def configure_launcher(root):
    manifest = root / "android/app/src/main/AndroidManifest.xml"
    text, count = re.subn(
        r'(<application\b[^>]*?\bandroid:label=")[^"]*"',
        rf'\g<1>{DISPLAY_NAME}"',
        manifest.read_text(encoding="utf-8"),
        count=1,
    )
    if not count:
        raise SystemExit("Missing Android launcher label in the demo.")
    manifest.write_text(text, encoding="utf-8")

    plist = root / "ios/Runner/Info.plist"
    info = plistlib.loads(plist.read_bytes())
    info["CFBundleDisplayName"] = info["CFBundleName"] = DISPLAY_NAME
    plist.write_bytes(plistlib.dumps(info, sort_keys=False))


def configure(root):
    configure_launcher(root)
    client = (CLIENT / "pubspec.yaml").read_text(encoding="utf-8")
    sdk = re.search(r"^environment:\n  sdk: (.+)$", client, re.MULTILINE)
    fonts = re.search(r"^  fonts:\n(?:    .+\n)+", client, re.MULTILINE)
    if not sdk or not fonts:
        raise SystemExit("Cannot read client SDK or font declarations.")

    license_file = "assets/fonts/ibm_plex_mono/OFL.txt"
    for asset in [license_file, *re.findall(r"- asset: (assets/fonts/\S+)", fonts[0])]:
        (root / asset).parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(CLIENT / asset, root / asset)

    pubspec = f"""name: twoalogisticcabineuser
publish_to: none
version: 0.1.0+1
environment:
  sdk: {sdk[1]}
dependencies:
  flutter:
    sdk: flutter
  flutter_localizations:
    sdk: flutter
  flutter_svg: ^2.2.3
  shared_preferences: ^2.5.4
  webview_flutter: 4.13.0
dev_dependencies:
  flutter_lints: ^6.0.0
flutter:
  uses-material-design: true
  assets:
    - assets/korobysh/
    - {license_file}
{fonts[0]}"""
    (root / "pubspec.yaml").write_text(pubspec, encoding="utf-8")


def copy_sources(root):
    for model in MODELS:
        path = Path("lib/src") / model
        (root / path).parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(CLIENT / path, root / path)

    # Preserve package imports and use the standalone WebView instead of
    # the platform channel registered by the Android and iOS cabinet targets.
    target = root / GAME
    target.mkdir(parents=True, exist_ok=True)
    for source in (CLIENT / GAME).glob("*.dart"):
        if source.name == "native_surface.dart":
            continue
        shutil.copyfile(source, target / source.name)
    shutil.copyfile(HERE / "native_surface.dart.in", target / "native_surface.dart")
    shutil.copyfile(HERE / "main.dart", root / "lib/main.dart")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("destination", type=Path)
    root = parser.parse_args().destination.expanduser().resolve()
    create_shell(root)
    configure(root)
    copy_sources(root)
    subprocess.run(["node", "pack_mobile.mjs", str(root)], cwd=HERE, check=True)
    subprocess.run(["flutter", "pub", "get", "--offline"], cwd=root, check=True)
    print(f"Standalone game ready: {root}")


if __name__ == "__main__":
    main()
