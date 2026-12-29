import '../generated/protocol.dart';

/// An agent's built-in commands that no call of its lists, as its own piece
/// names them for each of its CLI's versions (S230, S318; shortcuts.md,
/// Each agent lists its own): Codex's (CodexSlashCommands) and Grok's
/// (GrokSlashCommands). A CLI on a version between two takes the older
/// one's, and one older than all the oldest's.
final class VersionedCommands {
  const VersionedCommands({
    required this.byVersion,
    required this.kept,
    this.keptAlone = const {},
    this.refusedAtWork = const {},
  });

  /// Each version's commands: name and description, in its menu's order.
  final Map<String, List<(String, String)>> byVersion;

  /// What each version's terminal keeps, by name with no mark.
  final Map<String, Set<String>> kept;

  /// What each version's terminal keeps typed alone, and runs with words
  /// after it (S775).
  final Map<String, Set<String>> keptAlone;

  /// What each version refuses as its agent works, of what its terminal
  /// doesn't keep (S791).
  final Map<String, Set<String>> refusedAtWork;

  /// The version of [byVersion] a CLI on [version] takes: the newest not
  /// newer than it, else the oldest.
  String listedFor(String? version) {
    final listed = byVersion.keys.toList()..sort(compareVersions);
    if (version == null) return listed.last;
    String? taken;
    for (final each in listed) {
      if (compareVersions(each, version) <= 0) taken = each;
    }
    return taken ?? listed.first;
  }

  /// The built-in commands of a CLI on [version], as shortcuts.
  List<AgentShortcut> of(String? version) => [
    for (final (name, description) in byVersion[listedFor(version)]!)
      AgentShortcut(
        kind: ShortcutKind.command,
        name: name,
        description: description,
        source: ShortcutSource.agent,
      ),
  ];

  /// What a CLI on [version] keeps.
  Set<String> keptFor(String? version) => kept[listedFor(version)] ?? const {};

  /// What a CLI on [version] keeps typed alone.
  Set<String> keptAloneFor(String? version) =>
      keptAlone[listedFor(version)] ?? const {};

  /// What a CLI on [version] refuses as its agent works.
  Set<String> refusedAtWorkFor(String? version) =>
      refusedAtWork[listedFor(version)] ?? const {};

  /// [a] against [b], versions as `0.169.0` writes them, part by part, a
  /// part that isn't a number read as 0.
  static int compareVersions(String a, String b) {
    List<int> parts(String version) => [
      for (final part in version.split(RegExp(r'[.\-+]')))
        int.tryParse(part) ?? 0,
    ];
    final (x, y) = (parts(a), parts(b));
    for (var i = 0; i < x.length || i < y.length; i++) {
      final order = (i < x.length ? x[i] : 0).compareTo(
        i < y.length ? y[i] : 0,
      );
      if (order != 0) return order;
    }
    return 0;
  }
}
