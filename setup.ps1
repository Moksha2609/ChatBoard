# Prepare Android platform files for local development.
$ErrorActionPreference = 'Stop'
flutter create --no-pub --platforms=android --org com.example --project-name chatboard .
if ($LASTEXITCODE -ne 0) { throw 'flutter create failed' }

$manifest = 'android/app/src/main/AndroidManifest.xml'
$content = Get-Content $manifest -Raw
if ($content -notmatch 'android.permission.INTERNET') {
  $insert = [Environment]::NewLine + '    <uses-permission android:name="android.permission.INTERNET" />'
  $content = [regex]::Replace($content, '(<manifest[^>]*>)', ('$1' + $insert), 1)
  Set-Content -Path $manifest -Value $content -Encoding UTF8
}

$debugManifest = 'android/app/src/debug/AndroidManifest.xml'
$content = Get-Content $debugManifest -Raw
if ($content -notmatch 'usesCleartextTraffic') {
  $content = $content.Replace('</manifest>', '  <application android:usesCleartextTraffic="true" />' + [Environment]::NewLine + '</manifest>')
  Set-Content -Path $debugManifest -Value $content -Encoding UTF8
}
if (Test-Path 'test/widget_test.dart') { Remove-Item 'test/widget_test.dart' }
flutter pub get
if ($LASTEXITCODE -ne 0) { throw 'flutter pub get failed' }
Write-Host 'Android scaffold ready. Configure Firebase before production use.'
