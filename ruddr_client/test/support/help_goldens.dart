import 'dart:io';

/// What `ruddr` prints for help (S122, SPEC §20), each form as a golden
/// in `test/goldens/help`: the top list, `ruddr.txt`; a group's commands
/// in full, `<group>.txt`; a command of its own, as `savings.txt`. A
/// command's help is its part of its group's, under `Usage:`, as each
/// prints with its newline.
final class HelpGoldens {
  HelpGoldens();

  final _read = <String, String>{};

  String _golden(String name) => _read.putIfAbsent(
    name,
    () => File('test/goldens/help/$name.txt').readAsStringSync(),
  );

  /// `ruddr --help`'s.
  String get top => _golden('ruddr');

  /// `ruddr <group> --help`'s.
  String group(String group) => _golden(group);

  /// `ruddr <group> <command> --help`'s, or a command of its own's with no
  /// [command]: its forms and their text in its group's, from its first
  /// line, `  ruddr <group> <command>`, to the next command's.
  String command(String group, [String? command]) {
    if (command == null) return _golden(group);
    final lines = this.group(group).split('\n');
    final own = '  ruddr $group $command';
    bool isOwn(String line) => line == own || line.startsWith('$own ');
    final first = lines.indexWhere(isOwn);
    if (first < 0) throw StateError('No $group $command in its group\'s help');
    var end = first + 1;
    while (end < lines.length &&
        lines[end].isNotEmpty &&
        (!lines[end].startsWith('  ruddr ') || isOwn(lines[end]))) {
      end++;
    }
    return 'Usage:\n${lines.sublist(first, end).join('\n')}\n';
  }

  /// A wrong command line's whose first word names no group.
  String unknownGroup(String group) =>
      'Unknown command: $group. See `ruddr --help`.\n';

  /// A wrong command line's whose second word names none of its group's
  /// commands.
  String unknownCommand(String group, String command) =>
      'Unknown command: $group $command. See `ruddr $group --help`.\n';
}
