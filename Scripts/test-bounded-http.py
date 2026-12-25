#!/usr/bin/env python3
"""Run focused production-code tests without building the app or native media libraries."""
from pathlib import Path
import shutil
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]
with tempfile.TemporaryDirectory(prefix="tvcore-focused-") as directory:
    package = Path(directory)
    source = package / "Sources/LumaBoxCore"
    tests = package / "Tests/LumaBoxCoreTests"
    source.mkdir(parents=True)
    tests.mkdir(parents=True)
    (package / "Package.swift").write_text('''// swift-tools-version: 6.0
import PackageDescription
let package = Package(name: "LumaBoxCore", platforms: [.macOS(.v14)], targets: [
    .target(name: "LumaBoxCore"), .testTarget(name: "LumaBoxCoreTests", dependencies: ["LumaBoxCore"])
])
''')
    shutil.copy2(root / "Sources/LumaBoxCore/BoundedHTTPData.swift", source)
    shutil.copy2(root / "Tests/LumaBoxCoreTests/BoundedHTTPDataTests.swift", tests)
    raise SystemExit(subprocess.call(["swift", "test", "--package-path", str(package), "-q"]))
