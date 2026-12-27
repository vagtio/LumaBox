#!/bin/bash
# Build & package the trimmed, rebranded LumaBox macOS app (Command Line Tools, no Xcode).
# Template bundle: the installed app (keeps JavaHost for spider.jar; Node/Python hosts become
# an optional payload installed on demand; Aether/widgets/extras are dropped).
set -euo pipefail
cd "$(dirname "$0")/.."
SDK="${SDK:-/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk}"
SOURCE_APP="${SOURCE_APP:-/Applications/LumaBox.app}"
APP="${APP:-$PWD/build/LumaBox.app}"
JDK_HOME="${JDK_HOME:-${JAVA_HOME:-$(/usr/libexec/java_home -v 21 2>/dev/null || true)}}"
if [ -z "$JDK_HOME" ] || [ ! -x "$JDK_HOME/bin/jlink" ]; then
  JDK_HOME="$(ls -d "$HOME/.local/share/mise/installs/java"/21* 2>/dev/null | head -1 || true)"
fi

swift build -c release --product LumaBox --sdk "$SDK" -Xswiftc -Osize -Xlinker -dead_strip -Xlinker -no_exported_symbols
# The CLT build stamps SDK 15.0 in LC_BUILD_VERSION; macOS 27 then runs AppKit/SwiftUI in an old
# compatibility mode (sidebar hit-testing off by a row, NSImage symbol assertion). Stamp 27.3.
vtool -set-build-version macos 15.0 27.3 -replace -output /tmp/LumaBox-bin .build/release/LumaBox
strip -S -x /tmp/LumaBox-bin
rm -rf "$APP/Contents/MacOS/LumaBox-macOS" "$APP/Contents/MacOS/TVBox-macOS"
cp /tmp/LumaBox-bin "$APP/Contents/MacOS/LumaBox"
chmod +x "$APP/Contents/MacOS/LumaBox"

# Rebrand Info.plist, drop Sparkle keys, unused usage strings and the old localized names.
python3 - "$APP/Contents/Info.plist" <<'PY'
import plistlib, sys
path = sys.argv[1]
with open(path, 'rb') as f:
    info = plistlib.load(f)
for key in list(info):
    if key.startswith('SU'):
        info.pop(key, None)
for key in ['CFBundleIconName', 'NSPhotoLibraryAddUsageDescription', 'NSFaceIDUsageDescription',
            'NSMicrophoneUsageDescription', 'NSSpeechRecognitionUsageDescription']:
    info.pop(key, None)
info['CFBundleIdentifier'] = 'com.lumabox.macos'
info['CFBundleDisplayName'] = 'LumaBox'
info['CFBundleName'] = 'LumaBox'
info['CFBundleExecutable'] = 'LumaBox'
info['CFBundleIconFile'] = 'AppIcon'
info['CFBundleShortVersionString'] = '1.0'
info['CFBundleVersion'] = '1'
info['NSLocalNetworkUsageDescription'] = 'Connect to local media servers and subscriptions you configure.'
with open(path, 'wb') as f:
    plistlib.dump(info, f)
PY

# Prune optional runtimes / extras from the template (Node 141M, Python 83M, Aether 25M)
rm -rf "$APP/Contents/Resources/ScriptHost" "$APP/Contents/Resources/PythonHost" "$APP/Contents/Frameworks" \
       "$APP/Contents/Resources/releases.json" "$APP/Contents/Resources/turntable.glb" \
       "$APP/Contents/Resources/turntable-walnut.glb" "$APP/Contents/Resources/Metadata.appintents" \
       "$APP/Contents/Resources/runtime-probe.jar" "$APP/Contents/_CodeSignature"
rm -f "$APP/"$'Icon\r'

# Compressed host payloads for the optional on-demand JavaScript/Python runtimes (interpreters excluded)
if [ -d "$SOURCE_APP/Contents/Resources/ScriptHost" ] && [ -d "$SOURCE_APP/Contents/Resources/PythonHost" ]; then
  PAYLOAD="$(mktemp -d)"
  mkdir -p "$PAYLOAD/ScriptHost" "$PAYLOAD/PythonHost"
  cp "$SOURCE_APP/Contents/Resources/ScriptHost/host.mjs" "$SOURCE_APP/Contents/Resources/ScriptHost/LICENSE.assets" "$SOURCE_APP/Contents/Resources/ScriptHost/spider.sb" "$PAYLOAD/ScriptHost/"
  cp -R "$SOURCE_APP/Contents/Resources/ScriptHost/assets" "$PAYLOAD/ScriptHost/"
  cp "$SOURCE_APP/Contents/Resources/PythonHost/host.py" "$SOURCE_APP/Contents/Resources/PythonHost/cancellation.py" "$SOURCE_APP/Contents/Resources/PythonHost/spider.sb" "$PAYLOAD/PythonHost/"
  cp -R "$SOURCE_APP/Contents/Resources/PythonHost/base" "$SOURCE_APP/Contents/Resources/PythonHost/site-packages" "$PAYLOAD/PythonHost/"
  rm -f "$APP/Contents/Resources/RuntimePayloads.tar.gz"
  XZ_OPT=-9e tar -cJf "$APP/Contents/Resources/RuntimePayloads.tar.xz" -C "$PAYLOAD" ScriptHost PythonHost
  rm -rf "$PAYLOAD"
else
  echo "source LumaBox.app not found; re-optimizing existing RuntimePayloads.tar.xz" >&2
fi

# Prune tests/headers/metadata from the runtime payload and strip unused debug symbols from its Mach-O modules.
if [ -f "$APP/Contents/Resources/RuntimePayloads.tar.xz" ]; then
  PAYLOAD="$(mktemp -d)"
  tar -xJf "$APP/Contents/Resources/RuntimePayloads.tar.xz" -C "$PAYLOAD"
  # Always package this checkout's host scripts: the template app may carry an older copy.
  if [ -f Runtime/PythonHost/host.py ]; then cp Runtime/PythonHost/host.py "$PAYLOAD/PythonHost/host.py"; fi
  if [ -f Runtime/PythonHost/cancellation.py ]; then cp Runtime/PythonHost/cancellation.py "$PAYLOAD/PythonHost/cancellation.py"; fi
  if [ -d Runtime/PythonHost/base ]; then
    mkdir -p "$PAYLOAD/PythonHost/base"
    cp -R Runtime/PythonHost/base/. "$PAYLOAD/PythonHost/base/"
  fi
  if [ -f Runtime/sandbox/spider.sb ]; then
    cp Runtime/sandbox/spider.sb "$PAYLOAD/PythonHost/spider.sb"
    cp Runtime/sandbox/spider.sb "$PAYLOAD/ScriptHost/spider.sb"
  fi
  if [ -f Runtime/ScriptHost/host.mjs ]; then cp Runtime/ScriptHost/host.mjs "$PAYLOAD/ScriptHost/host.mjs"; fi
  find "$PAYLOAD" -name __pycache__ -type d -prune -exec rm -rf {} +
  find "$PAYLOAD" -name '*.dist-info' -type d -prune -exec rm -rf {} +
  rm -rf "$PAYLOAD/PythonHost/site-packages/Crypto/SelfTest" \
         "$PAYLOAD/PythonHost/site-packages/certifi/tests" \
         "$PAYLOAD/PythonHost/site-packages/lxml/includes"
  find "$PAYLOAD/PythonHost/site-packages" -type f \( -name '*.pyx' -o -name '*.pxd' -o -name '*.pxi' -o -name '*.pyi' \) -delete
  find "$PAYLOAD/PythonHost/site-packages" -type d \( -name tests -o -name testing \) -prune -exec rm -rf {} +
  while IFS= read -r -d '' f; do
    if file "$f" | grep -q 'Mach-O'; then
      strip -S -x "$f" 2>/dev/null || true
      codesign --force --sign - "$f" >/dev/null 2>&1 || true
    fi
  done < <(find "$PAYLOAD/PythonHost/site-packages" -name '*.so' -type f -print0)
  rm -f "$APP/Contents/Resources/RuntimePayloads.tar.xz"
  XZ_OPT=-9e tar -cJf "$APP/Contents/Resources/RuntimePayloads.tar.xz" -C "$PAYLOAD" ScriptHost PythonHost
  rm -rf "$PAYLOAD"
fi

# Pick up the Java host built by Scripts/build-java-host.sh (new host.jar and dependency jars).
if [ -f build/JavaHost/host.jar ] && [ -d build/JavaHost/lib ]; then
  mkdir -p "$APP/Contents/Resources/JavaHost/lib"
  cp build/JavaHost/host.jar "$APP/Contents/Resources/JavaHost/host.jar"
  for library in build/JavaHost/lib/*.jar; do cp "$library" "$APP/Contents/Resources/JavaHost/lib/$(basename "$library")"; done
  for stale in "$APP/Contents/Resources/JavaHost/lib"/*.jar; do
    [ -e "$stale" ] && [ ! -e "build/JavaHost/lib/$(basename "$stale")" ] && rm -f "$stale"
  done
fi
# Shrink the JRE for JavaHost with jlink (75M -> ~38M): no java.desktop (no GUI in the host).
if [ -x "$JDK_HOME/bin/jlink" ]; then
  JRE="$(mktemp -d)"
  COMPRESS=zip-6
  if "$JDK_HOME/bin/jlink" --add-modules java.base --compress=zip-9 --output "$JRE/probe" >/dev/null 2>&1; then COMPRESS=zip-9; fi
  rm -rf "$JRE/probe"
  "$JDK_HOME/bin/jlink" --add-modules java.base,java.xml,java.logging,java.management,jdk.charsets,jdk.crypto.ec,jdk.httpserver,jdk.unsupported \
    --compress="$COMPRESS" --no-header-files --no-man-pages --strip-debug --output "$JRE/jre" >/dev/null
  rm -rf "$APP/Contents/Resources/JavaHost/jre"
  cp -R "$JRE/jre" "$APP/Contents/Resources/JavaHost/jre"
  rm -rf "$JRE" "$APP/Contents/Resources/JavaHost/jre/legal" \
    "$APP/Contents/Resources/JavaHost/jre/bin/keytool" "$APP/Contents/Resources/JavaHost/jre/bin/jwebserver" \
    "$APP/Contents/Resources/JavaHost/jre/lib/jrt-fs.jar"
fi

# Strip debug symbols from the JRE's dylibs and launchers (ad-hoc signed again below).
if [ -d "$APP/Contents/Resources/JavaHost/jre" ]; then
  while IFS= read -r -d '' f; do
    strip -S -x "$f" 2>/dev/null || true
    codesign --force --sign - "$f" >/dev/null 2>&1 || true
  done < <(find "$APP/Contents/Resources/JavaHost/jre" -type f \( -name '*.dylib' -o -name java -o -name keytool \) -print0)
fi

# Slim the JavaHost libraries: keep only macOS arm64 natives (or darwin fat libs) and android.jar classes;
# drop jars only needed by removed features (BouncyCastle, SMB/WebDAV cloud files, unused Kotlin serialization).
python3 - "$APP/Contents/Resources/JavaHost/lib" "$APP/Contents/Resources/JavaHost/host.jar" <<'PY'
import os, sys, zipfile
root, host = sys.argv[1], sys.argv[2]
with zipfile.ZipFile(host) as z:
    host_needs_bc = any(b'org/bouncycastle' in z.read(i) for i in z.infolist() if i.filename.endswith('.class'))
DEAD_PREFIXES = (
    'smbj-', 'asn-one-', 'sardine-android-', 'simple-xml-', 'xmlParserAPIs-', 'xpp3-',
    'kotlinx-coroutines-core-jvm-', 'kotlinx-serialization-', 'baksmali-', 'jcommander-', 'demumble-',
)
if not host_needs_bc:
    DEAD_PREFIXES += ('bcprov-jdk18on-',)
def dead(name):
    return name.endswith('.jar') and name.startswith(DEAD_PREFIXES)
def keep(name, jar):
    if name.startswith('META-INF/maven/') or name.startswith('META-INF/versions/'):
        return False
    if name.count('/') == 1 and name.startswith('META-INF/') and name.endswith(('.SF', '.DSA', '.RSA', '.md')):
        return False
    if jar == 'android-4.1.1.4.jar':
        return name.endswith('.class') or name.upper() == 'META-INF/MANIFEST.MF'
    if jar in ('unicorn-1.0.14.jar', 'unidbg-unicorn2-0.9.8.jar'):
        return not name.startswith('natives/') or name.startswith('natives/osx_arm64/')
    if jar == 'keystone-0.9.7.jar':
        return not name.endswith(('.so', '.dll', '.dylib')) or name.startswith('darwin/')
    if jar == 'capstone-3.1.8.jar':
        return not name.endswith(('.so', '.dll', '.dylib')) or name.startswith(('darwin/', 'natives/osx_arm64/'))
    if jar == 'unidbg-android-0.9.8.jar':
        return not (name.startswith('android/sdk19/') or name.startswith('android/sdk23/lib/') or name.startswith('android/lib/armeabi-v7a/'))
    if jar == 'jna-5.10.0.jar':
        if name.startswith('com/sun/jna/') and '/' in name[len('com/sun/jna/'):]:
            plats = ('darwin-aarch64',)
            if name[len('com/sun/jna/'):].split('/')[0] not in plats and name.endswith(('.jnilib', '.dll', '.so', '.a', '.dylib')):
                return False
        return True
    return True
for fn in sorted(os.listdir(root)):
    if not fn.endswith('.jar') or fn == 'host.jar':
        continue
    path = os.path.join(root, fn)
    if dead(fn):
        os.remove(path)
        continue
    temp = path + '.new'
    with zipfile.ZipFile(path) as old, zipfile.ZipFile(temp, 'w', zipfile.ZIP_DEFLATED, compresslevel=9) as new:
        for info in old.infolist():
            if info.is_dir() or not keep(info.filename, fn):
                continue
            new.writestr(info.filename, old.read(info.filename))
    os.replace(temp, path)
PY
python3 Scripts/trim-java-host.py "$APP/Contents/Resources/JavaHost"

# Fresh LumaBoxCore resource bundle (localizations) minus non-watching script assets and unused languages.
BUNDLE_SRC=".build/release/LumaBox_LumaBoxCore.bundle"
rm -rf "$APP/Contents/Resources/LumaBox_LumaBoxCore.bundle"
cp -R "$BUNDLE_SRC" "$APP/Contents/Resources/LumaBox_LumaBoxCore.bundle"
for d in music lx legado venera; do
  rm -rf "$APP/Contents/Resources/LumaBox_LumaBoxCore.bundle/Contents/Resources/ScriptAssets/$d"
done
for loc in ja.lproj ko.lproj; do
  rm -rf "$APP/Contents/Resources/LumaBox_LumaBoxCore.bundle/Contents/Resources/$loc" "$APP/Contents/Resources/$loc"
done
# The app's own UI strings live in LumaBox_LumaBoxCore.bundle; drop old template lproj leftovers.
find "$APP/Contents/Resources" -maxdepth 1 -type d -name '*.lproj' -exec rm -rf {} +
# Binary .strings load faster and take roughly half the space of the text files.
find "$APP/Contents/Resources/LumaBox_LumaBoxCore.bundle" -name '*.strings' -print0 | while IFS= read -r -d '' f; do
  cp "$f" "$f.text"
  plutil -convert binary1 "$f"
  if [ "$(stat -f%z "$f")" -lt "$(stat -f%z "$f.text")" ]; then rm -f "$f.text"; else mv -f "$f.text" "$f"; fi
done

# Thin Assets.car: keep the watching UI's Kubai/menu/sidebar/rating artwork; drop removed features,
# alternate app-icon artwork, vinyl music art and old app-icon renditions.
if [ -f "$APP/Contents/Resources/Assets.car" ]; then
  if /usr/bin/assetutil --preserve-assets-named "$(cat Scripts/lite-assets.txt)" \
      --output "$APP/Contents/Resources/Assets.car.thin" "$APP/Contents/Resources/Assets.car" >/dev/null 2>&1 \
      && [ -s "$APP/Contents/Resources/Assets.car.thin" ]; then
    mv "$APP/Contents/Resources/Assets.car.thin" "$APP/Contents/Resources/Assets.car"
  else
    rm -f "$APP/Contents/Resources/Assets.car.thin"
  fi
fi

# Generate the LumaBox icon purely in code and install both the .icns and the in-app mark artwork.
ICON_DIR="$(mktemp -d)"
swiftc -sdk "$SDK" -O Scripts/make-lite-icon.swift -o "$ICON_DIR/make-icon"
"$ICON_DIR/make-icon" "$ICON_DIR/out"
cp "$ICON_DIR/out/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"
cp "$ICON_DIR/out/AppIconArt.png" "$APP/Contents/Resources/AppIconArt.png"
rm -rf "$ICON_DIR"

codesign --force --deep --sign - "$APP"
xattr -dr com.apple.quarantine "$APP" 2>/dev/null || true
du -sh "$APP"
