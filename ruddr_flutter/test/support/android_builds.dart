import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// The Android app's build for Google Play (A377): android/upload_key.sh,
// which makes the upload key, and the key read as keytool reads it. Each
// runs in a scratch home, never yours, so neither your upload key nor your
// Firebase json is ever read or made.

/// What a program run gave: its exit code, and its stdout and stderr
/// together.
typedef Ran = ({int exit, String output});

/// Runs android/upload_key.sh with [arguments], with [home] as its home,
/// RUDDR_UPLOAD_KEY as [named] when it names one, and nothing else of this
/// run's environment but its PATH.
Future<Ran> runUploadKey({
  required String home,
  required List<String> arguments,
  required String? named,
}) async {
  final ran = await Process.run(
    'android/upload_key.sh',
    arguments,
    environment: {
      'HOME': home,
      'PATH': Platform.environment['PATH']!,
      'RUDDR_UPLOAD_KEY': ?named,
    },
    includeParentEnvironment: false,
  );
  return (exit: ran.exitCode, output: '${ran.stdout}${ran.stderr}');
}

/// The `name=value` lines of the .properties file at [path].
Map<String, String> propertiesOf(String path) => {
  for (final line in File(path).readAsLinesSync())
    if (line.indexOf('=') case final at when at > 0)
      line.substring(0, at): line.substring(at + 1),
};

/// What `keytool -list` says of the keystore [key], opened with the store
/// password and alias of its .properties beside it, the password passed
/// through keytool's environment, as android/upload_key.sh passes it.
Future<Ran> listedKey(String key) async {
  final properties = propertiesOf(
    '${key.substring(0, key.length - '.jks'.length)}.properties',
  );
  final ran = await Process.run(
    'keytool',
    [
      '-list',
      '-keystore',
      key,
      '-alias',
      properties['keyAlias']!,
      '-storepass:env',
      'UPLOAD_KEY_PASSWORD',
    ],
    environment: {'UPLOAD_KEY_PASSWORD': properties['storePassword']!},
  );
  return (exit: ran.exitCode, output: '${ran.stdout}${ran.stderr}');
}

/// The SHA-256 digest of the certificate in the keystore [key], in
/// lowercase hex with no colons, as apksigner writes one: [listedKey]'s
/// fingerprint.
Future<String> certificateOf(String key) async {
  final listed = await listedKey(key);
  return _digestIn(listed.output, 'Certificate fingerprint (SHA-256): ');
}

/// [action], run by the first test of its group that sets up with it and
/// shared by the rest, which only read what it did: a setUpAll for an action
/// longer than the 12 minutes test_api gives every setUpAll, whatever the
/// file's timeout (`Declarer._timeout`), as a cold Gradle build on a loaded
/// machine is (A377). It runs under its first test's timeout instead. One
/// that fails fails each test that sets up with it, with its error.
Future<void> Function() once(Future<void> Function() action) {
  Future<void>? done;
  return () => done ??= action();
}

/// What a build gave: the build's own run, and where its [buildAndroid]
/// artifact was copied, or null when it built none.
typedef Built = ({Ran ran, String? artifact});

/// Builds this package's Android app with `flutter build` and [arguments],
/// as `apk --release`, for arm64 alone, with RUDDR_UPLOAD_KEY naming
/// [uploadKey] and RUDDR_GOOGLE_SERVICES [googleServices], each there or
/// not, so never your own, and Gradle and Kotlin's compiler with no daemon
/// left behind. Its [artifact], as `build/app/outputs/...`, is removed
/// before the build, and copied into [into] when the build made it.
///
/// The build is stopped with all it started once the test that started it
/// ends ([stopTree]), so one cut off by its test's timeout never builds on
/// beside the next in the same checkout.
Future<Built> buildAndroid(
  List<String> arguments, {
  required String uploadKey,
  required String googleServices,
  required String artifact,
  required String into,
}) async {
  final made = File(artifact);
  if (made.existsSync()) made.deleteSync();
  final flutter = switch (Platform.environment['FLUTTER_ROOT']) {
    final root? => '$root/bin/flutter',
    null => 'flutter',
  };
  final build = await Process.start(
    flutter,
    ['build', ...arguments, '--target-platform', 'android-arm64'],
    environment: {
      'RUDDR_UPLOAD_KEY': uploadKey,
      'RUDDR_GOOGLE_SERVICES': googleServices,
      'GRADLE_OPTS': '-Dorg.gradle.daemon=false',
      'ORG_GRADLE_PROJECT_kotlin.compiler.execution.strategy': 'in-process',
    },
  );
  addTearDown(() => stopTree(build.pid));
  final output = StringBuffer();
  final read = [
    build.stdout.transform(utf8.decoder).forEach(output.write),
    build.stderr.transform(utf8.decoder).forEach(output.write),
  ];
  final exit = await build.exitCode;
  await Future.wait(read);
  String? copy;
  if (made.existsSync()) {
    copy = '$into/${made.uri.pathSegments.last}';
    made.copySync(copy);
  }
  return (ran: (exit: exit, output: '$output'), artifact: copy);
}

/// Stops the process [root] and every process under it, by their pids: each
/// is held first, so none starts another as the rest go, then killed.
/// Completes once none of them runs. One already gone is passed over.
Future<void> stopTree(int root) async {
  final held = <int>{};
  for (var round = 0; round < 3; round++) {
    final more = _treeOf(root, _processes()).difference(held);
    if (more.isEmpty) break;
    for (final pid in more) {
      Process.killPid(pid, ProcessSignal.sigstop);
    }
    held.addAll(more);
  }
  for (final pid in held) {
    Process.killPid(pid, ProcessSignal.sigkill);
  }
  while (held.any(_runningIn(_processes()))) {
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}

/// Whether the process [pid] runs: it's there, and not a zombie whose
/// parent hasn't read its end yet.
bool isRunning(int pid) => _runningIn(_processes())(pid);

/// Whether a pid runs among [processes]: there, and no zombie.
bool Function(int pid) _runningIn(Map<int, _Listed> processes) =>
    (pid) => switch (processes[pid]) {
      final listed? => !listed.zombie,
      null => false,
    };

/// A process as `ps` lists it: its parent's pid, and whether it's a zombie.
typedef _Listed = ({int parent, bool zombie});

/// Every process this machine runs, by its pid, as `ps` lists them, on
/// Linux and macOS alike, which has no `/proc` (A377).
Map<int, _Listed> _processes() {
  final listed = Process.runSync('ps', ['-A', '-o', 'pid=,ppid=,stat=']);
  if (listed.exitCode != 0) {
    throw StateError('ps listed no processes: ${listed.stderr}');
  }
  return {
    for (final line in (listed.stdout as String).split('\n'))
      if (line.trim().split(RegExp(r'\s+')) case [
        final pid,
        final parent,
        final state,
        ...,
      ])
        int.parse(pid): (
          parent: int.parse(parent),
          zombie: state.startsWith('Z'),
        ),
  };
}

/// [root] and the pids of the processes under it among [processes]: none
/// when [root] doesn't run.
Set<int> _treeOf(int root, Map<int, _Listed> processes) {
  if (!_runningIn(processes)(root)) return {};
  final children = <int, List<int>>{};
  for (final MapEntry(key: pid, value: listed) in processes.entries) {
    (children[listed.parent] ??= []).add(pid);
  }
  final tree = <int>{root};
  final queue = [root];
  while (queue.isNotEmpty) {
    for (final child in children[queue.removeLast()] ?? const <int>[]) {
      if (tree.add(child)) queue.add(child);
    }
  }
  return tree;
}

/// Copies into [to] what Flutter reads of this package's Android project
/// before a build: its pubspec, Gradle files and manifest, so the copy holds
/// no APK.
void copyAndroidProject({required String to}) {
  for (final path in const [
    'pubspec.yaml',
    'android/settings.gradle.kts',
    'android/build.gradle.kts',
    'android/app/build.gradle.kts',
    'android/app/src/main/AndroidManifest.xml',
  ]) {
    final copy = File('$to/$path');
    copy.parent.createSync(recursive: true);
    File(path).copySync(copy.path);
  }
}

/// The app's id that Flutter's own tool takes for the Android [project]
/// before any build, as an integration test stops and uninstalls it as it
/// ends (A329): read by this SDK's flutter_tools, through a probe written
/// in [scratch], its last line `id: <id>`.
Future<Ran> idBeforeABuild({
  required String project,
  required String scratch,
}) async {
  final probe = File('$scratch/probe.dart')..writeAsStringSync(_idProbe);
  final root =
      Platform.environment['FLUTTER_ROOT'] ??
      (throw StateError('FLUTTER_ROOT names no Flutter'));
  final ran = await Process.run('$root/bin/cache/dart-sdk/bin/dart', [
    '--packages=$root/packages/flutter_tools/.dart_tool/package_config.json',
    probe.path,
    project,
  ]);
  return (exit: ran.exitCode, output: '${ran.stdout}${ran.stderr}');
}

/// Prints the id flutter_tools' AndroidApk takes for the project in its
/// one argument, as `id: <id>`.
const _idProbe = """
import 'package:flutter_tools/src/android/application_package.dart';
import 'package:flutter_tools/src/build_info.dart';
import 'package:flutter_tools/src/context_runner.dart';
import 'package:flutter_tools/src/globals.dart' as globals;
import 'package:flutter_tools/src/project.dart';

Future<void> main(List<String> arguments) => runInContext(() async {
  final project = FlutterProject.fromDirectory(
    globals.fs.directory(arguments.single),
  );
  final apk = await AndroidApk.fromAndroidProject(
    project.android,
    androidSdk: null,
    processManager: globals.processManager,
    userMessages: globals.userMessages,
    processUtils: globals.processUtils,
    logger: globals.logger,
    fileSystem: globals.fs,
    buildInfo: BuildInfo.debug,
  );
  print('id: \${apk?.id}');
});
""";

/// The SDK's build tool [name], as aapt2 or apksigner, from the newest
/// build-tools of the SDK ANDROID_HOME names.
String _buildTool(String name) {
  final sdk =
      Platform.environment['ANDROID_HOME'] ??
      (throw StateError('ANDROID_HOME names no Android SDK'));
  final versions = [
    for (final folder in Directory('$sdk/build-tools').listSync())
      folder.uri.pathSegments.where((part) => part.isNotEmpty).last,
  ]..sort(_byVersion);
  return '$sdk/build-tools/${versions.last}/$name';
}

int _byVersion(String a, String b) {
  final left = a.split('.').map(int.tryParse).toList();
  final right = b.split('.').map(int.tryParse).toList();
  for (var at = 0; at < left.length && at < right.length; at++) {
    final order = (left[at] ?? -1).compareTo(right[at] ?? -1);
    if (order != 0) return order;
  }
  return left.length.compareTo(right.length);
}

Future<String> _run(String program, List<String> arguments) async {
  final ran = await Process.run(program, arguments);
  if (ran.exitCode != 0) {
    throw StateError('$program ${arguments.join(' ')}: ${ran.stderr}');
  }
  return '${ran.stdout}';
}

/// The id of the APK at [apk], as aapt2 reads its manifest.
Future<String> idOf(String apk) async {
  final badging = await _run(_buildTool('aapt2'), ['dump', 'badging', apk]);
  return RegExp(r"^package: name='([^']+)'").firstMatch(badging)![1]!;
}

/// Who signed the APK at [apk], as `apksigner verify --print-certs` names
/// its one signer: its certificate's DN, and its SHA-256 digest.
typedef Signer = ({String dn, String sha256});

/// [Signer] of the APK at [apk].
Future<Signer> signerOf(String apk) async {
  final certs = await _run(_buildTool('apksigner'), [
    'verify',
    '--print-certs',
    apk,
  ]);
  return (
    dn: RegExp(
      r'^Signer #1 certificate DN: (.*)$',
      multiLine: true,
    ).firstMatch(certs)![1]!,
    sha256: _digestIn(certs, 'Signer #1 certificate SHA-256 digest: '),
  );
}

/// The SHA-256 digest of the certificate that signed the bundle at [aab],
/// as `keytool -printcert -jarfile` reads it.
Future<String> bundleSignerOf(String aab) async => _digestIn(
  await _run('keytool', ['-printcert', '-jarfile', aab]),
  'SHA256: ',
);

/// The digest after [label] in [text], in lowercase hex with no colons.
String _digestIn(String text, String label) {
  final at = text.indexOf(label);
  if (at < 0) throw StateError('no "$label" in: $text');
  final line = text.substring(at + label.length).split('\n').first;
  return line.trim().replaceAll(':', '').toLowerCase();
}

/// The Firebase resources the APK at [apk] holds, by name, of the four a
/// google-services.json gives: as `aapt2 dump resources` writes each, a
/// string's line, then its value's.
Future<Map<String, String>> firebaseOf(String apk) async {
  const names = {
    'google_app_id',
    'google_api_key',
    'gcm_defaultSenderId',
    'project_id',
  };
  final lines = (await _run(_buildTool('aapt2'), [
    'dump',
    'resources',
    apk,
  ])).split('\n');
  final string = RegExp(r'^\s*resource 0x[0-9a-f]+ string/(\w+)');
  final value = RegExp(r'^\s*\(\) "(.*)"$');
  final found = <String, String>{};
  for (var at = 0; at + 1 < lines.length; at++) {
    final name = string.firstMatch(lines[at])?[1];
    final text = value.firstMatch(lines[at + 1])?[1];
    if (name != null && names.contains(name) && text != null) {
      found[name] = text;
    }
  }
  return found;
}
