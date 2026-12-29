import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'changelog_versions.dart';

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
/// - `cut`: writes the section of a release, what people outside get, on top
///   of `CHANGELOG.md`, from its own lines, and prints its version and build
///   number (S590).
/// - `notes`: prints what GitHub, Google Play or the App Store shows of a
///   release.
/// - `rebuild`: folds the entry files into a version per install, once,
///   from the list of the installed commits (L282).
/// - `installed`: names under each version that names none the commit it
///   was installed from, from the same list (L309).
/// - `bake`: prints the entries of the app or the server as JSON, those of
///   `CHANGELOG.md`'s versions and the pending ones, each with its version
///   and the commit that landed it, for the app's What's new; with
///   `--release`, the releases' own lines and the rest of each instead.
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
    flags: command.flags,
  );
  await command.run(options);
}

final _usage =
    '''
Manages the pending changelog entries in $_changelogDir.

Usage: dart run tool/changelog.dart <command> [options]

Commands:
  add --unit <unit> [--only <where>] [--entry '<type>: <Description>']...
      Add changelog entries for a unit to $_changelogDir. With --only, each
      shows on ${_onlyNames.keys.join(', ')} alone, whatever its commit's
      files say.
  check
      Validate the pending entry files in $_changelogDir.
  preview
      Print the pending entries as they would be collected.
  collect [--version <version>] [--at <commit>]
      Move the pending entries into $_changelogFile under the next version,
      semver's from them unless given, under its heading the commit it is
      installed from, HEAD unless given, delete the entry files, and print
      the version and the build number, as 0.2.0+812, for the install to
      pass to the build. Once a release is cut, the next version counts
      towards the next release, as 1.1.0-14, the fourteenth install since.
  release --at <commit>
      What an install runs, in the tree at the commit it builds: with pending
      entries, collect them under the next version, naming <commit> as the
      one it is installed from, for the install to land as its fold; with
      none, keep the newest version. Either way print the version and the
      build number, as 0.2.0+812, or 1.1.0-14+2431 once a release is cut,
      for the install to pass to the build.
  cut --at <commit> --lines <file> [--version <version>]
      Write the section of a release on top of $_changelogFile: its version,
      semver's from every change since the last release unless given, which
      the first one's is; <commit>, the installed one it is cut from; now;
      and the file's lines, in its order, each an entry that may end in where
      it shows alone, <!-- on desktop --> (phone, windows, macOS or linux),
      and in the changes it tells, <!-- tells <entry file>, <entry file>#2 -->.
      Print the version and the build number of <commit>, as release does.
  notes --version <version> --for github|google-play|app-store
      Print what that place shows of a release: on GitHub its lines, then the
      rest by kind; in a store the lines the phone shows, as many whole ones
      as fit, saying on stderr which don't.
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
  bake --for app|server [--release] [--out <file>]
      Print the entries of the app or the server as JSON, $_changelogFile's
      and the pending ones, the newest landing first, each with its version
      and the commit that landed it. With --release, as a release's build,
      print the releases instead, the newest first, whichever part it's for:
      each one's own lines, then the rest of what its installs brought.''';

/// A command, the options it takes and what it does with them.
class _Command {
  const _Command(
    this.run, {
    this.single = const {},
    this.multi = const {},
    this.flags = const {},
  });

  final FutureOr<void> Function(Map<String, List<String>> options) run;

  /// Options given at most once.
  final Set<String> single;

  /// Options that repeat.
  final Set<String> multi;

  /// Options that take no value.
  final Set<String> flags;
}

final _commands = <String, _Command>{
  'add': _Command(
    (options) => _add(
      unit: options['unit']?.single,
      only: options['only']?.single,
      entries: options['entry'] ?? const [],
    ),
    single: {'unit', 'only'},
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
  'cut': _Command(
    (options) => _cut(
      at: options['at']?.single,
      lines: options['lines']?.single,
      version: options['version']?.single,
    ),
    single: {'at', 'lines', 'version'},
  ),
  'notes': _Command(
    (options) => _notes(
      version: options['version']?.single,
      place: options['for']?.single,
    ),
    single: {'version', 'for'},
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
    (options) => _bake(
      part: options['for']?.single,
      release: options.containsKey('release'),
      out: options['out']?.single,
    ),
    single: {'for', 'out'},
    flags: {'release'},
  ),
};

/// Reads `--name value` and `--name=value` options, and [flags]' `--name`,
/// refusing any other.
Map<String, List<String>> _parseOptions(
  List<String> arguments, {
  required Set<String> single,
  required Set<String> multi,
  required Set<String> flags,
}) {
  final options = <String, List<String>>{};
  for (var i = 0; i < arguments.length; i++) {
    final argument = arguments[i];
    if (!argument.startsWith('--')) _fail('Unexpected argument "$argument".');

    final equals = argument.indexOf('=');
    final name = argument.substring(2, equals == -1 ? null : equals);
    if (equals == -1 && flags.contains(name)) {
      options[name] = const [];
      continue;
    }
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
  required String? only,
  required List<String> entries,
}) async {
  if (only != null && !_onlyNames.containsKey(only)) {
    _fail('Pass --only ${_onlyNames.keys.join('|')}.');
  }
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
    final normalized = _marked(_normalizeEntry(entry), _onlyNames[only]);
    final (_, error) = _readChange(normalized);
    if (error != null) _fail('Invalid entry "$entry": $error');
    added.add(normalized);
  }

  if (added.isEmpty) {
    if (!interactive) {
      _fail('No entries given. Pass at least one --entry "<type>: <Text>".');
    }
    added.addAll(_promptEntries(on: _onlyNames[only]));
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
    next = _nextInstall(sections, files.expand((file) => file.entries));
  }
  if (sections.any((section) => section.version == '$next')) {
    _fail('$_changelogFile already has a "## $next" section.');
  }
  final build = await _buildNumber(installed);

  _insert(_sectionOf('$next', files, at: installed));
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

/// The version of the install that brings [entries] over [sections]'
/// versions: before any release, the one semver gives them after the newest;
/// once one is cut, the one it gives every change since the last release,
/// counted, as `1.1.0-14` for the fourteenth install since (S590;
/// first-release/c1).
_Version _nextInstall(List<_Section> sections, Iterable<_Change> entries) {
  final last = sections.indexWhere((section) => section.isRelease);
  if (last == -1) return _Version.after(_newestOf(sections), entries);
  final since = sections.take(last);
  return _Version.after(sections[last].number, [
    for (final changes in _changesIn(since.toList()).values) ...changes,
    ...entries,
  ]).counted(since.length + 1);
}

/// The newest version of [sections], as semver orders them; null for none.
_Version? _newestOf(List<_Section> sections) => sections.isEmpty
    ? null
    : sections
          .map((section) => section.number)
          .reduce((a, b) => b.compareTo(a) > 0 ? b : a);

/// Writes [section] into the changelog above the latest version, keeping
/// anything before it in place.
void _insert(String section) {
  final changelog = File(_changelogFile);
  final lines = changelog.existsSync()
      ? changelog.readAsLinesSync()
      : const ['# Changelog'];

  var insertAt = lines.indexWhere((line) => line.startsWith('## '));
  if (insertAt == -1) insertAt = lines.length;

  final head = lines.take(insertAt).join('\n');
  final tail = lines.skip(insertAt).join('\n');

  changelog.writeAsStringSync(
    [
      if (head.trim().isNotEmpty) '${head.trimRight()}\n\n',
      section,
      if (tail.isNotEmpty) '\n$tail\n',
    ].join(),
  );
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
  final newest =
      _newestOf(_readSections()) ??
      _fail(
        'No pending entries and no version in $_changelogFile: nothing to '
        'build as.',
      );
  final build = await _buildNumber(commit);
  stderr.writeln('No pending entries: kept $newest, nothing to fold.');
  stdout.writeln('$newest+$build');
}

/// Cuts a release, what people outside get (changelog.md, *Releases*;
/// first-release/c1; S590): writes its section on top of the changelog,
/// under [version], or the one semver gives every change since the last
/// release; naming [at], the installed commit it is cut from, as the one
/// its build number is; with [lines]' own, in its order. Prints the version
/// and the build number. Refuses, writing nothing, while an entry is
/// pending, since no install brought it yet, and at a commit that doesn't
/// hold each install since the last release, whose changes it counts.
Future<void> _cut({
  required String? at,
  required String? lines,
  required String? version,
}) async {
  if (at == null || lines == null) {
    _fail(
      'Pass --at <commit>, the installed commit the release is cut from, and '
      '--lines <file>, its own lines.\n\n$_usage',
    );
  }
  final commit =
      await _commitOf(at) ?? _fail('"$at" is no commit of this repository.');
  final pending = _loadEntryFiles();
  if (pending.isNotEmpty) {
    _fail(
      '${pending.length} entry files are pending in $_changelogDir: a '
      'release holds what an install brought, so install them first.',
    );
  }

  final sections = _readSections();
  final last = sections.indexWhere((section) => section.isRelease);
  final since = last == -1 ? sections : sections.sublist(0, last);
  final history = {
    for (final held in const LineSplitter().convert(
      await _run('git', ['rev-list', commit, '--']) ?? '',
    ))
      held.substring(0, 8),
  };
  for (final install in since) {
    if (install.at case final from? when !history.contains(from)) {
      _fail(
        '${commit.substring(0, 8)} doesn\'t hold ${install.version}, '
        'installed from $from: cut the release from that commit or a later '
        'one.',
      );
    }
  }
  final _Version next;
  if (version != null) {
    final named = _Version.parse(version.trim());
    next = named != null && named.count == null
        ? named
        : _fail('"$version" is no release\'s version: pass one as 1.1.0.');
  } else if (last == -1) {
    _fail(
      '$_changelogFile has no release to count from: name the first one\'s '
      'version with --version.',
    );
  } else {
    next = _Version.after(sections[last].number, [
      for (final changes in _changesIn(since).values) ...changes,
    ]);
  }
  final newest = _newestOf(sections);
  if (newest != null && next.compareTo(newest) <= 0) {
    _fail('$next isn\'t after $newest, the newest version.');
  }

  final own = _linesIn(
    lines,
    brought: _changesIn(since),
    since: last == -1 ? null : sections[last].version,
  );
  final build = await _buildNumber(commit);
  final released = DateTime.now().toUtc();
  _insert(
    '## $next\n${_installedLine(commit)}\n${_releasedLine(released)}\n\n'
    '${own.map((line) => '- ${line.written}').join('\n')}\n',
  );
  stderr.writeln(
    'Cut $next at ${commit.substring(0, 8)} with ${own.length} lines: land '
    '$_changelogFile as "chore: Ruddr $next", the commit to build it from.',
  );
  stdout.writeln('$next+$build');
}

/// The lines of the release that [path] lists, in its order, each an entry
/// as an entry file's, with what may end it ([_ReleaseLine]). Exits naming
/// each that isn't one, or that tells a change none of the installs since
/// the last release, [since], [brought], or that another line tells.
List<_ReleaseLine> _linesIn(
  String path, {
  required Map<String, List<_Change>> brought,
  required String? since,
}) {
  final file = File(path);
  if (!file.existsSync()) _fail('No file $path.');
  final (:entries, :errors) = _readEntries(file.readAsStringSync());
  final lines = <_ReleaseLine>[];
  final told = <({String file, int place})>{};
  for (final (:line, lines: written) in entries) {
    final (read, error) = _ReleaseLine.read(_joined(written).single);
    if (read == null) {
      errors.add((line: line, error: error!));
      continue;
    }
    lines.add(read);
    for (final (:file, :place) in read.tells) {
      final changes = brought[file]?.length ?? 0;
      final named = place == null ? file : '$file#$place';
      if (changes < (place ?? 1)) {
        errors.add((
          line: line,
          error:
              '$named is no change an install '
              '${since == null ? '' : 'since $since '}brought.',
        ));
      } else if (place == null && changes > 1) {
        errors.add((
          line: line,
          error:
              '$file holds $changes changes: name the one it tells by its '
              'place, $file#1 to $file#$changes.',
        ));
      } else if (!told.add((file: file, place: place ?? 1))) {
        errors.add((line: line, error: '$named is told already.'));
      }
    }
  }
  if (errors.isNotEmpty) {
    errors.sort((a, b) => a.line.compareTo(b.line));
    _fail(
      'Invalid lines for a release (see $_changelogDir/README.md):\n'
      '${errors.map((e) => '  $path:${e.line}: ${e.error}').join('\n')}',
    );
  }
  if (lines.isEmpty) {
    _fail('$path has no line: a release says what matters in it.');
  }
  return lines;
}

/// The changes [installs] brought, by their entry files, each file's in the
/// order it was collected, which places them, and each once: a file a merge
/// brought back is collected again.
Map<String, List<_Change>> _changesIn(List<_Section> installs) {
  final changes = <String, Set<_Change>>{};
  for (final install in installs.reversed) {
    for (final (:file, :change) in install.entries) {
      (changes[file] ??= {}).add(change);
    }
  }
  return changes.map((file, changes) => MapEntry(file, [...changes]));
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
  // A release names its commit as it's cut, and no install brought it.
  final sections = [
    for (final section in _readSections())
      if (!section.isRelease) section,
  ];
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
    if (named[versionHeadedBy(line)] case final commit?) {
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

/// The line that makes a version a release, under its commit's: when it was
/// cut, [at], in UTC (S590). None of its lines names an entry file as an
/// install's entry does, so neither reads as the other.
String _releasedLine(DateTime at) =>
    '<!-- released ${at.toIso8601String().split('.').first}Z -->';

/// The line under 0.1.0, the first install, which no entry reached.
const _firstInstall = 'The first install of Ruddr.';

/// The folders of each part, as `bake --for` names them. The client goes
/// with the server, whose install brings a change to it.
const _parts = {
  'app': ['ruddr_flutter/'],
  'server': ['ruddr_server/', 'ruddr_client/'],
};

/// The app's folders that only one of its platforms ships, for a mark: its
/// own code, its runner and its forks of plugins. The phone's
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
  'linux': [
    'ruddr_flutter/linux/',
    'ruddr_flutter/third_party/flutter_local_notifications_linux/',
  ],
};

/// The tests in the parts' folders, which no platform ships.
const _testFolders = [
  'ruddr_flutter/test/',
  'ruddr_flutter/integration_test/',
  'ruddr_client/test/',
  'ruddr_server/test/',
];

Future<void> _bake({
  required String? part,
  required bool release,
  required String? out,
}) async {
  if (!_parts.containsKey(part)) _fail('Pass --for ${_parts.keys.join('|')}.');

  final entries = release ? await _releases() : await _installs(part!);
  final json = '${const JsonEncoder.withIndent('  ').convert(entries)}\n';

  if (out == null) {
    stdout.write(json);
  } else {
    File(out).writeAsStringSync(json);
    stdout.writeln('Wrote ${entries.length} entries to $out');
  }
}

/// What an install of [part] bakes: the pending files' entries and what each
/// install's version of the changelog holds, the newest landing first. A
/// release's lines tell what the installs under it brought, so an install
/// leaves them out.
Future<List<Map<String, Object?>>> _installs(String part) async => [
  for (final (:file, :landing) in await _landedIn(
    [part],
    [
      for (final file in _loadEntryFiles())
        _Source(
          name: _basename(file.file),
          unit: file.unit,
          timestamp: file.timestamp,
          entries: file.entries,
        ),
      for (final section in _readSections()) ...section.sources,
    ],
  ))
    for (final entry in file.entries)
      _bakedEntry(
        file,
        entry,
        landing,
        version: file.version,
        files: part == 'app' && landing != null ? _platformOf(landing) : null,
      ),
];

/// What a release's build bakes: each release, the newest first, down to
/// the first, its own lines and then the rest of it (changelog.md,
/// *Releases*). A line's file is its release's version, which no entry file
/// is named, so a device that showed 1.0.0's lines finds 1.1.0's new.
Future<List<Map<String, Object?>>> _releases() async {
  final sections = _readSections();
  final entries = <Map<String, Object?>>[];
  for (final release in sections.where((section) => section.isRelease)) {
    final commit = await _commitOf(release.at!);
    for (final line in release.lines) {
      entries.add({
        'file': release.version,
        'unit': '',
        'type': line.type,
        'text': line.text,
        'commit': commit,
        'at': release.released!.toIso8601String(),
        'only': line.only,
        'version': release.version,
        'release': 'line',
        if (line.on == _desktop) 'shows': _desktop,
      });
    }
    entries.addAll(await _restOf(release, sections));
  }
  return entries;
}

/// The rest of [release], one of [sections]: what the installs since the
/// release before it brought, the app's and the server's, less what its
/// lines tell, the newest landing first. The first release has none.
Future<List<Map<String, Object?>>> _restOf(
  _Section release,
  List<_Section> sections,
) async {
  final older = sections.skip(sections.indexOf(release) + 1).toList();
  final last = older.indexWhere((section) => section.isRelease);
  if (last == -1) return const [];
  final told = {
    for (final line in release.lines)
      for (final (:file, :place) in line.tells) (file: file, place: place ?? 1),
  };
  final rest = [
    for (final MapEntry(key: name, value: changes) in _changesIn(
      older.sublist(0, last),
    ).entries)
      if ([
            for (final (index, change) in changes.indexed)
              if (!told.contains((file: name, place: index + 1))) change,
          ]
          case final left when left.isNotEmpty)
        _Source.named(name, left, version: release.version),
  ];
  return [
    for (final (:file, :landing) in await _landedIn(_parts.keys, rest))
      for (final entry in file.entries)
        {
          ..._bakedEntry(
            file,
            entry,
            landing,
            version: release.version,
            // One the server's install brings too shows wherever it runs.
            files: landing == null || _shipped('server', landing).isNotEmpty
                ? null
                : _platformOf(landing),
          ),
          'release': 'rest',
        },
  ];
}

/// The [sources] whose landing changed one of [parts], each with it, the
/// newest landing first, and one not committed yet before them all.
Future<List<({_Source file, _Landing? landing})>> _landedIn(
  Iterable<String> parts,
  List<_Source> sources,
) async {
  final landed = <({_Source file, _Landing? landing})>[];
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
        : !parts.any((part) => _changed(part, landing))) {
      continue;
    }
    landed.add((file: file, landing: landing));
  }

  return landed..sort((a, b) {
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
}

/// Whether [landing] changed [part], whose install then brings it.
bool _changed(String part, _Landing landing) =>
    landing.paths.any((path) => _parts[part]!.any(path.startsWith));

/// What [landing] changed that [part] ships: its paths there but the tests'.
List<String> _shipped(String part, _Landing landing) => [
  for (final path in landing.paths)
    if (_parts[part]!.any(path.startsWith) &&
        !_testFolders.any(path.startsWith))
      path,
];

/// [entry] of [file] as a build carries it: for where it says it shows
/// alone, else for [files], the one platform its commit's files are of.
Map<String, Object?> _bakedEntry(
  _Source file,
  _Change entry,
  _Landing? landing, {
  required String? version,
  required String? files,
}) => {
  'file': file.name,
  'unit': file.unit,
  'type': entry.type,
  'text': entry.text,
  'commit': landing?.commit,
  'at': landing?.at.toIso8601String(),
  'only': entry.on ?? files,
  'version': version,
};

/// Where a release's notes go, each with its name and how many characters
/// it takes; GitHub's takes any.
const _places = {
  'github': (name: 'GitHub', takes: null),
  'google-play': (name: 'Google Play', takes: 500),
  'app-store': (name: 'The App Store', takes: 4000),
};

/// Prints what [place] shows of the release [version]: on GitHub, its lines
/// and then the rest by kind, folded as the app folds it; in a store, whose
/// app is the phone's, the lines the phone shows, in their order, as many
/// whole ones as it takes, saying on stderr which it left out. A store's
/// text ends with its last line, with no line feed after it to count.
Future<void> _notes({required String? version, required String? place}) async {
  final (:name, :takes) =
      _places[place] ?? _fail('Pass --for ${_places.keys.join('|')}.');
  if (version == null) _fail('Pass --version <version>.');
  final sections = _readSections();
  final release = sections
      .where((section) => section.isRelease && section.version == version)
      .firstOrNull;
  if (release == null) _fail('$_changelogFile has no release $version.');

  if (takes == null) {
    final rest = await _restOf(release, sections);
    stdout.writeln(
      [
        for (final line in release.lines) '- ${line.text}',
        if (rest.isNotEmpty) ...[
          '\n<details>\n<summary>${rest.length} smaller '
              '${rest.length == 1 ? 'change' : 'changes'}</summary>',
          for (final (kind, types) in _kinds)
            if ([
                  for (final change in rest)
                    if (types.contains(change['type'])) '- ${change['text']}',
                ]
                case final changes when changes.isNotEmpty)
              '\n**$kind**\n\n${changes.join('\n')}',
          '\n</details>',
        ],
      ].join('\n'),
    );
    return;
  }

  // A store shows its text as it's written, so the marks of code go.
  final lines = [
    for (final line in release.lines)
      if (line.on == null || line.on == 'phone')
        '• ${line.text.replaceAll('`', '')}',
  ];
  var fits = 0;
  while (fits < lines.length &&
      lines.take(fits + 1).join('\n').length <= takes) {
    fits++;
  }
  if (fits == 0) {
    _fail(
      lines.isEmpty
          ? 'No line of $version shows on the phone.'
          : '$name takes $takes characters, and the first line of $version '
                'that the phone shows has ${lines.first.length}.',
    );
  }
  if (fits < lines.length) {
    stderr.writeln(
      '$name takes $takes characters, so it leaves out:\n'
      '${lines.skip(fits).join('\n')}',
    );
  }
  stdout.write(lines.take(fits).join('\n'));
}

/// The kinds of change as the app names and orders them, each with the
/// types of its entries.
const _kinds = [
  ('New', ['feat']),
  ('Fixed', ['fix']),
  ('Faster', ['perf']),
  ('Changed', ['refactor', 'docs', 'chore']),
];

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
  final shipped = _shipped('app', landing);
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
        '- ${_marked('${entry.type}: ${entry.text}', entry.on)} '
            '<!-- ${_basename(file.file)} -->',
  ];
  return '## $version\n${_installedLine(at)}\n\n${lines.join('\n')}\n';
}

/// An entry a version of the changelog holds, its file named after it.
final _foldedPattern = RegExp(
  r'^- ((?:\w+): .+) <!-- (\d{14}-[A-Z][1-9]\d*[a-z]?\.md) -->$',
);

/// The versions of the changelog, the newest first as it lists them, each
/// with its entries, a release's with its lines; none without one. Exits
/// naming any line under a version that starts as an entry but isn't one of
/// its, so nothing is lost.
List<_Section> _readSections() {
  final changelog = File(_changelogFile);
  if (!changelog.existsSync()) return const [];
  final sections = <_Section>[];
  final errors = <String>[];
  for (final version in versionsIn(changelog.readAsLinesSync())) {
    final section = _Section(version);
    sections.add(section);
    for (final (:number, text: line) in version.others) {
      if (!line.startsWith('- ')) continue;
      if (section.isRelease) {
        final (read, error) = _ReleaseLine.read(line.substring(2).trimRight());
        if (read != null) {
          section.lines.add(read);
        } else {
          errors.add('$_changelogFile:$number: $error');
        }
        continue;
      }
      final match = _foldedPattern.firstMatch(line.trimRight());
      final (change, error) = match == null
          ? (null, 'expected "- <type>: <Description> <!-- <entry file> -->".')
          : _readChange(match.group(1)!);
      if (change == null) {
        errors.add('$_changelogFile:$number: $error');
        continue;
      }
      section.entries.add((file: match!.group(2)!, change: change));
    }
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

    final (:entries, errors: wrong) = _readEntries(entity.readAsStringSync());
    final lines = [for (final entry in entries) ...entry.lines];
    final changes = <_Change>[];
    for (final (:line, lines: written) in entries) {
      final (change, error) = _readChange(_joined(written).single);
      if (change != null) {
        changes.add(change);
      } else {
        wrong.add((line: line, error: error!));
      }
    }
    wrong.sort((a, b) => a.line.compareTo(b.line));
    errors.addAll([for (final (:line, :error) in wrong) '$name:$line: $error']);

    if (lines.isEmpty && !errors.any((e) => e.startsWith('$name:'))) {
      errors.add('$name: has no entries.');
    }

    files.add(
      _EntryFile(
        file: entity,
        timestamp: timestamp,
        unit: match.group(2)!,
        lines: lines,
        entries: changes,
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

/// The entries [source] lists, each its lines as written, those indented
/// continuing the one before, e.g. when wrapped, with its first one's
/// number; and what is wrong with any other line, by its number.
({
  List<({int line, List<String> lines})> entries,
  List<({int line, String error})> errors,
})
_readEntries(String source) {
  final entries = <({int line, List<String> lines})>[];
  final errors = <({int line, String error})>[];
  for (final (index, line) in const LineSplitter().convert(source).indexed) {
    if (line.trim().isEmpty) continue;

    if (line.startsWith(RegExp(r'\s')) && entries.isNotEmpty) {
      entries.last.lines.add(line.trimRight());
      continue;
    }

    final error = line.startsWith('- ')
        ? _validateEntry(line.substring(2))
        : 'expected a list item starting with "- ".';
    if (error != null) {
      errors.add((line: index + 1, error: error));
    } else {
      entries.add((line: index + 1, lines: [line.trimRight()]));
    }
  }
  return (entries: entries, errors: errors);
}

/// The entries [lines] write, each with its continuing lines joined to it.
List<String> _joined(List<String> lines) {
  final joined = <String>[];
  for (final line in lines) {
    if (line.startsWith('- ')) {
      joined.add(line.substring(2));
    } else {
      joined.last = '${joined.last} ${line.trim()}';
    }
  }
  return joined;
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

/// Asks for entries, one a line, each showing on [on] alone when given.
List<String> _promptEntries({String? on}) {
  stdout.writeln(
    'Enter the changelog entries, one per line, as "<type>: <Description>" '
    '(e.g. "fix: Find says when it finds nothing."). Leave empty to finish.',
  );

  final entries = <String>[];
  while (true) {
    stdout.write('> ');
    final line = stdin.readLineSync();
    if (line == null || line.trim().isEmpty) return entries;

    final entry = _marked(_normalizeEntry(line), on);
    final (_, error) = _readChange(entry);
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
    required this.entries,
  });

  final File file;
  final String timestamp;
  final String unit;

  /// Its lines as written: each entry's, and those continuing it.
  final List<String> lines;

  /// Its entries, each with its continuing lines joined to it.
  final List<_Change> entries;
}

class _Landing {
  _Landing({required this.commit, required this.at, required this.paths});

  final String commit;
  final DateTime at;
  final List<String> paths;
}

/// A version, as semver writes it and orders it: an install's on the way to
/// a release, as `1.1.0-14`, comes before that release's, `1.1.0`, and after
/// the installs counted before it.
class _Version implements Comparable<_Version> {
  const _Version(this.major, this.minor, this.patch, [this.count]);

  /// The first install's (changelog/p4 D).
  static const first = _Version(0, 1, 0);

  /// [text] as a version, as `0.2.0` or `1.1.0-14`; null for what isn't one.
  static _Version? parse(String text) {
    final match = RegExp(r'^(\d+)\.(\d+)\.(\d+)(?:-(\d+))?$').firstMatch(text);
    if (match == null) return null;
    final [major, minor, patch] = [
      for (var group = 1; group <= 3; group++) int.parse(match.group(group)!),
    ];
    final count = match.group(4);
    return _Version(
      major,
      minor,
      patch,
      count == null ? null : int.parse(count),
    );
  }

  /// The version after [last] that [entries] make, by semver: a breaking
  /// one bumps the major, under 1.0.0 the minor; a `feat` the minor; and
  /// fixes alone the patch. [first] with no [last].
  static _Version after(_Version? last, Iterable<_Change> entries) {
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

  /// Which install on the way to this version it is, since the last
  /// release; null for a release's, and for an install's before the first.
  final int? count;

  /// This version, as its [count]th install names it.
  _Version counted(int count) => _Version(major, minor, patch, count);

  @override
  int compareTo(_Version other) {
    for (final (own, others) in [
      (major, other.major),
      (minor, other.minor),
      (patch, other.patch),
    ]) {
      if (own != others) return own.compareTo(others);
    }
    return switch ((count, other.count)) {
      (null, null) => 0,
      (null, _) => 1,
      (_, null) => -1,
      (final own?, final others?) => own.compareTo(others),
    };
  }

  @override
  String toString() => '$major.$minor.$patch${count == null ? '' : '-$count'}';
}

/// A version of the changelog: an install's, with the entries it holds in
/// its order, or a release's, with its lines.
class _Section {
  _Section(this._read);

  /// Its heading and what stands under it, as [versionsIn] reads them.
  final ChangelogVersion _read;

  String get version => _read.version;
  String? get at => _read.at;
  DateTime? get released => _read.released;
  bool get isRelease => _read.isRelease;

  final entries = <({String file, _Change change})>[];

  /// A release's own lines, in their order; none for an install's version.
  final lines = <_ReleaseLine>[];

  _Version get number => _Version.parse(version)!;

  /// Its entries, by their files.
  List<_Source> get sources {
    final byFile = <String, List<_Change>>{};
    for (final (:file, :change) in entries) {
      (byFile[file] ??= []).add(change);
    }
    return [
      for (final MapEntry(key: name, value: entries) in byFile.entries)
        _Source.named(name, entries, version: version),
    ];
  }
}

/// Where an entry or a line of a release can show alone: on the desktop, as
/// one about keys does, on the phone, or on one system.
const _desktop = 'desktop';
final _alone = [_desktop, ..._platforms.keys];

/// Each of [_alone] by its name in `add --only`, which has a Mac's as `mac`.
final _onlyNames = {for (final on in _alone) on == 'macOS' ? 'mac' : on: on};

/// A change as an entry writes it: its type, its words, and the one of
/// [_alone] it shows on, when it says one ([_marked]); null where its
/// commit's files decide.
typedef _Change = ({String type, String text, String? on});

/// [entry], ending in the comment that says it shows on [on] alone; as it is
/// for null.
String _marked(String entry, String? on) =>
    on == null ? entry : '$entry <!-- on $on -->';

/// [entry] as a change, or what is wrong with it.
(_Change?, String?) _readChange(String entry) {
  final (line, error) = _ReleaseLine.read(entry, telling: false);
  if (line == null) return (null, error);
  return ((type: line.type, text: line.text, on: line.on), null);
}

/// What an entry or a line of a release may end in, a comment the
/// changelog's page doesn't show.
final _asidePattern = RegExp(r'^(.*\S)\s*<!--\s*(.*?)\s*-->$');

/// A change by its entry file and its place in it, for a file of several.
final _toldPattern = RegExp(
  r'^(\d{14}-[A-Z][1-9]\d*[a-z]?\.md)(?:#([1-9]\d*))?$',
);

/// A line of a release (changelog.md, *Releases*): an entry as an entry
/// file's, written for the people who use Ruddr; where it shows, when that
/// isn't everywhere, `<!-- on desktop -->`; and the changes it tells, which
/// the release's rest then leaves out,
/// `<!-- tells 20261112190638-L81.md, 20261112190638-L82.md#2 -->`.
class _ReleaseLine {
  _ReleaseLine({
    required this.type,
    required this.text,
    required this.on,
    required this.tells,
  });

  /// [entry] as a line, or what is wrong with it; not [telling], as an entry
  /// of `changelog.d`, which is a change itself and tells none.
  static (_ReleaseLine?, String?) read(String entry, {bool telling = true}) {
    var words = entry.trim();
    String? on;
    var tells = const <({String file, int? place})>[];
    for (
      var aside = _asidePattern.firstMatch(words);
      aside != null;
      aside = _asidePattern.firstMatch(words)
    ) {
      words = aside.group(1)!;
      final [says, ...named] = aside.group(2)!.split(RegExp(r'[,\s]+'));
      final told = [
        for (final name in named)
          if (_toldPattern.firstMatch(name) case final match?)
            (
              file: match.group(1)!,
              place: match.group(2) == null ? null : int.parse(match.group(2)!),
            ),
      ];
      if (says == 'on' &&
          on == null &&
          named.length == 1 &&
          _alone.contains(named.single)) {
        on = named.single;
      } else if (telling &&
          says == 'tells' &&
          tells.isEmpty &&
          told.isNotEmpty &&
          told.length == named.length) {
        tells = told;
      } else {
        return (null, _unread('<!-- ${aside.group(2)} -->', telling: telling));
      }
    }
    if (_validateEntry(words) case final error?) return (null, error);
    if (words.contains('<!--')) {
      final said = words.substring(words.indexOf('<!--'));
      return (null, _unread(said, telling: telling));
    }
    return (
      _ReleaseLine(
        type: words.substring(0, words.indexOf(':')),
        text: words.substring(words.indexOf(':') + 1).trim(),
        on: on,
        tells: tells,
      ),
      null,
    );
  }

  static String _unread(String said, {required bool telling}) {
    final alone = '<!-- on ${_alone.join('|')} -->';
    return telling
        ? '"$said" says neither where the line shows alone, as $alone, nor '
              'the changes it tells, as '
              '<!-- tells <entry file>, <entry file>#2 -->, each once, at its '
              'end.'
        : '"$said" doesn\'t say where the entry shows alone, as $alone, once, '
              'at its end.';
  }

  final String type;
  final String text;

  /// The one of [_alone] it shows on; null for everywhere.
  final String? on;

  /// The changes it tells, each by its entry file, and by its place in one
  /// that holds several.
  final List<({String file, int? place})> tells;

  /// The one platform it shows on, as a change's `only` names it; null for
  /// one that shows on all, or on the desktop's three.
  String? get only => on == _desktop ? null : on;

  /// The line as the changelog writes it.
  String get written {
    final told = [
      for (final (:file, :place) in tells)
        place == null ? file : '$file#$place',
    ];
    return [
      _marked('$type: $text', on),
      if (told.isNotEmpty) '<!-- tells ${told.join(', ')} -->',
    ].join(' ');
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

  /// The entry file [name]'s, which says its unit and its time.
  factory _Source.named(
    String name,
    List<_Change> entries, {
    required String version,
  }) {
    final match = _fileNamePattern.firstMatch(name)!;
    return _Source(
      name: name,
      unit: match.group(2)!,
      timestamp: match.group(1)!,
      entries: entries,
      version: version,
    );
  }

  final String name;
  final String unit;
  final String timestamp;
  final List<_Change> entries;

  /// The version that holds it, or the release that brings it; null while
  /// pending.
  final String? version;
}
