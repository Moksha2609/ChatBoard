#!/usr/bin/env bash
set -euo pipefail
flutter create --no-pub --platforms=android --org com.example --project-name chatboard .
python3 - <<'PY'
from pathlib import Path
manifest = Path('android/app/src/main/AndroidManifest.xml')
s = manifest.read_text()
if 'android.permission.INTERNET' not in s:
    end = s.index('>') + 1
    s = s[:end] + '\n    <uses-permission android:name="android.permission.INTERNET" />' + s[end:]
    manifest.write_text(s)
debug = Path('android/app/src/debug/AndroidManifest.xml')
s = debug.read_text()
if 'usesCleartextTraffic' not in s:
    s = s.replace('</manifest>', '    <application android:usesCleartextTraffic="true" />\n</manifest>')
    debug.write_text(s)
p = Path('test/widget_test.dart')
if p.exists(): p.unlink()
PY
flutter pub get
printf '\nAndroid scaffold ready. Run flutterfire configure --platforms=android for production.\n'
