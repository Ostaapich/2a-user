"""Copy the shared runtime used by Flutter into the web/CI build context."""

import argparse
from pathlib import Path
import shutil


def sync(source: Path, destination: Path, *, check: bool) -> None:
    # Never copy the repository root, local tooling, absolute links or build output.
    if not (source / "lib/twoalogistic_shared.dart").is_file():
        raise SystemExit(f"Missing shared package: {source}")
    if destination.is_symlink() or destination.parent.is_symlink():
        raise SystemExit(f"Unexpected link in build destination: {destination}")
    runtime = {Path("pubspec.yaml")}
    for path in (source / "lib").rglob("*"):
        if path.is_symlink():
            raise SystemExit(f"Unexpected link in shared runtime: {path}")
        if path.is_file() and path.name != ".DS_Store":
            runtime.add(path.relative_to(source))
    for path in destination.rglob("*"):
        if path.is_symlink():
            raise SystemExit(f"Unexpected link in build context: {path}")
        if path.is_file() and path.name not in {".DS_Store", "pubspec.lock"}:
            if path.relative_to(destination) not in runtime:
                raise SystemExit(f"Review unexpected file before publishing: {path}")
    for relative in sorted(runtime):
        src, dst = source / relative, destination / relative
        if src.is_symlink():
            raise SystemExit(f"Unexpected link in shared runtime: {src}")
        if dst.is_file() and dst.read_bytes() == src.read_bytes():
            continue
        if check:
            raise SystemExit(f"Out of sync: {relative}")
        dst.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(src, dst)
        print(f"Updated {relative}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="Compare without writing")
    root = Path(__file__).resolve().parents[1]
    sync(root.parent / "2a-shared", root / ".coolify/2a-shared", check=parser.parse_args().check)
