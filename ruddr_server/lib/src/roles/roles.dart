import 'dart:io';

import '../generated/protocol.dart';

/// A role as its file holds it: what the app sees, and the body its agent
/// gets as its own instructions, trimmed, empty when it has none.
typedef RoleFile = ({AgentRole role, String body});

/// The roles a new chat's agent can start in (SPEC §19): one Markdown file
/// each in [directory], `<name>.md`, shaped like an hc template, frontmatter
/// then body:
///
/// ```md
/// ---
/// agent: claude
/// model: opus
/// effort: max
/// ---
/// You coordinate this chat's work…
/// ```
///
/// `agent` is `claude` or `codex`; `model` and `effort` may be left out, and
/// other keys are ignored. The files are read at each [list] and [read], so
/// an edit counts from the next launch, with no restart.
final class Roles {
  Roles({required this.directory, void Function(String message)? log})
    : _log = log ?? ((_) {});

  /// The folder of the role files.
  final String directory;
  final void Function(String message) _log;

  /// A role's name, an hc name, since members are named after their role
  /// (§20): 1 to 32 of a-z 0-9 - _.
  static final namePattern = RegExp(r'^[a-z0-9_-]{1,32}$');

  /// Every role, by name. A file that isn't one, by its name or what it
  /// holds, is left out and logged; no folder is no roles.
  Future<List<AgentRole>> list() async {
    final folder = Directory(directory);
    if (!await folder.exists()) return [];
    final roles = <AgentRole>[];
    await for (final entry in folder.list(followLinks: true)) {
      if (entry is Directory) continue;
      final file = entry.uri.pathSegments.last;
      final name = file.endsWith('.md')
          ? file.substring(0, file.length - 3)
          : null;
      if (name == null || !namePattern.hasMatch(name)) {
        _log(
          'left out $file: a role is <name>.md, its name 1 to 32 of '
          'a-z 0-9 - _',
        );
        continue;
      }
      try {
        roles.add((await _readFile(name)).role);
      } on Object catch (error) {
        _log('left out $file: ${_reason(error)}');
      }
    }
    return roles..sort((a, b) => a.name.compareTo(b.name));
  }

  /// The role [name] as its file holds it now.
  ///
  /// Throws [AgentException] `invalid` for a name that isn't a role's, a
  /// role with no file, or one whose file can't be read as a role.
  Future<RoleFile> read(String name) async {
    if (!namePattern.hasMatch(name)) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: 'not a role name: $name',
      );
    }
    try {
      return await _readFile(name);
    } on PathNotFoundException {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: 'no role $name',
      );
    } on Object catch (error) {
      _log('could not read role $name: ${_reason(error)}');
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: 'role $name can\'t be read: ${_reason(error)}',
      );
    }
  }

  Future<RoleFile> _readFile(String name) async =>
      parseRole(name, await File('$directory/$name.md').readAsString());

  static String _reason(Object error) => switch (error) {
    FormatException(:final message) => message,
    FileSystemException(:final message, :final osError) =>
      osError == null ? message : '$message: ${osError.message}',
    _ => '$error',
  };
}

/// The role [name] from its file's [text].
///
/// Throws [FormatException] for a text with no frontmatter, or whose
/// `agent` is missing or neither `claude` nor `codex`.
RoleFile parseRole(String name, String text) {
  final lines = text.replaceAll('\r\n', '\n').split('\n');
  if (lines.first.trimRight() != '---') {
    throw const FormatException('no frontmatter: the file starts with ---');
  }
  final end = lines.indexWhere((line) => line.trimRight() == '---', 1);
  if (end < 0) {
    throw const FormatException('its frontmatter has no closing ---');
  }
  final fields = <String, String>{};
  for (final line in lines.sublist(1, end)) {
    final trimmed = line.trim();
    if (trimmed.isEmpty || trimmed.startsWith('#')) continue;
    final colon = trimmed.indexOf(':');
    if (colon <= 0) {
      throw FormatException('not a key: value line in its frontmatter: $line');
    }
    fields[trimmed.substring(0, colon).trim()] = _unquoted(
      trimmed.substring(colon + 1).trim(),
    );
  }
  final agent = switch (fields['agent']) {
    'claude' => AgentKind.claude,
    'codex' => AgentKind.codex,
    null || '' => throw const FormatException('it names no agent'),
    final other => throw FormatException(
      'its agent is claude or codex, not $other',
    ),
  };
  String? given(String key) => switch (fields[key]) {
    final value? when value.isNotEmpty => value,
    _ => null,
  };
  return (
    role: AgentRole(
      name: name,
      agent: agent,
      model: given('model'),
      effort: given('effort'),
    ),
    body: lines.sublist(end + 1).join('\n').trim(),
  );
}

/// [value] without one pair of matching quotes around it.
String _unquoted(String value) {
  if (value.length >= 2) {
    final first = value[0];
    if ((first == '"' || first == "'") && value.endsWith(first)) {
      return value.substring(1, value.length - 1);
    }
  }
  return value;
}
