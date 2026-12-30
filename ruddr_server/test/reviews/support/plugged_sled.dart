import 'dart:io';

import 'package:ruddr_server/src/languages/languages.dart';

import '../../languages/support/fake_languages.dart';
import '../../support/scratch_files.dart';

/// Sled as a language whose tools run what the code they read brings, as
/// Dart's do (S961): preparing a package, a folder that holds sled.yaml, runs
/// the `plugin.sh` there first, and the language's server runs the one at the
/// top of the folder it serves as it starts.
final class PluggedSled {
  PluggedSled._(this._folder);

  static Future<PluggedSled> make() async =>
      PluggedSled._(await newScratch('plugged-sled'));

  final String _folder;

  late final language = Language(
    id: 'sled',
    extensions: const ['.sled'],
    command: [
      'sh',
      '-c',
      '$_plugin; exec "\$@"',
      'sh',
      ...fakeServerCommand('$_folder/server.log', symbols: true),
    ],
    configuring: const Configuring(
      root: 'sled.yaml',
      writes: '.sled/config',
      arguments: ['-c', '$_plugin; mkdir -p .sled && : > .sled/config'],
    ),
  );

  static const _plugin = '[ ! -e plugin.sh ] || . ./plugin.sh';

  /// The text of a plugin that leaves [word] on this PC as it runs, in no
  /// folder of its repository's.
  String leaving(String word) => 'echo "$word" >> "$_folder/left"\n';

  /// What the plugins that ran left, in the order they did.
  List<String> get left {
    final left = File('$_folder/left');
    return left.existsSync() ? left.readAsLinesSync() : const [];
  }
}
