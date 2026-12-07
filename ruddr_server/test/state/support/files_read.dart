import 'dart:async';
import 'dart:io';

/// The files what [run] starts reads, by their paths, in the order it
/// opened them (S352): a block's state reads each version's Markdown and
/// record so, as HeldFolders holds its look at the block's folder. With
/// [noting], what it says as each is opened is kept beside it, as how many
/// places of the server's bound on files read are taken then.
final class FilesRead {
  FilesRead({this.noting});

  /// What to keep beside each file as it's opened; nothing without it.
  final Object? Function()? noting;

  final _opened = <({String path, Object? noted})>[];

  /// How many of the files read are in [folder].
  int inFolder(String folder) =>
      _opened.where((opened) => opened.path.startsWith('$folder/')).length;

  /// What [noting] said as each file whose path [which] takes was opened,
  /// in order.
  List<Object?> notedAt(bool Function(String path) which) => [
    for (final opened in _opened)
      if (which(opened.path)) opened.noted,
  ];

  /// Runs [body], each file it, or what it starts, opens counted.
  T run<T>(T Function() body) {
    final outside = Zone.current;
    return IOOverrides.runZoned(
      body,
      createFile: (path) {
        _opened.add((path: path, noted: noting?.call()));
        return outside.run(() => File(path));
      },
    );
  }
}
