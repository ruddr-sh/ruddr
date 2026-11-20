import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import '../agents/agent_service.dart';
import '../decisions/code_lines.dart' show linesIn;
import '../generated/protocol.dart';
import '../languages/language_server.dart';
import '../languages/languages.dart';
import '../projects/repositories.dart';
import '../reviews/review_git.dart';
import '../reviews/review_servers.dart';
import '../reviews/review_tokens.dart';
import '../threads/thread_service.dart';
import '../transcripts/chat_work.dart';

/// Files (S132; review.md, Round 3, Files): a project's repository read as
/// it stands, any worktree of it. The worktrees in its picker, each with
/// who works there; a folder's files at a time, those git tracks and those
/// it doesn't ignore; a file's text, its language and its tokens, a hover
/// and a definition, from its language's server, as a review's lines have
/// them; a file found by its name, or words in every file by `git grep`;
/// and a note on any lines, a thread of the chat working in that worktree,
/// or of one you name.
///
/// A worktree's language servers ([ReviewServers], Files' own beside the
/// reviews') start at its first need and stop once it was quiet for
/// [quiet]. Every call names its worktree by its full path, one of its
/// project's repository's worktrees, and a file by its path from there,
/// never outside it, through `..` or a link out, nor one git ignores.
/// Errors are [AgentException]s.
final class FilesService {
  FilesService({
    required this.withSession,
    required this.agents,
    required this.threads,
    this.languages = Languages.none,
    this.chatWork,
    this.wslDistro,
    ReviewGit? git,
    this.quiet = const Duration(minutes: 10),
    Timer Function(Duration after, void Function() then)? timer,
    LanguageServer Function(Language language, List<String> folders)? serve,
    void Function(String message)? log,
  }) : _git = git ?? ReviewGit(),
       _timer = timer ?? Timer.new,
       _log = log ?? ((_) {}),
       _servers = ReviewServers(languages: languages, serve: serve);

  final WithSession withSession;
  final AgentService agents;

  /// Where a note on lines is a thread.
  final ThreadService threads;

  /// The languages a file is read in, its servers' commands (S116).
  final Languages languages;

  /// Each chat's work, as its transcripts tell it (S130): who works in a
  /// worktree, and whose agent last wrote there.
  final Future<ChatWork> Function(int chatId)? chatWork;

  /// The WSL distro the server runs in, as its start found it, named with
  /// each file for Open in VS Code on Windows (S141); null outside WSL.
  final String? wslDistro;

  /// How long a worktree's servers run with nothing asked of them.
  final Duration quiet;

  final ReviewGit _git;
  final Timer Function(Duration after, void Function() then) _timer;
  final void Function(String message) _log;
  final ReviewServers _servers;

  /// Each worktree's number among its servers, by its full path.
  final _numbers = <String, int>{};

  /// Each worktree's quiet timer, by its full path.
  final _quiets = <String, Timer>{};

  /// How many calls each worktree's servers have under way, by its full
  /// path: its quiet starts once none has.
  final _busy = <String, int>{};

  var _closed = false;

  /// The most files [findByName] gives, the most lines [findWords] gives,
  /// and how long one of those lines is cut at.
  static const mostNames = 50;
  static const mostMatches = 200;
  static const longestMatch = 500;

  /// The most bytes of a file read with its text.
  static const mostBytes = 4 * 1024 * 1024;

  /// Project [projectId]'s repository's worktrees, its main one first,
  /// each with its branch and who works there; none for a project in no
  /// repository.
  ///
  /// Throws [AgentException]: `notFound` for no such project; `invalid`
  /// when git can't list them.
  Future<List<FilesWorktree>> worktrees(int projectId) async {
    final project = await _projectOf(projectId);
    if (project.gitDir == null) return const [];
    final listed = await _listed(project);
    final paths = [for (final each in listed) each.path];
    final work = await _workIn(projectId, paths);
    final main = paths.first;
    final worktrees = <FilesWorktree>[];
    for (final (index, each) in listed.indexed) {
      final kind = each.path.split('/').contains('.ruddr')
          ? FilesWorktreeKind.ruddr
          : each.branch == null || await _ignoredAround(each.path)
          ? FilesWorktreeKind.check
          : FilesWorktreeKind.worktree;
      final holder = _holderOf(
        each.path,
        [for (final path in paths) path != each.path ? path : null],
      );
      worktrees.add(
        FilesWorktree(
          path: each.path,
          name: _nameOf(each.path),
          branch: each.branch,
          head: each.head,
          main: index == 0,
          kind: kind,
          within: kind == FilesWorktreeKind.worktree ? null : holder ?? main,
          chats: work[each.path]?.chats ?? const [],
          answers: work[each.path]?.answers,
        ),
      );
    }
    return worktrees;
  }

  /// What folder [folder] of [worktree] holds, by its path from its top,
  /// empty for the top: its folders, then its files, each by its name,
  /// case aside; the files git tracks there, and those it doesn't ignore.
  ///
  /// Throws [AgentException]: `notFound` for no such project; `invalid`
  /// for a worktree not its repository's, or a path that's no folder of
  /// it.
  Future<List<FilesEntry>> tree(
    int projectId,
    String worktree,
    String folder,
  ) async {
    final top = await _worktreeOf(projectId, worktree);
    final at = folder.isEmpty ? '' : _local(folder);
    final prefix = at.isEmpty ? '' : '$at/';
    final folders = <String>{};
    final files = <String>[];
    for (final path in await _filesOf(top)) {
      if (!path.startsWith(prefix)) continue;
      final rest = path.substring(prefix.length);
      final cut = rest.indexOf('/');
      if (cut < 0) {
        files.add(rest);
      } else {
        folders.add(rest.substring(0, cut));
      }
    }
    if (at.isNotEmpty && folders.isEmpty && files.isEmpty) {
      throw _invalid('$at is no folder of $top that git doesn\'t ignore');
    }
    return [
      for (final name in folders.toList()..sort(_byName))
        FilesEntry(name: name, path: '$prefix$name', folder: true),
      for (final name in files..sort(_byName))
        FilesEntry(name: name, path: '$prefix$name', folder: false),
    ];
  }

  /// The file at [path] of [worktree] as it stands there: its text, its
  /// language, and its tokens from that language's server, started for it
  /// when none runs; no text for a binary file or one over [mostBytes],
  /// and no tokens for one of no language, or one its server can't read.
  ///
  /// Throws [AgentException]: `notFound` for no such project; `invalid`
  /// for a worktree not its repository's, or a path that's no file of it
  /// git doesn't ignore.
  Future<FilesFile> file(int projectId, String worktree, String path) async {
    final top = await _worktreeOf(projectId, worktree);
    final local = _local(path);
    final read = await _read(top, local);
    final text = read.text;
    final language = text == null ? null : languages.of(local);
    var tokens = const <ReviewToken>[];
    if (text != null && language != null) {
      try {
        final read = await _asking(
          top,
          local,
          text,
          (server, uri) => server.tokensOf(uri),
        );
        if (read != null) tokens = reviewTokensOf(read);
      } on LspException catch (error) {
        _log('$top: no tokens in $local: ${error.message}');
      }
    }
    return FilesFile(
      worktree: top,
      path: local,
      full: '$top/$local',
      wslDistro: wslDistro,
      size: read.size,
      text: text,
      language: language?.id,
      tokens: tokens,
    );
  }

  /// What the language server of the file at [path] of [worktree] says of
  /// what's at [start] of its line [line], from 1, as Markdown, the file
  /// as it stands; null for nothing, or a file of no language.
  ///
  /// Throws [AgentException] as [file] does.
  Future<String?> hover(
    int projectId,
    String worktree,
    String path,
    int line,
    int start,
  ) async {
    final top = await _worktreeOf(projectId, worktree);
    final local = _local(path);
    final text = (await _read(top, local)).text;
    if (text == null || languages.of(local) == null) return null;
    try {
      return await _asking<String?>(
        top,
        local,
        text,
        (server, uri) =>
            server.hoverAt(uri, (line: line - 1, character: start)),
      );
    } on LspException catch (error) {
      _log('$top: no hover in $local: ${error.message}');
      return null;
    }
  }

  /// Where what's at [start] of line [line], from 1, of the file at [path]
  /// of [worktree] is defined, as its language's server says, the file as
  /// it stands: one in the worktree by its path from its top, one outside
  /// it, as the SDK's, by its full path, each with its line's text. None
  /// for a file of no language.
  ///
  /// Throws [AgentException] as [file] does.
  Future<List<ReviewPlace>> definition(
    int projectId,
    String worktree,
    String path,
    int line,
    int start,
  ) async {
    final top = await _worktreeOf(projectId, worktree);
    final local = _local(path);
    final text = (await _read(top, local)).text;
    if (text == null || languages.of(local) == null) return const [];
    final List<CodePlace>? places;
    try {
      places = await _asking(
        top,
        local,
        text,
        (server, uri) =>
            server.definitionAt(uri, (line: line - 1, character: start)),
      );
    } on LspException catch (error) {
      _log('$top: no definition in $local: ${error.message}');
      return const [];
    }
    return [
      for (final place in places ?? const <CodePlace>[])
        ?await _placeOf(top, local, text, place),
    ];
  }

  /// The files of [worktree] whose names hold [words], case aside, those
  /// git tracks and those it doesn't ignore, the closest first: named so,
  /// then starting with them, then holding them, then, for words with a
  /// `/`, whose paths hold them; the shortest path first among those. At
  /// most [mostNames].
  ///
  /// Throws [AgentException]: as [tree] does, and `invalid` for no words.
  Future<FilesNames> findByName(
    int projectId,
    String worktree,
    String words,
  ) async {
    final top = await _worktreeOf(projectId, worktree);
    final asked = words.trim().toLowerCase();
    if (asked.isEmpty) throw _invalid('Find looks for some words');
    final found = <(int, String)>[];
    for (final path in await _filesOf(top)) {
      final name = _nameOf(path).toLowerCase();
      final rank = name == asked
          ? 0
          : name.startsWith(asked)
          ? 1
          : name.contains(asked)
          ? 2
          : asked.contains('/') && path.toLowerCase().contains(asked)
          ? 3
          : null;
      if (rank != null) found.add((rank, path));
    }
    found.sort(
      (a, b) => a.$1 != b.$1
          ? a.$1.compareTo(b.$1)
          : a.$2.length != b.$2.length
          ? a.$2.length.compareTo(b.$2.length)
          : a.$2.compareTo(b.$2),
    );
    return FilesNames(
      paths: [for (final (_, path) in found.take(mostNames)) path],
      more: found.length > mostNames,
    );
  }

  /// The lines of [worktree]'s files holding [words], case aside, as `git
  /// grep` finds them: those git tracks and those it doesn't ignore, binary
  /// ones left out, in their files' order, each cut at [longestMatch]. At
  /// most [mostMatches].
  ///
  /// Throws [AgentException]: as [tree] does, and `invalid` for no words,
  /// or when git can't look.
  Future<FilesMatches> findWords(
    int projectId,
    String worktree,
    String words,
  ) async {
    final top = await _worktreeOf(projectId, worktree);
    if (words.trim().isEmpty) throw _invalid('Find looks for some words');
    try {
      final (:lines, :more) = await _git.grep(top, words, most: mostMatches);
      return FilesMatches(
        matches: [
          for (final (:path, :line, :text) in lines)
            FilesMatch(
              path: path,
              line: line,
              text: text.length > longestMatch
                  ? text.substring(0, longestMatch)
                  : text,
            ),
        ],
        more: more,
      );
    } on ReviewGitException catch (error) {
      throw _invalid('$top can\'t be searched: $error');
    }
  }

  /// Your note [text] on lines [first] to [last], from 1, of the file at
  /// [path] of [worktree] (Files' note on lines): a thread of chat
  /// [chatId], else of the chat whose agent last wrote in that worktree
  /// ([FilesWorktree.answers]), titled [topic], else by your first words,
  /// anchored at the worktree, the file and those lines
  /// ([ThreadService.begin]), with your [images] as any message of yours
  /// takes them. Lines past the file's end are cut there.
  /// Returns the thread.
  ///
  /// Throws [AgentException]: as [file] does; `invalid` for lines that
  /// aren't the file's, a file of no text, or no chat to answer: none
  /// wrote in that worktree, and you named none; and what
  /// [ThreadService.begin] throws.
  Future<ChatThread> note(
    int projectId,
    String worktree,
    String path,
    int first,
    int last,
    String text, {
    String? topic,
    int? chatId,
    List<ChatImage> images = const [],
  }) async {
    final top = await _worktreeOf(projectId, worktree);
    final local = _local(path);
    final read = (await _read(top, local)).text;
    if (read == null) throw _invalid('$local has no text to note');
    final lines = linesIn(read);
    if (first < 1 || last < first || first > lines.length) {
      throw _invalid(
        'lines $first to $last aren\'t $local\'s: it has ${lines.length}, '
        'from 1',
      );
    }
    final answers =
        chatId ??
        (await worktrees(
          projectId,
        )).where((each) => each.path == top).firstOrNull?.answers;
    if (answers == null) {
      throw _invalid(
        'no chat wrote in $top: name the chat that answers your note',
      );
    }
    final end = min(last, lines.length);
    return threads.begin(
      answers,
      text,
      topic: topic,
      images: images,
      place: (
        folder: top,
        path: local,
        first: first,
        last: end,
        lines: lines.sublist(first - 1, end),
      ),
    );
  }

  /// The threads on lines of [worktree]'s files, each chat's (Files'
  /// margin), in the order they were started, then each change to one, a
  /// new one included ([ThreadService.watchAt]).
  ///
  /// Throws [AgentException] as [tree] does.
  Future<Stream<ThreadEvent>> notes(int projectId, String worktree) async =>
      threads.watchAt(await _worktreeOf(projectId, worktree));

  /// Stops every worktree's servers, as the server stops.
  Future<void> close() async {
    _closed = true;
    for (final timer in _quiets.values) {
      timer.cancel();
    }
    _quiets.clear();
    await _servers.close();
  }

  /// What [ask] asks of [text], the file at [path] of worktree [top], in
  /// its language's server for that worktree, started for it when none
  /// runs: the document holds [text] while it asks, and is closed after,
  /// so the server reads the file from the worktree again. The worktree's
  /// quiet stops as it starts, so no server stops under a call, and
  /// starts again once none is under way. Null for a file of no
  /// language, or once [close]d.
  ///
  /// Throws [LspException] when its server can't read it or answer.
  Future<T?> _asking<T>(
    String top,
    String path,
    String text,
    Future<T> Function(LanguageServer server, String uri) ask,
  ) async {
    final number = _numbers[top] ??= _numbers.length + 1;
    _busy[top] = (_busy[top] ?? 0) + 1;
    _quiets.remove(top)?.cancel();
    try {
      final server = await _servers.of(number, path, root: top);
      if (server == null) return null;
      final uri = Uri.file('$top/$path').toString();
      return await server.reading(
        uri,
        text,
        () => ask(server, uri),
        leaving: () async => null,
      );
    } finally {
      final left = _busy[top]! - 1;
      if (left > 0) {
        _busy[top] = left;
      } else {
        _busy.remove(top);
        _quietFrom(top, number);
      }
    }
  }

  /// Starts worktree [top]'s quiet again: its servers stop once nothing
  /// was asked of them for [quiet].
  void _quietFrom(String top, int number) {
    _quiets.remove(top)?.cancel();
    if (_closed) return;
    _quiets[top] = _timer(quiet, () {
      _quiets.remove(top);
      unawaited(
        _servers.stop(number).catchError((Object error) {
          _log('$top: its servers didn\'t stop: $error');
        }),
      );
    });
  }

  /// [place] as the app shows it: one in [top] by its path from there,
  /// one outside it by its full path, its line's text the file's as it
  /// stands, [text] for [path]'s own; null for no file's.
  Future<ReviewPlace?> _placeOf(
    String top,
    String path,
    String text,
    CodePlace place,
  ) async {
    final uri = Uri.tryParse(place.uri);
    if (uri == null || !uri.isScheme('file')) return null;
    final full = uri.toFilePath();
    final inside = full.startsWith('$top/');
    final local = inside ? full.substring(top.length + 1) : full;
    String? its = local == path ? text : null;
    if (its == null) {
      try {
        its = await File(full).readAsString();
      } on FileSystemException {
        its = null;
      }
    }
    final lines = its == null ? const <String>[] : linesIn(its);
    final (:start, :end) = place.range;
    return ReviewPlace(
      path: local,
      side: ReviewSide.head,
      line: start.line + 1,
      start: start.character,
      length: end.line == start.line ? end.character - start.character : 0,
      text: start.line < lines.length ? lines[start.line] : '',
    );
  }

  /// The file at [path] of worktree [top] as it stands: its size, and its
  /// text, none for a binary file or one over [mostBytes].
  ///
  /// Throws [AgentException] `invalid` for no file of [top]'s there, one
  /// whose link leads out of it, or one git ignores.
  Future<({int size, String? text})> _read(String top, String path) async {
    final String real;
    final String root;
    try {
      root = await Directory(top).resolveSymbolicLinks();
      real = await File('$top/$path').resolveSymbolicLinks();
    } on FileSystemException {
      throw _invalid('$path is no file of $top');
    }
    if (!real.startsWith('$root/') || !await FileSystemEntity.isFile(real)) {
      throw _invalid('$path is no file of $top');
    }
    if (await _git.ignores(top, path)) {
      throw _invalid(
        '$path is a file git ignores in $top: Files reads those it doesn\'t',
      );
    }
    final file = File(real);
    final size = await file.length();
    if (size > mostBytes) return (size: size, text: null);
    final bytes = await file.readAsBytes();
    if (bytes.take(8000).contains(0)) return (size: size, text: null);
    return (size: size, text: utf8.decode(bytes, allowMalformed: true));
  }

  /// Project [projectId]'s row.
  ///
  /// Throws [AgentException] `notFound` for none.
  Future<Project> _projectOf(int projectId) async {
    final project = await withSession<Project?>(
      (session) => Project.db.findById(session, projectId),
    );
    if (project == null) throw _notFound('no project $projectId');
    return project;
  }

  /// [project]'s repository's worktrees, its main one first, then the
  /// others by their paths.
  ///
  /// Throws [AgentException] `invalid` when git can't list them.
  Future<List<({String path, String? branch, String? head})>> _listed(
    Project project,
  ) async {
    try {
      final listed = await _git.worktreesOf(project.folder);
      if (listed.isEmpty) throw const ReviewGitException('none listed');
      return [
        listed.first,
        ...listed.skip(1).toList()..sort((a, b) => a.path.compareTo(b.path)),
      ];
    } on ReviewGitException catch (error) {
      throw _invalid(
        '${project.folder}\'s worktrees can\'t be listed: $error',
      );
    }
  }

  /// [worktree] as project [projectId]'s repository lists it, the same
  /// folder by its real path too, as a link to it names it.
  ///
  /// Throws [AgentException]: `notFound` for no such project; `invalid`
  /// for a worktree not its repository's.
  Future<String> _worktreeOf(int projectId, String worktree) async {
    final project = await _projectOf(projectId);
    if (project.gitDir == null) {
      throw _invalid('project $projectId\'s folder is in no repository');
    }
    final listed = await _listed(project);
    for (final each in listed) {
      if (each.path == worktree) return each.path;
    }
    final real = await Repositories.realPath(worktree);
    for (final each in listed) {
      if (await Repositories.realPath(each.path) == real) return each.path;
    }
    throw _invalid(
      '$worktree is no worktree of ${project.folder}\'s repository',
    );
  }

  /// The files of worktree [top] git tracks or doesn't ignore.
  ///
  /// Throws [AgentException] `invalid` when git can't list them.
  Future<List<String>> _filesOf(String top) async {
    try {
      return await _git.filesOf(top);
    } on ReviewGitException catch (error) {
      throw _invalid('$top\'s files can\'t be listed: $error');
    }
  }

  /// Whether worktree [top] is in a folder the working tree around it
  /// ignores, as a member's check under an ignored folder is (S130's
  /// rule).
  Future<bool> _ignoredAround(String top) async {
    try {
      return await _git.inIgnored(top);
    } on ReviewGitException {
      return false;
    }
  }

  /// Who works in each of [paths], project [projectId]'s worktrees, by its
  /// path: its chats, the latest first, each that started there or whose
  /// agent wrote or worked there, as its transcripts tell ([chatWork]); and
  /// the one whose agent last wrote there. A path is the deepest
  /// worktree's that holds it.
  Future<Map<String, ({List<int> chats, int? answers})>> _workIn(
    int projectId,
    List<String> paths,
  ) async {
    final latest = <String, Map<int, DateTime>>{};
    final wrote = <String, ({int chatId, DateTime at})>{};
    for (final chat in agents.chats.values) {
      if (chat.projectId != projectId || chat.deletedAt != null) continue;
      final id = chat.id!;
      void worked(String path, DateTime at) {
        final holder = _holderOf(path, paths);
        if (holder == null) return;
        final times = latest[holder] ??= {};
        if (times[id] case final before? when !at.isAfter(before)) return;
        times[id] = at;
      }

      worked(chat.cwd, chat.createdAt);
      final work = await chatWork?.call(id) ?? ChatWork.none();
      for (final MapEntry(key: folder, value: at) in work.worked.entries) {
        worked(folder, at);
      }
      for (final MapEntry(key: file, value: at) in work.wrote.entries) {
        worked(file, at);
        final holder = _holderOf(file, paths);
        if (holder == null) continue;
        if (wrote[holder] case final before? when !at.isAfter(before.at)) {
          continue;
        }
        wrote[holder] = (chatId: id, at: at);
      }
    }
    return {
      for (final path in paths)
        path: (
          chats: [
            for (final MapEntry(:key)
                in (latest[path]?.entries.toList() ?? [])
                  ..sort((a, b) => b.value.compareTo(a.value)))
              key,
          ],
          answers: wrote[path]?.chatId,
        ),
    };
  }

  /// The deepest of [paths], folders, holding [path], itself among them;
  /// null for none. A null among [paths] is passed over.
  static String? _holderOf(String path, List<String?> paths) {
    String? holder;
    for (final folder in paths) {
      if (folder == null) continue;
      if (path != folder && !path.startsWith('$folder/')) continue;
      if (holder == null || folder.length > holder.length) holder = folder;
    }
    return holder;
  }

  /// [path], a file's or a folder's from a worktree's top, as given, its
  /// trailing `/` dropped.
  ///
  /// Throws [AgentException] `invalid` for one absolute, or through `.` or
  /// `..`.
  static String _local(String path) {
    final trimmed = path.endsWith('/')
        ? path.substring(0, path.length - 1)
        : path;
    final parts = trimmed.split('/');
    if (trimmed.startsWith('/') ||
        parts.any((part) => part.isEmpty || part == '.' || part == '..')) {
      throw _invalid(
        '"$path" isn\'t a path in a worktree: a file is named from its top, '
        'as lib/main.dart, never absolute or through ..',
      );
    }
    return trimmed;
  }

  /// [path]'s own name, its last part.
  static String _nameOf(String path) =>
      path.substring(path.lastIndexOf('/') + 1);

  /// By name, case aside, then by case.
  static int _byName(String a, String b) {
    final aside = a.toLowerCase().compareTo(b.toLowerCase());
    return aside != 0 ? aside : a.compareTo(b);
  }

  static AgentException _invalid(String message) =>
      AgentException(kind: AgentErrorKind.invalid, message: message);

  static AgentException _notFound(String message) =>
      AgentException(kind: AgentErrorKind.notFound, message: message);
}
