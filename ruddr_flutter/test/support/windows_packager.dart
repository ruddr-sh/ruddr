import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'programs.dart';

/// `windows/package.sh` on this machine, in a checkout of its own, with
/// stand-ins for what only Windows runs: git, at the commit
/// 0123456789abcdef, dart, which numbers it 1300 and bakes its changelog's
/// changes, and flutter, whose build makes a `ruddr.exe` that carries the
/// server staged and those changes, makepri, and makeappx, whose package
/// lists its files.
class Packager {
  Packager._(this.root);

  /// A checkout with [server] staged as its server's archive, none for
  /// null; and whose changelog's newest release is [release], over the
  /// install [install].
  static Future<Packager> start({
    required String? server,
    String release = '1.0.0',
    String install = '0.9.2',
  }) async {
    final root = await Directory.systemTemp.createTemp('package.');
    addTearDown(() => root.delete(recursive: true));
    final packager = Packager._(root.path);
    final windows = '${root.path}/ruddr_flutter/windows';
    await Directory(windows).create(recursive: true);
    await Process.run('cp', [
      '-R',
      'windows/package.sh',
      'windows/package',
      windows,
    ]);
    await packager._write(
      'ruddr_flutter/tool/release_steps.sh',
      await File('tool/release_steps.sh').readAsString(),
    );
    await packager._write('ruddr_flutter/assets/.keep', '');
    if (server != null) {
      await packager._write('ruddr_flutter/server/ruddr.tar.gz', server);
    }
    await packager._write('runtime/vcruntime140.dll', 'runtime');
    await packager._tool('git', 'echo 0123456789abcdef');
    await packager._tool(
      'dart',
      // dart run tool/changelog.dart bake --for app [--release] --out <file>
      'case "\$*" in\n'
          '  *" bake "*" --release "*) version=$release ;;\n'
          '  *" bake "*) version=$install ;;\n'
          '  *) echo 1300; exit ;;\n'
          'esac\n'
          'for out do :; done\n'
          r'''printf '[\n  {\n    "version": "%s"\n  }\n]\n' "$version" > "$out"''',
    );
    await packager._tool(
      'flutter',
      'made=build/windows/x64/runner/Release\n'
          r'mkdir -p "$made/data/flutter_assets/assets"; cp -R server "$made/"; '
          r'cp assets/changes.json "$made/data/flutter_assets/assets/"; '
          r'echo "RUDDR_PACKAGE=$RUDDR_PACKAGE $*" > "$made/ruddr.exe"',
    );
    await packager._tool('makepri.exe', 'true');
    await packager._tool(
      'makeappx.exe',
      // pack /d <layout> /p <package> /o
      r'cd "$3" && find . -type f | sort > "$5"',
    );
    return packager;
  }

  final String root;

  Future<void> _write(String path, String text) async {
    final file = File('$root/$path');
    await file.parent.create(recursive: true);
    await file.writeAsString(text);
  }

  Future<void> _tool(String name, String does) async {
    await _write('tools/$name', '#!/bin/sh\nset -e\n$does\n');
    await Process.run('chmod', ['+x', '$root/tools/$name']);
  }

  /// Makes the package of [version], for the release [release] or for none,
  /// with [store] as Partner Center's identity, in the script's own
  /// variables.
  Future<Packaged> make({
    required String version,
    String? release,
    Map<String, String> store = const {},
  }) async {
    final ran = await runProgram(
      '$root/ruddr_flutter/windows/package.sh',
      ['$root/out', version],
      environment: {
        'PATH': '$root/tools:/usr/bin:/bin',
        'WINDOWS_SDK_BIN': '$root/tools',
        'VC_RUNTIME_DIR': '$root/runtime',
        'RUDDR_RELEASE': ?release,
        ...store,
      },
      includeParentEnvironment: false,
    );
    final package = File('$root/out/Ruddr.msix');
    String? packed(String name) {
      final file = File('$root/out/layout/$name');
      return file.existsSync() ? file.readAsStringSync() : null;
    }

    return Packaged(
      exitCode: ran.exitCode,
      words: '${ran.stderr}'.trim(),
      files: package.existsSync() ? package.readAsLinesSync() : null,
      app: packed('ruddr.exe'),
      manifest: packed('AppxManifest.xml'),
      build: packed('ruddr.build'),
      number: packed('ruddr.number'),
      changes: switch (packed('data/flutter_assets/assets/changes.json')) {
        final baked? => [
          for (final change in jsonDecode(baked) as List)
            (change as Map)['version'] as String,
        ],
        null => null,
      },
    );
  }
}

/// What a run of `windows/package.sh` left.
class Packaged {
  const Packaged({
    required this.exitCode,
    required this.words,
    required this.files,
    required this.app,
    required this.manifest,
    required this.build,
    required this.number,
    required this.changes,
  });

  final int exitCode;

  /// What it said was wrong; empty when nothing was.
  final String words;

  /// The files the package holds, each from its root as `./ruddr.exe`; null
  /// with no package made.
  final List<String>? files;

  /// What the stand-in's build was told, which it writes as the app: whether
  /// it's the package's, then its arguments; null with none built.
  final String? app;

  /// The package's manifest; null with none written.
  final String? manifest;

  /// The commit it says it's built from, and that commit's number, each on a
  /// line; null with none written.
  final String? build, number;

  /// The version each change the app carries is of; null with none written.
  final List<String>? changes;
}
