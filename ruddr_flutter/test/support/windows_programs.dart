import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Windows' own programs as the tests stand in for them on Linux (A465): a
// script by each one's name in a folder of the test's own, for the app to
// run by its path. None ever runs on a Windows.

/// Programs in a scratch folder, each a script that first writes its name
/// and its arguments down, in [calls].
class WindowsPrograms {
  WindowsPrograms._(this._folder);

  /// Those of the test that asks, removed as it ends.
  static Future<WindowsPrograms> scratch() async {
    final folder = await Directory.systemTemp.createTemp('ruddr-windows-');
    addTearDown(() => folder.delete(recursive: true));
    return WindowsPrograms._(folder);
  }

  final Directory _folder;

  /// Where [name] is, or would be.
  String pathOf(String name) => '${_folder.path}/$name';

  /// Puts the program [name] in, which does [does], a shell's lines.
  Future<void> put(String name, String does) async {
    await File(pathOf(name)).writeAsString(
      '#!/bin/sh\n'
      'echo "$name \$*" >> "${pathOf('calls')}"\n'
      '$does\n',
    );
    await Process.run('chmod', ['+x', pathOf(name)]);
  }

  /// Each run of them so far, in order: the program and its arguments.
  List<String> get calls {
    final file = File(pathOf('calls'));
    return file.existsSync() ? file.readAsLinesSync() : const [];
  }
}
