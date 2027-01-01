import 'dart:convert';
import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';

import '../reviews/review_diff.dart' show PatchedFile, patchedFilesOf;
import '../word_list.dart';
import 'landing.dart';
import 'migration_remake.dart' show MigrationRemake, PatchMigration;
import 'review_worktrees.dart';

/// A line of units (S806; lands.md, *A line of units*): units that stand one
/// over another, joined and tested on a machine of their team's own, each a
/// commit whose subject starts with its unit's name, which land as one pull
/// request, their commits kept.

/// A commit of a line, as git gives it ([Landing.lineOf]).
typedef CommitOfLine = ({
  String commit,
  List<String> parents,
  String tree,
  String subject,
});

/// A unit as its commit of a line is read against it: its [name]; whether it
/// [isOver], landed or dropped; the [patch] it passed with, null while it
/// hasn't passed here; where it stands then, [unpassed], as `is held, not
/// passed`, and whose reading by mail is its pass, [reviewers]; the unit it's
/// built [over], and each it [needs], that one and the one it starts after,
/// while they haven't landed; and what else it [lacks] to land, each as words
/// after its name.
typedef LineUnit = ({
  String name,
  bool isOver,
  String? patch,
  String? unpassed,
  Set<String> reviewers,
  String? over,
  List<String> needs,
  List<String> lacks,
});

/// Who read a unit's commit in a line, joined by hand there or read by mail,
/// as `--read`'s file says it: its [unit], the [id] of the patch they read
/// ([LineCommit.id]), the [reader], and the [note] after them.
typedef LineRead = ({String unit, String id, String reader, String note});

/// A commit of a line as it was read ([LineReading.read]).
final class LineCommit {
  const LineCommit({
    required this.commit,
    required this.tree,
    required this.name,
    this.message,
    this.id,
    this.reader,
    this.byMail = false,
    this.lacks = const [],
  });

  final String commit;
  final String tree;

  /// The unit its subject starts with, whether the team has it or not.
  final String name;

  /// The message its unit lands with; null for one not given.
  final String? message;

  /// `git patch-id --stable` of its patch, the migration of its unit made
  /// again in it taken as its pass has it, so a line laid again, whose
  /// migrations take new names, keeps it; null for one that changes nothing.
  final String? id;

  /// Who read it, joined by hand or by mail; null for one that is what its
  /// unit's pass gave.
  final String? reader;

  /// Whether that reading is its unit's pass, as it has none in Ruddr.
  final bool byMail;

  /// What it lacks to land, each as words after its unit's name.
  final List<String> lacks;
}

/// A line as it was read ([LineReading.read]): the commit it stands on, its
/// commits, the first first, what the line itself [lacks], and the team's
/// units that somebody read and that aren't in it, [out].
final class LandLine {
  const LandLine({
    required this.base,
    required this.head,
    required this.commits,
    required this.lacks,
    this.out = const [],
  });

  final String base;
  final String head;
  final List<LineCommit> commits;
  final List<String> lacks;
  final List<String> out;

  /// Whether each of its units can land with it.
  bool get stands =>
      lacks.isEmpty && commits.every((commit) => commit.lacks.isEmpty);

  /// What it lacks, a line each: its own first, then each commit's, in its
  /// order.
  List<String> get lacking => [
    ...lacks,
    for (final commit in commits)
      for (final each in commit.lacks) '${commit.name} $each',
  ];

  /// What `--dry` prints: how many are ready, what's lacking ([lacking]),
  /// the units read that aren't in it ([out]), then those ready, one joined
  /// by hand or read by mail with who read it.
  String get words {
    final ready = [
      for (final commit in commits)
        if (commit.lacks.isEmpty) commit,
    ];
    List<String> read({required bool byMail}) => [
      for (final commit in ready)
        if (commit.reader case final reader? when commit.byMail == byMail)
          '${commit.name} ($reader)',
    ];
    final passed = [
      for (final commit in ready)
        if (commit.reader == null) commit.name,
    ];
    return [
      '${commits.length} ${commits.length == 1 ? 'commit' : 'commits'} from '
          '${base.substring(0, 7)} to ${head.substring(0, 7)} · '
          '${ready.length} ready'
          '${ready.length == commits.length ? '' : ', ${commits.length - ready.length} not'}',
      ...lacking,
      if (out.isNotEmpty) 'read, and not in the line: ${out.join(' ')}',
      if (passed.isNotEmpty) 'as passed: ${passed.join(' ')}',
      if (read(byMail: false) case final joined when joined.isNotEmpty)
        'joined by hand, read: ${joined.join(', ')}',
      if (read(byMail: true) case final mailed when mailed.isNotEmpty)
        'read by mail: ${mailed.join(', ')}',
    ].join('\n');
  }
}

/// A test that failed on GitHub (S806): the [job] it failed in, its [file]
/// from its package's folder, and its [name], empty for a file that failed as
/// it loaded.
typedef FailedTest = ({String job, String file, String name});

/// How many commits GitHub's rebase merging takes in one pull request
/// (docs.github.com, *Repository limits*, read 2026-12-27).
const mostInALine = 100;

/// The unit [subject], a commit's, starts with, up to its first space or
/// colon: `S80` of `S80: Adds it` and of `S80 feat: Add it`.
String lineUnitOf(String subject) =>
    RegExp(r'^[^\s:]*').firstMatch(subject.trimLeft())![0]!;

/// Each unit's message in [text], a line each after its unit's name, as
/// `S80 feat: Add S80`; a unit named twice is in [twice].
({Map<String, String> messages, List<String> twice}) lineMessagesIn(
  String text,
) {
  final messages = <String, String>{};
  final twice = <String>[];
  for (final line in const LineSplitter().convert(text)) {
    if (line.trim().isEmpty) continue;
    final name = lineUnitOf(line);
    final message = line
        .trimLeft()
        .substring(name.length)
        .replaceFirst(RegExp(r'^:?\s*'), '')
        .trim();
    if (messages.containsKey(name)) {
      twice.add(name);
    } else {
      messages[name] = message;
    }
  }
  return (messages: messages, twice: twice);
}

/// What [text], `--read`'s file, names, a line each: a unit, the id of the
/// patch read, then its reader, as `S80 41c0… server-reviewer`, and what
/// they note of it; any other line is one of the file's own notes.
List<LineRead> lineReadsIn(String text) => [
  for (final line in const LineSplitter().convert(text))
    if (_readLine.firstMatch(line) case final read?)
      (unit: read[1]!, id: read[2]!, reader: read[3]!, note: read[4]!.trim()),
];

final _readLine = RegExp(r'^\s*(\S+)\s+([0-9a-f]{40,64})\s+(\S+)(.*)$');

/// Reads a line for its land (S806): what stands between a branch and a
/// commit, each commit against the patch its unit passed with.
final class LineReading {
  const LineReading(this.landing, this.worktrees);

  final Landing landing;
  final ReviewWorktrees worktrees;

  /// The line that stands on [branch]'s [tip], where its remote has it, up
  /// to [head], commits of
  /// [cwd]'s repository, each commit's unit as [unitsOf] gives it by the name
  /// its subject starts with, none for no unit of the team's, its message in
  /// [messages], null for no message given yet, as `--dry` may, and who read
  /// it, joined by hand or by mail, in [reads]. [refused] says what a land of
  /// that unit alone would refuse of what its commit changes, from its
  /// parent to it, given what those who read it there noted of it, as the
  /// done of one read by mail may never have come here. [lacks] is what else
  /// stands in the line's way.
  ///
  /// A commit is what its unit passed with when git alone, applying that
  /// patch three-way on the commit's parent as a land does, leaves its very
  /// tree, or that tree but for its migration, made again there as a land
  /// makes one again ([_joined]). Any other was joined by hand, and lands
  /// only as somebody read it. A unit that hasn't passed here, as one that
  /// stands on others can be handed in on no branch, or that `unit pass --in`
  /// passed to go in with others (S1031), lands only as a reviewer of its team
  /// read it there, by mail: that reading is its pass.
  ///
  /// Throws [LandException] or [ReviewWorktreeException] with git's words.
  Future<LandLine> read(
    String cwd, {
    required String branch,
    required String tip,
    required String head,
    required Future<Map<String, LineUnit>> Function(Set<String> names) unitsOf,
    required Map<String, String>? messages,
    required List<LineRead> reads,
    required Future<List<String>> Function(
      LineUnit unit,
      String from,
      String to,
      String noted,
    )
    refused,
    List<String> lacks = const [],
  }) async {
    final base = await landing.meetOf(cwd, tip, head);
    if (base == null) {
      throw LandException(
        'the line at ${head.substring(0, 7)} shares no commit with $branch',
      );
    }
    final given = await landing.lineOf(cwd, base, head);
    final ids = await landing.patchIdsOf(cwd, base, head);
    final names = {for (final each in given) lineUnitOf(each.subject)};
    final units = await unitsOf({
      ...names,
      for (final read in reads) read.unit,
    });
    final below = <String>{};
    final commits = <LineCommit>[];
    var from = base;
    for (final each in given) {
      final name = lineUnitOf(each.subject);
      final unit = units[name];
      commits.add(
        await _read(
          cwd,
          each,
          from: from,
          name: name,
          unit: unit,
          id: ids[each.commit],
          branch: branch,
          below: below,
          messages: messages,
          reads: reads,
          refused: refused,
        ),
      );
      if (unit != null) below.add(unit.name);
      from = each.commit;
    }
    return LandLine(
      base: base,
      head: head,
      commits: commits,
      out: [
        for (final name in {for (final read in reads) read.unit})
          if (units[name] case final unit?
              when !unit.isOver && !below.contains(unit.name))
            unit.name,
      ],
      lacks: [
        ...lacks,
        if (base != tip)
          'the line stands on ${base.substring(0, 7)}, and $branch is at '
              '${tip.substring(0, 7)} on its remote: lay it again on $branch',
        if (given.isEmpty) 'the line holds nothing $branch hasn\'t',
        if (given.length > mostInALine) _tooMany(given, units),
        if (messages == null)
          'no message is given: one for each unit, a line each, as S80 '
              'feat: Add it'
        else
          for (final name in messages.keys)
            if (!names.contains(name)) 'a message names $name, not in it',
      ],
    );
  }

  /// [each], the line's commit on [from], read against [unit], the one its
  /// subject names as [name]; those [below] it in the line stand under it.
  Future<LineCommit> _read(
    String cwd,
    CommitOfLine each, {
    required String from,
    required String name,
    required LineUnit? unit,
    required String? id,
    required String branch,
    required Set<String> below,
    required Map<String, String>? messages,
    required List<LineRead> reads,
    required Future<List<String>> Function(
      LineUnit unit,
      String from,
      String to,
      String noted,
    )
    refused,
  }) async {
    final message = messages?[name];
    final short = each.commit.substring(0, 7);
    if (each.parents.length != 1) {
      return LineCommit(
        commit: each.commit,
        tree: each.tree,
        name: name,
        lacks: ['is a merge, $short, where a line has one commit a unit'],
      );
    }
    if (unit == null) {
      return LineCommit(
        commit: each.commit,
        tree: each.tree,
        name: name.isEmpty ? short : name,
        id: id,
        lacks: [
          'names no unit of your team, as $short: what it holds goes into '
              'the commit of the unit it belongs to',
        ],
      );
    }
    final lacks = [
      if (below.contains(unit.name)) 'is there twice, as $short too',
      ...unit.lacks,
      for (final base in unit.needs)
        if (!below.contains(base))
          'needs $base, neither on $branch nor below it in the line',
      if (messages != null && (message == null || message.isEmpty))
        'has no message: a line of its own, as ${unit.name} feat: Add it',
      if (id == null)
        'changes nothing, as $short, and GitHub leaves such a commit out',
    ];
    final theirReads = [
      for (final read in reads)
        if (read.unit == unit.name) read,
    ];
    // What was read of it, when that isn't what the line has.
    String others(String id) {
      final read = {for (final each in theirReads) each.id.substring(0, 12)};
      return 'its patch in the line is $id'
          '${read.isEmpty ? '' : ', where ${wordList([...read])} was read'}';
    }

    // What those who read it as [id] noted of it, a line each.
    String notesOn(String? id) => [
      for (final read in theirReads)
        if (read.id == id) read.note,
    ].join('\n');

    String? reader;
    var byMail = false;
    var noted = '';
    var theirs = id;
    if (unit.unpassed case final unpassed? when !unit.isOver) {
      final read = [
        for (final read in theirReads)
          if (read.id == id && unit.reviewers.contains(read.reader)) read,
      ].lastOrNull;
      reader = read?.reader;
      byMail = read != null;
      noted = notesOn(id);
      if (read == null) {
        lacks.add(
          '$unpassed, and no reviewer of its team read it by '
          'mail${id == null ? '' : ': ${others(id)}'}',
        );
      }
    } else if ((unit.patch, id) case (final patch?, final id?)) {
      final joined = await _joined(cwd, each, from, unit.name, patch, id);
      if (joined != null) {
        theirs = joined.id;
        noted = notesOn(joined.id);
        reader = [
          for (final read in theirReads)
            if (read.id == joined.id) read.reader,
        ].lastOrNull;
        if (reader == null) {
          lacks.add(
            'isn\'t as it passed, and nobody read it so: ${others(joined.id)}'
            '${joined.migration == null ? '' : '; ${joined.migration}'}',
          );
        }
      }
    }
    if (id != null && !unit.isOver) {
      if (await _misplaced(cwd, each, from, unit.name) case final why?) {
        lacks.add('is out of order: $why');
      }
      lacks.addAll(await refused(unit, from, each.commit, noted));
    }
    return LineCommit(
      commit: each.commit,
      tree: each.tree,
      name: unit.name,
      message: message,
      id: theirs,
      reader: reader,
      byMail: byMail,
      lacks: lacks,
    );
  }

  /// Null when [each], on [from], is what [name] passed with, the patch at
  /// [patch] ([read]); else the id it's read by, as it was joined by hand:
  /// its own, [id], or the one its patch has with its unit's own migration
  /// in place of the one made again in it; and why the [migration] it holds
  /// isn't one made again, when that's what it seems.
  ///
  /// Its patch's id alone never says it's as it passed: git's takes no notice
  /// of blanks, nor of where the lines go.
  Future<({String id, String? migration})?> _joined(
    String cwd,
    CommitOfLine each,
    String from,
    String name,
    String patch,
    String id,
  ) async {
    final what = ReviewWorktrees.landOf([name]);
    String? applied;
    await worktrees.check(
      cwd,
      [patch],
      at: from,
      what: what,
      migrations: MigrationRemake.sort,
      onApplied: (_, trees, _) async => applied = trees.single,
    );
    if (applied == each.tree) return null;
    final passed = _Patch(await File(patch).readAsBytes());
    final own = passed.migration;
    if (own == null) return (id: id, migration: null);
    final made = _Patch(await landing.patchOf(cwd, from, each.commit));
    if (!_keepsMigration(passed, made)) return (id: id, migration: null);
    final why = await worktrees.migrationApart(
      cwd,
      made.migration!,
      from: from,
      tree: each.tree,
      what: what,
    );
    if (why != null) return (id: id, migration: why);
    if (applied case final tree?) {
      final apart = await landing.changed(cwd, tree, each.tree);
      if (apart.every((path) => path.startsWith(own.folder))) return null;
    }
    return (
      id: await landing.patchIdOf(made.withMigrationOf(passed)) ?? id,
      migration: null,
    );
  }

  /// Why the migration that [each], [name]'s commit on [from], adds comes
  /// before the last one there, by its name, as when the one under it was
  /// made again after it: a land of [name] alone would make its own again
  /// there (S769), and nobody's reading puts it in its place. Null where each
  /// comes last, in every server package it adds one to, and for a commit
  /// that adds none.
  Future<String?> _misplaced(
    String cwd,
    CommitOfLine each,
    String from,
    String name,
  ) async {
    final changed = await landing.changed(cwd, from, each.commit);
    if (!changed.any(
      (path) => path.endsWith('migrations/${PatchMigration.registryName}'),
    )) {
      return null;
    }
    final scratch = await Directory.systemTemp.createTemp('ruddr-line.');
    try {
      final patch = File('${scratch.path}/$name.patch');
      await patch.writeAsBytes(await landing.patchOf(cwd, from, each.commit));
      return await worktrees.check(
        cwd,
        [patch.path],
        at: from,
        what: ReviewWorktrees.landOf([name]),
      );
    } finally {
      await scratch.delete(recursive: true);
    }
  }

  /// Whether [made], a line's commit, adds as many migrations as [passed],
  /// its unit's patch, does, each changing the same of the tables, its
  /// `migration.json` the same, and holding each line of the SQL it passed
  /// with, in its order: so nothing somebody wrote there is lost where it
  /// was made again under another name (S496). What else it holds is the
  /// generator's to say ([ReviewWorktrees.migrationApart]).
  static bool _keepsMigration(_Patch passed, _Patch made) {
    final own = passed.migration!;
    final again = made.migration;
    if (again == null || again.versions.length != own.versions.length) {
      return false;
    }
    for (final (at, version) in own.versions.indexed) {
      final other = again.versions[at];
      List<String>? added(_Patch patch, String version, String file) =>
          patch.addedAt('${own.folder}$version/$file');
      final json = added(passed, version, 'migration.json');
      if (json == null ||
          added(made, other, 'migration.json')?.join('\n') != json.join('\n')) {
        return false;
      }
      final sql = added(passed, version, 'migration.sql') ?? const [];
      final others = added(made, other, 'migration.sql') ?? const [];
      var next = 0;
      for (final line in others) {
        if (next < sql.length && sql[next].replaceAll(version, other) == line) {
          next++;
        }
      }
      if (next < sql.length) return false;
    }
    return true;
  }

  /// What failed of a line's checks, [tests], a file each with its tests,
  /// and the units of the line whose commits touch what it reads: those that
  /// change the file itself, then those that change what it imports, the
  /// files of its package's tests it imports in their turn, and each `lib`
  /// file those name, with what that one exports or is made of, never what a
  /// `lib` file imports itself, as that would be nearly all of them. [units]
  /// are the line's commits by their units, in its order, in [cwd]'s
  /// repository, the last its head.
  ///
  /// Throws [LandException] with git's words.
  Future<List<String>> failing(
    String cwd,
    List<FailedTest> tests,
    List<({String unit, String commit})> units,
  ) async {
    if (tests.isEmpty || units.isEmpty) return const [];
    final head = units.last.commit;
    final sources = _Sources(
      {...await landing.filesAt(cwd, head, const [])},
      (path) => landing.textAt(cwd, head, path),
    );
    final changed = [
      for (final (:unit, :commit) in units)
        (
          unit: unit,
          files: {...await landing.changed(cwd, '$commit^', commit)},
        ),
    ];
    final byFile = <String, List<String>>{};
    for (final test in tests) {
      (byFile[test.file] ??= []).add(test.name);
    }
    final lines = <String>[];
    for (final MapEntry(key: file, value: names) in byFile.entries) {
      final own = sources.named(file);
      final read = await sources.readBy(own);
      List<String> touching(Set<String> paths) => [
        for (final each in changed)
          if (each.files.any(paths.contains)) each.unit,
      ];
      final itself = touching(own);
      final through = [
        for (final unit in touching(read))
          if (!itself.contains(unit)) unit,
      ];
      lines
        ..add(
          [
            own.length == 1 ? own.single : file,
            if (itself.isNotEmpty)
              '${wordList(itself)} change${itself.length == 1 ? 's' : ''} it',
            if (through.isNotEmpty)
              '${wordList(through)} change${through.length == 1 ? 's' : ''} '
                  'what it imports',
            if (itself.isEmpty && through.isEmpty)
              'no unit of the line changes it, or what it imports',
          ].join(' · '),
        )
        // One with no name failed as it loaded, so none of its tests ran.
        ..addAll([
          for (final name in names) name.isEmpty ? '  as it loaded' : '  $name',
        ]);
    }
    return lines;
  }

  /// What a line of more commits than GitHub merges says: how many it
  /// holds, and the unit to end its first part on, the last one of the most
  /// it takes under which no unit after it is built over one before.
  static String _tooMany(
    List<CommitOfLine> given,
    Map<String, LineUnit> units,
  ) {
    final names = [for (final each in given) lineUnitOf(each.subject)];
    var cut = mostInALine;
    for (var at = mostInALine; at > 0; at--) {
      final first = {for (final name in names.take(at)) units[name]?.name};
      if (names.skip(at).every((name) => !first.contains(units[name]?.over))) {
        cut = at;
        break;
      }
    }
    return 'the line holds ${given.length} commits, and GitHub merges '
        '$mostInALine of a pull request at most: end its first part on '
        '${names[cut - 1]}';
  }
}

/// A patch by its files, its bytes kept as they are.
final class _Patch {
  _Patch(List<int> bytes) : _text = latin1.decode(bytes);

  /// Each byte a character, so what's put back is what was read.
  final String _text;

  late final List<PatchedFile> _files = patchedFilesOf(
    utf8.decode(latin1.encode(_text), allowMalformed: true),
  );

  /// Its own migrations in a Serverpod server package; null for none, or for
  /// a patch that does more there than add them ([PatchMigration.of]).
  late final PatchMigration? migration = () {
    for (final file in _files) {
      final path = file.to;
      if (path != null &&
          path.endsWith('migrations/${PatchMigration.registryName}')) {
        return PatchMigration.of(
          utf8.decode(latin1.encode(_text), allowMalformed: true),
          path,
        );
      }
    }
    return null;
  }();

  /// The lines of the file at [path], new in it; null for none.
  List<String>? addedAt(String path) {
    for (final file in _files) {
      if (file.from == null && file.to == path) {
        return [
          for (final hunk in file.hunks)
            for (final line in hunk.lines) line.text,
        ];
      }
    }
    return null;
  }

  /// Its files' own texts, each from its `diff --git` on.
  List<String> get _parts => [
    for (final part in _text.split(_start))
      if (part.startsWith('diff --git ')) part,
  ];

  static final _start = RegExp('^(?=diff --git )', multiLine: true);

  /// It, with the migrations' folder of [other]'s in place of its own.
  List<int> withMigrationOf(_Patch other) {
    final folder =
        'diff --git a/${latin1.decode(utf8.encode(other.migration!.folder))}';
    return latin1.encode(
      [
        for (final part in _parts)
          if (!part.startsWith(folder)) part,
        for (final part in other._parts)
          if (part.startsWith(folder)) part,
      ].join(),
    );
  }
}

/// The Dart files of a repository at one commit, and what each reads of the
/// others ([LineReading.failing]).
final class _Sources {
  _Sources(this._files, this._textAt);

  /// Every file there, from its top.
  final Set<String> _files;

  final Future<String?> Function(String path) _textAt;

  /// The folder of each package there, by its name, as its pubspec says it.
  late final Future<Map<String, String>> _packages = () async {
    final packages = <String, String>{};
    for (final path in _files) {
      if (path != 'pubspec.yaml' && !path.endsWith('/pubspec.yaml')) continue;
      final name = _packageName.firstMatch(await _textAt(path) ?? '')?[1];
      if (name == null) continue;
      packages[name] = path.substring(0, path.length - 'pubspec.yaml'.length);
    }
    return packages;
  }();

  static final _packageName = RegExp(r'^name:\s*(\w+)', multiLine: true);

  /// What each file names, once read.
  final _named = <String, Future<List<({String path, bool holds})>>>{};

  /// The files there that a test's job names [file], from its package's
  /// folder.
  Set<String> named(String file) => {
    for (final path in _files)
      if (path == file || path.endsWith('/$file')) path,
  };

  /// The files [own], test files, read, but for themselves: each file one
  /// imports, and of those outside a package's `lib`, what they import too;
  /// of one in a `lib`, what it exports or is made of alone.
  Future<Set<String>> readBy(Set<String> own) async {
    final read = <String>{};
    final next = [...own];
    while (next.isNotEmpty) {
      final path = next.removeLast();
      final inLib = '/$path'.contains('/lib/');
      for (final each in await (_named[path] ??= _namedIn(path))) {
        if (inLib && !each.holds) continue;
        if (!own.contains(each.path) && read.add(each.path)) {
          next.add(each.path);
        }
      }
    }
    return read;
  }

  /// The files there that [path]'s directives name: with whether it [holds]
  /// each, as an export or a part of it, else imports it.
  Future<List<({String path, bool holds})>> _namedIn(String path) async {
    final text = await _textAt(path);
    if (text == null) return const [];
    final packages = await _packages;
    final directives = parseString(
      content: text,
      path: '/$path',
      throwIfDiagnostics: false,
    ).unit.directives;
    return [
      for (final directive in directives)
        if (directive is UriBasedDirective)
          for (final uri in [
            directive.uri.stringValue,
            if (directive is NamespaceDirective)
              for (final other in directive.configurations)
                other.uri.stringValue,
          ])
            if (_pathOf(uri, path, packages) case final named?
                when _files.contains(named))
              (path: named, holds: directive is! ImportDirective),
    ];
  }

  /// Where the file [uri] names is, as [from] names it; null for one of no
  /// package there.
  static String? _pathOf(
    String? uri,
    String from,
    Map<String, String> packages,
  ) {
    if (uri == null) return null;
    final at = Uri.tryParse(uri);
    if (at == null) return null;
    if (at.scheme == 'package') {
      final [package, ...rest] = at.pathSegments;
      final folder = packages[package];
      return folder == null ? null : '${folder}lib/${rest.join('/')}';
    }
    if (at.hasScheme) return null;
    return Uri.parse('/$from').resolveUri(at).path.substring(1);
  }
}
