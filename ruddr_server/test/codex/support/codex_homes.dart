import 'dart:io';

import 'package:toml/toml.dart';

/// Makes Codex's Main home at [path] holding [entries], each a file of
/// its own made-up words, or a folder for a name ending in `/`.
Future<void> mainHome(String path, List<String> entries) async {
  await Directory(path).create(recursive: true);
  for (final entry in entries) {
    if (entry.endsWith('/')) {
      await Directory('$path/$entry').create();
    } else {
      await File('$path/$entry').writeAsString('$entry, made up');
    }
  }
}

/// What [folder] holds, by each entry's path under it: a file's words, a
/// folder as `folder`, a link as where it points; read through no link.
Future<Map<String, String>> snapshotOf(String folder) async => {
  await for (final entry in Directory(
    folder,
  ).list(recursive: true, followLinks: false))
    entry.path.substring(folder.length + 1): switch (entry) {
      Link() => 'link to ${await entry.target()}',
      File() => await entry.readAsString(),
      _ => 'folder',
    },
};

/// [home]'s links, by their names, each to where it points.
Map<String, String> linksIn(String home) => {
  for (final entry in Directory(home).listSync(followLinks: false))
    if (entry is Link) entry.path.split('/').last: entry.targetSync(),
};

/// The hooks' state a launch's [flags] give, as Codex reads its `-c
/// hooks.state=` value, by each hook's key; none for no such flag.
Map<String, dynamic> statesOf(List<String> flags) {
  for (var i = 0; i + 1 < flags.length; i++) {
    final value = flags[i + 1];
    if (flags[i] != '-c' || !value.startsWith('hooks.state=')) continue;
    final read = TomlDocument.parse(
      'state = ${value.substring('hooks.state='.length)}',
    ).toMap();
    return (read['state'] as Map).cast<String, dynamic>();
  }
  return const {};
}
