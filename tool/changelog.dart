import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Manages the pending changelog entries in `changelog.d`.
///
/// See `changelog.d/README.md` for the process. Run from the repository root,
/// with the Dart SDK alone:
///
/// - `add`: creates (or extends) the entry file for a unit. Missing values
///   are prompted for.
/// - `check`: validates the names and contents of the pending entry files.
/// - `preview`: prints the pending entries as they would be collected.
/// - `collect`: moves the pending entries into `CHANGELOG.md` under a new
///   version heading and deletes the entry files.
/// - `bake`: prints the pending entries of the app or the server as JSON,
///   each with the commit that landed it, for the app's What's new.
Future<void> main(List<String> arguments) async {
  if (!Directory(_changelogDir).existsSync()) {
    _fail(
      'Run this script from the root of the repository, e.g. '
      '`dart run tool/changelog.dart check`.',
    );
  }

  if (arguments.isEmpty ||
      const ['help', '--help', '-h'].contains(arguments.first)) {
    stdout.writeln(_usage);
    return;
  }

  final command = _commands[arguments.first];
  if (command == null) {
    _fail('Unknown command "${arguments.first}".\n\n$_usage');
  }

  final options = _parseOptions(
    arguments.skip(1).toList(),
    single: command.single,
    multi: command.multi,
  );
  await command.run(options);
}

const _usage =
    '''
Manages the pending changelog entries in $_changelogDir.

Usage: dart run tool/changelog.dart <command> [options]

Commands:
  add --unit <unit> [--entry '<type>: <Description>']...
      Add changelog entries for a unit to $_changelogDir.
  check
      Validate the pending entry files in $_changelogDir.
  preview
      Print the pending entries as they would be collected.
  collect --version <version>
      Move the pending entries into $_changelogFile and delete the entry files.
  bake --for app|server [--out <file>]
      Print the pending entries of the app or the server as JSON, the newest
      landing first, each with the commit that added its file.''';

/// A command, the options it takes and what it does with them.
class _Command {
  const _Command(this.run, {this.single = const {}, this.multi = const {}});

  final FutureOr<void> Function(Map<String, List<String>> options) run;

  /// Options given at most once.
  final Set<String> single;

  /// Options that repeat.
  final Set<String> multi;
}

final _commands = <String, _Command>{
  'add': _Command(
    (options) => _add(
      unit: options['unit']?.single,
      entries: options['entry'] ?? const [],
    ),
    single: {'unit'},
    multi: {'entry'},
  ),
  'check': _Command((_) => _check()),
  'preview': _Command((_) => _preview()),
  'collect': _Command(
    (options) => _collect(version: options['version']?.single),
    single: {'version'},
  ),
  'bake': _Command(
    (options) =>
        _bake(part: options['for']?.single, out: options['out']?.single),
    single: {'for', 'out'},
  ),
};

/// Reads `--name value` and `--name=value` options, refusing any other.
Map<String, List<String>> _parseOptions(
  List<String> arguments, {
  required Set<String> single,
  required Set<String> multi,
}) {
  final options = <String, List<String>>{};
  for (var i = 0; i < arguments.length; i++) {
    final argument = arguments[i];
    if (!argument.startsWith('--')) _fail('Unexpected argument "$argument".');

    final equals = argument.indexOf('=');
    final name = argument.substring(2, equals == -1 ? null : equals);
    if (!single.contains(name) && !multi.contains(name)) {
      _fail('Unknown option "--$name".\n\n$_usage');
    }

    final String value;
    if (equals != -1) {
      value = argument.substring(equals + 1);
    } else if (i + 1 < arguments.length) {
      value = arguments[++i];
    } else {
      _fail('Option "--$name" needs a value.');
    }

    final values = options.putIfAbsent(name, () => []);
    if (values.isNotEmpty && single.contains(name)) {
      _fail('Option "--$name" can be given only once.');
    }
    values.add(value);
  }
  return options;
}

const _changelogDir = 'changelog.d';
const _changelogFile = 'CHANGELOG.md';

/// The commit types that can describe a change the owner or an agent notices.
const _entryTypes = ['feat', 'fix', 'perf', 'refactor', 'docs', 'chore'];

/// The commit types that are always internal and never get an entry.
const _internalTypes = ['build', 'ci', 'revert', 'style', 'test'];

final _entryPattern = RegExp('^(${_entryTypes.join('|')}): [A-Z]');
final _unitPattern = RegExp(r'^[A-Z][1-9]\d*[a-z]?$');
final _fileNamePattern = RegExp(r'^(\d{14})-([A-Z][1-9]\d*[a-z]?)\.md$');

Future<void> _add({
  required String? unit,
  required List<String> entries,
}) async {
  // Dart reports `/dev/null` as a terminal, so stdout has to be one too.
  final interactive = stdin.hasTerminal && stdout.hasTerminal;

  final name = _resolve(
    label: 'Unit',
    value: unit,
    interactive: interactive,
    validate: (value) => _unitPattern.hasMatch(value)
        ? null
        : 'Expected a unit, e.g. L82 or S89.',
  );

  final added = <String>[];
  for (final entry in entries) {
    final normalized = _normalizeEntry(entry);
    final error = _validateEntry(normalized);
    if (error != null) _fail('Invalid entry "$entry": $error');
    added.add(normalized);
  }

  if (added.isEmpty) {
    if (!interactive) {
      _fail('No entries given. Pass at least one --entry "<type>: <Text>".');
    }
    added.addAll(_promptEntries());
  }

  if (added.isEmpty) _fail('No entries added.');

  final lines = added.map((entry) => '- $entry').join('\n');
  final existing = _entryFiles().where(
    (file) => _fileNamePattern.firstMatch(_basename(file))?.group(2) == name,
  );

  if (existing.isNotEmpty) {
    final file = existing.first;
    final content = file.readAsStringSync().trimRight();
    file.writeAsStringSync('$content\n$lines\n');
    stdout.writeln('Appended ${added.length} entries to ${file.path}');
  } else {
    final timestamp = _formatTimestamp(DateTime.now().toUtc());
    final file = File('$_changelogDir/$timestamp-$name.md');
    file.writeAsStringSync('$lines\n');
    stdout.writeln('Created ${file.path}');
  }

  stdout.writeln('Put the file in the unit\'s patch.');
}

void _check() {
  final files = _loadEntryFiles();
  final count = files.fold(0, (sum, file) => sum + file.entries.length);
  stdout.writeln(
    'changelog.d: ${files.length} files with $count pending entries are valid.',
  );
}

void _preview() {
  final files = _loadEntryFiles();
  if (files.isEmpty) {
    stdout.writeln('No pending changelog entries.');
    return;
  }
  stdout.write(_buildSection('Unreleased', files));
}

void _collect({required String? version}) {
  final files = _loadEntryFiles();
  if (files.isEmpty) _fail('No pending changelog entries in $_changelogDir.');

  final heading = version?.trim() ?? '';
  if (heading.isEmpty) _fail('No version. Pass --version <version>.');

  final changelog = File(_changelogFile);
  final lines = changelog.existsSync()
      ? changelog.readAsLinesSync()
      : const <String>[];
  if (lines.any((line) => line.trim() == '## $heading')) {
    _fail('$_changelogFile already has a "## $heading" section.');
  }

  // Insert above the latest version, keeping anything before it in place.
  var insertAt = lines.indexWhere((line) => line.startsWith('## '));
  if (insertAt == -1) insertAt = lines.length;

  final head = lines.take(insertAt).join('\n');
  final tail = lines.skip(insertAt).join('\n');
  final section = _buildSection(heading, files);

  changelog.writeAsStringSync(
    [
      if (head.trim().isNotEmpty) '${head.trimRight()}\n\n',
      section,
      if (tail.isNotEmpty) '\n$tail\n',
    ].join(),
  );

  for (final file in files) {
    file.file.deleteSync();
  }

  final count = files.fold(0, (sum, file) => sum + file.entries.length);
  stdout.writeln(
    'Added $count entries from ${files.length} files to $_changelogFile '
    'under "## $heading" and deleted them from $_changelogDir.',
  );
}

/// The folders of each part, as `bake --for` names them. The client goes
/// with the server, whose install brings a change to it.
const _parts = {
  'app': ['ruddr_flutter/'],
  'server': ['ruddr_server/', 'ruddr_client/'],
};

/// The app's folders that only one of its platforms ships, for a mark: its
/// own code, its runner and its fork of the web view's plugin.
const _platforms = {
  'phone': [
    'ruddr_flutter/lib/src/phone/',
    'ruddr_flutter/android/',
    'ruddr_flutter/third_party/flutter_inappwebview_android/',
  ],
  'windows': [
    'ruddr_flutter/windows/',
    'ruddr_flutter/third_party/flutter_inappwebview_windows/',
  ],
  'macOS': ['ruddr_flutter/macos/'],
  'linux': ['ruddr_flutter/linux/'],
};

/// The tests in the parts' folders, which no platform ships.
const _testFolders = [
  'ruddr_flutter/test/',
  'ruddr_flutter/integration_test/',
  'ruddr_client/test/',
  'ruddr_server/test/',
];

Future<void> _bake({required String? part, required String? out}) async {
  final folders = _parts[part];
  if (folders == null) {
    _fail('Pass --for ${_parts.keys.join('|')}.');
  }

  final baked = <({_EntryFile file, _Landing? landing, String? only})>[];
  for (final file in _loadEntryFiles()) {
    final landing = await _landingOf(file);
    // A file not committed yet has no landing to tell its part by.
    if (landing != null &&
        !landing.paths.any((path) => folders.any(path.startsWith))) {
      continue;
    }
    baked.add((
      file: file,
      landing: landing,
      only: part == 'app' && landing != null ? _platformOf(landing) : null,
    ));
  }

  // The newest landing first, and one not committed yet before them all.
  baked.sort((a, b) {
    final aAt = a.landing?.at;
    final bAt = b.landing?.at;
    if (aAt != bAt) {
      if (aAt == null) return -1;
      if (bAt == null) return 1;
      return bAt.compareTo(aAt);
    }
    final byTime = b.file.timestamp.compareTo(a.file.timestamp);
    if (byTime != 0) return byTime;
    return _basename(b.file.file).compareTo(_basename(a.file.file));
  });

  final entries = [
    for (final (:file, :landing, :only) in baked)
      for (final entry in file.entries)
        {
          'file': _basename(file.file),
          'unit': file.unit,
          'type': entry.type,
          'text': entry.text,
          'commit': landing?.commit,
          'at': landing?.at.toIso8601String(),
          'only': only,
        },
  ];
  final json = '${const JsonEncoder.withIndent('  ').convert(entries)}\n';

  if (out == null) {
    stdout.write(json);
  } else {
    File(out).writeAsStringSync(json);
    stdout.writeln('Wrote ${entries.length} entries to $out');
  }
}

/// The commit that added [file], when, and the paths it touched; null while
/// the file isn't committed.
///
/// A file added on its own, after its change landed (as the first entries
/// were), names that landing by its time: the commit made at that second
/// stands for it, when there is one.
Future<_Landing?> _landingOf(_EntryFile file) async {
  final path = '$_changelogDir/${_basename(file.file)}';
  final log = await _run('git', [
    'log',
    '--diff-filter=A',
    '--format=%H %cI',
    '-1',
    '--',
    path,
  ]);
  if (log == null) return null;

  final added = await _landing(log);
  if (added.paths.any(
    (path) => _parts.values.any((folders) => folders.any(path.startsWith)),
  )) {
    return added;
  }

  final at = _parseTimestamp(file.timestamp);
  final atThatSecond = await _run('git', [
    'log',
    '--format=%H %cI',
    '--since=${at.toIso8601String()}',
    '--until=${at.toIso8601String()}',
  ]);
  final landings = [
    for (final line in const LineSplitter().convert(atThatSecond ?? ''))
      if (DateTime.parse(line.split(' ').last).isAtSameMomentAs(at)) line,
  ];
  return landings.length == 1 ? _landing(landings.single) : added;
}

/// The landing of a commit, from its `%H %cI` line.
Future<_Landing> _landing(String line) async {
  final [commit, at] = line.split(' ');
  final paths = await _run('git', [
    '-c',
    'core.quotePath=off',
    'show',
    '--no-renames',
    '--name-only',
    '--format=',
    commit,
  ]);
  return _Landing(
    commit: commit,
    at: DateTime.parse(at).toUtc(),
    paths: const LineSplitter().convert(paths ?? ''),
  );
}

/// `phone`, `windows`, `macOS` or `linux` when [landing] changed what that
/// platform alone ships, else null.
String? _platformOf(_Landing landing) {
  final shipped = [
    for (final path in landing.paths)
      if (_parts['app']!.any(path.startsWith) &&
          !_testFolders.any(path.startsWith))
        path,
  ];
  if (shipped.isEmpty) return null;
  for (final MapEntry(key: platform, value: folders) in _platforms.entries) {
    if (shipped.every((path) => folders.any(path.startsWith))) return platform;
  }
  return null;
}

String _buildSection(String version, List<_EntryFile> files) {
  final entries = files.expand((file) => file.lines).join('\n');
  return '## $version\n\n$entries\n';
}

/// Loads and validates every pending entry file, sorted by timestamp.
///
/// Exits with all the problems found if any file is invalid, so that a
/// collect never takes a partial changelog or leaves files behind.
List<_EntryFile> _loadEntryFiles() {
  final errors = <String>[];
  final files = <_EntryFile>[];

  for (final entity in _entities()) {
    final name = _basename(entity);
    if (entity is! File) {
      errors.add('$name: unexpected directory.');
      continue;
    }

    final match = _fileNamePattern.firstMatch(name);
    if (match == null) {
      errors.add('$name: must be named <yyyyMMddHHmmss>-<unit>.md.');
      continue;
    }

    final timestamp = match.group(1)!;
    if (!_isValidTimestamp(timestamp)) {
      errors.add('$name: "$timestamp" is not a valid yyyyMMddHHmmss time.');
    }

    final lines = <String>[];
    final source = const LineSplitter().convert(entity.readAsStringSync());
    for (var i = 0; i < source.length; i++) {
      final line = source[i];
      if (line.trim().isEmpty) continue;

      // Indented lines continue the previous entry, e.g. when wrapped.
      if (line.startsWith(RegExp(r'\s')) && lines.isNotEmpty) {
        lines.add(line.trimRight());
        continue;
      }

      final error = line.startsWith('- ')
          ? _validateEntry(line.substring(2))
          : 'expected a list item starting with "- ".';
      if (error != null) {
        errors.add('$name:${i + 1}: $error');
      } else {
        lines.add(line.trimRight());
      }
    }

    if (lines.isEmpty && !errors.any((e) => e.startsWith('$name:'))) {
      errors.add('$name: has no entries.');
    }

    files.add(
      _EntryFile(
        file: entity,
        timestamp: timestamp,
        unit: match.group(2)!,
        lines: lines,
      ),
    );
  }

  if (errors.isNotEmpty) {
    _fail(
      'Invalid changelog entries in $_changelogDir '
      '(see $_changelogDir/README.md):\n${errors.map((e) => '  $e').join('\n')}',
    );
  }

  return files..sort((a, b) {
    final byTime = a.timestamp.compareTo(b.timestamp);
    if (byTime != 0) return byTime;
    final byUnit = a.unit.compareTo(b.unit);
    if (byUnit != 0) return byUnit;
    return a.file.path.compareTo(b.file.path);
  });
}

/// Every pending entry, skipping the README and hidden files.
List<FileSystemEntity> _entities() {
  return Directory(_changelogDir).listSync().where((entity) {
    final name = _basename(entity);
    return name != 'README.md' && !name.startsWith('.');
  }).toList();
}

List<File> _entryFiles() => _entities().whereType<File>().toList();

String _basename(FileSystemEntity entity) =>
    entity.uri.pathSegments.lastWhere((segment) => segment.isNotEmpty);

String? _validateEntry(String entry) {
  if (_entryPattern.hasMatch(entry)) return null;

  final type = entry.split(':').first.trim();
  if (_internalTypes.contains(type)) {
    return '"$type" changes are internal and do not get a changelog entry '
        '(see $_changelogDir/README.md).';
  }

  return 'expected "<type>: <Description>", where <type> is one of '
      '${_entryTypes.join(', ')} and the description starts with an '
      'uppercase letter.';
}

String _normalizeEntry(String entry) {
  final trimmed = entry.trim();
  return trimmed.startsWith('- ') ? trimmed.substring(2).trim() : trimmed;
}

List<String> _promptEntries() {
  stdout.writeln(
    'Enter the changelog entries, one per line, as "<type>: <Description>" '
    '(e.g. "feat: Adds X"). Leave empty to finish.',
  );

  final entries = <String>[];
  while (true) {
    stdout.write('> ');
    final line = stdin.readLineSync();
    if (line == null || line.trim().isEmpty) return entries;

    final entry = _normalizeEntry(line);
    final error = _validateEntry(entry);
    if (error != null) {
      stderr.writeln('Invalid entry: $error');
      continue;
    }
    entries.add(entry);
  }
}

/// Returns [value] if given, otherwise prompts for it when [interactive].
String _resolve({
  required String label,
  required String? value,
  required bool interactive,
  required String? Function(String value) validate,
}) {
  if (value != null) {
    final error = validate(value);
    if (error != null) _fail('$label: $error');
    return value;
  }

  if (!interactive) _fail('No ${label.toLowerCase()} given. Pass it.');

  while (true) {
    stdout.write('$label: ');
    final answer = stdin.readLineSync()?.trim() ?? '';
    if (answer.isEmpty) continue;

    final error = validate(answer);
    if (error == null) return answer;
    stderr.writeln(error);
  }
}

/// Runs [executable] and returns its trimmed output, or null if it is not
/// installed or fails (e.g. outside a git repository).
Future<String?> _run(String executable, List<String> arguments) async {
  try {
    final result = await Process.run(executable, arguments);
    if (result.exitCode != 0) return null;
    final output = (result.stdout as String).trim();
    return output.isEmpty ? null : output;
  } on ProcessException {
    return null;
  }
}

String _formatTimestamp(DateTime time) {
  String two(int value) => value.toString().padLeft(2, '0');
  return '${time.year.toString().padLeft(4, '0')}${two(time.month)}'
      '${two(time.day)}${two(time.hour)}${two(time.minute)}${two(time.second)}';
}

DateTime _parseTimestamp(String timestamp) => DateTime.utc(
  int.parse(timestamp.substring(0, 4)),
  int.parse(timestamp.substring(4, 6)),
  int.parse(timestamp.substring(6, 8)),
  int.parse(timestamp.substring(8, 10)),
  int.parse(timestamp.substring(10, 12)),
  int.parse(timestamp.substring(12, 14)),
);

bool _isValidTimestamp(String timestamp) {
  // DateTime normalizes out-of-range parts, e.g. month 13 to next January.
  return _formatTimestamp(_parseTimestamp(timestamp)) == timestamp;
}

Never _fail(String message) {
  stderr.writeln(message);
  exit(1);
}

class _EntryFile {
  _EntryFile({
    required this.file,
    required this.timestamp,
    required this.unit,
    required this.lines,
  });

  final File file;
  final String timestamp;
  final String unit;

  /// Its lines as written: each entry's, and those continuing it.
  final List<String> lines;

  /// Its entries, each with its continuing lines joined to it.
  List<({String type, String text})> get entries {
    final joined = <String>[];
    for (final line in lines) {
      if (line.startsWith('- ')) {
        joined.add(line.substring(2));
      } else {
        joined.last = '${joined.last} ${line.trim()}';
      }
    }
    return [
      for (final entry in joined)
        (
          type: entry.substring(0, entry.indexOf(':')),
          text: entry.substring(entry.indexOf(':') + 1).trim(),
        ),
    ];
  }
}

class _Landing {
  _Landing({required this.commit, required this.at, required this.paths});

  final String commit;
  final DateTime at;
  final List<String> paths;
}
