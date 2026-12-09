import 'dart:io';

/// How the server tells that a folder another program names is one of its
/// own (S271; platform.md, macOS: paths normalised the same way on both
/// sides): a folder an agent's transcript names, or Orca's, against the
/// project's or the chat's. Both sides are read as [keyOf] reads them,
/// never one side alone, so the rule holds whichever side another program
/// wrote.
///
/// - On every machine, a folder's trailing `/` is no part of it.
/// - On macOS ([macOS]), `/private/var`, `/private/tmp` and `/private/etc`
///   are `/var`, `/tmp` and `/etc`, which macOS links to them: a program
///   that asks the system where it runs names the first, one that asks the
///   shell the second.
/// - On a disk that tells no case apart ([caseBlind]), as macOS's by
///   default, names compare in lower case.
final class FolderPaths {
  const FolderPaths({this.macOS = false, this.caseBlind = false});

  /// Linux's: each folder as written.
  static const exact = FolderPaths();

  /// Whether `/private`'s folders are the ones macOS links to them.
  final bool macOS;

  /// Whether the disk tells no case apart.
  final bool caseBlind;

  /// The folders macOS links from `/`, by their own place under `/private`.
  static const _linked = ['/private/var', '/private/tmp', '/private/etc'];

  /// This machine's rule, [macOS] or not, its disk asked at [folder], a
  /// folder there whose own name holds a letter, as the home's does
  /// ([caseBlindAt]).
  static FolderPaths here(String folder, {required bool macOS}) =>
      FolderPaths(macOS: macOS, caseBlind: caseBlindAt(folder));

  /// Whether the disk that holds [folder] tells no case apart: [folder]
  /// with its own name in the other case is the same folder. False for a
  /// folder that isn't there, or whose name holds no letter to tell.
  static bool caseBlindAt(String folder) {
    folder = folder.replaceFirst(RegExp(r'(?<=.)/+$'), '');
    final at = folder.lastIndexOf('/') + 1;
    final other =
        folder.substring(0, at) +
        [
          for (final char in folder.substring(at).split(''))
            char.toUpperCase() != char
                ? char.toUpperCase()
                : char.toLowerCase(),
        ].join();
    if (other == folder) return false;
    try {
      return FileSystemEntity.typeSync(other, followLinks: false) !=
              FileSystemEntityType.notFound &&
          FileSystemEntity.identicalSync(folder, other);
    } on FileSystemException {
      return false;
    }
  }

  /// [folder] with its links resolved, as the system reaches it; as it is
  /// when it can't be, as one that's gone. A folder a session recorded
  /// before its project's rename is the renamed one through the link the
  /// rename leaves at its old path (S388; moveLinked).
  static String real(String folder) {
    try {
      return Directory(folder).resolveSymbolicLinksSync();
    } on FileSystemException {
      return folder;
    }
  }

  /// [folder] without its trailing `/`, which is no part of it, and which
  /// the agents never write in a `cwd`: `/` stays `/`.
  static String plain(String folder) {
    var plain = folder;
    while (plain.length > 1 && plain.endsWith('/')) {
      plain = plain.substring(0, plain.length - 1);
    }
    return plain;
  }

  /// [path] as its folder compares with another's: [plain], in lower case
  /// on a disk that tells no case apart, so `/PRIVATE/TMP` is `/private/tmp`
  /// there before `/private`'s folders are read as macOS links them.
  String keyOf(String path) {
    var key = plain(path);
    if (caseBlind) key = key.toLowerCase();
    if (macOS) {
      for (final linked in _linked) {
        if (key == linked || key.startsWith('$linked/')) {
          return key.substring('/private'.length);
        }
      }
    }
    return key;
  }

  /// Whether [a] and [b] are the same folder.
  bool same(String a, String b) => keyOf(a) == keyOf(b);

  /// Whether [path] is [folder] or inside it.
  bool within(String path, String folder) {
    final inside = keyOf(path);
    final holder = keyOf(folder);
    return inside == holder ||
        inside.startsWith(holder == '/' ? '/' : '$holder/');
  }
}
