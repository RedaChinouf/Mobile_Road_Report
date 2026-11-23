// Run once after `flutter create`:  dart run tool/patch_android.dart
// Adds permissions, the OAuth / password-reset deep link and the app label.
import 'dart:io';

void main() {
  final file = File('android/app/src/main/AndroidManifest.xml');
  if (!file.existsSync()) {
    stderr.writeln('android/ not found. Run: flutter create . --platforms=android --org com.roadalert --project-name roadalert');
    exit(1);
  }
  var xml = file.readAsStringSync();
  if (xml.contains('io.supabase.roadalert')) {
    stdout.writeln('AndroidManifest.xml already patched.');
    return;
  }

  const permissions = '''
    <uses-permission android:name="android.permission.INTERNET"/>
    <uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/>
    <uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION"/>
''';
  xml = xml.replaceFirst('<application', '$permissions    <application');

  const intentFilter = '''
            <intent-filter>
                <action android:name="android.intent.action.VIEW"/>
                <category android:name="android.intent.category.DEFAULT"/>
                <category android:name="android.intent.category.BROWSABLE"/>
                <data android:scheme="io.supabase.roadalert" android:host="login-callback"/>
            </intent-filter>
''';
  final activityEnd = xml.indexOf('</activity>');
  if (activityEnd == -1) {
    stderr.writeln('Could not find </activity> in the manifest.');
    exit(1);
  }
  xml = xml.replaceRange(activityEnd, activityEnd, intentFilter);
  xml = xml.replaceFirstMapped(RegExp(r'android:label="[^"]*"'), (_) => 'android:label="RoadAlert"');

  file.writeAsStringSync(xml);
  stdout.writeln('AndroidManifest.xml patched.');
}
