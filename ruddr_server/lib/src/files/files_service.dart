import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:ruddr_client/line_marks.dart';
import 'package:ruddr_client/page_files.dart' show ByteRange;
import 'package:ruddr_client/page_kit.dart' show isMarkdownFile;

import '../agents/agent_service.dart';
import '../keyed_reads.dart';
import '../decisions/code_lines.dart' show linesIn;
import '../decisions/ref_follow.dart';
import '../file_watch.dart';
import '../generated/protocol.dart';
import '../languages/language_server.dart';
import '../languages/languages.dart';
import '../pages/markdown_page.dart';
import '../pages/markdown_save.dart';
import '../pages/page_pictures.dart' show pageFilePartOf;
import '../pages/save_lines.dart';
import '../projects/project_service.dart';
import '../projects/repositories.dart';
import '../refusals.dart';
import '../reviews/review_blame.dart';
import '../reviews/review_generated.dart';
import '../reviews/review_git.dart';
import '../languages/language_servers.dart';
import '../reviews/review_symbols.dart';
import '../reviews/review_tokens.dart';
import '../said_duration.dart';
import '../threads/thread_service.dart';
import '../transcripts/chat_work.dart';
import '../units/team_units.dart';
import 'named_files.dart';

/// Files (S132; review.md, Round 3, Files): a project's repository read as
/// it stands, any worktree of it. The worktrees in its picker, each with
/// who works there; a folder's files at a time, those git tracks and those
/// it doesn't ignore; a file's text, its language and its tokens, a hover
/// and a definition, from its language's server, as a review's lines have
/// them; a file found by its name, or words in every file by `git grep`;
/// and a note on any lines, a thread of the chat that last wrote that file
/// ([writer]), or of one you name; and a Markdown file drawn as its page,
/// with the files it loads beside it (S433).
///
/// A project's folder in no repository is read the same, as its one
/// worktree, of no branch (S212): every file in it but those under a
/// dot-folder, words found in them by `git grep --no-index`. Each read
/// takes the project's repository from [projects], so a folder that has
/// become one's top is read as a repository from then on (S106).
///
/// A worktree's language servers are the pool's the reviews ask too
/// ([LanguageServers], S161), started at its first need, held by Files
/// while it watches the worktree's tree; once nothing was asked of it for
/// [quiet], its documents are closed there and its kept files let go of
/// while no one watches its tree. Every call names its worktree by its full path, one of its
/// project's repository's worktrees, and a file by its path from there,
/// never outside it, through `..` or a link out, nor one git ignores but
/// what Ruddr keeps in its `.ruddr/`, read alone (S741); and the folder of
/// its teams' units' reports, read alone too (S794).
/// Errors are [AgentException]s.
///
/// Which files a message's words name, [named] says (S741), for every text
/// the app draws for a chat.
///
/// At an editor's speed (S148): a file asked of stays open in its server,
/// the [mostOpen] latest of each worktree, and is given its file's text
/// as that changes, so a definition or a hover is asked at once, with no
/// wait for an analysis; a file's text comes with its hash, its tokens
/// read meanwhile and kept by it ([tokens]); and each worktree's files
/// are kept from its first call, listed again as its folders change, and
/// sent whole to who watches its tree ([watchTree]). Each project's
/// worktrees are kept as last listed, listed again for one they don't
/// hold.
final class FilesService {
  FilesService({
    required this.projects,
    required this.agents,
    required this.threads,
    this.languages = Languages.none,
    this.chatWork,
    this.wslDistro,
    this.teamUnits,
    this.reviewFolder,
    this.saves,
    ReviewGit? git,
    this.quiet = const Duration(minutes: 10),
    this.unwatchedEvery = const Duration(seconds: 10),
    Timer Function(Duration after, void Function() then)? timer,
    LanguageServers? servers,
    LanguageServer Function(Language language, List<String> folders)? serve,
    void Function(String message)? log,
  }) : _git = git ?? ReviewGit(),
       _timer = timer ?? Timer.new,
       _log = log ?? ((_) {}),
       _ownServers = servers == null,
       _servers =
           servers ??
           LanguageServers(
             languages: languages,
             quiet: quiet,
             timer: timer,
             serve: serve == null
                 ? null
                 : (language, root) => serve(language, [root]),
           );

  /// The projects, which answer each one's repository, a folder that
  /// became one's top adopted as it's read (S106, S212).
  final ProjectService projects;
  final AgentService agents;

  /// Where a note on lines is a thread.
  final ThreadService threads;

  /// The languages a file is read in, its servers' commands (S116).
  final Languages languages;

  /// Each chat's work, as its transcripts tell it (S130): who works in a
  /// worktree, whose agent last wrote there, and whose last wrote a file.
  final Future<ChatWork> Function(int chatId)? chatWork;

  /// The WSL distro the server runs in, as its start found it, named with
  /// each file for Open in VS Code on Windows (S141); null outside WSL.
  final String? wslDistro;

  /// How long a worktree's servers run with nothing asked of them.
  final Duration quiet;

  /// How often a kept tree reads what it can't watch, its index or a folder
  /// of its files (S601).
  final Duration unwatchedEvery;

  /// Where review `pageId`'s folder by its key holds its code at its head
  /// (S209; [ReviewService.codeFolderOf]), which Find reads as it reads a
  /// worktree: a chat's, a team's or a PR's, its clone's worktree at its
  /// head. Null where there are no reviews, whose folders are refused.
  final Future<String> Function(int pageId, String folder)? reviewFolder;

  /// The lines your saves of a Markdown file owe the chat working where
  /// it is (S408); none without it.
  final SaveLines? saves;

  final ReviewGit _git;

  final Timer Function(Duration after, void Function() then) _timer;

  final void Function(String message) _log;

  /// The language servers, the reviews' too when given ([servers]), else
  /// Files' own, which it stops as it closes.
  final LanguageServers _servers;

  final bool _ownServers;

  /// Each worktree's quiet timer, by its full path.
  final _quiets = <String, Timer>{};

  /// How many calls each worktree's servers have under way, by its full
  /// path: its quiet starts once none has.
  final _busy = <String, int>{};

  /// Each worktree's files as kept (S148), by its full path.
  final _kept = <String, _KeptTree>{};

  /// The projects' folders in no repository Files reads (S212), each by
  /// its full path, as last asked of: each read as it stands, not by git,
  /// until it's a repository's top.
  final _plain = <String>{};

  /// The folders of teams' units' reports Files reads (S794), each by its
  /// full path, as last asked of: each among [_plain], and never written.
  final _reports = <String>{};

  /// Each project's repository's worktrees as last listed, by its id: by
  /// the newest listing begun ([_listing]), let go as a rename moves the
  /// project ([moved]).
  final _listedBy =
      <int, List<({String path, String? branch, String? head})>>{};

  /// Each project's listings of its worktrees, by its id, the newest alone
  /// kept as its last (S185; SPEC §12.5).
  final _listings = KeyedReads<int, Null>((_) => null);

  /// Each project's reads that answer what its worktrees are, by its id
  /// ([worktrees]), or which one a call names ([_worktreeOf]): a rename
  /// drops them as it moves the project's folder ([moved]), and each is
  /// read again, whole, where the project is now (S185; SPEC §12.5).
  final _answers = KeyedReads<int, Null>((_) => null);

  /// Whether each worktree is in a folder the working tree around it
  /// ignores, by its full path, as first found.
  final _ignoredAt = <String, bool>{};

  /// The documents open in each worktree's servers, by its full path: each
  /// by its path from there, the least recently asked first, with its
  /// server.
  final _open = <String, Map<String, LanguageServer>>{};

  var _closed = false;

  /// The most files [findByName] gives, the most lines [findWords] gives,
  /// and how long one of those lines is cut at.
  static const mostNames = 50;

  /// The most symbols [symbolsNamed] gives.
  static const mostSymbols = 50;

  static const mostMatches = 200;

  static const longestMatch = 500;

  /// The most bytes of a file read with its text.
  static const mostBytes = 4 * 1024 * 1024;

  /// The most documents a worktree keeps open in its servers.
  static const mostOpen = 20;

  /// How long a worktree's folders' changes settle before its files are
  /// listed again.
  static const settling = Duration(milliseconds: 100);

  /// The longest a write of a file a screen has open waits to be told
  /// ([watchFile]), as it's written without a pause.
  static const longestWait = Duration(seconds: 1);

  /// Project [projectId]'s repository's worktrees, its main one first,
  /// each with its branch and who works there; for a project in no
  /// repository, its folder alone (S212), as its main one, of no branch.
  /// Its teams' units' reports come after them ([_reportsIn]; S794).
  ///
  /// Throws [AgentException]: `notFound` for no such project; `invalid`
  /// when git can't list them.
  Future<List<FilesWorktree>> worktrees(int projectId) =>
      _answered(projectId, () => _worktreesNow(projectId));

  /// Project [projectId]'s worktrees, as [worktrees] reads them.
  Future<List<FilesWorktree>> _worktreesNow(int projectId) async {
    final project = await _projectOf(projectId);
    if (project.gitDir == null) {
      final work = (await _workIn(projectId, [project.folder]))[project.folder];
      return [
        FilesWorktree(
          path: project.folder,
          name: _nameOf(project.folder),
          main: true,
          kind: FilesWorktreeKind.worktree,
          chats: work?.chats ?? const [],
          answers: work?.answers,
        ),
        ...await _reportsIn(projectId, project.folder),
      ];
    }
    final listed = await _listing(projectId, project);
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
    return [...worktrees, ...await _reportsIn(projectId, main)];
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
    for (final path in (await _keptOf(top)).files) {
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

  /// What folder [path] on this machine holds (S230; shortcuts.md, `#`: "A
  /// path that starts with `~/` or `/` lists that folder on the machine
  /// instead"), for your `#` alone: its folders, then its files, each by
  /// its name, case aside, every one of them, a hidden one too; each path
  /// as [path] writes the folder, `~/` kept, then its name, and its whole
  /// path, `~` expanded by the home the folder is read by, for a file's
  /// chip to send (S252). A link counts as what it leads to.
  ///
  /// Throws [AgentException] `invalid` for a path that starts with neither
  /// `~/` nor `/`, or that's no folder here.
  Future<List<FilesEntry>> machineFolder(String path) async {
    if (!(path == '~' || path.startsWith('~/') || path.startsWith('/'))) {
      throw _invalid('$path starts with neither ~/ nor /');
    }
    final shown = path == '~' || path.endsWith('/') ? path : '$path/';
    final whole = Repositories.withHome(shown, agents.home);
    final folder = Directory(whole);
    final folders = <String>[];
    final files = <String>[];
    try {
      await for (final entry in folder.list(followLinks: false)) {
        final name = entry.uri.pathSegments.lastWhere(
          (segment) => segment.isNotEmpty,
        );
        final isFolder =
            entry is Directory ||
            (entry is Link && await FileSystemEntity.isDirectory(entry.path));
        (isFolder ? folders : files).add(name);
      }
    } on FileSystemException catch (error) {
      throw refusal(
        AgentErrorKind.invalid,
        '$path is no folder here: ${error.osError?.message ?? error.message}',
        says: 'There is no folder at $path.',
      );
    }
    final prefix = shown == '~' ? '~/' : shown;
    final fullPrefix = whole.endsWith('/') ? whole : '$whole/';
    return [
      for (final name in folders..sort(_byName))
        FilesEntry(
          name: name,
          path: '$prefix$name',
          full: '$fullPrefix$name',
          folder: true,
        ),
      for (final name in files..sort(_byName))
        FilesEntry(
          name: name,
          path: '$prefix$name',
          full: '$fullPrefix$name',
          folder: false,
        ),
    ];
  }

  /// The file at [path] of [worktree] as it stands there: its text, its
  /// hash and its language, at once, its tokens and symbols read meanwhile
  /// from that language's server, started for it when none runs, for
  /// [tokens] and [code] to give (S148, S198); no text for a binary file or
  /// one over [mostBytes]. With where each thread on its lines stands in that
  /// text (A617).
  ///
  /// Throws [AgentException]: `notFound` for no such project; `invalid`
  /// for a worktree not its repository's, or a path that's no file of it
  /// git doesn't ignore.
  Future<FilesFile> file(int projectId, String worktree, String path) async {
    final top = await _worktreeOf(projectId, worktree);
    final local = _local(path);
    final read = await _read(top, local);
    final (:text, :hash, size: _, bytes: _) = read;
    final language = text == null ? null : languages.of(local);
    if (text != null && hash != null && language != null) {
      // Its tokens are read meanwhile, as the app asks for them ([tokens]);
      // one whose server can't start is told as it asks.
      unawaited(
        _codeRead(
          top,
          local,
          text,
          hash,
          symbols: false,
        ).then((_) {}, onError: (_) {}),
      );
    }
    return FilesFile(
      worktree: top,
      path: local,
      full: '$top/$local',
      wslDistro: wslDistro,
      size: read.size,
      text: text,
      hash: hash,
      language: language?.id,
      tokens: const [],
      notes: text == null
          ? const []
          : await threads.standingIn(top, local, linesIn(text)),
    );
  }

  /// The tokens of the file at [path] of [worktree] whose text has [hash]
  /// ([FilesFile.hash]), from its language's server, by their lines'
  /// numbers from 1, once it has them (S148): those [file] began to read,
  /// or read now, as [code] reads them, no symbols with them, so a server
  /// slow to give a document's symbols never holds them (S198). None for
  /// a hash that's no longer its text's, as asked or once they came, a
  /// file of no language, or one its server can't read.
  ///
  /// Throws [AgentException] as [file] does.
  Future<List<ReviewToken>> tokens(
    int projectId,
    String worktree,
    String path,
    String hash,
  ) async =>
      (await _codeAt(
        projectId,
        worktree,
        path,
        hash,
        symbols: false,
      ))?.tokens ??
      const [];

  /// The code of the file at [path] of [worktree] whose text has [hash]
  /// ([FilesFile.hash]), from its language's server, once it has it
  /// (S198): its tokens, the symbols it declares, as a tree, and the parts
  /// its server lacks, all of them for one that can't start or isn't on
  /// this machine ([Languages.unservedAt]), so the app asks them no more
  /// of the file. Null for a hash that's no longer its text's, as asked or
  /// once it came, a file of no language, or one its server can't read
  /// now, asked again next time.
  ///
  /// Throws [AgentException] as [file] does.
  Future<FilesCode?> code(
    int projectId,
    String worktree,
    String path,
    String hash,
  ) => _codeAt(projectId, worktree, path, hash, symbols: true);

  /// The code of the file at [path] of [worktree] whose text has [hash],
  /// as [code] gives it, its symbols read too with [symbols].
  Future<FilesCode?> _codeAt(
    int projectId,
    String worktree,
    String path,
    String hash, {
    required bool symbols,
  }) async {
    final top = await _worktreeOf(projectId, worktree);
    final local = _local(path);
    final read = await _read(top, local);
    final text = read.text;
    if (text == null || read.hash != hash) return null;
    if (languages.of(local) == null) {
      return languages.unservedAt(local) ? _lackingAll() : null;
    }
    final CodeRead? code;
    try {
      code = await _codeRead(top, local, text, hash, symbols: symbols);
    } on LspUnstarted {
      return _lackingAll();
    }
    if (code == null) return null;
    // The file may have changed, or gone, while its server read it.
    try {
      if ((await _read(top, local)).hash != hash) return null;
    } on AgentException {
      return null;
    }
    return FilesCode(
      tokens: reviewTokensOf(code.tokens),
      symbols: reviewSymbolsOf(code.symbols),
      lacks: reviewPartsOf(code.lacks) ?? const [],
    );
  }

  /// A file's code with no server to read it (S198): no tokens, no
  /// symbols, every part lacking.
  static FilesCode _lackingAll() => FilesCode(
    tokens: const [],
    symbols: const [],
    lacks: reviewPartsOf(CodePart.values.toSet())!,
  );

  /// The whole tree of [worktree] (S148): each of its folders and files,
  /// those git tracks and those it doesn't ignore, by its path from its
  /// top, first as it's kept, then again after each change to it, as a
  /// file comes or goes.
  ///
  /// Throws [AgentException] as [tree] does, the stream too when git can't
  /// list them.
  Future<Stream<FilesTreeEvent>> watchTree(
    int projectId,
    String worktree,
  ) async {
    final top = await _worktreeOf(projectId, worktree);
    final kept = _keepTree(top);
    StreamSubscription<List<FilesEntry>>? changes;
    late final StreamController<FilesTreeEvent> out;
    FilesTreeEvent event(List<FilesEntry> entries) =>
        FilesTreeEvent(kind: FilesTreeEventKind.tree, entries: entries);
    out = StreamController<FilesTreeEvent>(
      onListen: () async {
        kept.watchers++;
        try {
          await kept.ready;
        } on AgentException catch (error) {
          out.addError(error);
          return;
        }
        if (out.isClosed) return;
        out.add(event(kept.entries));
        changes = kept.changes.stream.listen((entries) {
          if (!out.isClosed) out.add(event(entries));
        });
      },
      onCancel: () async {
        kept.watchers--;
        await changes?.cancel();
        if (kept.watchers == 0) {
          // Left: Files holds its servers no more, none stopping for it.
          _servers.release(_filesHolder(top));
          if (!_busy.containsKey(top)) _forgetQuiet(top);
        }
      },
    );
    return out.stream;
  }

  /// Which text the file at [path] of [worktree] holds, by its hash, for as
  /// long as it's listened to, as a screen has it open (A625): first as it
  /// stands, then after each write that changed it, heard as its worktree's
  /// kept files hear one ([_keepTree]), many within a moment told as one
  /// ([_OpenFile]). While it's gone nothing is told, and it's told again as
  /// it comes back; its tree tells that it went.
  ///
  /// Throws [AgentException] as [file] does.
  Future<Stream<FilesFileEvent>> watchFile(
    int projectId,
    String worktree,
    String path,
  ) async {
    final top = await _worktreeOf(projectId, worktree);
    final local = _local(path);
    await _reached(top, local);
    StreamSubscription<({String? hash})>? telling;
    late final StreamController<FilesFileEvent> out;
    out = StreamController<FilesFileEvent>(
      onListen: () async {
        final open = _openFiles[(top, local)] ??= _OpenFile(
          read: () async {
            try {
              return (hash: (await _read(top, local)).hash);
            } on AgentException {
              return null;
            }
          },
          failed: (error) => _log('$top: $local not read again: $error'),
        );
        open.screens++;
        ({String? hash})? last;
        void tell(({String? hash}) text) {
          if (text == last || out.isClosed) return;
          last = text;
          out.add(
            FilesFileEvent(kind: FilesFileEventKind.text, hash: text.hash),
          );
        }

        telling = open.told.stream.listen(tell);
        // Followed before it's read, so that no write falls between.
        _keepTree(top).follow(local);
        if (await open.now() case final now?) tell(now);
      },
      onCancel: () async {
        await telling?.cancel();
        final open = _openFiles[(top, local)];
        if (open == null || --open.screens > 0) return;
        // Let go of whole before anything is waited for: a screen that opens
        // it meanwhile follows it anew.
        _openFiles.remove((top, local));
        _kept[top]?.unfollow(local);
        if (!_busy.containsKey(top)) _forgetQuiet(top);
        await open.close();
      },
    );
    return out.stream;
  }

  /// The files a screen has open now ([watchFile]), by their worktree and
  /// their path.
  final _openFiles = <(String, String), _OpenFile>{};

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
  ) => _placesAt(
    projectId,
    worktree,
    path,
    'definition',
    (server, uri) =>
        server.definitionAt(uri, (line: line - 1, character: start)),
  );

  /// Where what's declared at [start] of line [line], from 1, of the file
  /// at [path] of [worktree] is used (S162), its declaration left out, as
  /// [definition] gives its places, in order ([LanguageServer.usagesAt]).
  /// A generated file is asked too, as you edit there.
  ///
  /// Throws [AgentException] as [file] does.
  Future<List<ReviewPlace>> usages(
    int projectId,
    String worktree,
    String path,
    int line,
    int start,
  ) => _placesAt(
    projectId,
    worktree,
    path,
    'usages',
    (server, uri) => server.usagesAt(uri, (line: line - 1, character: start)),
  );

  /// Where the class or the method at [start] of line [line], from 1, of
  /// the file at [path] of [worktree] is implemented (S162), as [usages]
  /// gives its places.
  ///
  /// Throws [AgentException] as [file] does.
  Future<List<ReviewPlace>> implementations(
    int projectId,
    String worktree,
    String path,
    int line,
    int start,
  ) => _placesAt(
    projectId,
    worktree,
    path,
    'implementations',
    (server, uri) =>
        server.implementationsAt(uri, (line: line - 1, character: start)),
  );

  /// The places of the symbol at [start] of line [line], from 1, of the
  /// file at [path] of [worktree] (S198; review.md, Round 4, A cursor that
  /// reads), the file as it stands: in that file, each with how it's used
  /// there, as its language's server marks them, in their order. None for
  /// a file of no language, or when its server can't answer, logged.
  ///
  /// Throws [AgentException] as [file] does.
  Future<List<ReviewSymbolPlace>> places(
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
    try {
      final places = await _asking(
        top,
        local,
        text,
        (server, uri) =>
            server.placesAt(uri, (line: line - 1, character: start)),
      );
      return reviewSymbolPlacesOf(places ?? const []);
    } on LspException catch (error) {
      _log('$top: no places in $local: ${error.message}');
      return const [];
    }
  }

  /// The symbols of [worktree] whose names match [words] (S198; Go to), as
  /// the language servers running for it find them, none started for it,
  /// its own alone, never the SDK's, the closest first, as a review's
  /// [ReviewService.symbolsNamed] orders them: at most [mostSymbols], each
  /// declared at its place, as a definition's ([definition]), the files
  /// of those alone read. None for no words, or when no server running can
  /// answer, logged.
  ///
  /// Throws [AgentException] as [tree] does.
  Future<List<ReviewFoundSymbol>> symbolsNamed(
    int projectId,
    String worktree,
    String words,
  ) async {
    final top = await _worktreeOf(projectId, worktree);
    final asked = words.trim();
    if (asked.isEmpty) return const [];
    final symbols = await _servers.symbolsNamed(
      top,
      asked,
      holder: _filesHolder(top),
      failed: (error) =>
          _log('$top: no symbols named $asked: ${error.message}'),
    );
    if (symbols.isEmpty) return const [];
    final generated = await _generatedIn(top);
    final files = <String, Future<({String? text, List<String> lines})>>{};
    final placed = <ReviewFoundSymbol>[];
    // The closest first, and only as many files read as it gives.
    for (final symbol in closestSymbols(
      [
        for (final symbol in symbols)
          // The worktree's alone, never the SDK's.
          if (inFolder(symbol.place.uri, top)) symbol,
      ],
      asked,
      (each) => each.name,
    )) {
      if (placed.length == mostSymbols) break;
      final place = await _placeOf(top, symbol.place, generated, files);
      if (place == null) continue;
      placed.add(
        ReviewFoundSymbol(
          name: symbol.name,
          kind: symbol.kind,
          container: symbol.container,
          place: place,
        ),
      );
    }
    return placed;
  }

  /// The places [ask] answers of the file at [path] of [worktree], as it
  /// stands, in their order, as the app shows them ([_placeOf]): each
  /// marked generated as a review would set its file apart (S160), by the
  /// worktree's rules and its generator's header. None for a file of no
  /// language, or when its server can't answer, logged as no [what].
  Future<List<ReviewPlace>> _placesAt(
    int projectId,
    String worktree,
    String path,
    String what,
    Future<List<CodePlace>> Function(LanguageServer server, String uri) ask,
  ) async {
    final top = await _worktreeOf(projectId, worktree);
    final local = _local(path);
    final text = (await _read(top, local)).text;
    if (text == null || languages.of(local) == null) return const [];
    final List<CodePlace>? places;
    try {
      places = await _asking(top, local, text, ask);
    } on LspException catch (error) {
      _log('$top: no $what in $local: ${error.message}');
      return const [];
    }
    if (places == null || places.isEmpty) return const [];
    final generated = await _generatedIn(top);
    final files = <String, Future<({String? text, List<String> lines})>>{
      '$top/$local': Future.value((text: text, lines: linesIn(text))),
    };
    return [
      for (final place in places) ?await _placeOf(top, place, generated, files),
    ];
  }

  /// What worktree [top] sets apart as generated code (S160), as a review
  /// of it would: by its files and its `.review.yaml` as they stand.
  Future<GeneratedCode> _generatedIn(String top) async {
    String? review;
    try {
      review = await File('$top/.review.yaml').readAsString();
    } on FileSystemException {
      review = null;
    } on FormatException {
      review = null;
    }
    return GeneratedCode.of((await _keptOf(top)).files, review: review);
  }

  /// The files the words of [texts] name, texts of chat [chatId], as they
  /// stand now ([NamedFiles]; S741): none for a chat in no project, which
  /// has no Files.
  ///
  /// Throws [AgentException]: `notFound` for no such chat; `invalid` for
  /// more texts, or more words of one, than it takes at once.
  Future<List<NamedFile>> named(int chatId, List<NamedText> texts) async {
    if (!agents.isLoaded) await agents.loaded;
    final chat = agents.chat(chatId);
    if (chat == null) {
      throw AgentException(
        kind: AgentErrorKind.notFound,
        message: 'no chat $chatId',
      );
    }
    final projectId = chat.projectId;
    if (projectId == null) return const [];
    return _names.named(
      chat,
      projectId,
      texts,
      () async => await chatWork?.call(chatId) ?? ChatWork.none(),
    );
  }

  late final _names = NamedFiles(
    folderAround: _folderAround,
    projectFolder: projects.folderOf,
    startedIn: _startedIn,
    filesOf: _filesNow,
    ignoredOf: _refusedOf,
    home: agents.home,
  );

  /// The folder of a team's units' reports that [folder] is (S794), its
  /// links followed, read as one of its coordinator's project; null for any
  /// other, or for a coordinator in none.
  Future<NamedFolder?> _reportsAt(String folder) async {
    for (final MapEntry(key: chatId, value: own)
        in (teamUnits?.reports ?? const <int, String>{}).entries) {
      if (_nameOf(folder) != _nameOf(own)) return null;
      final projectId = agents.chat(chatId)?.projectId;
      if (projectId != null &&
          (folder == own ||
              await Repositories.realPath(folder) ==
                  await Repositories.realPath(own))) {
        // Read as it stands, in no repository, and never written.
        _plain.add(own);
        _reports.add(own);
        return (projectId: projectId, worktree: own);
      }
    }
    return null;
  }

  /// The folders of the reports of project [projectId]'s teams' units
  /// (S794), as Files' picker lists them, folded with Ruddr's own under
  /// [main], each named by whose they are; none for one that's gone. A note on
  /// one's lines goes to its coordinator.
  Future<List<FilesWorktree>> _reportsIn(int projectId, String main) async => [
    for (final MapEntry(key: chatId, value: folder)
        in (teamUnits?.reports ?? const <int, String>{}).entries)
      if (agents.chat(chatId) case final chat?
          when chat.projectId == projectId && await Directory(folder).exists())
        FilesWorktree(
          path: folder,
          name: _nameOf(folder),
          branch: chat.name ?? 'chat $chatId',
          main: false,
          kind: FilesWorktreeKind.ruddr,
          within: main,
          chats: const [],
          answers: chatId,
        ),
  ];

  /// The worktree the files in [folder], its top's or one in a project's
  /// folder in no repository, are read in, or a team's units' reports
  /// themselves ([_reportsAt]); null for one of no project's.
  Future<NamedFolder?> _folderAround(String folder) async {
    if (await _reportsAt(folder) case final reports?) return reports;
    final projectId = await projects.projectHolding(folder);
    if (projectId == null) return null;
    try {
      final worktree = await _answered(projectId, () async {
        final project = await _projectOf(projectId);
        return _listedOf(
          projectId,
          project.gitDir == null ? project.folder : folder,
        );
      });
      return (projectId: projectId, worktree: worktree);
    } on AgentException {
      // A clone, whose repository isn't its project's.
      return null;
    }
  }

  /// The project of the chats that started in [folder] itself; null for
  /// none, or for chats of several, as where one worktree took another's
  /// place.
  int? _startedIn(String folder) {
    final projects = {
      for (final chat in agents.chats.values)
        if (chat.cwd == folder) ?chat.projectId,
    };
    return projects.length == 1 ? projects.single : null;
  }

  /// The files of worktree [top] now, as Files lists them: those it keeps
  /// while they're looked at, else listed for this once, no folder watched.
  Future<List<String>> _filesNow(String top) async {
    try {
      if (_kept.containsKey(top)) return (await _keptOf(top)).files;
      return _plain.contains(top)
          ? (await _folderFilesOf(top)).files
          : await _filesOf(top);
    } on AgentException catch (error) {
      _log(error.message);
      return const [];
    }
  }

  /// Which of [paths], files of worktree [top], Files refuses, as [_reached]
  /// refuses one: those git ignores, or those under a dot-folder of one in
  /// no repository.
  Future<Set<String>> _refusedOf(String top, List<String> paths) async {
    if (_plain.contains(top)) return paths.where(_underDotFolder).toSet();
    try {
      return await _git.ignoredOf(top, paths);
    } on ReviewGitException catch (error) {
      _log('$top: not asked what git ignores: $error');
      return paths.toSet();
    }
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
  ) async => _namesIn(await _worktreeOf(projectId, worktree), words);

  /// The files of review [pageId]'s folder whose key is [folder] whose
  /// names hold [words] (S209), as [findByName] finds them in a worktree:
  /// in that folder's code at its head ([reviewFolder]), a PR's too.
  ///
  /// Throws [AgentException]: as [reviewFolder] does, `invalid` where there
  /// are no reviews, and as [findByName] does.
  Future<FilesNames> findByNameInReview(
    int pageId,
    String folder,
    String words,
  ) async => _namesIn(await _reviewFolderOf(pageId, folder), words);

  /// The files of [top] whose names hold [words], as [findByName] says.
  Future<FilesNames> _namesIn(String top, String words) async {
    final asked = words.trim().toLowerCase();
    if (asked.isEmpty) throw _invalid('Find looks for some words');
    final found = <(int, String)>[];
    for (final path in (await _keptOf(top)).files) {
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
  ) async => _wordsIn(await _worktreeOf(projectId, worktree), words);

  /// The lines of review [pageId]'s folder whose key is [folder] holding
  /// [words] (S209), as [findWords] finds them in a worktree: in that
  /// folder's code at its head ([reviewFolder]), a PR's too.
  ///
  /// Throws [AgentException]: as [reviewFolder] does, `invalid` where there
  /// are no reviews, and as [findWords] does.
  Future<FilesMatches> findWordsInReview(
    int pageId,
    String folder,
    String words,
  ) async => _wordsIn(await _reviewFolderOf(pageId, folder), words);

  /// The lines of [top]'s files holding [words], as [findWords] says.
  Future<FilesMatches> _wordsIn(String top, String words) async {
    if (words.trim().isEmpty) throw _invalid('Find looks for some words');
    try {
      final (:lines, :more) = await _git.grep(
        top,
        words,
        most: mostMatches,
        // A folder in no repository is searched as it stands (S212).
        folder: _plain.contains(top),
      );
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
      throw refusal(
        AgentErrorKind.invalid,
        '$top can\'t be searched: $error',
        says: 'The files couldn\'t be searched. Try again.',
      );
    }
  }

  /// Your note [text] on lines [first] to [last], from 1, of the file at
  /// [path] of [worktree] (Files' note on lines): a thread of chat
  /// [chatId], else of the chat whose agent last wrote that file
  /// ([writer]), titled [topic], else by your first words,
  /// anchored at the worktree, the file and those lines
  /// ([ThreadService.begin]), with your [images] as any message of yours
  /// takes them. Lines past the file's end are cut there.
  /// With what you [noted], those lines as you read them, it's on them
  /// wherever they stand as it comes, and its agent is given their numbers
  /// of now; where one changed since, or the file went, it's on them as you
  /// read them, and its agent is told so, never on others (A617).
  /// Returns the thread. With your [sendId], the app's id for it, it starts
  /// once (S629; [ThreadService.begin]): one sent before returns the thread
  /// it started, whatever its file holds by now, and only words that never
  /// went in go again, on its lines as they are.
  ///
  /// Throws [AgentException]: as [file] does; `invalid` for lines that
  /// aren't the file's, a file of no text, or no chat to answer: none
  /// wrote that file, and you named none; and what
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
    List<MessageChip> chips = const [],
    String? sendId,
    FilesNoted? noted,
  }) async {
    await threads.ready;
    final started = threads.startedAs(sendId);
    ThreadPlace Function() place;
    try {
      final read = await _linesOf(
        projectId,
        worktree,
        path,
        first,
        last,
        noted: noted,
      );
      place = () => read;
    } on AgentException catch (error) {
      // One sent before may have gone in, whatever its file holds by now.
      if (started == null) rethrow;
      place = () => throw error;
    }
    final answers =
        started?.chatId ??
        chatId ??
        await writer(projectId, place().folder, place().path);
    if (answers == null) {
      throw _invalid(
        'no chat wrote ${place().path} in ${place().folder}: name the chat '
        'that answers your note',
      );
    }
    return threads.begin(
      answers,
      text,
      topic: topic,
      images: images,
      chips: chips,
      place: place,
      sendId: sendId,
    );
  }

  /// The chat that answers a [note] on the file at [path] of [worktree]
  /// that names none (S792; review.md, *Files reads the repository*): of
  /// project [projectId]'s chats, the one whose agent last wrote it, as
  /// their transcripts tell ([chatWork]). One archived or deleted never
  /// wrote it. A file none wrote there was written in another worktree of
  /// its repository, then brought there: the last that wrote its path in
  /// one of those has it, then the last that did in a folder it worked in
  /// that's gone, as a worktree is once its work landed. One none wrote by
  /// its name now is asked so by the names it had before git renamed it
  /// ([_formerNamesOf]). Null for none.
  ///
  /// Throws [AgentException]: `notFound` for no such project; `invalid`
  /// for a worktree not its repository's, or a path out of it.
  Future<int?> writer(int projectId, String worktree, String path) async {
    final top = await _worktreeOf(projectId, worktree);
    final local = _local(path);
    final project = await _projectOf(projectId);
    // Read beside the chats' work, which waits for none of it (S828).
    final listing = project.gitDir == null
        ? null
        : _listing(projectId, project);
    listing?.ignore();
    final chats = await Future.wait([
      for (final Chat(:id!, :cwd) in _chatsOf(projectId))
        if (!(agents.recordOf(id)?.archived ?? false))
          _workOf(id).then(
            (work) => (
              id: id,
              wrote: work.wrote,
              folders: {cwd, ...work.worked.keys},
            ),
          ),
    ]);
    final others = [
      for (final each in await listing ?? const <Never>[])
        if (each.path != top) each.path,
    ];
    Future<int?> byNames(Set<String> names) async =>
        _latestOf([
          for (final chat in chats)
            for (final name in names)
              if (chat.wrote['$top/$name'] case final at?) (chat.id, at),
        ]) ??
        _latestOf([
          for (final chat in chats)
            for (final other in others)
              for (final name in names)
                if (chat.wrote['$other/$name'] case final at?) (chat.id, at),
        ]) ??
        _latestOf([
          for (final chat in chats)
            for (final MapEntry(key: file, value: at) in chat.wrote.entries)
              for (final name in names)
                if (_folderOver(file, name) case final folder?
                    when chat.folders.any(
                      (worked) => _holderOf(worked, [folder]) != null,
                    ))
                  if (!await Directory(folder).exists()) (chat.id, at),
        ]);

    return await byNames({local}) ??
        await byNames(await _formerNamesOf(top, local));
  }

  /// The chat of the latest of [writes], each a chat and when; null for
  /// none.
  static int? _latestOf(List<(int, DateTime)> writes) {
    (int, DateTime)? latest;
    for (final write in writes) {
      if (latest == null || write.$2.isAfter(latest.$2)) latest = write;
    }
    return latest?.$1;
  }

  /// The folder that [file], a full path, is [name] of; null for none.
  static String? _folderOver(String file, String name) {
    final end = file.length - name.length - 1;
    return end > 0 && file.endsWith('/$name') ? file.substring(0, end) : null;
  }

  /// The paths the file at [path] of worktree [top] had before git renamed
  /// it, a rename not committed yet included, as its blame names them: each
  /// line's file where it was last written ([GitBlame]). Not one where a
  /// file stands now, which is another file. None for a file git can't
  /// blame.
  Future<Set<String>> _formerNamesOf(String top, String path) async {
    final blame = await _git.blameOf(top, path);
    final former = {
      for (final origin in blame?.origins.values ?? const <Never>[])
        if (origin.path != path) origin.path,
    };
    return {
      for (final name in former)
        if (await FileSystemEntity.type('$top/$name') ==
            FileSystemEntityType.notFound)
          name,
    };
  }

  /// Lines [first] to [last], from 1, of the file at [path] of [worktree],
  /// as they are now, those past its end cut there: what a [note] on them
  /// tells its agent. Those you [noted], as you read them, are found where
  /// they stand now by the text you read them in ([linesStanding]); one of
  /// them changed since, or the file gone, they're as you read them, and
  /// [ThreadPlace.outdated].
  Future<ThreadPlace> _linesOf(
    int projectId,
    String worktree,
    String path,
    int first,
    int last, {
    FilesNoted? noted,
  }) async {
    final top = await _worktreeOf(projectId, worktree);
    final local = _local(path);
    if (noted != null) {
      if (first < 1 ||
          noted.lines.length != last - first + 1 ||
          last > marksIn(noted.marks).length) {
        throw _invalid('lines $first to $last aren\'t those you noted');
      }
      final now = await _textNow(top, local);
      if (now != null) {
        final lines = linesIn(now), marks = lineMarksOf(lines);
        if (linesStanding(
              noted.lines,
              first: first,
              marks: noted.marks,
              now: lines,
              nowMarks: marks,
            )
            case (:final first, :final last)) {
          return (
            folder: top,
            path: local,
            first: first,
            last: last,
            lines: lines.sublist(first - 1, last),
            marks: marks,
            outdated: false,
          );
        }
      }
      return (
        folder: top,
        path: local,
        first: first,
        last: last,
        lines: noted.lines,
        marks: noted.marks,
        outdated: true,
      );
    }
    final read = (await _read(top, local)).text;
    if (read == null) throw _invalid('$local has no text to note');
    final lines = linesIn(read);
    if (first < 1 || last < first || first > lines.length) {
      throw _invalid(
        'lines $first to $last aren\'t $local\'s: it has ${lines.length}, '
        'from 1',
      );
    }
    final end = min(last, lines.length);
    return (
      folder: top,
      path: local,
      first: first,
      last: end,
      lines: lines.sublist(first - 1, end),
      marks: lineMarksOf(lines),
      outdated: false,
    );
  }

  /// The text of the file at [path] of worktree [top]; null for one that
  /// went, or has none now.
  Future<String?> _textNow(String top, String path) async {
    try {
      return (await _read(top, path)).text;
    } on AgentException {
      return null;
    }
  }

  /// Saves your [changes] to the Markdown file at [path] of [worktree],
  /// made on [opened], its text as you opened it, which stands for the
  /// version you edited (S408; docs.md, A Markdown file in Files): each a
  /// block's lines, or a hunk of the whole file's, in place of lines of
  /// [opened]. The file is written once in the folder you picked, the
  /// lines you didn't change as it stands now; a change whose lines its
  /// agent changed since doesn't save, and the rest do ([savedOn]), one
  /// save of the file at a time ([fileSaves]). Then the chat a note on its
  /// lines goes to, whose agent last wrote that file ([writer]), else the
  /// one working in that worktree, whose agent last wrote there
  /// ([FilesWorktree.answers]), else the latest that started
  /// or worked there ([FilesWorktree.chats]), is owed a line naming the
  /// file and each change's lines, old and new ([savedLine]), typed in at
  /// its agent's next rest ([SaveLines]); no chat, in a worktree no chat
  /// works in. With none saved, nothing is written. Returns the changes
  /// that saved and those that didn't, and no version: a file in Files has
  /// none.
  ///
  /// Throws [AgentException]: as [file] does; `invalid` for a file that
  /// isn't Markdown, which Ruddr reads but doesn't edit (BRIEF §3), or
  /// one of no text, or [changes] that aren't lines of [opened], in order
  /// and none inside another.
  Future<MarkdownSaved> save(
    int projectId,
    String worktree,
    String path,
    String opened,
    List<MarkdownChange> changes,
  ) async {
    final top = await _worktreeOf(projectId, worktree);
    final local = _local(path);
    if (!isMarkdownFile(local)) {
      throw _invalid(
        '$local is no Markdown file: Ruddr edits a doc, and leaves code to '
        'your editor',
      );
    }
    if ((await _read(top, local, toWrite: true)).text == null) {
      throw _invalid('$local has no text to save');
    }
    final file = File('$top/$local');
    // Read and written before another save of the same file, Files' or a
    // page's, reads it.
    final (text: _, :saved, :refused) = await fileSaves.run(
      await file.resolveSymbolicLinks(),
      () async {
        final ({
          String text,
          List<MarkdownChange> saved,
          List<MarkdownChange> refused,
        })
        merged;
        try {
          merged = savedOn(
            edited: opened,
            now: await file.readAsString(),
            changes: changes,
          );
        } on FormatException catch (error) {
          throw _invalid(error.message);
        }
        if (merged.saved.isNotEmpty) {
          await file.writeAsString(merged.text, flush: true);
        }
        return merged;
      },
    );
    if (saved.isEmpty) return MarkdownSaved(saved: const [], refused: refused);
    if (await writer(projectId, top, local) ?? await _workingIn(projectId, top)
        case final chatId?) {
      await saves?.owe(
        chatId,
        savedLine(
          'the owner saved $top/$local where they read it in Files:',
          saved,
        ),
      );
    }
    return MarkdownSaved(saved: saved, refused: refused);
  }

  /// The chat working in project [projectId]'s worktree [top]: the one whose
  /// agent last wrote there, else the latest that started or worked there;
  /// null for none.
  Future<int?> _workingIn(int projectId, String top) async {
    final listed = (await worktrees(
      projectId,
    )).where((each) => each.path == top).firstOrNull;
    return listed?.answers ?? listed?.chats.firstOrNull;
  }

  /// The page the server draws of the Markdown file at [path] of
  /// [worktree] as it stands (S433; docs.md, A Markdown file in Files), as
  /// a page's version draws its file ([markdownPage]): its HTML, in the
  /// app's look, each block naming its lines for Edit. What it loads by a
  /// relative address, as an image beside it, [pageFile] gives.
  ///
  /// Throws [AgentException]: as [file] does; `invalid` for a file that
  /// isn't Markdown, or one of no text, as [save] refuses them.
  Future<String> page(int projectId, String worktree, String path) async {
    final top = await _worktreeOf(projectId, worktree);
    final local = _local(path);
    if (!isMarkdownFile(local)) {
      throw _invalid(
        '$local is no Markdown file: Ruddr draws a doc as it reads, and '
        'shows code as its lines',
      );
    }
    final text = (await _read(top, local)).text;
    if (text == null) throw _invalid('$local has no text to draw');
    return markdownPage(text);
  }

  /// The bytes of the file at [path] of [worktree] as it stands, which a
  /// page [page] draws loads by a relative address, as an image beside it
  /// (S433), as a page's version gives the files it keeps: any file of
  /// [worktree] Files reads ([_reached]), at any size. Its type is its
  /// path's, as the app serves a page's files (`contentTypeOf`).
  ///
  /// Throws [AgentException] as [file] does: `invalid` for a path out of
  /// [worktree], through `..` or a link that leads out of it.
  Future<ByteData> pageFile(
    int projectId,
    String worktree,
    String path,
  ) async {
    final top = await _worktreeOf(projectId, worktree);
    final real = await _reached(top, _local(path));
    return ByteData.sublistView(await File(real).readAsBytes());
  }

  /// The part [range] asks of the file [pageFile] gives, as it stands
  /// (L557), no more of it read: a video a page [page] draws plays on from
  /// where you click on its bar.
  ///
  /// Throws [AgentException] as [pageFile] does.
  Future<PageFilePart> pageFilePart(
    int projectId,
    String worktree,
    String path,
    ByteRange range,
  ) async {
    final top = await _worktreeOf(projectId, worktree);
    return pageFilePartOf(File(await _reached(top, _local(path))), range);
  }

  /// The threads on lines of [worktree]'s files, each chat's (Files'
  /// margin), in the order they were started, then each change to one, a
  /// new one included ([ThreadService.watchAt]).
  ///
  /// Throws [AgentException] as [tree] does.
  Future<Stream<ThreadEvent>> notes(int projectId, String worktree) async =>
      threads.watchAt(await _worktreeOf(projectId, worktree));

  /// Stops every worktree's servers, and its folders' watches, as the
  /// server stops.
  Future<void> close() async {
    _closed = true;
    for (final timer in _quiets.values) {
      timer.cancel();
    }
    _quiets.clear();
    final open = [..._openFiles.values];
    _openFiles.clear();
    for (final file in open) {
      await file.close();
    }
    final kept = [..._kept.values];
    _kept.clear();
    for (final tree in kept) {
      await tree.close();
    }
    _open.clear();
    if (_ownServers) await _servers.close();
  }

  /// Who Files is among the holders of worktree [top]'s servers.
  static String _filesHolder(String top) => 'files:$top';

  /// What [ask] asks of [text], the file at [path] of worktree [top], in
  /// its language's server for that worktree, started for it when none
  /// runs. The document stays open after, holding [text], one of the
  /// worktree's [mostOpen] latest, and takes its file's text as that
  /// changes ([_keepTree]). It's asked in its turn of its server's one
  /// queue (S172), so no other document changes meanwhile, a review's
  /// reading among them: one its server holds with this text now is sent
  /// none, as S148 asked it, and waits for its analysis no more; any other
  /// once the text went in. As a [code] read, its tokens, it lets the asks
  /// after it go first while it hasn't begun. The worktree's quiet stops
  /// as it starts, so no server stops under a call, and starts again once
  /// none is under way. Null for a file of no language, or once [close]d.
  ///
  /// Throws [LspException] when its server can't read it or answer.
  Future<T?> _asking<T>(
    String top,
    String path,
    String text,
    Future<T> Function(LanguageServer server, String uri) ask, {
    bool code = false,
  }) => _inServer(
    top,
    path,
    (server, uri) =>
        server.reading(uri, text, () => ask(server, uri), code: code),
  );

  /// What [work] does with the document of [path] in worktree [top], in
  /// its language's server for that worktree, started for it when none
  /// runs, the document one of the worktree's [mostOpen] latest from then
  /// on ([_opened]): an ask's reading ([_asking]), or an open that asks
  /// nothing ([_reopen]). The worktree's quiet stops as it starts and
  /// starts again once none is under way. Null for a file of no language.
  Future<T?> _inServer<T>(
    String top,
    String path,
    Future<T?> Function(LanguageServer server, String uri) work,
  ) async {
    _busy[top] = (_busy[top] ?? 0) + 1;
    _quiets.remove(top)?.cancel();
    try {
      final uri = Uri.file('$top/$path').toString();
      return await _servers.asking<T?>(top, path, holder: _filesHolder(top), (
        server,
      ) async {
        _opened(top, path, server);
        return await work(server, uri);
      });
    } finally {
      final left = _busy[top]! - 1;
      if (left > 0) {
        _busy[top] = left;
      } else {
        _busy.remove(top);
        _quietFrom(top);
      }
    }
  }

  /// The document of [path] in worktree [top] is open in [server] now,
  /// the most recently asked of the worktree's [mostOpen] kept open: the
  /// oldest beyond them is closed.
  void _opened(String top, String path, LanguageServer server) {
    final open = _open[top] ??= {};
    open.remove(path);
    open[path] = server;
    while (open.length > mostOpen) {
      final MapEntry(key: oldest, value: its) = open.entries.first;
      open.remove(oldest);
      unawaited(its.close(Uri.file('$top/$oldest').toString()));
    }
  }

  /// Starts worktree [top]'s quiet again: once nothing was asked of it
  /// for [quiet], its documents are closed in their servers, which stop by
  /// their own quiet ([LanguageServers]), and its kept files are let go of
  /// while no one watches its tree.
  void _quietFrom(String top) {
    _quiets.remove(top)?.cancel();
    if (_closed) return;
    _quiets[top] = _timer(quiet, () {
      _quiets.remove(top);
      for (final MapEntry(key: path, value: server)
          in (_open.remove(top) ?? const <String, LanguageServer>{}).entries) {
        unawaited(server.close(Uri.file('$top/$path').toString()));
      }
      if ((_kept[top]?.watchers ?? 0) == 0) _forgetQuiet(top);
    });
  }

  /// Lets go of worktree [top]'s kept files and its folders' watches, once
  /// no call has its servers, no quiet waits and no one watches its tree.
  void _forgetQuiet(String top) {
    if (_quiets.containsKey(top) || _busy.containsKey(top)) return;
    final kept = _kept[top];
    if (kept == null || kept.watchers > 0) return;
    if (_openFiles.keys.any((at) => at.$1 == top)) return;
    _kept.remove(top);
    unawaited(kept.close());
  }

  /// The code of [text], the file at [path] of worktree [top] whose hash
  /// is [hash], its tokens, its symbols with [symbols], and the parts its
  /// server lacks: as the pool keeps it ([LanguageServers.codeOf]), else
  /// read now from its language's server (S148, S161, S198). None when its
  /// server can't read
  /// it, logged, which is asked again next time. A file whose code is kept
  /// is opened again in its server when it's no longer open there, as
  /// after its worktree's quiet, so it stays open while it's shown.
  ///
  /// Throws [LspUnstarted] when its server can't start.
  Future<CodeRead?> _codeRead(
    String top,
    String path,
    String text,
    String hash, {
    required bool symbols,
  }) async {
    var reading = false;
    final read = _servers.codeOf(
      top,
      path,
      hash,
      symbols: symbols,
      read: (_) {
        reading = true;
        return _asking(
          top,
          path,
          text,
          (server, uri) => readCode(
            server,
            uri,
            symbols: symbols,
            failed: (error) =>
                _log('$top: no symbols in $path: ${error.message}'),
          ),
          code: true,
        );
      },
    );
    final uri = Uri.file('$top/$path').toString();
    if (!reading && _open[top]?[path]?.holds(uri, text) != true) {
      unawaited(_reopen(top, path, text));
    }
    try {
      return await read;
    } on LspUnstarted catch (error) {
      _log('$top: no code in $path: ${error.message}');
      rethrow;
    } on LspException catch (error) {
      _log('$top: no code in $path: ${error.message}');
      return null;
    }
  }

  /// The teams' units, whose lands a file's blame names (S199).
  final TeamUnits? teamUnits;

  /// The blame of the file at [path] of [worktree] whose text has [hash]
  /// ([FilesFile.hash]) (S199; review.md, Round 4, Files, in Code), as its
  /// text stands, over its worktree's HEAD: each line's commit, who wrote
  /// it, when, and its subject, a line Ruddr's team landed naming its
  /// units, and one HEAD lacks as not committed yet ([reviewBlameOf]),
  /// each landed one with whether its team's review holds it ([_heldIn]).
  /// Null for a hash that's no longer its text's, as asked or once it was
  /// blamed. No lines for a file outside git, as one git doesn't track or
  /// a worktree with no commit, and for a binary one.
  ///
  /// Throws [AgentException] as [file] does.
  Future<ReviewBlame?> blame(
    int projectId,
    String worktree,
    String path,
    String hash,
  ) async {
    final top = await _worktreeOf(projectId, worktree);
    final local = _local(path);
    final read = await _read(top, local);
    if (read.hash != hash) return null;
    // Its bytes as they are, which its text may not give again, as a
    // byte-order mark.
    final bytes = read.bytes;
    final blamed = bytes == null
        ? null
        : await _git.blameOf(top, local, contents: bytes);
    final blame = await _heldIn(
      await reviewBlameOf(
        blamed,
        path: path,
        local: local,
        units: teamUnits,
        git: _git,
        folder: top,
      ),
    );
    // The file may have changed, or gone, while git blamed it.
    try {
      if ((await _read(top, local)).hash != hash) return null;
    } on AgentException {
      return null;
    }
    return blame;
  }

  /// [blame] with each commit a unit landed marked with whether its team's
  /// review holds it (L364; review.md, Round 4, Blame on the cursor's
  /// line): whether it stands on its coordinator's branch beyond the
  /// default branch, in the folder its team's units are checked at
  /// ([TeamUnits.folderOf]), as the team's review reads that range
  /// ([ReviewGit.landedOn]), read once for each team, with nothing kept.
  /// A team git can't read holds none of its commits.
  Future<ReviewBlame> _heldIn(ReviewBlame blame) async {
    final byTeam = <int, List<String>>{};
    for (final commit in blame.commits) {
      if (commit.landed?.firstOrNull?.coordinatorChatId case final team?) {
        (byTeam[team] ??= []).add(commit.sha);
      }
    }
    if (byTeam.isEmpty) return blame;
    final held = <String>{};
    for (final MapEntry(key: team, value: shas) in byTeam.entries) {
      final folder = await teamUnits?.folderOf(team);
      final top = folder == null
          ? null
          : (await projects.repositoryIn(folder))?.worktree;
      if (top == null) continue;
      try {
        final landed = await _git.landedOn(top);
        if (landed == null || landed.base == landed.head) continue;
        // Those the default branch doesn't hold, then of them those its
        // branch does.
        final beyond = await _git.notIn(top, landed.base, shas);
        final lacking = (await _git.notIn(top, landed.head, beyond)).toSet();
        held.addAll(beyond.where((sha) => !lacking.contains(sha)));
      } on ReviewGitException catch (error) {
        _log('$top: no team\'s review read for a blame: $error');
      }
    }
    return blame.copyWith(
      commits: [
        for (final commit in blame.commits)
          if (commit.landed?.firstOrNull?.coordinatorChatId != null)
            commit.copyWith(held: held.contains(commit.sha))
          else
            commit,
      ],
    );
  }

  /// Opens [text], the file at [path] of worktree [top], in its language's
  /// server again, asking nothing of it: a change of its one queue, never
  /// an ask, so it takes its turn after the code reads before it (S172).
  Future<void> _reopen(String top, String path, String text) async {
    try {
      await _inServer(top, path, (server, uri) => server.open(uri, text));
    } on LspException catch (error) {
      _log('$top: $path not opened again: ${error.message}');
    }
  }

  /// [place] as the app shows it: one in [top] by its path from there,
  /// one outside it by its full path, its line's text the file's as it
  /// stands, each file read and split into lines once into [files], the
  /// asked one's given; generated in a file [generated] holds, or one
  /// whose generator's header it carries. Null for no file's.
  Future<ReviewPlace?> _placeOf(
    String top,
    CodePlace place,
    GeneratedCode generated,
    Map<String, Future<({String? text, List<String> lines})>> files,
  ) async {
    final uri = Uri.tryParse(place.uri);
    if (uri == null || !uri.isScheme('file')) return null;
    final full = uri.toFilePath();
    final inside = full.startsWith('$top/');
    final local = inside ? full.substring(top.length + 1) : full;
    final (text: its, :lines) = await (files[full] ??= () async {
      try {
        final read = await File(full).readAsString();
        return (text: read, lines: linesIn(read));
      } on FileSystemException {
        return (text: null, lines: const <String>[]);
      }
    }());
    final (:start, :end) = place.range;
    return ReviewPlace(
      path: local,
      side: ReviewSide.head,
      line: start.line + 1,
      start: start.character,
      length: end.line == start.line ? end.character - start.character : 0,
      text: start.line < lines.length ? lines[start.line] : '',
      generated:
          generated.holds(local) || (its != null && GeneratedCode.headed(its)),
    );
  }

  /// The file at [path] of worktree [top] as it stands: its size, and its
  /// text, its hash and its bytes, none for a binary file or one over
  /// [mostBytes].
  ///
  /// Throws [AgentException] as [_reached] does, [toWrite] or not.
  Future<({int size, String? text, String? hash, List<int>? bytes})> _read(
    String top,
    String path, {
    bool toWrite = false,
  }) async {
    final file = File(await _reached(top, path, toWrite: toWrite));
    final size = await file.length();
    if (size > mostBytes) {
      return (size: size, text: null, hash: null, bytes: null);
    }
    final bytes = await file.readAsBytes();
    if (bytes.take(8000).contains(0)) {
      return (size: size, text: null, hash: null, bytes: null);
    }
    return (
      size: size,
      text: utf8.decode(bytes, allowMalformed: true),
      hash: sha256.convert(bytes).toString(),
      bytes: bytes,
    );
  }

  /// Where the file at [path] of worktree [top] really is, as Files reads
  /// it: inside [top], its links followed, and not one git ignores. One
  /// its kept files hold is one git doesn't ignore; git is asked of
  /// another.
  ///
  /// Throws [AgentException] `invalid` for no file of [top]'s there, one
  /// whose link leads out of it, or one git ignores, unless Ruddr keeps it,
  /// in the `.ruddr/` of [top], which Files reads and, [toWrite], leaves as
  /// it is (S741), as it leaves a unit's report (S794).
  Future<String> _reached(
    String top,
    String path, {
    bool toWrite = false,
  }) async {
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
    if (toWrite && _reports.contains(top)) {
      throw refusal(
        AgentErrorKind.invalid,
        '$path is a report as its unit handed it in: Files reads it, and '
        'leaves it as it is',
        says:
            'This report is as its unit handed it in, so it can\'t be edited here.',
      );
    }
    final kept = _keepTree(top);
    if (await _isRuddrs(root, real)) {
      if (!toWrite || kept.holds(path)) return real;
      throw refusal(
        AgentErrorKind.invalid,
        '$path is one Ruddr keeps in $top, which git ignores: Files reads '
        'it, and leaves it as it is',
        says: 'This file is Ruddr\'s own, so it can\'t be edited here.',
      );
    }
    if (kept.plain) {
      // A folder in no repository leaves out its dot-folders alone (S212).
      if (_underDotFolder(path)) {
        throw refusal(
          AgentErrorKind.invalid,
          '$path is under a dot-folder of $top, which is in no repository: '
          'Files reads the files outside those',
          says: 'Files doesn\'t show hidden folders.',
        );
      }
    } else if (!kept.holds(path) && await _git.ignores(top, path)) {
      throw refusal(
        AgentErrorKind.invalid,
        '$path is a file git ignores in $top: Files reads those it doesn\'t',
        says: 'Files doesn\'t show what git ignores.',
      );
    }
    return real;
  }

  /// Whether the file at [real] is one Ruddr keeps in the folder [root], in
  /// its `.ruddr/` (S741): not one of a working tree in there, as a land's,
  /// which that one's own rules hold.
  static Future<bool> _isRuddrs(String root, String real) async {
    if (!NamedFiles.isRuddrs(real.substring(root.length + 1))) return false;
    final top = await NamedFiles.topAround(File(real).parent.path);
    return top == null || !top.startsWith('$root/');
  }

  /// Project [projectId], its repository as its folder holds it now: a
  /// folder that became one's top is adopted as it's read
  /// ([ProjectService.project]; S106, S212). As the server starts, it waits
  /// for the chats too (S901), which say whose work its worktrees hold, and
  /// whose reports are its own.
  ///
  /// Throws [AgentException] `notFound` for none.
  Future<Project> _projectOf(int projectId) async {
    if (!agents.isLoaded) await agents.loaded;
    return projects.project(projectId);
  }

  /// Project [projectId]'s worktrees, listed now ([_listed]): kept as its
  /// last listing ([_listedBy]) only while it's the newest begun, so an
  /// older one that ends after it answers its own asker and keeps none,
  /// nor one a rename dropped ([moved]).
  ///
  /// Throws [AgentException] `invalid` when git can't list them.
  Future<List<({String path, String? branch, String? head})>> _listing(
    int projectId,
    Project project,
  ) async {
    final read = _listings.begin(projectId, at: null, newest: true);
    try {
      final listed = await _listed(project);
      if (read.lands) _listedBy[projectId] = listed;
      return listed;
    } finally {
      read.end();
    }
  }

  /// Project [projectId]'s folder moved, as its rename names its new one,
  /// or its old one again as the rename is taken back (S185;
  /// ProjectRenames' `folderMoved`): its reads under way are dropped, each
  /// read again where it is now, and its last listing let go.
  void moved(int projectId) {
    _answers.drop(projectId);
    _listings.drop(projectId);
    _listedBy.remove(projectId);
  }

  /// What [read] answers of project [projectId]'s worktrees, one read of
  /// [_answers] begun before it and asked whether it lands as it answers,
  /// what it throws too: one a rename dropped is read again, whole, where
  /// the project is now (S185).
  Future<T> _answered<T>(int projectId, Future<T> Function() read) async {
    while (true) {
      final reading = _answers.begin(projectId, at: null);
      try {
        final T answer;
        try {
          answer = await read();
        } on Object {
          if (reading.lands) rethrow;
          continue;
        }
        if (reading.lands) return answer;
      } finally {
        reading.end();
      }
    }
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
      throw refusal(
        AgentErrorKind.invalid,
        '${project.folder}\'s worktrees can\'t be listed: $error',
        says: 'The project\'s worktrees couldn\'t be listed. Try again.',
      );
    }
  }

  /// [worktree] as project [projectId]'s repository lists it, the same
  /// folder by its real path too, as a link to it names it.
  ///
  /// Throws [AgentException]: `notFound` for no such project; `invalid`
  /// for a worktree not its repository's.
  Future<String> _worktreeOf(int projectId, String worktree) async {
    final top = await _answered(
      projectId,
      () => _listedOf(projectId, worktree),
    );
    // Asked of now: its quiet starts again, unless a call has its servers.
    if (!_busy.containsKey(top)) _quietFrom(top);
    return top;
  }

  /// Where review [pageId]'s folder whose key is [folder] holds its code
  /// at its head ([reviewFolder]), asked of now as a worktree is
  /// ([_worktreeOf]): its quiet starts again, which lets its kept files go.
  ///
  /// Throws [AgentException]: as [reviewFolder] does, and `invalid` where
  /// there are no reviews.
  Future<String> _reviewFolderOf(int pageId, String folder) async {
    final of = reviewFolder;
    if (of == null) throw _invalid('there are no reviews to find in');
    final top = await of(pageId, folder);
    if (!_busy.containsKey(top)) _quietFrom(top);
    return top;
  }

  /// [worktree] as project [projectId]'s repository lists it, as
  /// [_worktreeOf] says.
  Future<String> _listedOf(int projectId, String worktree) async {
    final project = await _projectOf(projectId);
    if (await _reportsAt(worktree)
        case (
              projectId: final of,
              worktree: final folder,
            )? when of == projectId) {
      return folder;
    }
    if (project.gitDir == null) {
      // Its folder alone (S212), read as it stands.
      final folder = project.folder;
      if (worktree != folder &&
          await Repositories.realPath(worktree) !=
              await Repositories.realPath(folder)) {
        throw refusal(
          AgentErrorKind.invalid,
          '$worktree isn\'t $folder, which is in no repository: '
          'Files reads that folder alone',
          says:
              'Files shows this project\'s own folder alone, as it\'s in no repository.',
        );
      }
      _plain.add(folder);
      return folder;
    }
    final top = await _inRepository(projectId, project, worktree);
    // A folder Files read in no repository is one's top now (S106).
    _plain.remove(top);
    return top;
  }

  /// [worktree] as [project]'s repository lists it, as [_worktreeOf]
  /// says.
  Future<String> _inRepository(
    int projectId,
    Project project,
    String worktree,
  ) async {
    // As last listed (S148), else listed again.
    for (final each in _listedBy[projectId] ?? const []) {
      if (each.path == worktree) return each.path;
    }
    final listed = await _listing(projectId, project);
    for (final each in listed) {
      if (each.path == worktree) return each.path;
    }
    final real = await Repositories.realPath(worktree);
    for (final each in listed) {
      if (await Repositories.realPath(each.path) == real) return each.path;
    }
    throw refusal(
      AgentErrorKind.invalid,
      '$worktree is no worktree of ${project.folder}\'s repository',
      says: 'This folder is no longer one of the project\'s worktrees.',
    );
  }

  /// The files of worktree [top] git tracks or doesn't ignore.
  ///
  /// Throws [AgentException] `invalid` when git can't list them.
  Future<List<String>> _filesOf(String top) async {
    try {
      return await _git.filesOf(top);
    } on ReviewGitException catch (error) {
      throw refusal(
        AgentErrorKind.invalid,
        '$top\'s files can\'t be listed: $error',
        says: 'The files couldn\'t be listed. Try again.',
      );
    }
  }

  /// The files of [top], a project's folder in no repository (S212), each
  /// by its path from it, and its folders that hold none, as it stands:
  /// every one but those under a dot-folder, a link listed as a file, as
  /// git lists one, and never followed.
  ///
  /// Throws [AgentException] `invalid` when [top] can't be listed.
  static Future<({List<String> files, List<String> folders})> _folderFilesOf(
    String top,
  ) async {
    final files = <String>[];
    final empty = <String>[];
    // Whether [folder] holds a file, in it or deeper.
    Future<bool> walk(String folder) async {
      final List<FileSystemEntity> entries;
      try {
        entries = await Directory(
          folder.isEmpty ? top : '$top/$folder',
        ).list(followLinks: false).toList();
      } on FileSystemException catch (error) {
        if (folder.isEmpty) {
          throw refusal(
            AgentErrorKind.invalid,
            '$top\'s files can\'t be listed: ${error.message}',
            says: 'The files couldn\'t be listed. Try again.',
          );
        }
        // It went meanwhile, or can't be read.
        return false;
      }
      var holds = false;
      for (final entry in entries) {
        final name = _nameOf(entry.path);
        final path = folder.isEmpty ? name : '$folder/$name';
        if (entry is! Directory) {
          files.add(path);
          holds = true;
        } else if (!name.startsWith('.')) {
          if (await walk(path)) {
            holds = true;
          } else {
            empty.add(path);
          }
        }
      }
      return holds;
    }

    await walk('');
    return (files: files, folders: empty);
  }

  /// Whether [path], by its path from a folder's top, is under one of its
  /// dot-folders, which a folder in no repository leaves out (S212).
  static bool _underDotFolder(String path) {
    final parts = path.split('/');
    return parts.take(parts.length - 1).any((part) => part.startsWith('.'));
  }

  /// Whether worktree [top] is in a folder the working tree around it
  /// ignores, as a member's check under an ignored folder is (S130's
  /// rule).
  Future<bool> _ignoredAround(String top) async {
    if (_ignoredAt[top] case final ignored?) return ignored;
    try {
      return _ignoredAt[top] = await _git.inIgnored(top);
    } on ReviewGitException {
      return false;
    }
  }

  /// Worktree [top]'s kept files, once listed.
  ///
  /// Throws [AgentException] `invalid` when git can't list them.
  Future<_KeptTree> _keptOf(String top) async {
    final kept = _keepTree(top);
    await kept.ready;
    return kept;
  }

  /// Worktree [top]'s kept files (S148), listed at its first need: each
  /// folder they're in watched, and each other folder in those that git
  /// doesn't ignore, there or made later, so a file that comes or goes, or
  /// a changed `.gitignore`, has them listed again once its folder settled
  /// for [settling], and sent to who watches its tree when they changed;
  /// its index followed too, so do a file git starts or stops tracking. A
  /// change to a file open in its servers gives them its text. What can't
  /// be watched is read every [unwatchedEvery] (S601).
  ///
  /// A project's folder in no repository ([_plain]; S212) is kept as it
  /// stands, every file in it but those under a dot-folder, with no index
  /// to follow; once it's a repository's top, it's kept by git from its
  /// next need, the one kept before let go.
  _KeptTree _keepTree(String top) {
    final plain = _plain.contains(top);
    if (_kept[top] case final kept? when kept.plain == plain) return kept;
    if (_kept.remove(top) case final before?) unawaited(before.close());
    late final _KeptTree kept;
    // A folder's own: its folders holding no file, as last listed.
    var empty = const <String>[];
    kept = _kept[top] = plain
        ? _KeptTree(
            top,
            plain: true,
            list: () async {
              final (:files, :folders) = await _folderFilesOf(top);
              empty = folders;
              return files;
            },
            ignored: (folders) async => {
              for (final folder in folders)
                if (_underDotFolder('$folder/')) folder,
            },
            untracked: () async => empty,
            index: null,
            unwatchedEvery: unwatchedEvery,
            changed: (path) => _fileChanged(top, path),
            written: (path) => _openFiles[(top, path)]?.moved(),
            log: _log,
          )
        : _KeptTree(
            top,
            list: () => _filesOf(top),
            ignored: (folders) async {
              try {
                return await _git.ignoredOf(top, folders);
              } on ReviewGitException catch (error) {
                _log('$top: not asked what git ignores: $error');
                return folders.toSet();
              }
            },
            untracked: () => _git.untrackedFoldersOf(top),
            index: () => _git.indexOf(top),
            unwatchedEvery: unwatchedEvery,
            changed: (path) => _fileChanged(top, path),
            written: (path) => _openFiles[(top, path)]?.moved(),
            log: _log,
          );
    for (final (at, path) in _openFiles.keys) {
      if (at == top) kept.follow(path);
    }
    // Asked as the server stops, it watches nothing (S930).
    if (_closed) unawaited(kept.close());
    // One whose listing failed is listed again at the next need.
    kept.ready.catchError((Object _) {
      if (identical(_kept[top], kept)) _kept.remove(top);
    });
    return kept;
  }

  /// Gives the servers holding the file at [path] of worktree [top] open
  /// its text as it stands now, or closes it there when it's gone or holds
  /// none.
  void _fileChanged(String top, String path) {
    // Its documents' code is read again at its next need (S161).
    _servers.moved(top);
    final server = _open[top]?[path];
    if (server == null) return;
    final uri = Uri.file('$top/$path').toString();
    void closed() {
      if (identical(_open[top]?[path], server)) _open[top]!.remove(path);
    }

    unawaited(
      server
          .keep(uri, () async {
            try {
              final text = (await _read(top, path)).text;
              if (text == null) closed();
              return text;
            } on AgentException {
              closed();
              return null;
            }
          })
          .catchError((Object error) {
            _log('$top: $path not kept current: $error');
          }),
    );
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
    final chats = _chatsOf(projectId);
    final works = await Future.wait([
      for (final chat in chats) _workOf(chat.id!),
    ]);
    for (final (index, chat) in chats.indexed) {
      final id = chat.id!;
      void worked(String path, DateTime at) {
        final holder = _holderOf(path, paths);
        if (holder == null) return;
        final times = latest[holder] ??= {};
        if (times[id] case final before? when !at.isAfter(before)) return;
        times[id] = at;
      }

      worked(chat.cwd, chat.createdAt);
      final work = works[index];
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

  /// Project [projectId]'s chats, but those deleted, as they are now.
  List<Chat> _chatsOf(int projectId) => [
    for (final chat in agents.chats.values)
      if (chat.projectId == projectId && chat.deletedAt == null) chat,
  ];

  /// Chat [chatId]'s work, as its transcripts tell it ([chatWork]).
  Future<ChatWork> _workOf(int chatId) async =>
      await chatWork?.call(chatId) ?? ChatWork.none();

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
}

/// A worktree's files as Files keeps them (S148): those git tracks and
/// those it doesn't ignore, as [list] lists them, and its whole tree;
/// listed again once a folder they're in, watched, settled after a file
/// came or went there, or once its index, at [index], moved, as a file git
/// starts or stops tracking moves it. A folder that holds none of them is
/// watched too, so what comes into it is seen: one there at its listing
/// that git lists whole as [untracked], as an empty one, and one made
/// later in a watched one, unless [ignored] says git ignores it.
/// [changed] hears each file whose text changed. Who watches its tree
/// hears [changes]. A file it's told to [follow], as a screen has it open, is
/// heard by [written] too, one git ignores with them (A625).
///
/// A folder whose watch fails, one that can't start too ([watched]), is
/// said so once, and is looked at every [unwatchedEvery] (S601; [_look]):
/// its files' changes and what came or went there are heard then, late, and
/// it's watched again once a watch of it starts.
final class _KeptTree {
  _KeptTree(
    this.top, {
    this.plain = false,
    required this.list,
    required this.ignored,
    required this.untracked,
    required this.index,
    required this.unwatchedEvery,
    required this.changed,
    required this.written,
    required this.log,
  }) {
    ready = _list().then(
      (_) {},
      onError: (Object error) {
        _closed = true;
        throw error;
      },
    );
    // One nothing waits for fails no one.
    ready.ignore();
    unawaited(
      ready.then((_) async {
        await _watchUntracked();
        await _followIndex();
      }, onError: (Object _) {}),
    );
  }

  final String top;

  /// Whether it's a project's folder in no repository (S212), listed as it
  /// stands, with no index.
  final bool plain;
  final Future<List<String>> Function() list;

  /// Which of the folders given, each by its path from [top], git ignores.
  final Future<Set<String>> Function(List<String> folders) ignored;

  /// The folders that hold none of the files git tracks and that it
  /// doesn't ignore, each by its path from [top].
  final Future<List<String>> Function() untracked;

  /// Its index's full path; none for a folder in no repository.
  final Future<String> Function()? index;

  /// How often it looks at what it can't watch.
  final Duration unwatchedEvery;
  final void Function(String path) changed;
  final void Function(String path) written;
  final void Function(String message) log;

  /// Done once its files were first listed.
  late final Future<void> ready;

  /// Its files, as git lists them, and the same as a set.
  var files = const <String>[];
  var _held = const <String>{};

  /// The folders its files are in.
  var _folders = const <String>{};

  /// Its whole tree: its folders, then its files, each by its path, case
  /// aside.
  var entries = const <FilesEntry>[];

  /// Each whole tree after a change to it.
  final changes = StreamController<List<FilesEntry>>.broadcast();

  /// How many watch its tree now.
  var watchers = 0;

  /// The watch of each folder, by its path from [top], '' for its top.
  final _watches = <String, StreamSubscription<FileSystemEvent>>{};

  /// The folders whose watch failed since the last look began (S601;
  /// [_look]).
  final _unwatched = <String>{};

  /// The mark ([fileMark]) of each file a look read, by its path, till
  /// every folder is watched.
  final _marks = <String, String>{};

  /// The next look, whether one is under way, and whether a watch failed
  /// and not all started since: said once.
  Timer? _nextLook;
  var _looking = false;
  var _failing = false;

  /// The folders that hold none of its files and that git doesn't ignore,
  /// there at its listing or made since, watched all the same.
  final _made = <String>{};

  /// The files it follows ([follow]), and the folders they're in, watched
  /// all the same.
  final _followed = <String>{};
  Set<String> get _followedIn => {
    for (final path in _followed) _folderOf(path),
  };

  /// The folders git was found to ignore, not asked of again until a
  /// `.gitignore` changes.
  final _ignored = <String>{};

  /// The follow of its index, once it started.
  RefFollow? _index;

  Timer? _settling;
  Future<void>? _listing;
  var _again = false;
  var _closed = false;

  /// Whether [path] is one of its files.
  bool holds(String path) => _held.contains(path);

  /// Has [written] hear the file at [path] from now on, one of its files or
  /// not, as one git ignores that Files reads (S741): its folder is watched
  /// for it alone where it wasn't.
  void follow(String path) {
    _followed.add(path);
    final folder = _folderOf(path);
    if (!_closed && !_watches.containsKey(folder)) _watch(folder);
  }

  /// Has [written] hear the file at [path] no more.
  void unfollow(String path) {
    _followed.remove(path);
    final folder = _folderOf(path);
    if (_watchedFor(folder) || _followedIn.contains(folder)) return;
    unawaited(_watches.remove(folder)?.cancel());
  }

  /// Whether [folder] is watched for its files, not for one it follows alone.
  bool _watchedFor(String folder) =>
      folder.isEmpty || _folders.contains(folder) || _made.contains(folder);

  /// The file at [path] was written, came or went, if it's one heard.
  void _told(String path) {
    if (_held.contains(path)) changed(path);
    if (_followed.contains(path)) written(path);
  }

  /// Lists its files again, once the listing under way ended when one is,
  /// and watches the folders they're in.
  Future<void> _list() async {
    if (_listing case final listing?) {
      _again = true;
      return listing;
    }
    final listing = _listing = () async {
      do {
        _again = false;
        final listed = await list();
        if (_closed) return;
        final folders = <String>{};
        for (final path in listed) {
          for (
            var cut = path.indexOf('/');
            cut > 0;
            cut = path.indexOf('/', cut + 1)
          ) {
            folders.add(path.substring(0, cut));
          }
        }
        final before = entries;
        files = listed;
        _held = listed.toSet();
        _folders = folders;
        entries = [
          for (final folder in folders.toList()..sort(_byPath))
            FilesEntry(name: _nameOf(folder), path: folder, folder: true),
          for (final path in [...listed]..sort(_byPath))
            FilesEntry(name: _nameOf(path), path: path, folder: false),
        ];
        _made.removeWhere(
          (folder) =>
              folders.contains(folder) ||
              !Directory('$top/$folder').existsSync(),
        );
        _watchOnly({'', ...folders, ..._made, ..._followedIn});
        if (!_same(before, entries) && !changes.isClosed) changes.add(entries);
      } while (_again && !_closed);
    }();
    try {
      await listing;
    } finally {
      _listing = null;
    }
  }

  /// Watches [folders], each by its path from [top], and no other.
  void _watchOnly(Set<String> folders) {
    for (final folder in [..._watches.keys]) {
      if (!folders.contains(folder)) {
        unawaited(_watches.remove(folder)!.cancel());
      }
    }
    for (final folder in folders) {
      if (!_watches.containsKey(folder)) _watch(folder);
    }
  }

  /// Watches [folder].
  void _watch(String folder) {
    final full = Directory(folder.isEmpty ? top : '$top/$folder');
    _watches[folder] = watched(full.watch).listen(
      (event) => _heard(folder, event),
      onError: (Object error) => _failed(folder, error),
      onDone: () => _watches.remove(folder),
    );
  }

  /// [folder]'s watch failed with [error], as one does that can't start:
  /// it's looked at from then on ([_look]). Said for the first alone: with
  /// no file watcher left, every folder's fails the same.
  void _failed(String folder, Object error) {
    unawaited(_watches.remove(folder)?.cancel());
    _unwatched.add(folder);
    if (!_failing) {
      log(
        '$top: could not watch ${folder.isEmpty ? 'its top' : folder}, '
        'reading what it can\'t watch every '
        '${saidDuration(unwatchedEvery)}: $error',
      );
    }
    _failing = true;
    _lookLater();
  }

  /// Looks after [unwatchedEvery], unless a look is to come or under way.
  void _lookLater() {
    if (_closed || _looking) return;
    _nextLook ??= Timer(unwatchedEvery, () => unawaited(_look()));
  }

  /// A look at the folders whose watch failed since the last one: lists its
  /// files again, which watches each folder that isn't, then tells each of
  /// those folders' files that changed since a look read it, as every one
  /// at the first. They're watched before they're read, so a change
  /// between the two is told. Looks go on until one finds that none
  /// failed.
  Future<void> _look() async {
    _nextLook = null;
    if (_unwatched.isEmpty) {
      _failing = false;
      _marks.clear();
      // What no watch told meanwhile: a changed `.gitignore`, and a folder
      // made that holds none of its files, to watch too.
      _ignored.clear();
      return _watchUntracked();
    }
    _looking = true;
    final unwatched = {..._unwatched};
    _unwatched.clear();
    final files = {..._held, ..._followed};
    try {
      await _list();
    } on Object catch (error) {
      log('$top: not listed again: $error');
      _unwatched.addAll(unwatched);
    }
    for (final path
        in files
          ..addAll(_held)
          ..addAll(_followed)) {
      if (_closed) return;
      if (!unwatched.contains(_folderOf(path))) continue;
      final mark = await fileMark('$top/$path');
      if (_marks[path] == mark) continue;
      _marks[path] = mark;
      _told(path);
    }
    _looking = false;
    _lookLater();
  }

  /// What a watched [folder] tells: a file whose text changed, a file or a
  /// folder that came or went, a folder made in it.
  void _heard(String folder, FileSystemEvent event) {
    final name = _nameOf(event.path);
    if (name == '.git') return;
    final path = folder.isEmpty ? name : '$folder/$name';
    if (name == '.gitignore') _ignored.clear();
    if (event is FileSystemModifyEvent) {
      if (!event.isDirectory && event.contentChanged) {
        _told(path);
        if (name != '.gitignore') return;
      } else {
        return;
      }
    }
    if (event case FileSystemMoveEvent(
      destination: final to?,
    ) when to.startsWith('$top/')) {
      final moved = to.substring(top.length + 1);
      _told(moved);
    }
    _told(path);
    // What comes or goes beside a file it follows, in a folder git ignores,
    // is none of its files.
    if (!_watchedFor(folder)) return;
    if (event is FileSystemCreateEvent && event.isDirectory) {
      unawaited(_watchMade([path]));
    }
    _settle();
  }

  /// Watches the folders there at its listing that hold none of its files,
  /// as git lists them ([untracked]).
  Future<void> _watchUntracked() async {
    final List<String> folders;
    try {
      folders = await untracked();
    } on Object catch (error) {
      log('$top: its folders holding none of its files not watched: $error');
      return;
    }
    await _watchMade(folders, asked: true);
  }

  /// Watches the folders in [folder], one made since its listing, that
  /// hold none of its files ([_watchMade]).
  Future<void> _watchIn(String folder) async {
    final full = folder.isEmpty ? top : '$top/$folder';
    final found = <String>[];
    try {
      await for (final entry in Directory(full).list(followLinks: false)) {
        if (entry is! Directory) continue;
        final name = _nameOf(entry.path);
        final path = folder.isEmpty ? name : '$folder/$name';
        if (name != '.git' && !_folders.contains(path)) found.add(path);
      }
    } on FileSystemException {
      // It went meanwhile.
      return;
    }
    await _watchMade(found);
  }

  /// Watches [folders], each holding none of its files, but those git
  /// ignores, unless it was [asked] of them already, so what comes into
  /// them is seen, each with the folders in it; then lists its files again
  /// when it watched any, for what came into them before. A repository or
  /// worktree in one of its folders is left out, as git leaves it.
  Future<void> _watchMade(List<String> folders, {bool asked = false}) async {
    bool fresh(String folder) =>
        !_closed &&
        !_watches.containsKey(folder) &&
        !_folders.contains(folder) &&
        !_ignored.contains(folder);
    final fresher = [...folders.where(fresh)];
    if (fresher.isEmpty) return;
    final ignored = asked ? const <String>{} : await this.ignored(fresher);
    _ignored.addAll(ignored);
    var watched = false;
    for (final folder in fresher) {
      if (ignored.contains(folder) ||
          !fresh(folder) ||
          FileSystemEntity.typeSync('$top/$folder/.git') !=
              FileSystemEntityType.notFound) {
        continue;
      }
      _made.add(folder);
      _watch(folder);
      unawaited(_watchIn(folder));
      watched = true;
    }
    if (watched) _settle();
  }

  /// Follows its index, so a file git starts or stops tracking, as by
  /// `git add -f` or `git rm --cached`, has its files listed again, and
  /// once as the follow starts, for one since its first listing.
  Future<void> _followIndex() async {
    final index = this.index;
    if (index == null) return;
    final String at;
    try {
      at = await index();
    } on Object catch (error) {
      log('$top: its index not followed: $error');
      return;
    }
    if (_closed) return;
    final follow = await RefFollow.file(
      path: at,
      every: unwatchedEvery,
      moved: _settle,
      failed: (error) => log('$top: its index not followed: $error'),
    );
    if (_closed) {
      await follow.stop();
    } else {
      _index = follow;
    }
  }

  /// Lists its files again once its folders settled for
  /// [FilesService.settling].
  void _settle() {
    if (_closed) return;
    _settling?.cancel();
    _settling = Timer(FilesService.settling, () {
      _settling = null;
      unawaited(
        ready
            .then((_) => _list())
            .catchError(
              (Object error) => log('$top: not listed again: $error'),
            ),
      );
    });
  }

  /// Stops its watches and the follow of its index.
  Future<void> close() async {
    _closed = true;
    _settling?.cancel();
    _nextLook?.cancel();
    await _index?.stop();
    final watches = [..._watches.values];
    _watches.clear();
    for (final watch in watches) {
      await watch.cancel();
    }
    await changes.close();
  }

  /// The folder [path] is in, by its path from [top]: '' for its top.
  static String _folderOf(String path) =>
      path.contains('/') ? path.substring(0, path.lastIndexOf('/')) : '';

  static String _nameOf(String path) =>
      path.substring(path.lastIndexOf('/') + 1);

  static int _byPath(String a, String b) {
    final aside = a.toLowerCase().compareTo(b.toLowerCase());
    return aside != 0 ? aside : a.compareTo(b);
  }

  static bool _same(List<FilesEntry> a, List<FilesEntry> b) {
    if (a.length != b.length) return false;
    for (var at = 0; at < a.length; at++) {
      if (a[at].path != b[at].path || a[at].folder != b[at].folder) {
        return false;
      }
    }
    return true;
  }
}

/// A file that [screens] have open (A625; [FilesService.watchFile]), which
/// tells them its text's hash as it changes. Writes that come together are one
/// telling, [FilesService.settling] after the first of them. One written on
/// and on is told as it goes, each telling twice as long after the last, up to
/// [FilesService.longestWait], as each has the app read it again; so does one
/// long to read, ten times as long as its last read took.
final class _OpenFile {
  _OpenFile({required this.read, required this.failed});

  /// Reads its text's hash as it stands; null once it's gone.
  final Future<({String? hash})?> Function() read;
  final void Function(Object error) failed;

  /// Each new text of it.
  final told = StreamController<({String? hash})>.broadcast();

  /// How many screens have it open.
  var screens = 0;

  ({String? hash})? _last;
  var _took = Duration.zero;

  /// How long the last write waited, and since when it's told.
  var _waited = Duration.zero;
  final _rested = Stopwatch();
  Timer? _next;
  Future<void>? _reading;
  var _again = false;
  var _closed = false;

  /// It was written, came or went: it's read again in a while.
  void moved() {
    if (_closed || _next != null) return;
    // The read under way may have begun before.
    if (_reading != null) {
      _again = true;
      return;
    }
    final goesOn = _rested.isRunning && _rested.elapsed < _waited;
    var wait = goesOn ? _waited * 2 : FilesService.settling;
    if (_took * 10 > wait) wait = _took * 10;
    if (wait > FilesService.longestWait) wait = FilesService.longestWait;
    _waited = wait;
    _next = Timer(wait, () {
      _next = null;
      unawaited(_read());
    });
  }

  /// Which text it holds, read now; null for none.
  Future<({String? hash})?> now() async {
    await _reading;
    await _read();
    return _last;
  }

  Future<void> _read() => _reading ??= () async {
    final clock = Stopwatch()..start();
    try {
      final text = await read();
      if (_closed || text == null || text == _last) return;
      _last = text;
      told.add(text);
    } on Object catch (error) {
      failed(error);
    } finally {
      _took = clock.elapsed;
      _rested
        ..reset()
        ..start();
      _reading = null;
      if (_again) {
        _again = false;
        moved();
      }
    }
  }();

  Future<void> close() {
    _closed = true;
    _next?.cancel();
    return told.close();
  }
}
