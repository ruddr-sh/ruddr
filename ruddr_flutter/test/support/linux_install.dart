import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'programs.dart';

// Linux's install.sh as the tests run it (S585): the script itself, with a
// scratch home and a clean environment, on releases packed as release.sh
// packs one, signed by a key of the test's own.

/// The name of a release's archive, which never changes.
const releaseArchive = 'Ruddr-linux-x64.tar.gz';

/// A stand-in for the app's program, which writes `opened` in the home it's
/// opened from.
const opensInHome = '#!/bin/sh\necho opened > opened\n';

/// One home on one Linux, and the releases it's given, in a scratch folder
/// gone after the test.
final class LinuxHome {
  LinuxHome._(this.root);

  /// A home with nothing in it, on a Linux with systemd.
  static Future<LinuxHome> make() async {
    final root = await Directory.systemTemp.createTemp('linux-install.');
    addTearDown(() => root.delete(recursive: true));
    final linux = LinuxHome._(root.path);
    for (final folder in [
      'home',
      'releases',
      'bin',
      'system/run/systemd/system',
    ]) {
      await Directory('${linux.root}/$folder').create(recursive: true);
    }
    for (final key in ['ours', 'theirs']) {
      await _ran('openssl', [
        ...['ecparam', '-name', 'prime256v1', '-genkey', '-noout'],
        ...['-out', '${linux.root}/$key.pem'],
      ]);
    }
    await _ran('openssl', [
      ...['pkey', '-in', '${linux.root}/ours.pem', '-pubout'],
      ...['-out', '${linux.root}/ours.pub'],
    ]);
    return linux;
  }

  final String root;

  String get home => '$root/home';

  /// Where the script puts the app, as a home with no `XDG_DATA_HOME` has
  /// it.
  String get app => '$home/.local/share/ruddr-app';

  /// The app's entry among the home's apps.
  File get entry =>
      File('$home/.local/share/applications/sh.ruddr.app.desktop');

  /// Where the releases' files are.
  String get releases => '$root/releases';

  /// Puts out [build], its number [number], as the newest release: each
  /// of its files says which build it is, but [program], the app's own. It's
  /// signed by our key, or by [signedBy]'s. It carries the WebKit
  /// [webKit], by its folder's name, when given.
  Future<void> release(
    String build, {
    required int number,
    String program = opensInHome,
    String signedBy = 'ours',
    String? webKit,
  }) async {
    final packed = await Directory(
      '$root/packed/ruddr',
    ).create(recursive: true);
    Future<void> write(String path, String text) async {
      final file = File('${packed.path}/$path');
      await file.parent.create(recursive: true);
      await file.writeAsString(text);
    }

    await write('ruddr', program);
    await _ran('chmod', ['755', '${packed.path}/ruddr']);
    await write('lib/libapp.so', build);
    await write('data/flutter_assets/version.json', '{}');
    await write('server/ruddr.tar.gz', build);
    if (webKit != null) {
      await write('$webKit/libWPEWebKit-2.0.so.1', build);
      await Link('${packed.path}/webkit').create(webKit);
    }
    await write('ruddr.png', build);
    await write('ruddr.number', '$number\n');
    await write('ruddr.build', '$build\n');
    await File('linux/install.sh').copy('${packed.path}/install.sh');
    final archive = '$releases/$releaseArchive';
    await _ran('tar', ['-czf', archive, '-C', '$root/packed', 'ruddr']);
    await _ran('openssl', [
      ...['dgst', '-sha256', '-sign', '$root/$signedBy.pem'],
      ...['-out', '$archive.sig', archive],
    ]);
    await File('$releases/latest.json').writeAsString(
      '{"version": "1.0.$number", "build": "$build", '
      '"buildNumber": $number, "changes": []}\n',
    );
    await packed.parent.delete(recursive: true);
  }

  /// Puts a stand-in for the tool [name] before the machine's own.
  Future<void> stand(String name, String script) async {
    await File('$root/bin/$name').writeAsString('#!/bin/sh\n$script\n');
    await _ran('chmod', ['755', '$root/bin/$name']);
  }

  /// Leaves this Linux with [tools] alone, of the machine's own.
  Future<void> onlyWith(List<String> tools) async {
    _path = '$root/bin';
    for (final tool in tools) {
      final found = await _ran('sh', ['-c', 'command -v $tool']);
      await Link('$root/bin/$tool').create(found.stdout.toString().trim());
    }
  }

  String? _path;

  /// What the script runs with, over nothing of this machine's own: on
  /// [desktop], a display; its files from [from], else this home's
  /// releases; and [dataHome] as its `XDG_DATA_HOME`, when given.
  Map<String, String> environment({
    bool desktop = false,
    String? from,
    String? dataHome,
  }) => {
    'HOME': home,
    'PATH': _path ?? '$root/bin:/usr/bin:/bin',
    'RUDDR_RELEASES': from ?? 'file://$releases',
    'RUDDR_RELEASE_KEY': '$root/ours.pub',
    'INSTALL_ROOT': '$root/system',
    if (desktop) 'DISPLAY': ':none',
    'XDG_DATA_HOME': ?dataHome,
  };

  /// Runs the command as ruddr.sh gives it, the script piped into `sh`,
  /// with [arguments], and gives what it said once whatever it opened ended
  /// too: that holds this run's output open, as descriptor 8.
  Future<ProcessResult> install({
    List<String> arguments = const [],
    bool desktop = false,
    String? from,
    String? dataHome,
  }) => runProgram(
    '/bin/sh',
    [
      ...['-c', r'exec 8>&1; script=$1; shift; /bin/sh -s -- "$@" < "$script"'],
      ...['sh', File('linux/install.sh').absolute.path, ...arguments],
    ],
    environment: environment(desktop: desktop, from: from, dataHome: dataHome),
    includeParentEnvironment: false,
  );

  /// Runs the script the app holds as the app runs it, its files from [from],
  /// else this home's releases.
  Future<ProcessResult> update({String? from}) => runProgram(
    '/bin/sh',
    ['$app/install.sh', '--update'],
    environment: environment(from: from),
    includeParentEnvironment: false,
  );

  /// Has the app installed run, until it's killed or the test ends: a program
  /// of its own, so the one that runs is the app's file: a shell, which runs
  /// under any name, where Ubuntu 26.04's sleep, all of its tools in one file,
  /// knows itself by no other. It waits for a line that never comes, once it
  /// says that it runs.
  Future<Process> runs() async {
    File('/bin/sh').copySync('$app/ruddr');
    final running = await Process.start('$app/ruddr', [
      '-c',
      'echo runs; read line',
    ]);
    addTearDown(() async {
      running.kill();
      await running.exitCode.timeout(const Duration(seconds: 10));
    });
    // Fails where it ended instead, saying nothing.
    await running.stdout.first.timeout(const Duration(seconds: 10));
    return running;
  }

  /// The build each of the app's files says it is, by its path; none for
  /// one that's missing.
  Map<String, String?> get builds => {
    for (final path in [
      'lib/libapp.so',
      'server/ruddr.tar.gz',
      'ruddr.png',
      'ruddr.build',
    ])
      path: textIn('$app/$path'),
  };

  /// The build that brought each WebKit the app's folder holds, by its name.
  Map<String, String?> get webKits => {
    for (final entry in Directory(app).listSync(followLinks: false))
      if (entry.path.split('/').last case final name
          when name.startsWith('webkit-'))
        name: textIn('${entry.path}/libWPEWebKit-2.0.so.1'),
  };

  /// What the app's folder holds that isn't the app's: what a run left.
  List<String> get left => [
    for (final entry in Directory(app).listSync())
      if (entry.path.split('/').last case final name when name.startsWith('.'))
        name.replaceFirst(RegExp(r'\.[A-Za-z0-9]{6}$'), ''),
  ];
}

/// Each of the app's files saying it is [build], as [LinuxHome.builds] has
/// a whole version.
Map<String, String> whole(String build) => {
  'lib/libapp.so': build,
  'server/ruddr.tar.gz': build,
  'ruddr.png': build,
  'ruddr.build': build,
};

/// The text of the file at [path], without its line end; none without one.
String? textIn(String path) {
  final file = File(path);
  return file.existsSync() ? file.readAsStringSync().trim() : null;
}

Future<ProcessResult> _ran(String executable, List<String> arguments) async {
  final ran = await runProgram(executable, arguments);
  if (ran.exitCode != 0) {
    throw StateError('$executable $arguments: ${ran.stderr}');
  }
  return ran;
}
