import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import 'changelog_repo.dart';
import 'changelog_tool.dart';
import 'stand_in_github.dart';

/// A commit and its build's number, which a file was built from, and the
/// version it's of, by the newest of the changes it carries; or, for the
/// Mac's, the release it names, null for one built for none.
typedef Build = (String commit, int number, String? version);

/// What tool/release.sh meets (S586; mechanics only): a checkout of `main`,
/// [repo], with the script and what it runs; GitHub, stood in for; and a
/// scratch folder with Ruddr's key, the Mac's files and what the script
/// makes.
final class ReleaseScene {
  ReleaseScene._(this.folder, this.github, this.head, this._checkout);

  final String folder;
  final StandInGitHub github;

  /// The checkout's one commit, whose `CHANGELOG.md` the test gave.
  final String head;

  final String _checkout;

  /// Ruddr's key, made here, its public half beside it, as `<key>.pub`.
  String get key => '$folder/release.pem';

  /// The key of the Mac's next versions, made here as [key] is, whose public
  /// half the checkout's `Info.plist` holds.
  String get macKey => '$folder/appcast.pem';

  /// The Mac's files.
  String get mac => '$folder/mac';

  /// What tool/ci/release_here.sh and Windows' build leave on a PC of ours.
  String get built => '$folder/built';

  /// Makes a checkout whose one commit holds [changelog].
  static Future<ReleaseScene> make({required String changelog}) async {
    await newChangelogRepo();
    for (final (from, to) in [
      ('release.sh', 'tool/release.sh'),
      ('appcast.sh', 'tool/appcast.sh'),
      (
        '../ruddr_flutter/tool/release_steps.sh',
        'ruddr_flutter/tool/release_steps.sh',
      ),
      ('ci/release_commit.sh', 'tool/ci/release_commit.sh'),
    ]) {
      write(to, await File(from).readAsString());
    }
    (await changelogTool()).forEach(write);
    await _run('chmod', [
      '755',
      '${repo.path}/tool/release.sh',
      '${repo.path}/tool/appcast.sh',
      '${repo.path}/tool/ci/release_commit.sh',
    ]);
    write('CHANGELOG.md', changelog);
    final folder = await Directory.systemTemp.createTemp('release-');
    addTearDown(() => folder.delete(recursive: true));
    write(
      'ruddr_flutter/macos/Runner/Info.plist',
      '<dict>\n\t<key>SUPublicEDKey</key>\n'
          '\t<string>${await _newMacKey('${folder.path}/appcast.pem')}'
          '</string>\n</dict>\n',
    );
    write(
      'ruddr_flutter/macos/Runner.xcodeproj/project.pbxproj',
      '\t\t\t\tMACOSX_DEPLOYMENT_TARGET = 13.0;\n' * 3,
    );
    await commit(at: '2027-01-19T14:20:00Z');
    final scene = ReleaseScene._(
      folder.path,
      await StandInGitHub.make(),
      await headCommit(),
      repo.path,
    );
    await scene.newKey(scene.key);
    return scene;
  }

  /// Makes a key of a Mac's next versions at [path], with its public half
  /// beside it, and returns that half as Sparkle takes it.
  static Future<String> _newMacKey(String path) async {
    await _run('openssl', ['genpkey', '-algorithm', 'ed25519', '-out', path]);
    await _run('openssl', [
      ...['pkey', '-in', path, '-pubout', '-out', '$path.pub'],
    ]);
    final [_, public, ...] = await File('$path.pub').readAsLines();
    // Its last 32 bytes, after what names its kind.
    return base64.encode(base64.decode(public).sublist(12));
  }

  /// Makes another key of a Mac's next versions, at [path].
  Future<void> newMacKey(String path) => _newMacKey(path);

  /// Whether [signature], in base64, is [macKey]'s, on [bytes].
  Future<bool> macSigned(List<int> bytes, {required String signature}) async {
    File('$folder/signed').writeAsBytesSync(bytes);
    File('$folder/signature').writeAsBytesSync(base64.decode(signature));
    final said = await Process.run('openssl', [
      ...['pkeyutl', '-verify', '-pubin', '-inkey', '$macKey.pub', '-rawin'],
      ...['-in', '$folder/signed', '-sigfile', '$folder/signature'],
    ]);
    return said.exitCode == 0;
  }

  /// Makes a key as Ruddr's is made, at [path], with its public half.
  Future<void> newKey(String path) async {
    await _run('openssl', [
      ...['ecparam', '-name', 'prime256v1', '-genkey', '-noout'],
      ...['-out', path],
    ]);
    await _run('openssl', [
      ...['pkey', '-in', path, '-pubout', '-out', '$path.pub'],
    ]);
  }

  /// Keeps what a release is made of: on GitHub, the run [run], a release's,
  /// ended well, with Linux's app from [linux], which checks against
  /// [key] and carries the server from [server], whose one change is [line],
  /// and Windows' package from [windows], named [store], carrying
  /// [windowsServer], that very server unless given; and in [mac], what
  /// macos/release.sh hands out from [onMac].
  Future<void> keep({
    required String run,
    required Build linux,
    required Build server,
    required Build windows,
    required Build onMac,
    String line = 'Draws a map.',
    String store = '12345Atlas.Ruddr',
    String windowsServer = _server,
  }) async {
    github.keepRun(run, title: 'Release', conclusion: 'success');
    await _keepLinux(
      github.artifact(run, 'linux').path,
      linux: linux,
      server: server,
      line: line,
    );
    await _keepWindows(
      github.artifact(run, 'windows').path,
      windows: windows,
      store: store,
      server: windowsServer,
    );
    await _keepMac(onMac);
  }

  /// Keeps what a release is made of as [keep] does, but built on a PC of
  /// ours: Linux's app in [built], and Windows' package from [windows], or
  /// none, each with its sum in [built]'s done.
  Future<void> keepBuilt({
    required Build linux,
    required Build server,
    required Build? windows,
    required Build onMac,
    String store = '12345Atlas.Ruddr',
  }) async {
    Directory('$built/linux').createSync(recursive: true);
    await _keepLinux(
      '$built/linux',
      linux: linux,
      server: server,
      line: 'Draws a map.',
    );
    if (windows != null) {
      Directory('$built/windows').createSync();
      await _keepWindows(
        '$built/windows',
        windows: windows,
        store: store,
        server: _server,
      );
    }
    _write(
      '$built/done',
      await _run('sha256sum', [
        'linux/Ruddr-linux-x64.tar.gz',
        if (windows != null) 'windows/Ruddr.msix',
      ], from: built),
    );
    await _keepMac(onMac);
  }

  Future<void> _keepLinux(
    String kept, {
    required Build linux,
    required Build server,
    required String line,
  }) async {
    final app = '$folder/ruddr';
    _write('$app/ruddr.build', '${linux.$1}\n');
    _write('$app/ruddr.number', '${linux.$2}\n');
    _write(
      '$app/server/changes.json',
      '{"build": "${server.$1}", "buildNumber": ${server.$2}, '
          '"changes": ${_changes(line, version: server.$3)}}\n',
    );
    _write('$app/$_appChanges', _changes('Draws a map.', version: linux.$3));
    _write('$app/server/ruddr.tar.gz', _server);
    _write(
      '$app/install.sh',
      "release_key() {\n  cat << 'KEY'\n"
          '${File('$key.pub').readAsStringSync()}KEY\n}\n',
    );
    await _run('tar', [
      ...['-czf', '$kept/Ruddr-linux-x64.tar.gz', '-C', folder, 'ruddr'],
    ]);
  }

  Future<void> _keepWindows(
    String kept, {
    required Build windows,
    required String store,
    required String server,
  }) async {
    final package = '$folder/package';
    _write('$package/ruddr.build', '${windows.$1}\n');
    _write('$package/ruddr.number', '${windows.$2}\n');
    _write('$package/AppxManifest.xml', '<Identity\n    Name="$store" />\n');
    _write('$package/server/ruddr.tar.gz', server);
    _write(
      '$package/$_appChanges',
      _changes('Draws a map.', version: windows.$3),
    );
    await _run('zip', ['-qr', '$kept/Ruddr.msix', '.'], from: package);
  }

  Future<void> _keepMac(Build onMac) async {
    _write('$mac/Ruddr.dmg', 'the image\n');
    _write('$mac/ruddr.build', '${onMac.$1}\n');
    _write('$mac/ruddr.number', '${onMac.$2}\n');
    if (onMac.$3 case final version?) {
      _write('$mac/ruddr.version', '$version\n');
    }
    _write('$mac/done', await _run('sha256sum', ['Ruddr.dmg'], from: mac));
  }

  /// Runs the first call, on the run [run], the Mac's files, [key] and
  /// [macKey], with [options] besides; signing with [signedBy], or the Mac's
  /// with [macSignedBy], when given.
  Future<ProcessResult> draft({
    required String run,
    List<String> options = const [],
    String? signedBy,
    String? macSignedBy,
  }) => _release([
    ...['--run', run, '--mac', mac, '--key', signedBy ?? key],
    ...['--mac-key', macSignedBy ?? macKey],
    ...options,
    '$folder/out',
  ]);

  /// Runs the first call as [draft] does, on what's [built] in place of a
  /// run, with [options] besides.
  Future<ProcessResult> draftBuilt({List<String> options = const []}) =>
      _release([
        ...['--built', built, '--mac', mac, '--key', key],
        ...['--mac-key', macKey],
        ...options,
        '$folder/out',
      ]);

  /// Runs the second call, for [version].
  Future<ProcessResult> publish(String version) =>
      _release(['--publish', version]);

  /// What the first call left in its folder, sorted.
  List<String> get left => [
    for (final entity in Directory('$folder/out').listSync())
      entity.path.split('/').last,
  ]..sort();

  /// Why the first call made no draft, as its folder's `failed` says; null
  /// when it made one.
  String? get failed {
    final said = File('$folder/out/failed');
    return said.existsSync() ? said.readAsStringSync() : null;
  }

  Future<ProcessResult> _release(List<String> arguments) => Process.run(
    '$_checkout/tool/release.sh',
    arguments,
    environment: {
      'PATH':
          '${github.folder}:${File(Platform.resolvedExecutable).parent.path}'
          ':/usr/bin:/bin',
      'HOME': '$folder/home',
    },
    includeParentEnvironment: false,
  );

  /// Where Linux's app and Windows' hold their changes.
  static const _appChanges = 'data/flutter_assets/assets/changes.json';

  /// One change, [text], of [version], as `tool/changelog.dart bake` writes
  /// them.
  static String _changes(String text, {required String? version}) =>
      '${const JsonEncoder.withIndent('  ').convert([
        {'text': text, 'version': version},
      ])}\n';

  /// The server a release's Linux job built, which both apps carry.
  static const _server = 'the server';

  static void _write(String path, String text) => File(path)
    ..createSync(recursive: true)
    ..writeAsStringSync(text);
}

/// Runs [executable], which has to end well, and returns what it printed.
Future<String> _run(
  String executable,
  List<String> arguments, {
  String? from,
}) async {
  final result = await Process.run(
    executable,
    arguments,
    workingDirectory: from,
  );
  if (result.exitCode != 0) {
    throw StateError('$executable $arguments: ${result.stderr}');
  }
  return result.stdout as String;
}
