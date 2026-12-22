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
/// - `collect`: moves the pending entries into `CHANGELOG.md` under the next
///   version, which semver gives them unless named, naming the commit it is
///   installed from, deletes the entry files, and prints the version and the
///   build number for the install's build.
/// - `number`: prints a commit's build number, as a server's build counts it.
/// - `release`: what an install runs at the commit it builds: collects the
///   pending entries under the next version, naming that commit, or, with
///   none, keeps the newest version; either way prints the version and the
///   build number for its build (L334).
/// - `rebuild`: folds the entry files into a version per install, once,
///   from the list of the installed commits (L282).
/// - `installed`: names under each version that names none the commit it
///   was installed from, from the same list (L309).
/// - `bake`: prints the entries of the app or the server as JSON, those of
///   `CHANGELOG.md`'s versions and the pending ones, each with its version
///   and the commit that landed it, for the app's What's new.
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
  collect [--version <version>] [--at <commit>]
      Move the pending entries into $_changelogFile under the next version,
      semver's from them unless given, under its heading the commit it is
      installed from, HEAD unless given, delete the entry files, and print
      the version and the build number, as 0.2.0+812, for the install to
      pass to the build.
  release --at <commit>
      What an install runs, in the tree at the commit it builds: with pending
      entries, collect them under the next version, naming <commit> as the
      one it is installed from, for the install to land as its fold; with
      none, keep the newest version. Either way print the version and the
      build number, as 0.2.0+812, for the install to pass to the build.
  number [--at <commit>]
      Print the build number of <commit>, HEAD unless given: the commits in
      its history, and $_buildOffsetFile's number when its tree holds one.
  rebuild --installs <file>
      Fold the entry files into a version per installed commit, the file's
      lines in history order, each starting with its commit; once, before
      $_changelogFile has any version.
  installed --installs <file>
      Name under each version of $_changelogFile that names none the commit
      it was installed from: the first of the file's installs, as rebuild
      reads them, that brought its entries.
  bake --for app|server [--out <file>]
      Print the entries of the app or the server as JSON, $_changelogFile's
      and the pending ones, the newest landing first, each with its version
      and the commit that landed it.''';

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
    (options) => _collect(
      version: options['version']?.single,
      at: options['at']?.single,
    ),
    single: {'version', 'at'},
  ),
  'release': _Command(
    (options) => _release(at: options['at']?.single),
    single: {'at'},
  ),
  'number': _Command(
    (options) => _number(at: options['at']?.single),
    single: {'at'},
  ),
  'rebuild': _Command(
    (options) => _rebuild(installs: options['installs']?.single),
    single: {'installs'},
  ),
  'installed': _Command(
    (options) => _installed(installs: options['installs']?.single),
    single: {'installs'},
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

/// The app's pubspec, whose version the rebuild stamps once, the base of
/// a build from the tree.
const _pubspec = 'ruddr_flutter/pubspec.yaml';

/// The number a commit's count is raised by for its build number, one line,
/// where a history starts over shorter than the builds before it counted: a
/// phone refuses a build numbered below the one it has. A commit whose tree
/// has no such file raises none.
const _buildOffsetFile = 'tool/build_offset';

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

/// Collects the pending entries under [version], or the next one semver
/// gives them, naming [at] as the commit it is installed from, HEAD's
/// unless given, and prints the version and the build number, both of
/// which it returns.
Future<({_Version version, int build})> _collect({
  required String? version,
  String? at,
}) async {
  final files = _loadEntryFiles();
  if (files.isEmpty) _fail('No pending changelog entries in $_changelogDir.');
  final installed =
      await _commitOf(at ?? 'HEAD') ??
      _fail('"${at ?? 'HEAD'}" is no commit of this repository.');

  final sections = _readSections();
  final _Version next;
  if (version != null) {
    next =
        _Version.parse(version.trim()) ??
        _fail('"$version" is no version: pass one as 0.2.0.');
  } else {
    next = _Version.after(
      sections.isEmpty ? null : _Version.parse(sections.first.version),
      files.expand((file) => file.entries),
    );
  }
  if (sections.any((section) => section.version == '$next')) {
    _fail('$_changelogFile already has a "## $next" section.');
  }
  final build = await _buildNumber(installed);

  final changelog = File(_changelogFile);
  final lines = changelog.existsSync()
      ? changelog.readAsLinesSync()
      : const ['# Changelog'];

  // Insert above the latest version, keeping anything before it in place.
  var insertAt = lines.indexWhere((line) => line.startsWith('## '));
  if (insertAt == -1) insertAt = lines.length;

  final head = lines.take(insertAt).join('\n');
  final tail = lines.skip(insertAt).join('\n');

  changelog.writeAsStringSync(
    [
      if (head.trim().isNotEmpty) '${head.trimRight()}\n\n',
      _sectionOf('$next', files, at: installed),
      if (tail.isNotEmpty) '\n$tail\n',
    ].join(),
  );

  for (final file in files) {
    file.file.deleteSync();
  }

  // The install passes the version and the build number to the build,
  // leaving $_pubspec as it is: a fold that touches only the changelog
  // checks no part of the app in the land queue (L282).
  final count = files.fold(0, (sum, file) => sum + file.entries.length);
  stderr.writeln(
    'Added $count entries from ${files.length} files to $_changelogFile '
    'under "## $next", and deleted them from $_changelogDir.',
  );
  stdout.writeln('$next+$build');
  return (version: next, build: build);
}

/// What an install runs at [at], the commit it builds (changelog/p4 D: a
/// version per install; L334): with pending entries, collects them under
/// the next version, naming [at] ([_collect]), and says the fold is the
/// install's to land; with none, keeps the newest version. Either way
/// prints the version and the build number, its one line on stdout.
Future<void> _release({required String? at}) async {
  if (at == null) {
    _fail('Pass --at <commit>, the commit the install builds.\n\n$_usage');
  }
  final commit =
      await _commitOf(at) ?? _fail('"$at" is no commit of this repository.');
  if (_loadEntryFiles().isNotEmpty) {
    final (:version, build: _) = await _collect(version: null, at: commit);
    stderr.writeln(
      'Folded the pending entries into $version, at ${commit.substring(0, 8)}: '
      'land $_changelogFile and $_changelogDir as "chore: Ruddr $version".',
    );
    return;
  }
  final sections = _readSections();
  if (sections.isEmpty) {
    _fail(
      'No pending entries and no version in $_changelogFile: nothing to '
      'build as.',
    );
  }
  final newest = sections.first.version;
  final build = await _buildNumber(commit);
  stderr.writeln('No pending entries: kept $newest, nothing to fold.');
  stdout.writeln('$newest+$build');
}

/// Folds the entry files into a version per install, once (changelog/p4 D;
/// L282): [installs] lists the installed commits in history order, one a
/// line, each starting with its commit. Each file goes to the first install
/// whose history holds its landing ([_landingOf]); the first install is
/// 0.1.0, and each later one that brought an entry the next version semver
/// gives its entries ([_Version.after]), one that brought none taking no
/// version. What landed after the last install stays pending.
Future<void> _rebuild({required String? installs}) async {
  if (installs == null) _fail('Pass --installs <file>.\n\n$_usage');
  if (_readSections().isNotEmpty) {
    _fail(
      '$_changelogFile has versions already: rebuild runs once, before any.',
    );
  }

  final (:commits, :histories) = await _installsIn(installs);

  final brought = [for (final _ in commits) <_EntryFile>[]];
  final pending = <_EntryFile>[];
  for (final file in _loadEntryFiles()) {
    final install = await _installOf(
      _basename(file.file),
      file.timestamp,
      histories,
    );
    (install < 0 ? pending : brought[install]).add(file);
  }

  final sections = <String>[];
  _Version? version;
  for (final (index, files) in brought.indexed) {
    if (index > 0 && files.isEmpty) continue;
    version = index == 0
        ? _Version.first
        : _Version.after(version, files.expand((file) => file.entries));
    sections.add(
      _sectionOf(
        '$version',
        files,
        note: index == 0 ? _firstInstall : null,
        at: commits[index],
      ),
    );
  }
  final build = await _buildNumber('HEAD');

  File(
    _changelogFile,
  ).writeAsStringSync('# Changelog\n\n${sections.reversed.join('\n')}');
  final folded = brought.expand((files) => files).toList();
  for (final file in folded) {
    file.file.deleteSync();
  }
  _stamp(version!, build);

  stdout.writeln(
    'Wrote ${sections.length} versions to $_changelogFile, '
    '${_Version.first} to $version, from ${folded.length} files, and '
    'stamped $_pubspec $version+$build; ${pending.length} files stay '
    'pending in $_changelogDir.',
  );
}

/// Names under each version of the changelog that names none the commit it
/// was installed from (L309; startup.md, *The wire only grows*), from
/// [installs], the installed commits in history order as `rebuild` reads
/// them: the first install whose history holds the landings of all its
/// entries, as `rebuild` put them there; 0.1.0's the first install. Exits
/// naming a version whose entries no single install brought, or that comes
/// before an older one's, so no version names a commit it wasn't
/// installed from.
Future<void> _installed({required String? installs}) async {
  if (installs == null) _fail('Pass --installs <file>.\n\n$_usage');
  final sections = _readSections();
  if (sections.isEmpty) _fail('$_changelogFile has no version to name.');
  final (:commits, :histories) = await _installsIn(installs);

  // Oldest first, each version's install after the one before it.
  final named = <String, String>{};
  var after = -1;
  for (final section in sections.reversed) {
    final brought = {
      if (section.entries.isEmpty && after < 0) 0,
      for (final source in section.sources)
        await _installOf(source.name, source.timestamp, histories),
    };
    if (brought.length != 1 || brought.single <= after) {
      _fail(
        '${section.version}: no one install of $installs after the '
        'version before it brought its entries.',
      );
    }
    after = brought.single;
    if (section.at == null) named[section.version] = commits[after];
  }

  final lines = File(_changelogFile).readAsLinesSync();
  final written = <String>[];
  for (final line in lines) {
    written.add(line);
    final heading = _sectionPattern.firstMatch(line);
    if (named[heading?.group(1)] case final commit?) {
      written.add(_installedLine(commit));
    }
  }
  File(_changelogFile).writeAsStringSync('${written.join('\n')}\n');
  stdout.writeln(
    'Named the commit each of ${named.length} versions of $_changelogFile '
    'was installed from; ${sections.length - named.length} named theirs '
    'already.',
  );
}

/// The installed commits [installs] lists, one a line in history order,
/// each starting with its commit, as their full ids, with each one's
/// history, which holds what it brought and all before.
Future<({List<String> commits, List<Set<String>> histories})> _installsIn(
  String installs,
) async {
  final listed = File(installs);
  if (!listed.existsSync()) _fail('No file $installs.');
  final commits = <String>[];
  final histories = <Set<String>>[];
  for (final line in listed.readAsLinesSync()) {
    if (line.trim().isEmpty) continue;
    final named = line.trim().split(RegExp(r'\s+')).first;
    final commit =
        await _commitOf(named) ??
        _fail('$named is no commit of this repository.');
    final history = await _run('git', ['rev-list', commit, '--']);
    commits.add(commit);
    histories.add(const LineSplitter().convert(history ?? '').toSet());
  }
  if (commits.isEmpty) _fail('No installed commits in $installs.');
  return (commits: commits, histories: histories);
}

/// The first of the installs, by their [histories], that holds the
/// landing of the entry file [name], of [timestamp]; -1 for one no install
/// holds, or a file not committed.
Future<int> _installOf(
  String name,
  String timestamp,
  List<Set<String>> histories,
) async {
  final landing = await _landingOf(name, timestamp);
  return landing == null
      ? -1
      : histories.indexWhere((history) => history.contains(landing.commit));
}

/// The full id of the commit [name] names; null for none.
Future<String?> _commitOf(String name) =>
    _run('git', ['rev-parse', '--verify', '-q', '$name^{commit}']);

/// The line under a version's heading naming the [commit] it was installed
/// from, by its first 8 characters (L309).
String _installedLine(String commit) => '<!-- at ${commit.substring(0, 8)} -->';

/// The line under 0.1.0, the first install, which no entry reached.
const _firstInstall = 'The first install of Ruddr.';

/// The folders of each part, as `bake --for` names them. The client goes
/// with the server, whose install brings a change to it.
const _parts = {
  'app': ['ruddr_flutter/'],
  'server': ['ruddr_server/', 'ruddr_client/'],
};

/// The app's folders that only one of its platforms ships, for a mark: its
/// own code, its runner and its fork of the web view's plugin. The phone's
/// are Android's and the iPhone's alike (S548).
const _platforms = {
  'phone': [
    'ruddr_flutter/lib/src/phone/',
    'ruddr_flutter/android/',
    'ruddr_flutter/ios/',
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

  // The pending files, then what each version of the changelog holds.
  final sources = [
    for (final file in _loadEntryFiles())
      _Source(
        name: _basename(file.file),
        unit: file.unit,
        timestamp: file.timestamp,
        entries: file.entries,
      ),
    for (final section in _readSections()) ...section.sources,
  ];
  final baked = <({_Source file, _Landing? landing, String? only})>[];
  for (final file in sources) {
    final landing = await _landingOf(
      file.name,
      file.timestamp,
      folded: file.version != null,
    );
    // A file not committed yet has no landing to tell its part by. An entry
    // a version holds was committed before that version was cut, so one with
    // no landing changed what this repository's history doesn't hold.
    if (landing == null
        ? file.version != null
        : !landing.paths.any((path) => folders.any(path.startsWith))) {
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
    return b.file.name.compareTo(a.file.name);
  });

  final entries = [
    for (final (:file, :landing, :only) in baked)
      for (final entry in file.entries)
        {
          'file': file.name,
          'unit': file.unit,
          'type': entry.type,
          'text': entry.text,
          'commit': landing?.commit,
          'at': landing?.at.toIso8601String(),
          'only': only,
          'version': file.version,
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

/// The commit that added the entry file [name], of [timestamp], when, and
/// the paths it touched; null while the file isn't committed. A file a
/// version of the changelog holds, deleted since, is found in the history
/// all the same.
///
/// A file added on its own, after its change landed (as the first entries
/// were), names that landing by its time: the commit made at that second
/// stands for it, when there is one. So does one a version holds ([folded])
/// that no commit here added: the public history has no commit that brought
/// entries alone.
Future<_Landing?> _landingOf(
  String name,
  String timestamp, {
  bool folded = false,
}) async {
  final path = '$_changelogDir/$name';
  final log = await _run('git', [
    'log',
    '--diff-filter=A',
    '--format=%H %cI',
    '-1',
    '--',
    path,
  ]);
  if (log == null && !folded) return null;

  final added = log == null ? null : await _landing(log);
  if (added != null &&
      added.paths.any(
        (path) => _parts.values.any((folders) => folders.any(path.startsWith)),
      )) {
    return added;
  }

  final at = _parseTimestamp(timestamp);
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

/// The section of [version] in the changelog, its heading followed by the
/// commit it was installed from, [at], as a comment ([_installedLine]);
/// holding [files]' entries in their order, each on one line, its file
/// named after it as a comment, which `bake` finds its landing by; [note]
/// above them, as a line of its own.
String _sectionOf(
  String version,
  List<_EntryFile> files, {
  String? note,
  required String at,
}) {
  final lines = [
    ?note,
    for (final file in files)
      for (final entry in file.entries)
        '- ${entry.type}: ${entry.text} <!-- ${_basename(file.file)} -->',
  ];
  return '## $version\n${_installedLine(at)}\n\n${lines.join('\n')}\n';
}

/// A version heading of the changelog.
final _sectionPattern = RegExp(r'^## (\d+\.\d+\.\d+)\s*$');

/// The line under a version's heading naming the commit it was installed
/// from ([_installedLine]).
final _installedPattern = RegExp(r'^<!-- at ([0-9a-f]{8}) -->$');

/// An entry a version of the changelog holds, its file named after it.
final _foldedPattern = RegExp(
  r'^- ((?:\w+): .+) <!-- (\d{14}-[A-Z][1-9]\d*[a-z]?\.md) -->$',
);

/// The versions of the changelog, the newest first as it lists them, each
/// with its entries; none without one. Exits naming any line under a
/// version that starts as an entry but isn't one, so nothing is lost.
List<_Section> _readSections() {
  final changelog = File(_changelogFile);
  if (!changelog.existsSync()) return const [];
  final sections = <_Section>[];
  final errors = <String>[];
  for (final (index, line) in changelog.readAsLinesSync().indexed) {
    if (_sectionPattern.firstMatch(line) case final heading?) {
      sections.add(_Section(heading.group(1)!));
      continue;
    }
    // The commit it was installed from, the line under its heading.
    final named = sections.isEmpty
        ? null
        : _installedPattern.firstMatch(line.trim());
    if (named != null) {
      sections.last.at ??= named.group(1);
      continue;
    }
    if (sections.isEmpty || !line.startsWith('- ')) continue;
    final match = _foldedPattern.firstMatch(line.trimRight());
    final entry = match?.group(1);
    final error = entry == null
        ? 'expected "- <type>: <Description> <!-- <entry file> -->".'
        : _validateEntry(entry);
    if (error != null) {
      errors.add('$_changelogFile:${index + 1}: $error');
      continue;
    }
    sections.last.entries.add((
      file: match!.group(2)!,
      type: entry!.substring(0, entry.indexOf(':')),
      text: entry.substring(entry.indexOf(':') + 1).trim(),
    ));
  }
  if (errors.isNotEmpty) {
    _fail('Invalid entries in $_changelogFile:\n${errors.join('\n')}');
  }
  return sections;
}

/// Prints the build number of [at], HEAD's unless given, its one line on
/// stdout, as the server's bundle takes it (tool/build_bundle.sh).
Future<void> _number({required String? at}) async {
  final commit =
      await _commitOf(at ?? 'HEAD') ??
      _fail('"${at ?? 'HEAD'}" is no commit of this repository.');
  stdout.writeln(await _buildNumber(commit));
}

/// The build number of [commit]: the commits in its history, raised by
/// [_buildOffsetFile]'s number when that commit's own tree holds one,
/// whatever is checked out, so a commit has one number and a later build a
/// larger one, whatever branch it's built on.
Future<int> _buildNumber(String commit) async {
  final count =
      int.tryParse(
        await _run('git', ['rev-list', '--count', commit, '--']) ?? '',
      ) ??
      _fail('git didn\'t count the commits of $commit.');
  final offset = await _run('git', [
    'rev-parse',
    '--verify',
    '--quiet',
    '$commit:$_buildOffsetFile',
  ]);
  if (offset == null) return count;
  final raised = await _run('git', ['cat-file', 'blob', offset]) ?? '';
  return count +
      (int.tryParse(raised) ??
          _fail('$_buildOffsetFile holds "$raised", which is no number.'));
}

/// Stamps [_pubspec] with [version] and [build], as `0.2.0+812`.
void _stamp(_Version version, int build) {
  final pubspec = File(_pubspec);
  if (!pubspec.existsSync()) _fail('No $_pubspec to stamp.');
  final content = pubspec.readAsStringSync();
  final line = RegExp(r'^version: .*$', multiLine: true);
  if (!line.hasMatch(content)) _fail('$_pubspec has no version line.');
  pubspec.writeAsStringSync(
    content.replaceFirst(line, 'version: $version+$build'),
  );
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

/// A version, as semver writes it.
class _Version {
  const _Version(this.major, this.minor, this.patch);

  /// The first install's (changelog/p4 D).
  static const first = _Version(0, 1, 0);

  /// [text] as a version, as `0.2.0`; null for what isn't one.
  static _Version? parse(String text) {
    final match = RegExp(r'^(\d+)\.(\d+)\.(\d+)$').firstMatch(text);
    if (match == null) return null;
    final [major, minor, patch] = [
      for (var group = 1; group <= 3; group++) int.parse(match.group(group)!),
    ];
    return _Version(major, minor, patch);
  }

  /// The version after [last] that [entries] make, by semver: a breaking
  /// one bumps the major, under 1.0.0 the minor; a `feat` the minor; and
  /// fixes alone the patch. [first] with no [last].
  static _Version after(
    _Version? last,
    Iterable<({String type, String text})> entries,
  ) {
    if (last == null) return first;
    final breaking = entries.any((entry) => entry.text.startsWith('BREAKING.'));
    if (breaking && last.major > 0) return _Version(last.major + 1, 0, 0);
    if (breaking || entries.any((entry) => entry.type == 'feat')) {
      return _Version(last.major, last.minor + 1, 0);
    }
    return _Version(last.major, last.minor, last.patch + 1);
  }

  final int major;
  final int minor;
  final int patch;

  @override
  String toString() => '$major.$minor.$patch';
}

/// A version of the changelog and the entries it holds, in its order.
class _Section {
  _Section(this.version);

  final String version;

  /// The commit it was installed from, by its first 8 characters; null
  /// for one that names none.
  String? at;
  final entries = <({String file, String type, String text})>[];

  /// Its entries, by their files.
  List<_Source> get sources {
    final byFile = <String, List<({String type, String text})>>{};
    for (final (:file, :type, :text) in entries) {
      (byFile[file] ??= []).add((type: type, text: text));
    }
    return [
      for (final MapEntry(key: name, value: entries) in byFile.entries)
        _Source(
          name: name,
          unit: _fileNamePattern.firstMatch(name)!.group(2)!,
          timestamp: _fileNamePattern.firstMatch(name)!.group(1)!,
          entries: entries,
          version: version,
        ),
    ];
  }
}

/// An entry file's entries as `bake` reads them: from the file pending, or
/// from the version of the changelog that holds them.
class _Source {
  _Source({
    required this.name,
    required this.unit,
    required this.timestamp,
    required this.entries,
    this.version,
  });

  final String name;
  final String unit;
  final String timestamp;
  final List<({String type, String text})> entries;

  /// The version that holds it; null while pending.
  final String? version;
}
