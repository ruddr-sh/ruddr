part of 'decision_service.dart';

/// The pages (SPEC §25; decisions.md, A page in the app): a page is its
/// agent's own file in its project's repository, put on its chat by
/// `ruddr page open`, one per topic of a project. The app shows a version
/// of it, never the file as it changes, adds its own layer by script, and
/// writes your notes on its elements; its agent answers in each note's
/// thread, ends each round with `ruddr page publish`, and asks its
/// questions as decisions pinned to it.
///
/// A page is its folder, `pages/<project>/<topic>/` in the server's data
/// directory, and one pointer row ([Page]). Each version is `v<N>/`, its
/// `version.json` and, under `files/`, the page's file and every file it
/// loads by a relative address, recursively, each at its path from the
/// repository's root, so the addresses resolve there as they do in the
/// repository ([PageService._loadsOf]). Beside them, `thread.jsonl`: a JSON
/// line for each of your notes and writes, its agent's replies and
/// resolves, each version it published, and each read of a note's replies
/// ([read]). Nothing goes into the project's repository.
///
/// A page's file is an HTML or a Markdown file; for a Markdown one, each
/// version keeps the page the server draws of it too, which the app opens
/// (S93). Each version is pictured as it's opened or published, light and
/// dark, its pictures beside its `files/` ([PagePictures]). The style your
/// lists of pages take is kept as yours, the desktop's and the phone's
/// ([style]).
///
/// Its writes go one at a time with the decisions' ([DecisionService]),
/// and each of your notes and writes reaches its agent once, with them:
/// typed in (S157), to the chat that holds the page when its delivery
/// starts. A page's notes go at once, or
/// together (S81): kept, with your notes on its questions, until you send
/// them, and deleted if you like meanwhile. A page opened again from
/// another chat of its project moves there, its questions with it, once
/// what goes into the chat that held it went in, and says so in both
/// (S114). One opened by mistake
/// its agent drops (S83): it leaves its chat's pages, its open questions
/// withdrawn, and its folder stays, until an open brings it back.
///
/// A review is a page too (S115; [ReviewService]), of the review kind: no
/// file and no versions, its folder holding its thread alone, its notes on
/// lines at a commit, and a line in its chat for each new head. A PR's
/// review opened from its row is held by no chat (S567; github-prs/p3 A)
/// until you give it to one: its notes wait, given to no agent, and it
/// sends no chat a line ([PageHolder]).
final class PageService {
  PageService._(this._decisions, this._rows);

  final DecisionService _decisions;

  /// What git says of a caller's repository: the projects' own, else one
  /// in the decisions' git and environment.
  late final Repositories _repositories =
      _decisions.projects?.repositories ??
      Repositories(
        git: _decisions.git,
        environment: _decisions.environment,
        starts: _decisions._starts,
      );

  /// The pointer rows, by id, in the order they were opened, and by their
  /// project, their topic and the chat that holds them.
  final TopicRows<Page> _rows;

  /// No pages yet, to hold each so.
  static TopicRows<Page> rowsByTopic() => TopicRows(
    topicOf: (row) => (row.projectId, row.topic),
    chatOf: (row) => row.holder,
  );

  /// Each page's latest version's files and those missing, by its
  /// folder's path (S527; chat-open/p2 A): as the start reads it, and as
  /// each version its row moves to is, which takes the place of the one
  /// before. An older one is read from its file.
  ///
  /// A page's versions are made one at a time, their files copied before
  /// the decisions' line is taken ([DecisionService._making]; S600).
  final _versions =
      <String, ({int number, List<String> files, List<String> missing})>{};

  /// Each page's latest version's `<title>`, by its folder (S600): read
  /// once from the page the app opens of it, which a version never changes,
  /// so no note on a page reads its files again ([_titleHeld]).
  final _titles = <String, ({int number, String? title})>{};

  final _changes = TellsInOrder<PageEvent>();

  /// Each page's changes, as [get] streams them.
  final _views = TellsInOrder<({int pageId, PageViewEvent event})>();

  /// The latest of your notes and writes in each page's thread, by its
  /// row's id: as 3 for n3.
  final _lastYours = <int, int>{};

  /// The pages an open by another chat's agent moved from each chat, by
  /// their rows' ids, by that chat's id (S114): their moves' lines stand in
  /// it ([_linesOf]), as their threads' entries say.
  final _left = <int, Set<int>>{};

  /// Each page's card and lines in each chat that holds them
  /// ([_linesOf]), by its row's id, with the row and the thread they
  /// were made of (S527): made again for it alone once either moved.
  final _lines =
      <
        int,
        ({
          Page row,
          List<Map<String, Object?>> thread,
          Map<int, List<_Placed>> chats,
        })
      >{};

  /// Each page as its last read held it ([standing]), by its row's id: its card
  /// is made once, however many streams are sent it, and again only once its
  /// row, its thread, its questions or its review's card moved (S1007).
  final _held = <int, HeldPage>{};

  /// The threads as their agent reads them back (S979).
  late final _reads = _NoteReads(this);

  /// Whether the rows kept were read.
  var _isRead = false;

  /// The files the versions keep, each one's bytes once on disk (S788).
  late final _keptFiles = KeptFiles(
    '$_directory/pages',
    link: _decisions.linkFile,
    log: _decisions._log,
  );

  /// A note's full id: its page's topic, then its id.
  static final _noteId = RegExp(r'^([a-z0-9-]+)/(n[1-9][0-9]*)$');

  /// The most of an element's text a watch's line quotes.
  static const _elementChars = 60;

  /// How a page opened from now on takes your notes (S81): together, as
  /// decisions.md settled ("starting on Together"), since the app has the
  /// notes' switch and Send notes (A68). A page opened before keeps its own.
  static const newPageNotes = PageNotes.together;

  String get _directory => _decisions.directory;

  /// Takes the rows [stored], which the decisions' start reads along with its
  /// own, each with where its file is ([_rooted]). A row from before notes kept
  /// their own marks takes its thread's latest entry as [Page.notesReadUpTo], so
  /// the replies it holds read as read. A row behind the latest send its thread holds takes that
  /// send's mark, as a stop between a send's entry and its row's write
  /// leaves it (S81). Each is summed ([_summed]) once all are held.
  Future<void> _start(List<Page> stored, _StartReads read) async {
    _rows.clear();
    _left.clear();
    final rows = await _rooted(stored);
    // Every page's standing, read once and held from now on (S527): as the
    // folders' read has it, else by its own.
    await _decisions._eachRead([
      for (final row in rows)
        if (!_take(row, read)) row,
    ], _hold);
    for (final row in rows) {
      final thread = await _threadOf(row);
      for (final entry in thread) {
        if (entry case {'kind': 'move', 'fromChatId': final int from}) {
          (_left[from] ??= {}).add(row.id!);
        }
      }
      final sent = DecisionService._sendsIn(thread).lastOrNull?.upTo ?? 0;
      // A stop between a drop's or a coming back's entry and its row's
      // write leaves the row behind its thread (S83).
      final dropped = _droppedIn(thread);
      final kept =
          row.notesReadUpTo != null &&
              sent <= row.sentUpTo &&
              (row.droppedAt == null) == (dropped == null)
          ? row
          : await _decisions.withSession(
              (session) => Page.db.updateRow(
                session,
                row.copyWith(
                  notesReadUpTo:
                      row.notesReadUpTo ?? nextEntryNumber(thread) - 1,
                  sentUpTo: sent > row.sentUpTo ? sent : row.sentUpTo,
                  droppedAt: dropped == null ? null : row.droppedAt ?? dropped,
                ),
                columns: (t) => [t.notesReadUpTo, t.sentUpTo, t.droppedAt],
              ),
            );
      _rows[row.id!] = kept;
      _lastYours[row.id!] = latestOfYours(thread, givesNothing: _givesNothing);
      _decisions._answers.pageRead(kept, thread);
    }
    // Summed once every row is held: whether a review waits on you reads
    // which of its chat's reviews Work lists (A188).
    for (final MapEntry(key: id, value: row) in [..._rows.entries]) {
      _rows[id] = await _summed(row);
    }
    _isRead = true;
  }

  /// Holds [row]'s standing as [read] has it (S723), when nothing was
  /// written in its folder since: it's of the version [row] is at now, and
  /// its thread was held. Whether it did.
  bool _take(Page row, _StartReads read) {
    final folder = '$_directory/${row.folder}';
    final held = read.pages[folder];
    if (held == null ||
        held.version != row.latestVersion ||
        !_decisions._threads.holds('$folder/thread.jsonl')) {
      return false;
    }
    _versions.putIfAbsent(
      folder,
      () => (number: held.version, files: held.files, missing: held.missing),
    );
    _titles.putIfAbsent(
      row.folder,
      () => (number: held.version, title: held.title),
    );
    return true;
  }

  /// Holds [row]'s standing, read from its folder (S527): its thread and
  /// its latest version, as the start reads each page's once. One whose
  /// files can't be read is left to what reads it, which says so.
  Future<void> _hold(Page row) async {
    try {
      await _threadOf(row);
      if (row.hasFile) {
        final read = await _versionRead(row, row.latestVersion);
        // One published meanwhile is the newer.
        _versions.putIfAbsent('$_directory/${row.folder}', () => read);
      }
    } on Object {
      return;
    }
  }

  Future<void> _close() async {
    await _changes.close();
    await _views.close();
    await _keptFiles.close();
    await _decisions.pictures?.close();
  }

  /// The file the app opens for a page of [file], its path from its root
  /// ([_rootOf]): the file itself, or for a Markdown file the page
  /// the server draws of it, beside it as `<file>.html` (S93).
  static String _openedAs(String file) =>
      isMarkdownFile(file) ? '$file.html' : file;

  /// Has version [number] of the page in [folder], of [file], pictured
  /// light and dark (S93), the open or publish not waiting for it.
  void _picture(String folder, int number, String file) => _decisions.pictures
      ?.take('$_directory/$folder/v$number', _openedAs(file));

  /// Puts the page at [file], an absolute path in the caller's folder, on
  /// the caller's chat under [topic], as `ruddr page open` does. A new
  /// page snapshots its v1 ([_snapshot]); one the topic has already, of the
  /// same file, its path from the root ([_rootOf]), is the same page,
  /// with every version and note, and moves to the caller's chat
  /// ([_moveTo]), whose folder supplies its publishes from then on. One its
  /// agent dropped comes back so ([_bringBack]), as `decisions · page · v3
  /// · back`, its withdrawn questions still withdrawn (S83).
  /// Returns the CLI's line, as `decisions · page · v1`, with the files the
  /// page names that weren't there, as `· 1 missing: design/x/app.css`.
  ///
  /// A Markdown file is a page as an HTML one is (S93): each version keeps
  /// the page the server draws of it ([markdownPage]), which the app opens
  /// ([_openedAs]), beside the file and what that page loads.
  ///
  /// A file in the repository's `.ruddr/`, where a page's file goes
  /// ([RuddrFolder.pages]; S305), is kept out of its status
  /// ([RuddrFolder.keepOutOfStatus]), as `ruddr page new`'s is.
  ///
  /// Throws [AgentException]: `unauthorized` for a [token] of no live
  /// chat; `invalid` for a topic that isn't lowercase letters, digits and
  /// `-`, a file that isn't an HTML or a Markdown file under the caller's
  /// root ([_rootOf]), or a topic whose page is another file; `notFound`
  /// for no such file.
  Future<String> open(
    String token, {
    required String file,
    required String topic,
  }) async {
    final caller = await _decisions._callerOf(token);
    if (!DecisionService._topic.hasMatch(topic)) {
      throw DecisionService._invalid(
        'topic "$topic": a topic is lowercase letters, digits and -',
      );
    }
    await _decisions._read.future;
    final folder = 'pages/${caller.place}/$topic';
    // One open of a topic at a time, its page's own folder looked for among them:
    // of two first ones at once, from two worktrees, the second finds the page.
    final opened = await _decisions._making.run(folder, () async {
      final there = _pageOf(caller.place, topic);
      final (:root, :gitDir, :words) = await _rootOf(
        caller.folder,
        page: there,
      );
      if (!await File(file).exists()) {
        throw DecisionService._notFound('no file $file');
      }
      final own =
          there != null && there.hasFile && await _isFileOf(there, root, file);
      final path = own ? there.file : await _fromRoot(root, file);
      if (path == null) {
        throw DecisionService._invalid(
          there != null && there.hasFile
              ? '$topic\'s page is $root/${there.file}: one topic has one page'
              : '$file is outside $words: a page is a file in it',
        );
      }
      if (!RegExp(r'\.html?$', caseSensitive: false).hasMatch(path) &&
          !isMarkdownFile(path)) {
        throw DecisionService._invalid(
          '$path is no HTML or Markdown file: a page is one',
        );
      }
      if (gitDir != null && path.startsWith('${RuddrFolder.name}/')) {
        await RuddrFolder.keepOutOfStatus(gitDir);
      }
      // A new page's v1 is copied before its row is written (S600).
      final version = _pageOf(caller.place, topic) != null
          ? null
          : await _snapshot(
              root: root,
              path: path,
              folder: folder,
              number: await _nextVersion(folder, 0),
            );
      return _named(
        folder,
        version,
        (named) => _openOrTake(
          caller,
          topic,
          fresh: () => _openNew(
            caller,
            path: path,
            root: root,
            topic: topic,
            folder: folder,
            version: version!,
            named: named,
          ),
          check: (held) {
            if (!held.hasFile) {
              throw DecisionService._invalid(
                '$topic\'s page is ${held.whatItIs}: one topic has one page',
              );
            }
            if (held.file != path) {
              throw DecisionService._invalid(
                '$topic\'s page is ${held.file}: one topic has one page',
              );
            }
          },
          line: (held) => '$topic · page · v${held.latestVersion}',
          // Its own folder gone, it's this one's from here.
          taken: (held) async {
            if (held.fileRoot == root) return;
            await _update(held.copyWith(fileRoot: root), (t) => [t.fileRoot]);
          },
        ),
      );
    });
    final held = _pageOf(caller.place, topic);
    return held == null ? opened : '$opened${await _kitNoteOf(held)}';
  }

  /// The words an open's line ends with for [page], as its latest version
  /// keeps it (S208; pages.md, The kit): for an HTML page that links no
  /// kit, which opens as it is, that `ruddr page new` starts one with it;
  /// none for one that links it, by the page or by a stylesheet of its
  /// own ([_linksKit]), and none for a Markdown page, which the server
  /// draws in the app's look. What the version kept is read, never the
  /// file again: it's what shows.
  Future<String> _kitNoteOf(Page page) async {
    if (isMarkdownFile(page.file)) return '';
    final version = await _versionOf(page, page.latestVersion);
    for (final file in version.files) {
      final kind = _kindOf(file);
      if (kind == null) continue;
      final text = utf8.decode(
        await File(
          '$_directory/${page.folder}/v${version.version}/files/$file',
        ).readAsBytes(),
        allowMalformed: true,
      );
      if (_linksKit(text, kind)) return '';
    }
    return ' · links no kit: `ruddr page new` starts one with it';
  }

  /// Writes a page from the kit's template, as `ruddr page new` does
  /// (S208; pages.md, The kit): `<topic>.html` in `.ruddr/pages/` under
  /// the caller's root ([_rootOf]; [RuddrFolder.pages]; S305), made as
  /// needed and kept out of its repository's status, when it's in one
  /// ([RuddrFolder.keepOutOfStatus]), the kit's
  /// base baked in ahead of its live link ([kitTemplate]), titled with
  /// [topic]'s words under the caller's project, today and v1, for its
  /// agent to draw in. Returns the CLI's line: the file's path. It opens
  /// nothing: `ruddr page open` does.
  ///
  /// Throws [AgentException]: `unauthorized` for a [token] of no live
  /// chat; `invalid` for a topic that isn't lowercase letters, digits and
  /// `-`, or a file already at that path, which stays as it is.
  Future<String> create(String token, {required String topic}) async {
    final caller = await _decisions._callerOf(token);
    if (!DecisionService._topic.hasMatch(topic)) {
      throw DecisionService._invalid(
        'topic "$topic": a topic is lowercase letters, digits and -',
      );
    }
    final projectId = caller.projectId;
    final project = projectId == null
        ? null
        : await _decisions.withSession(
            (session) => Project.db.findById(session, projectId),
          );
    final now = _decisions._now();
    final eyebrow = [
      if (project != null) project.name,
      '${shortMonthOf(now)} ${now.day}',
      'v1',
    ].join(' · ');
    final words = topic.replaceAll('-', ' ');
    final page = kitTemplate(
      title: '${words[0].toUpperCase()}${words.substring(1)}',
      eyebrow: eyebrow,
    );
    await _decisions._read.future;
    // One already on [topic] has its file under its own root, so a second
    // one is never made beside it.
    final (:root, :gitDir, words: _) = await _rootOf(
      caller.folder,
      page: _pageOf(caller.place, topic),
    );
    if (gitDir != null) await RuddrFolder.keepOutOfStatus(gitDir);
    final pages = Directory('$root/${RuddrFolder.pages}');
    await pages.create(recursive: true);
    final file = File('${pages.path}/$topic.html');
    try {
      // Made only where no file is, so an agent's own is never replaced.
      await file.create(exclusive: true);
    } on PathExistsException {
      throw DecisionService._invalid(
        '${file.path} is there already: `ruddr page open` puts it on your '
        'chat',
      );
    }
    await file.writeAsString(page, flush: true);
    return file.path;
  }

  /// Shoots a state of a page's drawing at a capture's size and theme, as
  /// `ruddr page shot` does (L305; pages.md, *A drawing stays true to the
  /// app*): the page on [topic] in the caller's place, its file under the
  /// caller's root ([_rootOf]) as it is now, or the file [file] names, an
  /// absolute path under it; at [address], `#<section>-<state>` with its `#`
  /// or without; its drawing, or the element at [on] in its section, alone
  /// at real size ([PagePictures.shot]). The size and theme are the
  /// capture's at [capture], an absolute path: its record beside it,
  /// `<its name less .png>.json`, as the project's capture run writes it
  /// (L302), else its own size in pixels at 1 pixel each, light. The PNG
  /// goes to [out], an absolute path, else beside the capture as
  /// `<its name less .png>.shot.png`.
  ///
  /// Returns the CLI's line: the shot's path, then the state, its size and
  /// theme, and where they came from, as `/…/strip.shot.png · #team-built
  /// at 981×117, 1×, dark, from strip.json`.
  ///
  /// Throws [AgentException]: `unauthorized` for a [token] of no live
  /// chat; `invalid` for neither or both of [topic] and [file], a review, a
  /// Markdown page, a file outside the repository or that is no HTML file,
  /// a capture that is no PNG, a record beside it that can't be read, an
  /// address the page can't show, or a machine with no Chromium;
  /// `notFound` for no page on [topic], or no [file].
  Future<String> shot(
    String token, {
    required String address,
    required String capture,
    String? topic,
    String? file,
    String? on,
    String? out,
  }) async {
    final caller = await _decisions._callerOf(token);
    if ((topic == null) == (file == null)) {
      throw DecisionService._invalid('a shot takes a page: its topic or file');
    }
    final String root;
    final String page;
    if (topic != null) {
      final row = _pageOf(caller.place, topic);
      if (row == null) {
        throw DecisionService._notFound(
          'no page on $topic in your project: name its file',
        );
      }
      if (!row.hasFile) {
        throw DecisionService._invalid(
          '$topic is ${row.whatItIs}: it draws nothing',
        );
      }
      root = await _ownRootOf(row);
      page = row.file;
    } else {
      if (!await File(file!).exists()) {
        throw DecisionService._notFound('no file $file');
      }
      final String words;
      (:root, gitDir: _, :words) = await _rootOf(caller.folder);
      page =
          await _fromRoot(root, file) ??
          (throw DecisionService._invalid(
            '$file is outside $words: a page is a file in it',
          ));
    }
    if (isMarkdownFile(page) ||
        !RegExp(r'\.html?$', caseSensitive: false).hasMatch(page)) {
      throw DecisionService._invalid(
        '$page is no HTML page: a shot is of a drawing\'s state',
      );
    }
    final pixels = await _pngSizeOf(capture);
    if (pixels == null) throw DecisionService._invalid('$capture is no PNG');
    final name = capture.substring(capture.lastIndexOf('/') + 1);
    final bare = capture.endsWith('.png')
        ? capture.substring(0, capture.length - 4)
        : capture;
    final kept = File('$bare.json');
    final ShotSize size;
    final String from;
    if (await kept.exists()) {
      size = switch (_jsonOf(await kept.readAsString())) {
        {
          'width': final num width,
          'height': final num height,
          'pixelRatio': final num ratio,
          'theme': final String theme,
        }
            when width > 0 &&
                height > 0 &&
                ratio > 0 &&
                (theme == 'light' || theme == 'dark') =>
          (
            width: width.toDouble(),
            height: height.toDouble(),
            ratio: ratio.toDouble(),
            dark: theme == 'dark',
          ),
        _ => throw DecisionService._invalid(
          'the record beside $name, ${kept.path}, can\'t be read: it holds '
          '"width" and "height" in logical pixels, "pixelRatio" and '
          '"theme", light or dark',
        ),
      };
      from = 'from ${kept.path.substring(kept.path.lastIndexOf('/') + 1)}';
    } else {
      final (width, height) = pixels;
      size = (
        width: width.toDouble(),
        height: height.toDouble(),
        ratio: 1,
        dark: false,
      );
      from = 'no record beside $name: its own size, light';
    }
    final target = out ?? '$bare.shot.png';
    final at = address.startsWith('#') ? address.substring(1) : address;
    final pictures = _decisions.pictures;
    if (pictures == null) {
      throw DecisionService._invalid(
        'no Chromium on this machine, to draw it in',
      );
    }
    final Uint8List png;
    try {
      png = await pictures.shot(root, page, address: at, size: size, on: on);
    } on ShotFault catch (fault) {
      throw DecisionService._invalid('#$at: $fault');
    } on TimeoutException {
      throw DecisionService._invalid(
        '#$at: $page didn\'t draw within ${pictures.deadline.inSeconds} s',
      );
    }
    await writeBytesWhole(target, png);
    return '$target · #$at at ${_figure(size.width)}×${_figure(size.height)}, '
        '${_figure(size.ratio)}×, ${size.dark ? 'dark' : 'light'}, $from';
  }

  /// The width and height in pixels of the PNG at [path], from its header;
  /// null for a file that can't be read or is no PNG.
  static Future<(int, int)?> _pngSizeOf(String path) async {
    final head = <int>[];
    try {
      await for (final chunk in File(path).openRead(0, _pngHead)) {
        head.addAll(chunk);
      }
    } on FileSystemException {
      return null;
    }
    return _pngSizeIn(head);
  }

  /// How much of a PNG its size is read from.
  static const _pngHead = 24;

  /// The size a PNG says in its first bytes, [head]; null for no PNG's.
  static (int, int)? _pngSizeIn(List<int> head) {
    if (head.length < _pngHead) return null;
    // Its header, 13 bytes long, comes first.
    if (!isPng(head) || !holdsAt(head, const [0, 0, 0, 13, ...pngHeader], 8)) {
      return null;
    }
    int at(int offset) =>
        head[offset] << 24 |
        head[offset + 1] << 16 |
        head[offset + 2] << 8 |
        head[offset + 3];
    final (width, height) = (at(16), at(20));
    return width == 0 || height == 0 ? null : (width, height);
  }

  /// [text] read as JSON; null for text that isn't.
  static Object? _jsonOf(String text) {
    try {
      return jsonDecode(text);
    } on FormatException {
      return null;
    }
  }

  /// [value], a size or a ratio, whole, or to a tenth.
  static String _figure(num value) {
    final tenths = (value * 10).round();
    return tenths % 10 == 0 ? '${tenths ~/ 10}' : '${tenths / 10}';
  }

  /// Opens the page on [topic] on [caller]'s chat, as `ruddr page open`
  /// and `ruddr review open` do (S115): [fresh] makes it when the topic has
  /// none and returns its line; one it has, once [check] took it, is the
  /// same page, which comes back when its agent dropped it, or a review's
  /// when it closed (S291; [_bringBack]), and moves to the caller's chat
  /// when another holds it ([_moveTo]), once what goes into that chat went
  /// in. Each passes the row it's at after to [taken] when given; one
  /// brought back passes it to [brought] first, when given, in the same
  /// write, as a review's close is cleared with its entry (S334). Returns
  /// the CLI's line: [line]'s of the page, with `· back` and `· moved here`
  /// as they happened.
  Future<String> _openOrTake(
    _Caller caller,
    String topic, {
    required Future<String> Function() fresh,
    required void Function(Page held) check,
    required String Function(Page held) line,
    Future<void> Function(Page taken)? taken,
    Future<void> Function(Page back)? brought,
  }) async {
    while (true) {
      final opened = await _decisions._write(() async {
        await _decisions._read.future;
        final held = _pageOf(caller.place, topic);
        if (held == null) return fresh();
        check(held);
        // A review closed comes back as a dropped page does (S291).
        final back =
            held.droppedAt != null || _decisions.reviews._isClosed(held.id!);
        if (held.chatId == caller.chatId) {
          if (back) {
            await _bringBack(held);
            await brought?.call(_rows[held.id]!);
          }
          await taken?.call(_rows[held.id]!);
          return [line(held), if (back) 'back'].join(' · ');
        }
        // What goes into the chat that holds it goes in first.
        if (held.holder case final from?
            when _decisions._typing.contains(from)) {
          return null;
        }
        final moved = await _moveTo(held, caller.chatId);
        if (back) {
          await _bringBack(moved);
          await brought?.call(_rows[held.id]!);
        }
        await taken?.call(_rows[held.id]!);
        return [line(held), if (back) 'back', 'moved here'].join(' · ');
      });
      if (opened != null) return opened;
      final from = _pageOf(caller.place, topic)?.holder;
      if (from == null) continue;
      _decisions._log(
        'the page on $topic moves to chat ${caller.chatId} once chat '
        '$from\'s notes went in',
      );
      await _decisions._typedInto(from);
    }
  }

  /// Opens a new page of [path], from [root] ([Page.fileRoot]), under [topic] on
  /// [caller]'s chat, its [folder] holding its v1, [version], already
  /// ([_snapshot]): its row, [named] as it's written, and its card.
  Future<String> _openNew(
    _Caller caller, {
    required String path,
    required String root,
    required String topic,
    required String folder,
    required PageVersion version,
    required void Function() named,
  }) async {
    final now = _decisions._now().toUtc();
    final inserted = await _decisions.withSession(
      (session) => Page.db.insertRow(
        session,
        Page(
          projectId: caller.place,
          topic: topic,
          chatId: caller.chatId,
          file: path,
          fileRoot: root,
          folder: folder,
          latestVersion: version.version,
          openedAt: now,
          heldSince: now,
          notesReadUpTo: 0,
          notes: newPageNotes,
        ),
      ),
    );
    named();
    _picture(folder, version.version, path);
    _holdLatest(folder, version);
    _lastYours[inserted.id!] = latestOfYours(
      await _threadOf(inserted),
      givesNothing: _givesNothing,
    );
    final row = await _told(inserted);
    _tellChat(row, _cardOf(row));
    // A page opened on a chat is an event for you (S89, S211).
    unawaited(_decisions.agents?.forYou(row.chatId, ForYouKind.page, now));
    return '$topic · page · v${version.version}${_missingOf(version.missing)}';
  }

  /// Opens a new review's page under [topic] on [caller]'s chat (S115): a
  /// page of the review kind, with no file and no versions, its folder
  /// holding its thread alone; [beside] writes its review's row by the
  /// page's, before any device is told of it; then its card in the chat,
  /// news for it, as a page's open is. Returns its row.
  Future<Page> _openReview(
    _Caller caller,
    String topic, {
    required Future<void> Function(Page inserted) beside,
  }) => _openWithNoFile(
    caller.place,
    topic,
    kind: PageKind.review,
    chatId: caller.chatId,
    beside: beside,
  );

  /// Opens a new page of [kind], one with no file, under [topic] in place
  /// [place], a review's as [_openReview] does, or [issue]'s (S591), on
  /// chat [chatId]; with none, held by no chat (S567; github-prs/p3 A), a
  /// PR's review opened from its row, or an issue no chat works on: its
  /// card in no chat, and no news. [beside] writes what stands beside its
  /// row before any device is told of it. An issue's notes go to its agent
  /// at once, as Send note says (github.md, *An issue, opened*). Returns
  /// its row.
  Future<Page> _openWithNoFile(
    int place,
    String topic, {
    required PageKind kind,
    required int? chatId,
    _IssueKey? issue,
    Future<void> Function(Page inserted)? beside,
  }) async {
    final now = _decisions._now().toUtc();
    final inserted = await _decisions.withSession(
      (session) => Page.db.insertRow(
        session,
        Page(
          projectId: place,
          topic: topic,
          chatId: chatId ?? noChat,
          kind: kind,
          issue: issue?.number,
          repository: issue?.repository,
          file: '',
          folder: 'pages/$place/$topic',
          latestVersion: 0,
          openedAt: now,
          heldSince: now,
          notesReadUpTo: 0,
          notes: kind == PageKind.issue ? PageNotes.atOnce : newPageNotes,
        ),
      ),
    );
    await beside?.call(inserted);
    _lastYours[inserted.id!] = latestOfYours(
      await _threadOf(inserted),
      givesNothing: _givesNothing,
    );
    final row = await _told(inserted);
    if (row.holder case final holder? when row.hasCard) {
      _tellChat(row, _cardOf(row));
      unawaited(_decisions.agents?.forYou(holder, ForYouKind.page, now));
    }
    return row;
  }

  /// Adds a review's new head, [sha], to [row]'s thread (S115): its line,
  /// `Commit <sha> <subject>`, comes into the chat at its time, every
  /// device told.
  Future<PageEntry> _addCommit(Page row, String sha, String subject) =>
      _addToThread(row, {'kind': 'commit', 'address': sha, 'text': subject});

  /// Adds a folder that joined review [row] (S130) to its thread, its
  /// name and branch, as `kestrel-optimizer · measure-tokens`, its line in
  /// the chat `Folder <text>`.
  Future<PageEntry> _addFolder(Page row, String text) =>
      _addToThread(row, {'kind': 'folder', 'text': text});

  /// Moves [row] to chat [chatId], with its questions, open and settled:
  /// their notes, answers, replies and calls follow it, your notes' images
  /// into that chat's folder (S84). Its card stands in that chat from now
  /// on, and what it owes goes to that chat's agent as any note does:
  /// typed in. Its thread gets an entry of the
  /// move at that moment, naming both chats, whose line comes into each
  /// (S114): on the page's card in that chat, and in the one it left where
  /// its card stood, at the time that chat took it. Returns its row.
  ///
  /// A review no chat held (S567) takes no entry, as no chat left it: its
  /// card stands in that chat from now on, as a page opened there. With
  /// no [chatId], a review is given back to you: no chat holds it from now
  /// on, its notes' images copied into its own folder, the chat's staying
  /// for the message that named them; its entry names the chat it left
  /// alone, whose line where its card stood says so, but with no [line],
  /// for a chat deleted next; and nothing goes to an agent.
  Future<Page> _moveTo(Page row, int? chatId, {bool line = true}) async {
    final moved = await _update(
      row.copyWith(
        chatId: chatId ?? noChat,
        heldSince: _decisions._now().toUtc(),
      ),
      (t) => [t.chatId, t.heldSince],
    );
    // Your notes' images go with the words that carried them (S84).
    _decisions._movePageImages(row, chatId, await _threadOf(row));
    if (chatId != null) {
      for (final question in _questionsOf(moved)) {
        if (question.chatId != chatId) {
          await _decisions._update(
            question.copyWith(chatId: chatId),
            (t) => [t.chatId],
          );
          _decisions._moveImages(
            question.chatId,
            chatId,
            await _decisions._threadOf(question),
          );
        }
      }
      if (moved.hasCard) _tellChat(moved, _cardOf(moved));
    }
    // Its entry keeps when the chat it left took it, where its line stands
    // there (S114).
    if (row.holder case final from? when line) {
      await _addToThread(moved, {
        'kind': 'move',
        'at': moved.heldSince.toIso8601String(),
        'fromChatId': from,
        'toChatId': ?chatId,
        'heldSince': row.heldSince.toUtc().toIso8601String(),
      });
    }
    if (chatId == null) return moved;
    _decisions._noteCame(chatId);
    // Opened on that chat, it's an event for you there (S89, S211), but an
    // issue's, which your Start gave it (S591).
    if (moved.hasCard) {
      unawaited(
        _decisions.agents?.forYou(chatId, ForYouKind.page, moved.heldSince),
      );
    }
    return moved;
  }

  /// Brings [row], a page its agent dropped, or a review that closed
  /// (S291), back on the chat that holds it, as an open of it does (S83):
  /// an entry of its thread, whose line comes into the chat as its drop's
  /// did, then its row no longer dropped, every device told. The questions
  /// its drop withdrew stay withdrawn.
  Future<void> _bringBack(Page row) async {
    final back = await _addToThread(row, {'kind': 'back'});
    await _update(row.copyWith(droppedAt: null), (t) => [t.droppedAt]);
    // Back on its chat, it's an event for you (S89, S211). A review's head
    // is followed again by its open (S115), once it took its PR's close
    // (S291; ReviewService._openOn).
    if (row.holder case final chatId?) {
      unawaited(_decisions.agents?.forYou(chatId, ForYouKind.page, back.at));
    }
  }

  /// Ends the caller's page's round on [topic], as `ruddr page publish`
  /// does: its next version, from the file and the files it loads as the
  /// caller's folder has them now, and the notes it [answers] resolved, as
  /// far as its agent had been given their words. Its entry in the thread
  /// names the page's questions opened since the version before.
  /// Returns the CLI's line, as `decisions · v2 · resolved n3 · opened p9`,
  /// with each answered note left open by words its agent hasn't had, and
  /// the files the page names that weren't there.
  ///
  /// With [decision], `--decision`'s Markdown, the version is published
  /// with its question (S181; decisions.md, A page is published with its
  /// decision): a decision of the page's topic, of [several] choices or
  /// one, that waits for you, pinned to the page as `ruddr decision open`
  /// pins one, at [pageAt], on [pageOn], from [fromNote]. Both or neither,
  /// in one write: the question is written first, and the version's entry
  /// names it; no one is told of it until that entry is written, and a
  /// failure to write it takes the question back. So no read of the page
  /// finds the version without its question, or the question without its
  /// version, and one that can't open publishes no version. Its states are
  /// checked in the version as it was written (S254), never in the file,
  /// which a save can change meanwhile.
  ///
  /// Throws [AgentException]: `unauthorized` as [open]; `invalid` for a
  /// page another chat holds, or a note that isn't on it; `notFound` for
  /// no page on the topic, or its file gone from the page's own folder. With
  /// [decision], as `ruddr decision open` throws for its Markdown and its
  /// pins, and `invalid` for a question with no pin; without it, `invalid`
  /// for a pin or [several].
  Future<String> publish(
    String token, {
    required String topic,
    List<String> answers = const [],
    String? decision,
    bool several = false,
    String? pageAt,
    String? pageOn,
    String? fromNote,
  }) async {
    final caller = await _decisions._callerOf(token);
    final pins = [pageAt, pageOn, fromNote].map(DecisionService._pinOf);
    if (decision == null && (several || pins.nonNulls.isNotEmpty)) {
      throw DecisionService._invalid(
        '--at, --on, --from and --several are a question\'s: publish it '
        'with --decision <file>',
      );
    }
    if (decision != null && pins.nonNulls.isEmpty) {
      throw DecisionService._invalid(
        'a page\'s question is pinned to the state that draws it: give '
        '--at, --on or --from',
      );
    }
    final asked = decision == null
        ? null
        : await _decisions._asked(
            caller,
            topic: topic,
            kind: several ? DecisionKind.several : DecisionKind.one,
            waits: true,
            markdown: decision,
            pageAt: pageAt,
            pageOn: pageOn,
            fromNote: fromNote,
          );
    await _decisions._read.future;
    final folder = _publishedBy(caller, topic).folder;
    return _decisions._making.run(folder, () async {
      final row = _publishedBy(caller, topic);
      // Refused before anything is copied, as in the write.
      _notesNamed(topic, await _threadOf(row), answers);
      final root = await _ownRootOf(row);
      final file = File('$root/${row.file}');
      if (!await file.exists()) {
        throw DecisionService._notFound('no file ${row.file} in $root');
      }
      // Its files, copied before the write, as a version no row names yet
      // (S600), whole as a save of its file leaves it (S408).
      final version = await fileSaves.run(
        await file.resolveSymbolicLinks(),
        () async => _snapshot(
          root: root,
          path: row.file,
          folder: folder,
          number: await _nextVersion(folder, row.latestVersion),
        ),
      );
      return _named(folder, version, (named) async {
        final states = asked == null
            ? null
            : await _statesFor(row, asked, version.version);
        return _decisions._write(
          () => _publish(
            caller,
            topic,
            version,
            answers: answers,
            asked: asked,
            states: states,
            named: named,
          ),
        );
      });
    });
  }

  /// The caller's page on [topic], to publish a version of ([publish]).
  ///
  /// Throws [AgentException]: as [_heldBy]; `invalid` for a review, or an
  /// issue's page (S591).
  Page _publishedBy(_Caller caller, String topic) {
    final row = _heldBy(caller, topic);
    if (!row.hasFile) {
      throw DecisionService._invalid(
        '$topic is ${row.whatItIs}: it has no versions to publish; answer its '
        'notes with `ruddr note reply`',
      );
    }
    return row;
  }

  /// The notes of [thread], [topic]'s page's, that [answers] name, each
  /// once.
  ///
  /// Throws [AgentException] `invalid` for one it doesn't have.
  static List<String> _notesNamed(
    String topic,
    List<Map<String, Object?>> thread,
    List<String> answers,
  ) => {
    for (final answer in answers)
      _noteOf(thread, _bareId(topic, answer)) ??
          (throw DecisionService._invalid('$topic has no note $answer')),
  }.toList();

  /// Runs [write], the write that names [version], written in [folder] as
  /// one no row names yet ([_snapshot]; S600), its title read first
  /// ([_titleHeld]), and calls what it's given once it's named. One that
  /// ends without naming it leaves none: the next version takes its number.
  /// Null for no [version], which leaves nothing.
  Future<T> _named<T>(
    String folder,
    PageVersion? version,
    Future<T> Function(void Function() named) write,
  ) async {
    if (version == null) return write(() {});
    var isNamed = false;
    try {
      await _titleHeld(folder, version.version, version.file);
      return await write(() => isNamed = true);
    } finally {
      if (!isNamed) {
        _titles.remove(folder);
        await Directory(
          '$_directory/$folder/v${version.version}',
        ).delete(recursive: true);
      }
    }
  }

  /// [publish]'s write, once [version]'s files are in its page's folder:
  /// [named] as its entry in the page's thread names it. [states] are those
  /// it declares, for [asked]'s pins ([_statesFor]).
  Future<String> _publish(
    _Caller caller,
    String topic,
    PageVersion version, {
    required List<String> answers,
    required _Asked? asked,
    required List<String>? states,
    required void Function() named,
  }) async {
    final row = _publishedBy(caller, topic);
    final thread = await _threadOf(row);
    final answered = _notesNamed(topic, thread, answers);
    // A question its version can't hold publishes neither (S254).
    final pinned = asked == null
        ? null
        : await _decisions._pinned(caller, asked, states: states);
    // Its question is written before the version is published, and no
    // one is told of it until the version's entry is: a version written
    // whole but never published is none (_nextVersion), and a question
    // written for a version that wasn't is taken back.
    final opened = pinned == null
        ? null
        : await _decisions._written(
            pinned.draft,
            asked!.markdown,
            asked.code,
            copied: pinned.copied,
            addresses: asked.addresses,
          );
    // Those opened since the version before are those no version's entry
    // names yet: each names those opened since the one before it, and the
    // first those since the page opened. A time can't tell them, as a row
    // keeps its time to the millisecond, and one asked in its page's own
    // millisecond, or its last version's, reads as asked before it (S666).
    final earlier = {
      for (final entry in thread)
        if (entry['kind'] == 'version')
          ...?(entry['questions'] as List?)?.cast<String>(),
    };
    final questions = [
      for (final question in _questionsOf(row))
        if (question.openedAt != null && !earlier.contains(question.code))
          question.code,
      ?opened?.code,
    ];
    final PageEntry entry;
    try {
      entry = await _addToThread(row, {
        'kind': 'version',
        'version': version.version,
        'answers': answered,
        'questions': questions,
        'missing': version.missing,
        'upTo': row.watchedUpTo,
      });
    } on Object {
      if (opened != null) await _decisions._unwritten(opened);
      // One its entry names all the same keeps its files.
      final kept = await _threadOf(row);
      if (kept.any((entry) => entry['version'] == version.version)) named();
      rethrow;
    }
    named();
    _picture(row.folder, version.version, row.file);
    if (opened != null) await _decisions._announced(opened);
    final published = await _update(
      row.copyWith(latestVersion: version.version),
      (t) => [t.latestVersion],
    );
    _holdLatest(row.folder, version);
    // A new version is an event for you (S89, S211).
    unawaited(
      _decisions.agents?.forYou(published.chatId, ForYouKind.page, entry.at),
    );
    _tell(
      published,
      PageViewEvent(
        kind: PageViewEventKind.version,
        version: version.copyWith(pageId: published.id!),
      ),
    );
    final after = await _threadOf(published);
    final resolved = [
      for (final note in answered)
        if (!_isOpen(after, note)) note,
    ];
    final open = [
      for (final note in answered)
        if (_isOpen(after, note)) note,
    ];
    return [
          '$topic · v${version.version}',
          if (resolved.isNotEmpty) 'resolved ${resolved.join(' ')}',
          if (open.isNotEmpty)
            'still open, with words you haven\'t had: ${open.join(' ')}',
          if (questions.isNotEmpty) 'opened ${questions.join(' ')}',
        ].join(' · ') +
        _missingOf(version.missing);
  }

  /// Saves your [changes] to page [pageId]'s Markdown file, made on its
  /// version [version], as Save does where you read it (S408; docs.md,
  /// Read, Edit, Markdown): a block's lines, or the hunks of the whole
  /// file's, each in place of lines of that version. The file in its
  /// chat's folder, as [publish] reads it, is written once, the lines you
  /// didn't change as it stands now, so what its agent wrote elsewhere
  /// since stays; a change whose lines its agent changed since doesn't
  /// save, and the rest do ([savedOn]): nothing is overwritten (docs.md,
  /// Build notes), one save of the file at a time, a page's or Files'
  /// ([fileSaves]). Then, as [publish] makes one, the page's next version,
  /// whose entry is marked yours with the changes that saved, which the
  /// page outlines; and its chat's agent is owed a line naming the file,
  /// the version and each change's lines, old and new ([savedLine]), typed
  /// in at its next rest, never held with your notes ([SaveLines]). With
  /// none saved, nothing is written. Returns the version, and the changes
  /// that saved and those that didn't.
  ///
  /// Throws [AgentException]: `notFound` for no such page or version, or
  /// a file gone from the page's own folder; `invalid` for a review, an HTML
  /// page, a page its agent dropped, or [changes] that aren't lines of
  /// [version], in order and none inside another.
  Future<MarkdownSaved> save(
    int pageId, {
    required int version,
    required List<MarkdownChange> changes,
  }) async {
    final folder = (await _pageById(pageId)).folder;
    // Its page's versions one at a time, its file and its next version
    // written before the decisions' line is taken (S600).
    return _decisions._making.run(folder, () async {
      final row = _undropped(await _pageById(pageId));
      if (!row.hasFile) {
        throw DecisionService._invalid(
          '${row.topic} is ${row.whatItIs}: it has no file of yours to save',
        );
      }
      if (!isMarkdownFile(row.file)) {
        throw DecisionService._invalid(
          '${row.topic}\'s page is ${row.file}: a Markdown page saves your '
          'changes',
        );
      }
      if (version < 1 || version > row.latestVersion) {
        throw DecisionService._notFound('${row.topic} has no v$version');
      }
      final kept = File('$_directory/$folder/v$version/files/${row.file}');
      final chatFolder = _decisions.team.agents.chat(row.chatId)?.cwd;
      if (chatFolder == null || !await kept.exists()) {
        throw DecisionService._notFound(
          '${row.topic}\'s v$version has no ${row.file} to save',
        );
      }
      final root = await _ownRootOf(row);
      final file = File('$root/${row.file}');
      if (!await file.exists()) {
        throw DecisionService._notFound(
          'no file ${row.file} in $root',
        );
      }
      final edited = await kept.readAsString();
      // Read, written and kept as a version before another save of the same
      // file, a page's or Files', reads it.
      final written = await fileSaves.run(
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
              edited: edited,
              now: await file.readAsString(),
              changes: changes,
            );
          } on FormatException catch (error) {
            throw DecisionService._invalid(error.message);
          }
          if (merged.saved.isEmpty) return (merged: merged, made: null);
          await file.writeAsString(merged.text, flush: true);
          final made = await _snapshot(
            root: root,
            path: row.file,
            folder: folder,
            number: await _nextVersion(folder, row.latestVersion),
          );
          return (merged: merged, made: made);
        },
      );
      final (merged: (text: _, :saved, :refused), :made) = written;
      if (made == null) {
        return MarkdownSaved(saved: const [], refused: refused);
      }
      await _decisions._write(
        () => _saved(pageId, made, saved, edited: version),
      );
      return MarkdownSaved(
        version: made.version,
        saved: saved,
        refused: refused,
      );
    });
  }

  /// [save]'s write, once [made], the page's next version, is in its
  /// folder, with the changes [saved] on version [edited]: its entry, marked
  /// yours, its row, and the line its chat's agent is owed. The file has
  /// your changes by now, so its version stands whatever the page's chat
  /// did meanwhile.
  Future<void> _saved(
    int pageId,
    PageVersion made,
    List<MarkdownChange> saved, {
    required int edited,
  }) async {
    final row = await _pageById(pageId);
    _picture(row.folder, made.version, row.file);
    await _addToThread(row, {
      'kind': 'version',
      'version': made.version,
      'answers': const <String>[],
      'questions': const <String>[],
      'missing': made.missing,
      'upTo': row.watchedUpTo,
      'yours': true,
      'changes': [for (final change in saved) change.toJson()],
    });
    final published = await _update(
      row.copyWith(latestVersion: made.version),
      (t) => [t.latestVersion],
    );
    _holdLatest(row.folder, made);
    _tell(
      published,
      PageViewEvent(
        kind: PageViewEventKind.version,
        version: made.copyWith(pageId: published.id!),
      ),
    );
    await _decisions.saves?.owe(
      published.chatId,
      savedLine(
        '${row.topic} page v${made.version} · the owner saved ${row.file} '
        'where they read it:',
        saved,
        edited: 'v$edited',
      ),
    );
  }

  /// Takes the caller's page on [topic], opened by mistake, off its chat,
  /// as `ruddr page drop` does (S83): each of its open questions withdrawn,
  /// with no reason, as `ruddr decision withdraw` withdraws one
  /// ([DecisionService._withdraw]); then an entry of its thread naming
  /// them, whose line comes into the chat as a version's does, and its row
  /// dropped, every device told. Its notes and versions stay in its
  /// folder; it takes no notes, publish or replies from then on
  /// ([_heldBy]). Returns the CLI's line, as
  /// `picker-r2 · dropped · withdrew p1 p2`.
  ///
  /// Throws [AgentException]: as [publish] for the caller and [topic];
  /// `invalid` while you answered one of its open questions, even once its
  /// agent replied, as a withdraw refuses it, or while your notes on the
  /// page ([_awaitingIn]) or on its open questions, one that waits on its
  /// agent ([DecisionService._turnIn]), wait for its answer, or, on a page
  /// whose notes go together, to be sent ([_unsentIn], [_questionWaits]).
  Future<String> drop(String token, {required String topic}) async {
    final caller = await _decisions._callerOf(token);
    return _decisions._write(() async {
      final row = _heldBy(caller, topic);
      if (row.kind == PageKind.issue) {
        throw DecisionService._invalid(
          '$topic holds the owner\'s notes on an issue: it leaves your chat '
          'with their Undo, never with a drop',
        );
      }
      final questions = _openQuestionsOf(row);
      for (final question in questions) {
        final id = DecisionService._idOf(question);
        final thread = await _decisions._threadOf(question);
        if (DecisionService._answerIn(thread) case final answer?) {
          throw DecisionService._invalid(
            '$id was answered, $answer: a question the owner answered is '
            'never withdrawn; settle it, then drop the page',
          );
        }
      }
      if (await _waitingOn(row, questions) case final waiting?) {
        throw DecisionService._invalid(waiting);
      }
      for (final question in questions) {
        await _decisions._withdraw(question);
      }
      final codes = [for (final question in questions) question.code];
      final dropped = await _addToThread(row, {
        'kind': 'drop',
        'questions': codes,
      });
      await _update(row.copyWith(droppedAt: dropped.at), (t) => [t.droppedAt]);
      // A dropped review's head is followed no more (S115).
      if (row.kind == PageKind.review) {
        unawaited(_decisions.reviews._unfollow(row.id!));
      }
      return [
        '$topic · dropped',
        if (codes.isNotEmpty) 'withdrew ${codes.join(' ')}',
      ].join(' · ');
    });
  }

  /// [row]'s open questions, waiting for you or not blocking.
  List<Decision> _openQuestionsOf(Page row) => [
    for (final question in _questionsOf(row))
      if (question.state == DecisionState.waiting ||
          question.state == DecisionState.notBlocking)
        question,
  ];

  /// Why [row] can't leave its chat yet, as a drop ([drop]) or a review's
  /// close ([_closeReview]) can't: your notes on it and on its open
  /// [questions] that wait for its agent's answer ([_awaitingIn], a
  /// question waiting on its agent), or, on a page whose notes go
  /// together, to be sent ([_unsentIn], [_questionWaits]), by their ids;
  /// null for none.
  Future<String?> _waitingOn(Page row, List<Decision> questions) async {
    final topic = row.topic;
    final thread = await _threadOf(row);
    final awaiting = [
      for (final note in _awaitingIn(row, thread)) '$topic/$note',
    ];
    final unsent = [
      for (final note in _unsentIn(row, thread)) '$topic/$note',
    ];
    for (final question in questions) {
      final id = DecisionService._idOf(question);
      if (question.waitsOn == DecisionWaitsOn.agent) awaiting.add(id);
      if (_questionWaits(question, _decisions._lastNoted[question.id] ?? 0)) {
        unsent.add(id);
      }
    }
    if (awaiting.isEmpty && unsent.isEmpty) return null;
    return [
      if (awaiting.isNotEmpty)
        'the owner\'s notes on $topic wait for your answer: '
            '${awaiting.join(', ')}',
      if (unsent.isNotEmpty)
        'the owner\'s notes on $topic wait to be sent to you: '
            '${unsent.join(', ')}',
    ].join('; ');
  }

  /// Closes review [row] as [how] says (S291; review.md, A PR's review
  /// closes with its PR), its PR's [url] when its PR's close closed it: an
  /// entry of its thread, whose line comes into the chat as a drop's does,
  /// and, with no words of yours on it ([_holdsYours]), its row dropped,
  /// every device told, so it leaves Code and Work as a dropped page does.
  /// Its notes stay either way, and so do its questions. Nothing is written while
  /// your words on it wait ([_waitingOn]): returns why, else null. Else
  /// [closing], its review's own close, runs first, so whoever sees its
  /// entry sees it closed (S291). Runs in the decisions' write.
  Future<String?> _closeReview(
    Page row,
    ReviewClose how, {
    String? url,
    required Future<void> Function() closing,
  }) async {
    if (await _waitingOn(row, _openQuestionsOf(row)) case final waiting?) {
      return waiting;
    }
    await closing();
    final noted = _holdsYours(await _threadOf(row));
    final closed = await _addToThread(row, {
      'kind': 'close',
      'text': how.name,
      'url': ?url,
      // What [_droppedIn] reads back.
      if (!noted) 'dropped': true,
    });
    if (!noted) {
      await _update(row.copyWith(droppedAt: closed.at), (t) => [t.droppedAt]);
    }
    return null;
  }

  /// Whether [thread] holds words of yours, so that its review stays in
  /// reach as it closes (S345; review.md, A PR's review closes with its
  /// PR: "With threads of yours on it"): a note you started, or a write of
  /// yours in a note's thread, whoever started it, its agent's own note's
  /// (S333) too; or your edit of a draft for GitHub that stands as its
  /// thread's draft ([_PullGitHub.draftsIn]), which Post sends no more once
  /// its PR closed. Those you deleted (S81), and the writes in a note you
  /// deleted, count for nothing, and so does a draft you discarded or
  /// Post sent, which stands in the thread no more; and so does a note
  /// with no words of yours, as Resolve and Comment begin one in GitHub's
  /// thread (S304; S492; [_givesNothing]).
  static bool _holdsYours(List<Map<String, Object?>> thread) {
    final gone = deletedIn(thread);
    final written = thread.any(
      (entry) =>
          (entry['kind'] == 'note' || entry['kind'] == 'write') &&
          entry['id'] is String &&
          !gone.contains(entry['id']) &&
          !_givesNothing(entry),
    );
    final drafts = _PullGitHub.draftsIn(thread).values;
    return written || drafts.any((draft) => draft['yours'] == true);
  }

  /// Answers [note], as `decisions/n3`, in its thread on the caller's page
  /// with [markdown], as `ruddr note reply` does: it marks the page and the
  /// note for you ([read]), and never calls. Returns the reply's full id,
  /// as `decisions/n4`.
  ///
  /// Throws [AgentException]: `unauthorized` as [open]; `invalid` for an
  /// id that isn't `<topic>/n<N>`, no Markdown, or a page another chat
  /// holds; `notFound` for no page on the topic, or no such note.
  Future<String> reply(String token, String note, String markdown) =>
      _answer(token, note, markdown, kind: 'reply', starterOf: _starterOf);

  /// Drafts your reply for GitHub in [note]'s thread, as `ruddr note draft`
  /// does (S258; review.md, Round 2: "Draft comment asks the agent for
  /// your reply, which stands in the thread, Draft, yours to edit or
  /// discard"): [markdown] as the thread's draft, in place of an agent's
  /// before it, or of yours that you asked it to write again since (A620),
  /// which Post review sends from the app and nothing else does. The
  /// thread is a PR's review's on lines, one of GitHub's, or your review's
  /// summary's. It's an answer for you, as a reply is ([reply]). Returns
  /// the draft's full id, as `pr-rocket-sled-7/n5`.
  ///
  /// Throws [AgentException]: as [reply] does, and `invalid` for a page of
  /// no PR's review, or a thread where a draft of yours stands.
  ///
  /// On an issue's page (S591), it's the issue's one reply, by the same rule,
  /// which waits for Post reply: no entry of the thread
  /// ([_IssuePages._drafted]). Returns the note's full id then, as
  /// `issue-harbor-5/n3`. So is one on a PR's review itself, your comment in
  /// the PR's Conversation (A784): with no entry there that answers you, your
  /// Draft reply is resolved by it, so that its review doesn't stay open for it.
  Future<String> draft(String token, String note, String markdown) async {
    final caller = await _decisions._callerOf(token);
    final (topic, id) = _fullIdOf(note);
    final page = _pageOf(caller.place, topic);
    if (page?.kind == PageKind.issue || await _isOnPull(page, id)) {
      final row = _heldBy(caller, topic);
      final drafted = await _decisions.reviews._issuePages._drafted(
        caller,
        row,
        id,
        markdown,
      );
      if (row.kind == PageKind.review &&
          _draftAskIn(await _threadOf(row), _fullIdOf(drafted).$2) != null) {
        await resolve(token, drafted);
      }
      return drafted;
    }
    return _answer(
      token,
      note,
      markdown,
      kind: 'draft',
      starterOf: (row, thread, id) {
        if (row.kind != PageKind.review ||
            _decisions.reviews._rows[row.id]?.source != ReviewSource.pr) {
          throw DecisionService._invalid(
            '${row.topic} reviews no PR: a draft goes to GitHub, from a '
            'PR\'s review or an issue',
          );
        }
        final starter = _PullGitHub._draftThreadOf(row, thread, id);
        final standing = _PullGitHub.draftsIn(thread)[starter];
        if (standing?['yours'] == true &&
            thread.indexOf(_draftAskIn(thread, starter) ?? const {}) <
                thread.indexOf(standing!)) {
          throw _IssueGlances._yours(
            'the owner\'s own comment on ${row.topic}/$starter waits for Post',
          );
        }
        return starter;
      },
    );
  }

  /// Whether note [id] on [page] is on a PR's review itself, whose draft is a
  /// comment in its PR's Conversation (A784).
  Future<bool> _isOnPull(Page? page, String id) async {
    if (page == null || _decisions.reviews._unposted._pullOf(page) == null) {
      return false;
    }
    return _isOnItself(await _threadOf(page), id);
  }

  /// Whether [id], an entry of a review's [thread], is in the thread of a note
  /// on the review itself.
  static bool _isOnItself(List<Map<String, Object?>> thread, Object? id) {
    final starter = _noteOf(thread, '$id');
    return starter != null &&
        thread.any((entry) => entry['id'] == starter && _onItself(entry));
  }

  /// Your last ask, in the thread of note [note] among [thread]'s, that its
  /// agent draft your words for GitHub, as Draft reply and Draft comment give
  /// it; null for none.
  static Map<String, Object?>? _draftAskIn(
    List<Map<String, Object?>> thread,
    String note,
  ) => thread
      .where(
        (entry) =>
            entry['draft'] == true &&
            (entry['id'] == note || entry['note'] == note),
      )
      .lastOrNull;

  /// Opens its agent's own note on the caller's review [topic], as `ruddr
  /// note open` does (S333; review.md: as yours are): [markdown] on [on],
  /// a file's lines, as `lib/picker.dart:58-60`, at the commit [at] names,
  /// one the review holds, its head when null, or [reviewItselfPath] for
  /// the review itself, with no commit. It's its agent's word for you, as
  /// its reply is ([_addAgentsWord]), the caller's chat its author for
  /// good (`byChatId`), and starts its own thread, which you answer as you
  /// answer one of your notes. Returns its full id, as `review-picker/n5`.
  ///
  /// Throws [AgentException]: as [reply] does for the caller and [topic];
  /// `invalid` for no Markdown, a page that's no review, a commit given for
  /// the review itself, a commit the review doesn't hold, or lines it
  /// doesn't hold at that commit, as your note's are refused
  /// ([ReviewService._linesOf]), saying what it holds.
  Future<String> openNote(
    String token,
    String topic, {
    required String on,
    String? at,
    required String markdown,
  }) async {
    final caller = await _decisions._callerOf(token);
    final text = DecisionService.trimmedMarkdown(markdown);
    if (text.isEmpty) {
      throw DecisionService._invalid('a note needs its Markdown');
    }
    final itself = on.trim() == reviewItselfPath;
    if (itself && at != null) {
      throw DecisionService._invalid(
        'a note on the review itself is at no commit: --at goes with lines',
      );
    }
    // The commits the review holds and the note's lines, read outside the
    // decisions' writes, as a review's reads are: its head's needs none.
    final review = _reviewHeldBy(caller, topic);
    final held = at == null
        ? null
        : await _decisions.reviews._heldCommits(review.id!);
    final lines = itself
        ? const {'path': reviewItselfPath}
        : await _decisions.reviews._linesOf(
            review,
            path: on,
            address: at,
            held: held,
          );
    return _decisions._write(() async {
      final row = _reviewHeldBy(caller, topic);
      final added = await _addAgentsWord(row, await _threadOf(row), {
        'kind': 'agentNote',
        ...lines,
        'text': text,
        'byChatId': caller.chatId,
      });
      return '$topic/${added.id}';
    });
  }

  /// The caller's review on [topic] ([_heldBy]), for its agent's own note
  /// (S333).
  ///
  /// Throws [AgentException] as [_heldBy] does, and `invalid` for a page
  /// that's no review.
  Page _reviewHeldBy(_Caller caller, String topic) {
    final row = _heldBy(caller, topic);
    if (row.kind != PageKind.review) {
      throw DecisionService._invalid(
        '$topic is no review: your note goes on a review\'s lines, or on the '
        'review itself',
      );
    }
    return row;
  }

  /// The agent's answer of [kind], `reply` or `draft`, to [note] in its
  /// thread on the caller's page, [markdown]: its entry after the note
  /// [starterOf] finds its thread starts with, the page marked for you
  /// ([read]) and its event for you told, with no call. Returns its full
  /// id.
  ///
  /// Throws [AgentException] as [reply] does, and as [starterOf] does.
  Future<String> _answer(
    String token,
    String note,
    String markdown, {
    required String kind,
    required String Function(
      Page row,
      List<Map<String, Object?>> thread,
      String id,
    )
    starterOf,
  }) async {
    final caller = await _decisions._callerOf(token);
    final text = DecisionService.trimmedMarkdown(markdown);
    if (text.isEmpty) {
      throw DecisionService._invalid('$kind needs its Markdown');
    }
    final (topic, id) = _fullIdOf(note);
    return _decisions._write(() async {
      final row = _heldBy(caller, topic);
      final thread = await _threadOf(row);
      final starter = starterOf(row, thread, id);
      final added = await _addAgentsWord(row, thread, {
        'kind': kind,
        'note': starter,
        'text': text,
        // Its author for good, whichever chat holds the review next (S709).
        if (kind == 'draft') 'byChatId': caller.chatId,
      });
      return '$topic/${added.id}';
    });
  }

  /// Adds [entry], its agent's word for you on [row], whose thread is
  /// [thread], with the page's next id after its kind: an answer in a
  /// note's thread ([_answer]), or its own note (S333; [openNote]). The
  /// page is marked for you ([read]), and its event for you told, with no
  /// call (S89, S211). Returns the entry.
  Future<PageEntry> _addAgentsWord(
    Page row,
    List<Map<String, Object?>> thread,
    Map<String, Object?> entry,
  ) async {
    final added = await _addToThread(row, {
      'kind': entry['kind'],
      'id': 'n${nextEntryNumber(thread)}',
      ...entry,
    });
    if (!row.replyUnseen) {
      await _update(row.copyWith(replyUnseen: true), (t) => [t.replyUnseen]);
    }
    unawaited(
      _decisions.agents?.forYou(row.chatId, ForYouKind.reply, added.at),
    );
    return added;
  }

  /// The note [id] of [row]'s [thread], whose thread it's in, as a reply
  /// answers it.
  ///
  /// Throws [AgentException] `notFound` for no such note.
  static String _starterOf(
    Page row,
    List<Map<String, Object?>> thread,
    String id,
  ) =>
      _noteOf(thread, id) ??
      (throw DecisionService._notFound('no note ${row.topic}/$id'));

  /// Resolves [note], as `decisions/n3`, on the caller's page with no
  /// change, as `ruddr note resolve` does: as far as its agent had been
  /// given its words, so words that came after leave it open. Returns the
  /// CLI's line, as `decisions/n3 · resolved`.
  ///
  /// Throws [AgentException] as [reply].
  Future<String> resolve(String token, String note) async {
    final caller = await _decisions._callerOf(token);
    final (topic, id) = _fullIdOf(note);
    return _decisions._write(() async {
      final row = _heldBy(caller, topic);
      final thread = await _threadOf(row);
      final starter = _noteOf(thread, id);
      if (starter == null) throw DecisionService._notFound('no note $note');
      // Its own note (S333) it needs no one to give it.
      final own = _agentsOwnIn(thread, starter);
      await _resolveIn(
        row,
        starter,
        upTo: own > row.watchedUpTo ? own : row.watchedUpTo,
      );
      final open = _isOpen(await _threadOf(row), starter);
      return '$topic/$starter · '
          '${open ? 'still open, with words you haven\'t had' : 'resolved'}';
    });
  }

  /// Resolves your [note], as `n3`, on page [pageId] as you, from its
  /// card's head in the app (L117; decisions.md: "You resolve one from its
  /// card's head"): the resolve entry its agent's [resolve] makes, marked
  /// yours, closing every word of yours in its thread, so that it reads
  /// resolved until you write in it again. Returns the entry. Its [sendId]
  /// is taken once, as [note]'s is (S714): a Resolve of one it took is
  /// answered with that entry, and closes nothing more, though you wrote in
  /// the thread again since.
  ///
  /// Throws [AgentException]: `notFound` for no such page, or no note
  /// [note] on it; `invalid` for a page its agent dropped, or a note
  /// resolved already.
  Future<PageEntry> resolveYours(int pageId, String note, {String? sendId}) =>
      _decisions._write(() async {
        final page = await _pageById(pageId);
        final thread = await _threadOf(page);
        if (entrySentAs(thread, sendId) case final sent?) {
          return _entryOf(sent);
        }
        final row = _undropped(page);
        return _addToThread(row, {
          ..._yourResolveOf(row, thread, note),
          'sendId': ?sendId,
        });
      });

  /// Your resolve of [note] on [row], whose thread is [thread], as
  /// [resolveYours] makes it: the entry to add.
  ///
  /// Throws [AgentException]: `notFound` for no note [note] in [thread];
  /// `invalid` for a note resolved already.
  static Map<String, Object?> _yourResolveOf(
    Page row,
    List<Map<String, Object?>> thread,
    String note,
  ) {
    final starter = _noteOf(thread, note);
    if (starter == null) {
      throw DecisionService._notFound('${row.topic} has no note $note');
    }
    final standing = standsIn(thread)[starter];
    if (standing == null || !standing.open) {
      throw DecisionService._invalid(
        '${row.topic}/$starter is resolved already',
      );
    }
    return _resolveOf(row, starter, upTo: standing.openedUpTo, yours: true);
  }

  /// Adds its agent's resolve of [note] to [row]'s thread, as [_resolveOf]
  /// makes it. Returns the entry.
  Future<PageEntry> _resolveIn(Page row, String note, {required int upTo}) =>
      _addToThread(row, _resolveOf(row, note, upTo: upTo));

  /// The resolve of [note] on [row], its agent's or [yours], to add to its
  /// thread: at the version that answered the words it closes, the latest,
  /// closing them up to [upTo] ([_isOpen]).
  static Map<String, Object?> _resolveOf(
    Page row,
    String note, {
    required int upTo,
    bool yours = false,
  }) => {
    'kind': 'resolve',
    'note': note,
    'version': row.latestVersion,
    'upTo': upTo,
    if (yours) 'yours': true,
  };

  /// Every page's row, then each change, as `pages.watch` streams them.
  /// A review no chat holds (S567) is on it only with [holdsNone], as an
  /// app since S567 asks: an app before it reads [Page.chatId] as a chat's,
  /// and is sent no page with none ([PageHolder]). An issue's page (S591) is
  /// on it only with [issues], as an app since S591 asks: an app before it
  /// reads a kind it doesn't know as a file's page.
  Stream<PageEvent> watch({bool holdsNone = false, bool issues = false}) {
    StreamSubscription<PageEvent>? changes;
    var cancelled = false;
    late final StreamController<PageEvent> controller;
    bool sent(Page row) =>
        row.kind == PageKind.issue ? issues : holdsNone || row.holder != null;
    void follow() {
      controller.add(
        PageEvent(
          kind: PageEventKind.snapshot,
          pages: [
            for (final row in _rows.values)
              if (sent(row)) row,
          ],
        ),
      );
      changes = _changes.stream.listen((event) {
        if (event.page case final row? when !sent(row)) return;
        // What's left as a project was deleted (S837): its own, as the first.
        controller.add(switch (event.pages) {
          final pages? => event.copyWith(pages: [...pages.where(sent)]),
          null => event,
        });
      }, onDone: controller.close);
    }

    controller = StreamController<PageEvent>(
      onListen: () async {
        // A review's page waits on you only while Work lists its row, read
        // from the chats (A188): the pages are taken once each review's
        // page is summed with the chats read, if they are, and told again
        // meanwhile, its row and its change never apart.
        final reviews = _decisions.reviews;
        if (_isRead && reviews._waitsSettled) return follow();
        try {
          await _decisions._read.future;
        } on Object catch (error, stack) {
          controller.addError(error, stack);
          await controller.close();
          return;
        }
        reviews._waitsLoaded();
        await Future.wait([...reviews._waitsTold.values]);
        if (!cancelled) follow();
      },
      onCancel: () {
        cancelled = true;
        return changes?.cancel();
      },
    );
    return controller.stream;
  }

  /// Page [pageId] as the app shows it, as `pages.get` streams it: a
  /// snapshot first, of version [version], the latest when null, with its
  /// files and those missing, the thread, the newest version you looked
  /// at, and the notes with a reply you haven't read ([_unreadIn]); then
  /// each new entry of the thread and each version published. A review's
  /// has no version (S115), its code `reviews.get`'s.
  /// Taken between two writes, so the snapshot and the changes after it
  /// miss nothing and repeat nothing.
  ///
  /// The stream fails with [AgentException] `notFound` for no such page,
  /// or no such version of it.
  Stream<PageViewEvent> get(int pageId, {int? version}) {
    StreamSubscription<PageViewEvent>? changes;
    var cancelled = false;
    late final StreamController<PageViewEvent> controller;
    controller = StreamController<PageViewEvent>(
      onListen: () async {
        try {
          await _decisions._write(() async {
            final row = await _pageById(pageId);
            final thread = await _threadOf(row);
            final snapshot = PageViewEvent(
              kind: PageViewEventKind.snapshot,
              // A review has no versions (S115).
              version: switch (row.kind) {
                PageKind.review when version == null => null,
                // An issue's page has none, whichever is asked (S591).
                PageKind.issue => null,
                _ => await _versionOf(row, version ?? row.latestVersion),
              },
              thread: _entriesOf(row, thread),
              seenVersion: row.seenVersion,
              unread: _unreadIn(thread, row),
            );
            // In the order its watchers are told (S155): what a write
            // before its snapshot tells is in the snapshot, never told it.
            _decisions._inOrder.tell(() {
              if (cancelled) return;
              controller.add(snapshot);
              changes = _views.stream
                  .where((told) => told.pageId == pageId)
                  .map((told) => told.event)
                  .listen(controller.add, onDone: controller.close);
            });
          });
        } on Object catch (error, stack) {
          controller.addError(error, stack);
          await controller.close();
        }
      },
      onCancel: () {
        cancelled = true;
        return changes?.cancel();
      },
    );
    return controller.stream;
  }

  /// Page [pageId] as a chat's model holds it (S154): its row as [watch]
  /// has it; its latest version, its thread and the notes with a reply you
  /// haven't read, as [get]'s snapshot has them; the decisions asked on
  /// it, by id, in the order they were opened; and a review's card, as
  /// the review keeps it ([ReviewService.cardOf]), with no read of git: as
  /// its card reads it, or whole, whichever is asked ([HeldPage]; S1007).
  /// All of them as the server holds them (S527; chat-open/p2 A), taken in
  /// one step once the writes given before it are done, so that its thread
  /// and its version are those its row points at: its thread and its
  /// version were read as the server started, or as they were written
  /// since, and nothing reads them again for it. Null for no such page,
  /// and one whose latest version can't be read.
  Future<HeldPage?> standing(int pageId) async {
    await _decisions._read.future;
    // Between two writes: its row as those given before it left it.
    await _decisions._writes.idle;
    final row = _rows[pageId];
    if (row == null) return null;
    final asked = _questionsOf(row);
    final questions = [for (final question in asked) question.id!];
    final counted = [
      for (final question in asked)
        if (_decisions.isCounted(question)) question.id!,
    ];
    final PageVersion? version;
    final List<Map<String, Object?>> thread;
    try {
      thread = await _threadOf(row);
      // A review has no versions (S115), nor has an issue's page (S591).
      version = row.hasFile ? await _versionOf(row, row.latestVersion) : null;
    } on Object catch (error) {
      _decisions._log('page ${row.topic} can\'t be read for its chat: $error');
      return null;
    }
    // One never read yet waits for its review's first read, which goes
    // beside the decisions' writes, never in them.
    final review = row.kind == PageKind.review
        ? await _decisions.reviews.cardOf(pageId)
        : null;
    if (_held[pageId] case final held?
        when held.isStill(
          row,
          thread,
          questions: questions,
          counted: counted,
          review: review,
        )) {
      return held;
    }
    void log(Object error) => _decisions._log(
      'page ${row.topic} can\'t be read for its chat: $error',
    );
    final held = HeldPage(
      page: row,
      lines: thread,
      questions: questions,
      counted: counted,
      review: review,
      entryOf: _entryOf,
      whole: () {
        try {
          return ChatPageState(
            page: row,
            version: version,
            thread: _entriesOf(row, thread),
            unread: _unreadIn(thread, row),
            questions: questions,
            review: review,
          );
        } on Object catch (error) {
          log(error);
          return null;
        }
      },
    );
    try {
      // Made here, where a line of it that can't be told costs its card alone.
      held.card;
    } on Object catch (error) {
      log(error);
      return null;
    }
    // None is held of a page that moved, or was let go, as it was read.
    if (identical(_rows[pageId], row)) _held[pageId] = held;
    return held;
  }

  /// Each page whose [standing] may have moved, by id, as it moves (S154):
  /// its row told again, a new entry of its thread, a version published,
  /// and a review's card, only once what it draws changed (chat-open/p1 A):
  /// nothing else of a review's read is on its page.
  Stream<int> get moved {
    late final TellsInOrder<int> controller;
    final subscriptions = <StreamSubscription<Object?>>[];
    controller = TellsInOrder<int>(
      onListen: () => subscriptions.addAll([
        _changes.stream.listen((event) {
          if (event.page?.id case final id?) controller.add(id);
        }),
        _views.stream.listen((told) => controller.add(told.pageId)),
        _decisions.reviews._cards.stream.listen(controller.add),
      ]),
      onCancel: () async {
        for (final subscription in subscriptions) {
          await subscription.cancel();
        }
        subscriptions.clear();
      },
    );
    return controller.stream;
  }

  /// The pages chat [chatId] holds that its agent hasn't dropped (S166),
  /// by id, in the order they were opened, once the rows kept were read: a
  /// chat's model holds each of them, its card in the turn or not.
  Future<List<int>> heldBy(int chatId) async {
    await _decisions._read.future;
    return [
      for (final row in _rows.inChat(chatId))
        if (row.droppedAt == null) row.id!,
    ];
  }

  /// The pages of project [projectId] that their agents haven't dropped
  /// (S173), by id, in the order they were opened, once the rows kept were
  /// read: its kept list holds each of them ([ProjectPages]), its chat
  /// archived or not; none a chat doesn't hold (S567), nor an issue's
  /// (S591), as no chat's model holds one ([ChatModels.shows]).
  Future<List<int>> ofProject(int projectId) async {
    await _decisions._read.future;
    return [
      for (final row in _rows.inProject(projectId))
        if (row.droppedAt == null && row.holder != null && row.hasCard) row.id!,
    ];
  }

  /// What of page [pageId] waits, on you or on its agent (S621), counted
  /// as the app's lists count it ([PageStanding]) from its row, its thread
  /// and its questions' as the server holds them (S527), once the writes
  /// given before it are done: nothing is read from a file for it. Null for
  /// a page no list of its project's holds: none of that id, one its agent
  /// dropped, or a review, which is never a page (A156).
  Future<PageStanding?> standsOf(int pageId) async {
    await _decisions._read.future;
    await _decisions._writes.idle;
    final row = _rows[pageId];
    if (row == null || row.droppedAt != null || !row.hasFile) return null;
    final questions = _questionsOf(row);
    final thread = await _threadOf(row);
    final gone = deletedIn(thread);
    var toSend = 0;
    for (final entry in thread) {
      if (entry case {
        'kind': 'note' || 'write',
        'id': final String id,
      } when !gone.contains(id) && _waits(row, entryNumberOf(id))) {
        toSend++;
      }
    }
    for (final question in questions) {
      toSend += await _decisions._toSendOn(question);
    }
    return PageStanding.of(
      threads: standsIn(thread).values.map((thread) => thread.standing),
      questions: questions.map(DecisionService.turnOf),
      toSend: toSend,
    );
  }

  /// Page [pageId]'s row as the server holds it now (S166); null for none,
  /// and before the rows kept were read.
  Page? rowOf(int pageId) => _rows[pageId];

  /// The page of project [projectId] on [topic] whose question [question]
  /// is (S154), by id; null for a decision asked on no page.
  int? pageAsking(Decision question) {
    if (!DecisionService.isOnPage(question)) return null;
    return _pageOf(question.projectId, question.topic)?.id;
  }

  /// The bytes of [path], one of the files version [version] of page
  /// [pageId] keeps, as the app serves it to the page. A Markdown page's
  /// drawn page is drawn from the file its version keeps as it's asked for
  /// ([markdownPage]; S408), so one drawn before its blocks named their
  /// lines names them too, for Edit.
  ///
  /// Throws [AgentException] `notFound` for no such page, version or file
  /// of it.
  Future<ByteData> file(int pageId, int version, String path) async {
    final (:file, :drawnFrom) = await _keptFile(pageId, version, path);
    if (drawnFrom != null) {
      return ByteData.sublistView(await _drawnPage(drawnFrom));
    }
    return ByteData.sublistView(await file.readAsBytes());
  }

  /// The page the server draws of the Markdown [file] a version keeps.
  static Future<Uint8List> _drawnPage(File file) async =>
      utf8.encode(markdownPage(await file.readAsString()));

  /// The part [range] asks of the file [file] gives (L557), no more of it
  /// read; null for a Markdown page's drawn page, which comes whole.
  ///
  /// Throws [AgentException] as [file] does.
  Future<PageFilePart?> filePart(
    int pageId,
    int version,
    String path,
    ByteRange range,
  ) async {
    final (:file, :drawnFrom) = await _keptFile(pageId, version, path);
    return drawnFrom == null ? pageFilePartOf(file, range) : null;
  }

  /// Where version [version] of page [pageId] keeps [path], and for a
  /// Markdown page's drawn page the file it's drawn from.
  ///
  /// Throws [AgentException] `notFound` for no such page, version or file
  /// of it.
  Future<({File file, File? drawnFrom})> _keptFile(
    int pageId,
    int version,
    String path,
  ) async {
    final row = await _pageById(pageId);
    final kept = await _versionOf(row, version);
    if (!kept.files.contains(path)) {
      throw DecisionService._notFound(
        '${row.topic} v$version keeps no file $path',
      );
    }
    return (
      file: File('$_directory/${row.folder}/v$version/files/$path'),
      drawnFrom: _drawnFrom(row, kept, path),
    );
  }

  /// The Markdown file that [path], one version [kept] of [row] keeps, is drawn
  /// from as it's asked for; null for a file that's as it was kept.
  File? _drawnFrom(Page row, PageVersion kept, String path) =>
      row.kind != PageKind.review &&
          path != row.file &&
          path == _openedAs(row.file) &&
          kept.files.contains(row.file)
      ? File('$_directory/${row.folder}/v${kept.version}/files/${row.file}')
      : null;

  /// Version [version] of page [pageId] pictured in the app's [dark] or
  /// light theme, its top at 1,280 by 800 as WebP (S93; [PagePictures]):
  /// as it was taken when the version was opened or published, else taken
  /// now, as a version from before is when first asked for, a Markdown page's
  /// drawn as the app is sent it then (S962). Null for one that can't be
  /// pictured.
  ///
  /// Throws [AgentException] `notFound` for no such page or version.
  Future<ByteData?> picture(
    int pageId,
    int version, {
    required bool dark,
  }) async {
    final row = await _pageById(pageId);
    final folder = '$_directory/${row.folder}/v$version';
    final pictures = _decisions.pictures;
    var bytes = await pictures?.kept(folder, dark: dark);
    if (bytes == null) {
      // A picture kept says its version is there (S815).
      final kept = await _versionOf(row, version);
      final page = _openedAs(row.file);
      final from = _drawnFrom(row, kept, page);
      bytes = await pictures?.of(
        folder,
        page,
        dark: dark,
        drawn: from == null ? null : () => _drawnPage(from),
      );
    }
    return bytes == null ? null : ByteData.sublistView(bytes);
  }

  /// The style your lists of pages take on the [phone] or the desktop
  /// (S93; pages.md, One style everywhere): the one you left them in,
  /// kept as yours, a list until you choose another.
  Future<PagesStyle> style({required bool phone}) async {
    final kept = await _decisions.withSession(
      (session) => PagesStyleChoice.db.findFirstRow(
        session,
        where: (t) => t.phone.equals(phone),
      ),
    );
    return kept?.style ?? PagesStyle.list;
  }

  /// Keeps [style] as the one your lists of pages take on the [phone] or
  /// the desktop, the other's left as it is: in one statement, so of two
  /// choices made at once the last stays.
  Future<void> setStyle({required bool phone, required PagesStyle style}) =>
      _decisions.withSession((session) async {
        await PagesStyleChoice.db.upsertRow(
          session,
          PagesStyleChoice(phone: phone, style: style),
          conflictColumns: (t) => [t.phone],
          updateColumns: (t) => [t.style],
        );
      });

  /// Your note on page [pageId]'s element: the one [path] finds on
  /// [version], the version you saw, showing [element], at the page's
  /// [address] with its state, null for none, on the [words] you selected
  /// in it (S409; docs.md, A note on words), null for the whole element;
  /// your [text], with its
  /// [images], kept with the page's chat's as a message's are (S84): [text]
  /// holds `[image 1]` where each stood, and its agent gets each one's
  /// path after the words. It takes the page's next id, as `n3`, starts
  /// its own thread, and goes to the chat's agent once. Returns the entry.
  /// Its [chips], the skills and files you picked in [text], are kept with
  /// it as you picked them, and the agent holding the page when it's given
  /// the note gets each in its own form (S230; shortcuts.md, Whose lists):
  /// its words reach the agent inside the note, so a command is refused.
  ///
  /// A review's note is on lines (S115): [path] is its file and lines at
  /// the commit [address] names, the review's head when null, as
  /// `lib/src/sync_streams.dart:58-60`; [version] and [element] count for
  /// nothing, the entry keeping the commit in full and those lines' text
  /// as the server read them there ([ReviewService._linesOf]), with the [words]
  /// you selected in its page, a Markdown file's (S949). Or it's on
  /// the review itself (S206), for what belongs to no line: [path] is
  /// [reviewItselfPath], which its entry keeps, with no lines, commit or
  /// element.
  ///
  /// With [sendId], the app's id for it, it's taken once (S491): a note of
  /// an id taken before writes nothing, and is answered with the entry
  /// that one took ([entrySentAs]).
  ///
  /// With [draft], it's Draft comment on a PR's review's lines, from a new
  /// note's card (S516; [_PullGitHub.draftOnLines]): marked `draft`, it
  /// asks its agent for your comment on GitHub on them, and [text] may be
  /// blank. On the review itself, it's Draft reply, for your comment in its
  /// PR's Conversation (A784), marked with the one that waits there, `again`.
  /// A note there that [takes] a draft is from that Conversation's box, and
  /// takes it as an issue's does.
  ///
  /// An issue's note (S591) is on [element], its post, a comment or the
  /// whole issue ([_IssuePages._placeFor]), on the [words] you selected in
  /// it; [version] and [path] count for nothing. One on the whole issue is
  /// its box's, whose draft goes with it, as it stood when the note came
  /// ([_IssueBoxes.standing]), or the one it [takes], by its number, as the
  /// device that sent it knew the box. One that [keepsDraft] leaves the box as it is,
  /// as a chat's message does ([AgentService.sendToChat]): it waited for the
  /// server, and you may have written there since, on any device.
  ///
  /// Throws [AgentException]: `notFound` for no such page or version;
  /// `invalid` for blank [text] with no image and no [draft], an image
  /// refused, a blank [path], a chip refused, or a page its agent dropped;
  /// on a review, for a [path] of no file's lines, or lines its commit's
  /// file doesn't have.
  Future<PageEntry> note(
    int pageId, {
    required int version,
    required String path,
    required String element,
    String? address,
    QuotedWords? words,
    required String text,
    List<ChatImage> images = const [],
    List<MessageChip> chips = const [],
    String? sendId,
    bool draft = false,
    bool keepsDraft = false,
    int? takes,
  }) async {
    await _decisions._read.future;
    final reviews = _decisions.reviews;
    // What it's the box's of: its issue, or its review's PR.
    final of = switch (_rows[pageId]) {
      final page? when page.kind == PageKind.issue && !keepsDraft =>
        reviews._issuePages._answersOn(page),
      final page? when path.trim() == reviewItselfPath && takes != null =>
        reviews._issuePages._answersOn(page),
      _ => null,
    };
    final box = of == null
        ? null
        : await reviews._issuePages._boxOf(
            of.projectId,
            of.number,
            _rows[pageId]!.kind == PageKind.issue ? element : _IssuePages.whole,
            repository: of.repository,
            takes: takes,
          );
    final noted = await _noted(
      pageId,
      version: version,
      path: path,
      element: element,
      address: address,
      words: words,
      text: text,
      images: images,
      chips: chips,
      sendId: sendId,
      draft: draft,
      box: box,
    );
    if ((_rows[pageId], noted.box) case (final page?, final box?)) {
      await reviews._issuePages._boxSent(page, box);
    }
    return noted.entry;
  }

  /// [note], which keeps the number of the draft of its issue's [box] it took
  /// ([_IssueBoxes._went]); and that number, the first's for one whose
  /// [sendId] was taken before.
  Future<({PageEntry entry, int? box})> _noted(
    int pageId, {
    required int version,
    required String path,
    required String element,
    String? address,
    QuotedWords? words,
    required String text,
    required List<ChatImage> images,
    required List<MessageChip> chips,
    String? sendId,
    required bool draft,
    required int? box,
  }) async {
    if (text.trim().isEmpty && images.isEmpty && !draft) {
      throw DecisionService._invalid('a note needs its text');
    }
    if (path.trim().isEmpty) {
      throw DecisionService._invalid('a note needs its element\'s path');
    }
    _decisions._checkImages(images);
    MessageChips.refuseCommands(chips);
    await _decisions._read.future;
    ({PageEntry entry, int? box}) before(Map<String, Object?> sent) =>
        (entry: _entryOf(sent), box: sent['box'] as int?);
    Map<String, Object?>? lines;
    if (_rows[pageId] case final page? when !page.hasFile) {
      final thread = await _threadOf(page);
      if (entrySentAs(thread, sendId) case final sent?) {
        return before(sent);
      }
      // A review's lines, which git reads, or an issue's words, which
      // GitHub gives, before the write (S600).
      lines = page.kind == PageKind.issue
          ? await _decisions.reviews._issuePages._placeFor(
              page,
              element,
              words,
              draft: draft,
            )
          : path.trim() == reviewItselfPath
          ? {
              'path': reviewItselfPath,
              if (draft)
                'again': ?await _decisions.reviews._issuePages._waitingOf(page),
            }
          : {
              ...await _decisions.reviews._linesOf(
                _undropped(page, unsent: 'note'),
                path: path,
                address: address,
              ),
              'words': ?wordsKept(words),
            };
    }
    return _decisions._write(() async {
      final page = await _pageById(pageId);
      final thread = await _threadOf(page);
      if (entrySentAs(thread, sendId) case final sent?) {
        return before(sent);
      }
      final row = _undropped(page, unsent: 'note');
      final yours = _yours(row, text, chips);
      if (row.hasFile && (version < 1 || version > row.latestVersion)) {
        throw DecisionService._notFound('${row.topic} has no v$version');
      }
      final entry = await _addWithImages(row, images, {
        'kind': 'note',
        'id': 'n${nextEntryNumber(thread)}',
        if (row.hasFile) ...{
          'version': version,
          'path': path,
          'element': element,
          if (address != null && address.isNotEmpty) 'address': address,
          'words': ?wordsKept(words),
        } else ...{
          ...?lines,
          if (draft) 'draft': true,
        },
        ...yours,
        'sendId': ?sendId,
        'box': ?box,
      });
      return (entry: entry, box: box);
    });
  }

  /// Your [text] in [note]'s thread on page [pageId], after its note, with
  /// its [images], as [this.note] takes them (S84): it opens a resolved
  /// note again, and goes to the chat's agent once. Returns the entry. Its
  /// [chips] are written as [this.note]'s are, and its [sendId] taken once
  /// as [this.note]'s is (S491).
  ///
  /// Throws [AgentException]: `notFound` for no such page, or no such
  /// note on it; `invalid` for blank [text] with no image, an image
  /// refused, a chip refused, or a page its agent dropped.
  Future<PageEntry> write(
    int pageId,
    String note,
    String text, {
    List<ChatImage> images = const [],
    List<MessageChip> chips = const [],
    String? sendId,
  }) async {
    if (text.trim().isEmpty && images.isEmpty) {
      throw DecisionService._invalid('a write needs its text');
    }
    _decisions._checkImages(images);
    MessageChips.refuseCommands(chips);
    return _decisions._write(() async {
      final page = await _pageById(pageId);
      final thread = await _threadOf(page);
      if (entrySentAs(thread, sendId) case final sent?) {
        return _entryOf(sent);
      }
      final row = _undropped(page, unsent: 'reply');
      final yours = _yours(row, text, chips);
      // A reviewer's finding's thread is its reviewer's (S131).
      if (thread.any(
        (entry) => entry['kind'] == 'finding' && entry['id'] == note,
      )) {
        throw DecisionService._invalid(
          '${row.topic}/$note is a finding of its unit\'s reviewer: its thread '
          'is read-only',
        );
      }
      final starter = _noteOf(thread, note);
      if (starter == null) {
        throw DecisionService._notFound('${row.topic} has no note $note');
      }
      return _addWithImages(row, images, {
        'kind': 'write',
        'id': 'n${nextEntryNumber(thread)}',
        'note': starter,
        ...yours,
        'sendId': ?sendId,
      });
    });
  }

  /// Your [text], your note's, write's or edit's on [row], as its thread
  /// keeps it, its [chips] with it, checked as the page's chat's agent would
  /// take them now ([DecisionService._yours]), so a page another chat takes
  /// gives them in its agent's form.
  Map<String, Object?> _yours(Page row, String text, List<MessageChip> chips) =>
      _decisions._yours(row.holder, text, chips);

  /// [entry], your note or write on [row], as the agent holding [row] now
  /// is given it ([DecisionService._asGiven]), whichever held it when you
  /// wrote it.
  Map<String, Object?> _asGiven(Page row, Map<String, Object?> entry) =>
      _decisions._asGiven(row.holder, entry);

  /// Adds [entry], your note or write, to [row]'s thread, as
  /// [_addToThread] does, with [images] kept with the page's chat's
  /// (S84), or its own while no chat holds it (S567): none stays when the
  /// thread wasn't written.
  Future<PageEntry> _addWithImages(
    Page row,
    List<ChatImage> images,
    Map<String, Object?> entry,
  ) async {
    final kept = _decisions._keepPageImages(row, images);
    try {
      return await _addToThread(row, {
        ...entry,
        if (kept.isNotEmpty) 'images': kept,
      });
    } on FileSystemException {
      _decisions._dropPageImages(row, kept);
      rethrow;
    }
  }

  /// Clears page [pageId]'s mark for a reply you haven't seen, and with
  /// [version], the version you looked at (Seen), keeps the newest you
  /// have on its row, for every device, never moved back. With [upTo], the
  /// number of the latest entry of its threads the app had drawn, 0 for none,
  /// its agent's word that came since keeps the mark (S830).
  ///
  /// Throws [AgentException] `notFound` for no such page, or a [version]
  /// it doesn't have.
  Future<void> seen(
    int pageId, {
    int? version,
    int? upTo,
  }) => _decisions._write(() async {
    final row = await _pageById(pageId);
    if (version != null && (version < 1 || version > row.latestVersion)) {
      throw DecisionService._notFound('${row.topic} has no v$version');
    }
    final seenVersion = version != null && version > row.seenVersion
        ? version
        : row.seenVersion;
    final replyUnseen =
        row.replyUnseen &&
        upTo != null &&
        (await _threadOf(row)).any(
          (entry) =>
              (entry['kind'] == 'agentNote' || _agentSaid(entry)) &&
              entryNumberOf(entry['id']) > upTo,
        );
    if (row.replyUnseen != replyUnseen || seenVersion != row.seenVersion) {
      await _update(
        row.copyWith(replyUnseen: replyUnseen, seenVersion: seenVersion),
        (t) => [t.replyUnseen, t.seenVersion],
      );
    }
  });

  /// Reads the replies in [note]'s thread on page [pageId], as the app
  /// does once that note's card shows whole: an entry of the thread up to
  /// its latest reply, or to [upTo], the number of the latest the app had
  /// drawn, which leaves one that came since unread (S830); every device's
  /// [get] streams take it. Nothing is written while none of them is unread,
  /// or for a read that comes after a later one. The page's own mark stays
  /// for [seen].
  ///
  /// Throws [AgentException] `notFound` for no such page, or no such note
  /// on it.
  Future<void> read(
    int pageId,
    String note, {
    int? upTo,
  }) => _decisions._write(() async {
    final row = await _pageById(pageId);
    final thread = await _threadOf(row);
    final starter = _noteOf(thread, note);
    if (starter == null) {
      throw DecisionService._notFound('${row.topic} has no note $note');
    }
    if (!_unreadIn(thread, row).contains(starter)) return;
    final last = _lastReplyIn(thread, starter);
    final to = upTo == null ? last : math.min(upTo, last);
    final read = thread.fold(
      0,
      (most, entry) => entry['kind'] == 'read' && entry['note'] == starter
          ? math.max(most, entry['upTo'] as int? ?? 0)
          : most,
    );
    if (to <= read) return;
    await _addToThread(row, {'kind': 'read', 'note': starter, 'upTo': to});
  });

  /// Sets how your notes on page [pageId] and its questions reach its
  /// agent, as the notes' switch does (S81): [notes] together keeps each
  /// until you send them ([sendNotes]); at once sends what waits, and each
  /// from then on as you write it. Every device's [watch] takes the row.
  /// Nothing changes when the page takes [notes] already.
  ///
  /// Throws [AgentException]: `notFound` for no such page; `invalid` for
  /// [PageNotes.unknown].
  Future<void> setNotes(int pageId, PageNotes notes) async {
    if (notes == PageNotes.unknown) {
      throw DecisionService._invalid(
        'a page\'s notes go together or at once',
      );
    }
    await _decisions._write(() async {
      final row = await _pageById(pageId);
      if (row.notes == notes) return;
      final letGo = await _letGo(row, notes: notes);
      if (letGo) _yoursCameFor(row);
    });
  }

  /// Keeps [line] as what goes after your notes on page [pageId], a review's
  /// or an issue's, as they go to an agent with an ask, in the place of the
  /// server's own ([_ReviewGives.changesLine]; A675): none goes once it's
  /// empty, and the server's own words are none of yours. It stays with the
  /// page, whatever goes, and every device's [watch] takes the row. Nothing
  /// changes when it holds [line] already.
  ///
  /// Throws [AgentException]: `notFound` for no such page; `invalid` for a
  /// file's page, whose notes go with no ask.
  Future<void> setNotesLine(int pageId, String line) =>
      _decisions._write(() async {
        final row = await _pageById(pageId);
        if (row.hasFile) {
          throw DecisionService._invalid(
            '${row.topic} is a file\'s page: its notes go with no ask',
          );
        }
        final kept = line == _ReviewGives.changesLine ? null : line;
        if (row.notesLineKept == kept) return;
        await _update(
          row.copyWith(notesLineKept: kept),
          (t) => [t.notesLineKept],
        );
      });

  /// Sends what waits of your notes on page [pageId], as Send notes does
  /// (S81): each of your notes and writes on it, and your notes on its
  /// questions, that wait reach its agent, in one watch line, a line each,
  /// in the order you wrote them, a review's notes on itself first
  /// ([DecisionService._inGivenOrder]), and its chat shows them in that
  /// order. Nothing changes when none waits.
  ///
  /// Throws [AgentException] `notFound` for no such page.
  Future<void> sendNotes(int pageId) => _decisions._write(() async {
    final row = await _pageById(pageId);
    if (row.notes != PageNotes.together) return;
    if (await _letGo(row)) _yoursCameFor(row);
  });

  /// Deletes [note], a note or a write of yours on page [pageId], as `n3`,
  /// while it waits to be sent (S81): an entry of its thread, which every
  /// device's [get] streams take. A note's writes go with it. Neither ever
  /// reaches its agent, nor its chat, which a waiting note's line reaches
  /// only once it's sent. The images of what goes go too (S84).
  ///
  /// Throws [AgentException]: `notFound` for no such page, or no such note
  /// or write of yours on it; `invalid` for one that doesn't wait.
  Future<void> delete(int pageId, String note) => _decisions._write(() async {
    final row = await _pageById(pageId);
    final thread = await _threadOf(row);
    final gone = deletedIn(thread);
    final yours = thread
        .where(
          (entry) =>
              entry['id'] == note &&
              (entry['kind'] == 'note' || entry['kind'] == 'write') &&
              !gone.contains(note),
        )
        .firstOrNull;
    if (yours == null) {
      throw DecisionService._notFound('${row.topic} has no note $note');
    }
    if (!_waits(row, entryNumberOf(note))) {
      throw refusal(
        AgentErrorKind.invalid,
        '${row.topic}/$note went to its agent: only one that waits is deleted',
        says: DecisionService._sentUndeletable,
      );
    }
    await _deleteFrom(
      row,
      note,
      of: yours['kind'] == 'note' ? note : '${yours['note']}',
    );
  });

  /// Deletes [note], a note or a write of yours in the thread of note [of],
  /// from [row]'s thread, with what hangs on it: its writes and its images
  /// (S84).
  Future<void> _deleteFrom(Page row, String note, {required String of}) async {
    final gone = deletedIn(await _threadOf(row));
    await _addToThread(row, {'kind': 'delete', 'note': of, 'deletes': note});
    final after = await _threadOf(row);
    final goneNow = deletedIn(after).difference(gone);
    _decisions._dropPageImages(row, [
      for (final entry in after)
        if (goneNow.contains(entry['id'])) ...DecisionService._imagesIn(entry),
    ]);
    _lastYours[row.id!] = latestOfYours(after, givesNothing: _givesNothing);
  }

  /// Edits [note], a note or a write of yours on page [pageId], as `n3`,
  /// while it waits to be sent (S136): [text], [images] and [chips] in
  /// place of its words, images and picks, as [this.note] takes them
  /// (S230), an entry of its note's thread that every device's [get]
  /// streams take. Its agent and its chat get it as edited once it's sent,
  /// never its earlier words; its earlier images go (S84). Returns the
  /// entry.
  ///
  /// With [sendId], the app's id for it, it's taken once (S497): an edit
  /// of an id taken before changes nothing, and is answered with the edit
  /// that one made, though its note went or was edited again since
  /// ([entrySentAs]).
  ///
  /// Throws [AgentException]: `notFound` for no such page, or no such note
  /// or write of yours on it; `invalid` for blank [text] with no image, an
  /// image refused, a chip refused, or one that doesn't wait.
  Future<PageEntry> edit(
    int pageId,
    String note,
    String text, {
    List<ChatImage> images = const [],
    List<MessageChip> chips = const [],
    String? sendId,
  }) async {
    if (text.trim().isEmpty && images.isEmpty) {
      throw DecisionService._invalid('an edit needs its text');
    }
    _decisions._checkImages(images);
    MessageChips.refuseCommands(chips);
    return _decisions._write(() async {
      final row = await _pageById(pageId);
      final thread = await _threadOf(row);
      if (entrySentAs(thread, sendId) case final sent?) {
        return _entryOf(sent);
      }
      final gone = deletedIn(thread);
      final yours = thread
          .where(
            (entry) =>
                entry['id'] == note &&
                (entry['kind'] == 'note' || entry['kind'] == 'write') &&
                !gone.contains(note),
          )
          .firstOrNull;
      if (yours == null) {
        throw DecisionService._notFound('${row.topic} has no note $note');
      }
      if (!_waits(row, entryNumberOf(note))) {
        throw refusal(
          AgentErrorKind.invalid,
          '${row.topic}/$note went to its agent: only one that waits is '
          'edited',
          says: DecisionService._sentUneditable,
        );
      }
      final added = await _addWithImages(row, images, {
        'kind': 'edit',
        'note': yours['kind'] == 'note' ? note : yours['note'],
        'edits': note,
        ..._yours(row, text, chips),
        'sendId': ?sendId,
      });
      final kept = added.images ?? const <String>[];
      _decisions._dropPageImages(row, [
        for (final id in DecisionService._imagesIn(yours))
          if (!kept.contains(id)) id,
      ]);
      return added;
    });
  }

  /// Lets go of what waits of your notes on [row] and its questions, with
  /// [notes], their new way, when given, in one pass (S494). On a page
  /// whose notes went together, each thread that holds some is read at
  /// once, before anything moves, so one that can't be read fails the Send
  /// with nothing sent. Then one transaction sends them: its sentUpTo and
  /// each question's moved to the latest of yours, and each closed question
  /// a note of yours among them reopened open again (A383). Then a send
  /// entry in each of those threads at this time, its record of that, the
  /// files written beside each other at once, so their flushes share the
  /// disk's ([DecisionService._sendEntryIn]). Then every device is told of the
  /// rows back to back ([_kept], [DecisionService._keptAll]), so whom they
  /// wait on and what waits to be sent move in one step, and of the
  /// entries; then their lines in the chat at it, the page's and its
  /// questions' together at their places in the order its agent is given
  /// them, which each send entry keeps for the chat opened again
  /// ([DecisionService._placesOf], [DecisionService._inChatOrder]).
  /// Returns whether any waited.
  Future<bool> _letGo(Page row, {PageNotes? notes}) async {
    // A review no chat holds lets nothing go (S567): your notes wait for
    // the chat it's given to, which takes them with its ask.
    final chatId = row.holder;
    if (chatId == null) {
      if (notes != null && notes != row.notes) {
        await _update(row.copyWith(notes: notes), (t) => [t.notes]);
      }
      return false;
    }
    final together = row.notes == PageNotes.together;
    final last = _lastYours[row.id] ?? 0;
    final from = row.sentUpTo > row.watchedUpTo
        ? row.sentUpTo
        : row.watchedUpTo;
    final questions = [
      for (final question in _questionsOf(row))
        if ((_decisions._lastNoted[question.id] ?? 0) > question.sentUpTo)
          question,
    ];
    final sendsPage = together && last > from;
    final sending = [
      if (together)
        for (final question in questions)
          if (_decisions._lastNoted[question.id]! >
              DecisionService._sentFrom(question))
            question,
    ];
    final read = await Future.wait([
      if (sendsPage) _threadOf(row),
      for (final question in sending) _decisions._threadOf(question),
    ]);
    final pageThread = sendsPage ? read.first : null;
    final threads = {
      for (final (index, question) in sending.indexed)
        question.id!: read[sendsPage ? index + 1 : index],
    };
    final pageBatch = pageThread == null
        ? const <_Yours>[]
        : _itselfFirst(
            row,
            _yoursIn(
              row,
              pageThread,
              (number) => number > from && number <= last,
            ),
          );
    final batches = {
      for (final question in sending)
        question.id!: _decisions._yoursIn(
          question,
          threads[question.id]!,
          (number) =>
              number > DecisionService._sentFrom(question) &&
              number <= _decisions._lastNoted[question.id]!,
        ),
    };
    final places = DecisionService._placesOf([
      ...pageBatch,
      for (final question in sending) ...batches[question.id]!,
    ]);
    // A closed question your note reopened while it waited reopens as it's
    // sent (A383): nothing of it waits once this send is in.
    final reopened = {
      for (final question in sending)
        if (DecisionService._isClosed(question) &&
            DecisionService._closingIn(
                  threads[question.id]!,
                  (number) => false,
                ) ==
                _Closing.reopen)
          question.id!,
    };
    final moves = last > row.sentUpTo || notes != null;
    if (!moves && questions.isEmpty) return false;
    final (page, moved) = await _decisions.withSession(
      (session) => session.db.transaction(
        (transaction) async => (
          moves
              ? await Page.db.updateRow(
                  session,
                  row.copyWith(
                    notes: notes ?? row.notes,
                    sentUpTo: last > row.sentUpTo ? last : row.sentUpTo,
                  ),
                  columns: (t) => [t.notes, t.sentUpTo],
                  transaction: transaction,
                )
              : null,
          questions.isEmpty
              ? const <Decision>[]
              : await Decision.db.update(
                  session,
                  [
                    for (final question in questions)
                      question.copyWith(
                        sentUpTo: _decisions._lastNoted[question.id],
                        state: reopened.contains(question.id)
                            ? DecisionState.waiting
                            : question.state,
                      ),
                  ],
                  columns: (t) => [t.sentUpTo, t.state],
                  transaction: transaction,
                ),
        ),
      ),
    );
    final at = _decisions._now().toUtc();
    final kept = await Future.wait([
      if (sendsPage)
        _decisions._sendEntryIn(
          _threadFileOf(row),
          'page ${row.topic}',
          from,
          last,
          at,
          DecisionService._placesIn(pageBatch, places),
        ),
      for (final question in sending)
        _decisions._sendEntryIn(
          _decisions._threadFileOf(question),
          DecisionService._idOf(question),
          DecisionService._sentFrom(question),
          _decisions._lastNoted[question.id]!,
          at,
          DecisionService._placesIn(batches[question.id]!, places),
        ),
    ]);
    final pageSend = sendsPage ? kept.first : null;
    final sends = {
      for (final (index, question) in sending.indexed)
        question.id!: kept[sendsPage ? index + 1 : index],
    };
    final summedPage = page == null ? null : await _summed(page);
    final summed = [
      for (final question in moved)
        await _decisions._summed(
          question,
          thread: switch (threads[question.id]) {
            final thread? => [...thread, ?sends[question.id]],
            null => null,
          },
        ),
    ];
    if (summedPage != null) _kept(summedPage);
    await _decisions._keptAll(summed);
    if (summedPage != null && summed.isEmpty) _decisions._answers.moved();
    if (pageSend != null) {
      await _toldAdded(row, [pageSend], thread: [...pageThread!, pageSend]);
    }
    for (final question in sending) {
      if (sends[question.id] case final send?) {
        _decisions._toldAdded(question, send);
      }
    }
    final lines = DecisionService._inChatOrder([
      for (final yours in pageBatch)
        if (_lineOf(row, _entryOf(yours.entry), at: at) case final line?)
          (chatId: chatId, line: line, place: places[yours.id]),
      for (final question in sending)
        for (final yours in batches[question.id]!)
          if (DecisionService._lineOf(
                question,
                DecisionService._entryOf(yours.entry),
                at: at,
              )
              case final line?)
            (chatId: question.chatId, line: line, place: places[yours.id]),
    ], (told) => (line: told.line, place: told.place));
    for (final (:chatId, :line, place: _) in lines) {
      _tellChat(row, line, into: chatId);
    }
    return sendsPage || sending.isNotEmpty;
  }

  /// How far [row]'s agent was given your notes and writes on it: while its
  /// notes go together, or no chat holds it, as an issue no agent works on
  /// (S591), each waits for Send notes.
  GivenYours _givenOf(Page row) => GivenYours(
    latest: _lastYours[row.id] ?? 0,
    given: row.watchedUpTo,
    sent: () => row.notes == PageNotes.together || row.holder == null
        ? row.sentUpTo
        : null,
  );

  /// Keeps that yours numbered [wentIn] on [row] went into its agent, with
  /// the [drafts] under them, each in place of the one kept of its thread
  /// (S979).
  Future<void> _wentIn(
    Page row,
    Iterable<int> wentIn, [
    List<DraftGiven> drafts = const [],
  ]) async {
    final last = _givenOf(row).movedBy(wentIn);
    if (last == null && drafts.isEmpty) return;
    final threads = {for (final draft in drafts) draft.note};
    await _update(
      row.copyWith(
        watchedUpTo: last ?? row.watchedUpTo,
        draftsGiven: drafts.isEmpty
            ? row.draftsGiven
            : [
                for (final before in row.draftsGiven ?? const <DraftGiven>[])
                  if (before.chatId == row.holder &&
                      !threads.contains(before.note))
                    before,
                ...drafts,
              ],
      ),
      (t) => [t.watchedUpTo, t.draftsGiven],
    );
  }

  /// Puts back how far [row]'s agent was given yours to where it stood
  /// [before] a give that's undone, so that yours are owed again to the next
  /// chat: the one way the mark goes back.
  Future<void> _owedAgain(Page row, int? before) async {
    if (_givenOf(row).backTo(before) case final given?) {
      await _update(row.copyWith(watchedUpTo: given), (t) => [t.watchedUpTo]);
    }
  }

  /// Whether your note or write numbered [number] on [row] waits to be
  /// sent.
  bool _waits(Page row, int number) => _givenOf(row).waits(number);

  /// Whether your note numbered [number] on decision [question] waits to
  /// be sent.
  bool _questionWaits(Decision question, int number) =>
      _decisions._givenOf(question).waits(number);

  /// Whether [question] is a page's question whose notes go together.
  bool _isQuestionWithNotesTogether(Decision question) =>
      DecisionService.isOnPage(question) &&
      _pageOf(question.projectId, question.topic)?.notes == PageNotes.together;

  /// The page of [topic] in place [place] ([ChatPlace.place]), as a land
  /// reads it (S373; checks.md, check 4): its file, and the ids of its
  /// questions, pinned to it ([DecisionService.isOnPage]), settled or
  /// built, as `misses/p1`, none of a decision of its topic alone; null
  /// for no page there, a review, or one its agent dropped (S83).
  ({String file, Set<String> settled})? settledOf(int place, String topic) {
    final row = _pageOf(place, topic);
    if (row == null || row.droppedAt != null || row.kind != PageKind.file) {
      return null;
    }
    return (
      file: row.file,
      settled: {
        for (final question in _questionsOf(row))
          if (question.kind != DecisionKind.check &&
              (question.state == DecisionState.settled ||
                  question.state == DecisionState.built))
            '${question.topic}/${question.code}',
      },
    );
  }

  /// The page of [topic] in project [projectId]; null for none.
  Page? _pageOf(int projectId, String topic) =>
      _rows.on(projectId, topic).firstOrNull;

  /// [caller]'s project's page of [topic], which the caller's chat holds:
  /// none holds a page its agent dropped (S83).
  Page _heldBy(_Caller caller, String topic) {
    final row = _pageOf(caller.place, topic);
    if (row == null) {
      throw DecisionService._notFound('no page on $topic in your project');
    }
    _undropped(row);
    if (row.chatId != caller.chatId) {
      throw DecisionService._invalid(
        '$topic\'s page is another chat\'s: `ruddr page open` it to take it',
      );
    }
    return row;
  }

  /// [row], while its agent hasn't dropped it (S83): a dropped page takes
  /// no notes, publish or replies. What you meant for its agent, your
  /// [unsent] note or reply, is refused as not sent.
  static Page _undropped(Page row, {String? unsent}) {
    if (row.droppedAt != null) {
      throw refusal(
        AgentErrorKind.invalid,
        '${row.topic}\'s page was dropped',
        says: [
          'Its agent closed this page.',
          if (unsent != null) "Your $unsent wasn't sent.",
        ].join(' '),
      );
    }
    return row;
  }

  /// The bytes of image [imageId] of a note on page [pageId] (S567),
  /// wherever they're kept ([imagesOf]).
  ///
  /// Throws [AgentException] `notFound` for no such page, or no such
  /// image there.
  Future<ByteData> image(int pageId, String imageId) async {
    final folder = await imagesOf(pageId);
    final store = _decisions.images;
    if (store == null) {
      throw DecisionService._notFound('no image $imageId on page $pageId');
    }
    return store.readIn(folder, imageId);
  }

  /// Where the images of the notes on page [pageId] are kept: with the chat
  /// that holds it, or in its own folder while none does
  /// ([DecisionService._imagesFolderOf]), so the app reads a picture the
  /// same way as its review is given (S567).
  ///
  /// Throws [AgentException] `notFound` for no such page.
  Future<ImageFolder> imagesOf(int pageId) async =>
      DecisionService._imagesFolderOf(await _pageById(pageId));

  /// Page [pageId]'s row, once the rows kept were read.
  Future<Page> _pageById(int pageId) async {
    await _decisions._read.future;
    final row = _rows[pageId];
    if (row == null) throw DecisionService._notFound('no page $pageId');
    return row;
  }

  /// [page]'s questions, in the order they were opened: the decisions of
  /// its project and topic pinned to it, found among that topic's alone.
  List<Decision> _questionsOf(Page page) => [
    for (final question in _decisions._rows.on(page.projectId, page.topic))
      if (DecisionService.isOnPage(question)) question,
  ];

  /// The topic and the id of [note], a note's full id, as `decisions/n3`.
  static (String, String) _fullIdOf(String note) {
    final match = _noteId.firstMatch(note);
    if (match == null) {
      throw DecisionService._invalid(
        '"$note" is no note\'s id: one is <topic>/n<N>, as decisions/n3',
      );
    }
    return (match.group(1)!, match.group(2)!);
  }

  /// [id] without its topic, when it is [topic]'s full id, as `n3` for
  /// `decisions/n3`.
  static String _bareId(String topic, String id) =>
      id.startsWith('$topic/') ? id.substring(topic.length + 1) : id;

  /// The id of the note whose thread holds the entry [id] of [thread]: the
  /// note's own, its agent's own note's (S333), a write's or a reply's;
  /// null for none, or one you deleted or whose note you deleted (S81).
  static String? _noteOf(List<Map<String, Object?>> thread, String id) {
    final gone = deletedIn(thread);
    for (final entry in thread) {
      if (entry['id'] != id) continue;
      final note = switch (entry['kind']) {
        'note' || 'agentNote' => id,
        'write' || 'reply' || 'draft' => entry['note'] as String?,
        _ => null,
      };
      return gone.contains(id) || gone.contains(note) ? null : note;
    }
    return null;
  }

  /// Whether [note]'s thread is open: words of yours in it, its note or a
  /// write, or its agent's own note that starts it (S333), came after the
  /// last its resolves and the versions answering it closed it up to
  /// ([standsIn]).
  static bool _isOpen(List<Map<String, Object?>> thread, String note) =>
      standsIn(thread)[note]?.open ?? false;

  /// The number of your latest words in [note]'s thread, its note or a
  /// write, as 5 for n5, those [counts] takes alone when given; 0 for none. A
  /// write you deleted counts for nothing.
  static int _lastYoursOn(
    List<Map<String, Object?>> thread,
    String note, {
    bool Function(Map<String, Object?> entry)? counts,
  }) {
    final gone = deletedIn(thread);
    var yours = 0;
    for (final entry in thread) {
      if (gone.contains(entry['id'])) continue;
      final kind = entry['kind'];
      final number = entryNumberOf(entry['id']);
      if (counts != null && !counts(entry)) continue;
      if (((kind == 'note' && entry['id'] == note) ||
              (kind == 'write' && entry['note'] == note)) &&
          number > yours) {
        yours = number;
      }
    }
    return yours;
  }

  /// The number of its agent's own note that starts [note]'s thread in
  /// [thread] (S333), as 5 for n5; 0 for a thread one of yours starts.
  static int _agentsOwnIn(List<Map<String, Object?>> thread, String note) {
    for (final entry in thread) {
      if (entry case {
        'kind': 'agentNote',
        'id': final String id,
      } when id == note) {
        return entryNumberOf(id);
      }
    }
    return 0;
  }

  /// [note]'s thread, on the caller's page, as `ruddr note show` prints it
  /// (S979; [_NoteReads.show]).
  Future<String> showNote(String token, String note) =>
      _reads.show(token, note);

  /// The threads of the caller's page on [topic], as `ruddr note ls` prints
  /// them (S979; [_NoteReads.list]).
  Future<String> listNotes(String token, String topic) =>
      _reads.list(token, topic);

  /// Your notes on [row] that wait for its agent's answer, by id, in
  /// [thread]'s order (S83): open ([_isOpen]), with your latest words in
  /// it its agent was given, those that wait to be sent (S81) and those
  /// that give it nothing ([_givesNothing]) aside, after its last reply
  /// there ([_lastReplyIn]).
  List<String> _awaitingIn(
    Page row,
    List<Map<String, Object?>> thread,
  ) => [
    for (final entry in thread)
      if (entry case {'kind': 'note' || 'agentNote', 'id': final String note}
          when _isOpen(thread, note) &&
              _lastYoursOn(
                    thread,
                    note,
                    counts: (entry) =>
                        !_waits(row, entryNumberOf(entry['id'])) &&
                        !_givesNothing(entry),
                  ) >
                  _lastReplyIn(thread, note))
        note,
  ];

  /// When [thread]'s page was dropped, its last drop, or a review's close
  /// that dropped it, with no words of yours on it (S291; [_closeReview]),
  /// while no coming back followed it (S83); else null.
  static DateTime? _droppedIn(List<Map<String, Object?>> thread) {
    final last = thread
        .where(
          (entry) =>
              entry['kind'] == 'drop' ||
              entry['kind'] == 'back' ||
              entry['kind'] == 'close',
        )
        .lastOrNull;
    return switch (last) {
      {'kind': 'drop', 'at': final String at} ||
      {
        'kind': 'close',
        'dropped': true,
        'at': final String at,
      } => DateTime.parse(at),
      _ => null,
    };
  }

  /// Your notes on [row] with words of yours that wait to be sent, by id,
  /// in [thread]'s order (S83): on a page whose notes go together, the
  /// note, or a write in its thread, that came after the last Send notes
  /// ([_waits]), those you deleted and those that give its agent nothing
  /// ([_givesNothing]) aside.
  List<String> _unsentIn(
    Page row,
    List<Map<String, Object?>> thread,
  ) {
    final gone = deletedIn(thread);
    return [
      for (final entry in thread)
        if (entry
            case {
              'kind': 'note' || 'agentNote',
              'id': final String note,
            }
            when !gone.contains(note) &&
                _lastYoursOn(
                      thread,
                      note,
                      counts: (entry) =>
                          _waits(row, entryNumberOf(entry['id'])) &&
                          !_givesNothing(entry),
                    ) >
                    0)
          note,
    ];
  }

  /// The notes of [row]'s [thread] with a reply you haven't read, by id,
  /// in its order: a reply in its thread after the reply its last read
  /// reached, and after the row's [Page.notesReadUpTo]. Your write in it
  /// answers its agent's words before it, so it reads them, and your resolve of a
  /// note reads it as far as its agent's words before it, its replies or
  /// its own note, as opening its card would have (L338): it waits on you
  /// again only for a reply after it.
  static List<String> _unreadIn(List<Map<String, Object?>> thread, Page row) {
    final gone = deletedIn(thread);
    final notes = <String>[];
    final lastReply = <String, int>{};
    final readUpTo = <String, int>{};
    for (final entry in thread) {
      switch (entry) {
        case {'kind': 'note', 'id': final String note}
            when !gone.contains(note):
          notes.add(note);
        // Its agent's own note (S333) is its word you haven't read, as a
        // reply is.
        case {'kind': 'agentNote', 'id': final String note}:
          notes.add(note);
          lastReply[note] = entryNumberOf(note);
        case {'kind': 'reply' || 'draft', 'note': final String note}
            when _agentSaid(entry):
          final number = entryNumberOf(entry['id']);
          if (number > (lastReply[note] ?? 0)) lastReply[note] = number;
        case {'kind': 'read', 'note': final String note}:
          final upTo = entry['upTo'] as int? ?? 0;
          if (upTo > (readUpTo[note] ?? 0)) readUpTo[note] = upTo;
        case {'kind': 'write', 'note': final String note} ||
            {'kind': 'resolve', 'note': final String note, 'yours': true}:
          final upTo = lastReply[note] ?? 0;
          if (upTo > (readUpTo[note] ?? 0)) readUpTo[note] = upTo;
      }
    }
    final before = row.notesReadUpTo ?? 0;
    return [
      for (final note in notes)
        if ((lastReply[note] ?? 0) > before &&
            (lastReply[note] ?? 0) > (readUpTo[note] ?? 0))
          note,
    ];
  }

  /// The notes of [row]'s [thread] whose agent answered words of yours
  /// there, and you haven't read that answer (S356; threads.md, *A reply to
  /// your note says where it is*): of those with a reply you haven't read
  /// ([_unreadIn]), each with a note or a write of yours before its
  /// agent's latest words there ([_lastReplyIn]), those you deleted and
  /// those that give it nothing ([_givesNothing]) aside; in the thread's
  /// order, each with when those words came and the path its note keeps.
  static List<_Answer> _answeredIn(
    List<Map<String, Object?>> thread,
    Page row,
  ) {
    final paths = {
      for (final entry in thread)
        if (entry case {'kind': 'note' || 'agentNote', 'id': final String id})
          id: entry['path'] as String?,
    };
    return [
      for (final note in _unreadIn(thread, row))
        if ((
              _lastReplyIn(thread, note),
              ReviewService._answeredAt(thread, note),
            )
            case (final last, final at?)
            when _lastYoursOn(
                  thread,
                  note,
                  counts: (entry) =>
                      entryNumberOf(entry['id']) < last &&
                      !_givesNothing(entry),
                ) >
                0)
          (note: note, at: at, path: paths[note]),
    ];
  }

  /// The number of the latest reply in [note]'s thread, as 5 for n5, its
  /// agent's draft for GitHub one too (S258), and its own note that starts
  /// it (S333); 0 for none.
  static int _lastReplyIn(List<Map<String, Object?>> thread, String note) =>
      thread.fold(0, (last, entry) {
        final said =
            (entry['kind'] == 'agentNote' && entry['id'] == note) ||
            (_agentSaid(entry) && entry['note'] == note);
        if (!said) return last;
        final number = entryNumberOf(entry['id']);
        return number > last ? number : last;
      });

  /// Whether [entry] is its agent's word in a note's thread: a reply, or a
  /// draft for GitHub it wrote as Draft comment asked (S258), never your
  /// edit of one, nor the draft you made of its reply (S304;
  /// [_PullGitHub.makeDraft]), nor one your Undo put back (S709;
  /// [_Unposted.restore]), which said nothing new.
  static bool _agentSaid(Map<String, Object?> entry) =>
      entry['kind'] == 'reply' ||
      (entry['kind'] == 'draft' &&
          entry['yours'] != true &&
          entry['answer'] == null &&
          entry['restores'] == null);

  /// The chat whose agent wrote [entry], a reply or a draft of [row]'s
  /// [thread]: the one it names, else, as one from before S709 names none,
  /// the chat that held the page then, which the next move left; null for
  /// one no chat holds now.
  static int? _writerOf(
    Page row,
    List<Map<String, Object?>> thread,
    Map<String, Object?> entry,
  ) {
    if (entry['byChatId'] case final int by) return by;
    for (final after in thread.skip(thread.indexOf(entry) + 1)) {
      if (after case {'kind': 'move', 'fromChatId': final int from}) {
        return from;
      }
    }
    return row.holder;
  }

  /// Whether [entry], your note or write, holds nothing for its agent: no
  /// words, no image and no draft asked, as the note Resolve begins in a
  /// thread of GitHub's that holds none of yours (S304;
  /// [_PullGitHub.resolveHere]). Its agent is never given it, Send notes
  /// never sends it, and its chat has no line of it.
  static bool _givesNothing(Map<String, Object?> entry) =>
      (entry['kind'] == 'note' || entry['kind'] == 'write') &&
      '${entry['text'] ?? ''}'.isEmpty &&
      DecisionService._imagesIn(entry).isEmpty &&
      entry['draft'] != true;

  /// [entry], your note or write in [thread], as its agent is given it: a
  /// write in the thread of a note it was never given ([_givesNothing];
  /// S304) as that note, with the write's id, words and ask, so that its
  /// line names what it's on, as a note's does.
  static Map<String, Object?> _givenAs(
    List<Map<String, Object?>> thread,
    Map<String, Object?> entry,
  ) {
    if (entry case {'kind': 'write', 'note': final String note}) {
      for (final starter in thread) {
        if (starter case {
          'kind': 'note',
          'id': final String id,
        } when id == note && _givesNothing(starter)) {
          return {...starter, ...entry, 'kind': 'note'};
        }
      }
    }
    return entry;
  }

  /// Whether chat [chatId]'s agent is owed one of your notes or writes on
  /// the pages it holds: one that doesn't wait to be sent (S81).
  bool _owes(int chatId) =>
      _rows.inChat(chatId).any((row) => _givenOf(row).owesAny);

  /// Your notes and writes on the pages chat [chatId] holds that its agent
  /// wasn't given, and that don't wait to be sent (S81): each with where it
  /// stands among all of yours ([DecisionService._standOf]), its line, as
  /// a watch prints it before its images, and their paths (S84), in its
  /// thread's order, the draft for GitHub you edited there under them
  /// (S979; [_NoteReads.under]);
  /// and by page, the latest of them, and those drafts. One that gives its
  /// agent nothing ([_givesNothing]) has no line. Only the threads of pages whose
  /// latest of yours is past what their agent was given are read ([_lastYours];
  /// S491), as [DecisionService._owedTo]'s, and with [before], those before then
  /// alone ([DecisionService._owesBefore]).
  Future<
    ({
      List<OwedOfYours> lines,
      Map<int, int> upTo,
      Map<int, List<DraftGiven>> drafts,
    })
  >
  _owedTo(int chatId, {required DateTime? before}) async {
    final lines = <OwedOfYours>[];
    final upTo = <int, int>{};
    final drafts = <int, List<DraftGiven>>{};
    for (final row in _rows.inChat(chatId)) {
      final given = _givenOf(row);
      if (!given.owesAny) continue;
      final thread = await _threadOf(row);
      final owes = _yoursIn(
        row,
        thread,
        DecisionService._owesBefore(
          given,
          _decisions._sendsOf(_threadFileOf(row), thread),
          thread,
          before,
        ),
      );
      final under = await _reads.under(row, thread, owes);
      for (final yours in owes) {
        final (:line, :below) = _lineWith(row, thread, yours, under);
        lines.add((
          stand: yours.stand,
          line: line,
          paths: _decisions._pagePathsOf(row, yours.entry),
          then: null,
          below: below,
        ));
      }
      if (given.movedBy(DecisionService._numbersOf(owes)) case final last?) {
        upTo[row.id!] = last;
      }
      if (under.goes.isNotEmpty) drafts[row.id!] = _reads.givenOf(row, under);
    }
    return (lines: lines, upTo: upTo, drafts: drafts);
  }

  /// The line of [yours], one of [row]'s [thread], as its agent is given it,
  /// and what stands below it: the draft that goes in [under] it, if any, but
  /// where it's a Draft reply, which quotes the one that waits itself (S979).
  ({String line, String? below}) _lineWith(
    Page row,
    List<Map<String, Object?>> thread,
    _Yours yours,
    _Under under,
  ) {
    final entry = _asGiven(row, _givenAs(thread, yours.entry));
    final quoted = switch (under.waiting) {
      final waiting? when _IssuePages._quotes(entry, waiting) => waiting,
      _ => null,
    };
    final goes = under.goes[yours.entry['id']];
    return (
      line: _watchedLineOf(row, entry, quoted: quoted),
      below: goes == null || quoted != null ? null : _reads.belowOf(row, goes),
    );
  }

  /// Your notes and writes on [row] no agent was given yet, waiting or
  /// not, as a give takes them with its ask (S567): their lines as a watch
  /// prints them, each with its images' paths where [row] keeps them, a
  /// review's notes on itself first ([_itselfFirst]), and the draft for GitHub
  /// you edited there under them (S979); and their numbers, and those drafts,
  /// for the give to keep once they went in ([_wentIn]).
  Future<({List<String> lines, List<int> wentIn, List<DraftGiven> drafts})>
  _toGive(Page row) async {
    final thread = await _threadOf(row);
    final given = _givenOf(row);
    final gives = _itselfFirst(row, _yoursIn(row, thread, given.isNew));
    final under = await _reads.under(row, thread, gives);
    final lines = <String>[];
    var first = 1;
    for (final yours in gives) {
      final paths = _decisions._pagePathsOf(row, yours.entry);
      final (:line, :below) = _lineWith(row, thread, yours, under);
      lines.add(ChatImages.watchLineWith(line, paths, first, below: below));
      first += paths.length;
    }
    return (
      lines: lines,
      wentIn: DecisionService._numbersOf(gives),
      drafts: _reads.givenOf(row, under),
    );
  }

  /// Your notes and writes on [row] its [thread] holds whose numbers
  /// [owes] names, none deleted, nor one that gives its agent nothing
  /// ([_givesNothing]), in its thread's order, each as a batch of yours is
  /// ordered by ([DecisionService._inGivenOrder]): its agent's message's
  /// ([_owedTo]) and a Send's ([_letGo]).
  List<_Yours> _yoursIn(
    Page row,
    List<Map<String, Object?>> thread,
    bool Function(int number) owes,
  ) {
    final gone = deletedIn(thread);
    final sends = _decisions._sendsOf(_threadFileOf(row), thread);
    final yours = <_Yours>[];
    for (final entry in thread) {
      if ((entry['kind'] != 'note' && entry['kind'] != 'write') ||
          !owes(entryNumberOf(entry['id'])) ||
          gone.contains(entry['id']) ||
          _givesNothing(entry)) {
        continue;
      }
      final id = 'page:${row.id}:${entry['id']}';
      yours.add((
        id: id,
        stand: DecisionService._standOf(
          sends,
          entry,
          _decisions._takenOrder[id] ?? 0,
        ),
        entry: entry,
      ));
    }
    return yours;
  }

  /// [batch], what one Send of [row]'s lets go of, or one give takes, in its
  /// thread's order, with a review's notes on itself first (S206: its agent
  /// reads what's on the review before what's on its lines): where the first of
  /// them all stands, and before it, so that they keep their place among its
  /// questions' ([DecisionService._inGivenOrder]). What went by itself, or with
  /// another Send, has its own place (S967).
  static List<_Yours> _itselfFirst(Page row, List<_Yours> batch) {
    if (row.kind != PageKind.review || batch.isEmpty) return batch;
    final first = batch.first.stand;
    return [
      for (final one in batch)
        if (_onItself(one.entry)) (id: one.id, stand: first, entry: one.entry),
      for (final one in batch)
        if (!_onItself(one.entry)) one,
    ];
  }

  /// Whether [entry], of a review's thread, is a note on the review itself
  /// (S206; [reviewItselfPath]), on no lines: yours, or its agent's own
  /// (S333).
  static bool _onItself(Map<String, Object?> entry) =>
      (entry['kind'] == 'note' || entry['kind'] == 'agentNote') &&
      entry['path'] == reviewItselfPath;

  /// Keeps in each row [upTo] names the latest of your notes and writes
  /// its agent was given, by its id, with its [drafts] (S979).
  Future<void> _given(
    Map<int, int> upTo, [
    Map<int, List<DraftGiven>> drafts = const {},
  ]) async {
    for (final MapEntry(key: id, value: last) in upTo.entries) {
      await _wentIn(_rows[id]!, [last], drafts[id] ?? const []);
    }
  }

  /// [entry], your note or write on [row], as a watch prints it:
  /// `decisions page note n3 on #rules > li:nth-of-type(7) “Try it opens…”
  /// in #d-card · “…”`, its element's path, then its text, at most 60
  /// characters, with `at v1` when you saw an older version than the
  /// latest, the words you selected in it first (S409), `decisions page
  /// note n3 on the words “opens” in #rules > li:nth-of-type(7) “Try it
  /// opens…” in #d-card · “…”`; or `decisions page note n5 in n3 · “…”`. One of images alone
  /// has no words (S84). A review's note (S115) names its file and lines
  /// and its commit, `review-picker page note n3 on lib/picker.dart:58-60
  /// at 74271bd · “…”`, then those lines' text there, a line each, the words
  /// you selected first here too (S949); one on
  /// the review itself (S206), the review, `review-picker page note n4 on
  /// the review · “…”`. An issue's Draft reply, or a PR's, says when you edited
  /// the reply that waits, [quoted], where it quotes one of yours (S979).
  String _watchedLineOf(
    Page row,
    Map<String, Object?> entry, {
    _Draft? quoted,
  }) {
    final line = _noteLineOf(row, entry);
    if (entry['draft'] != true) return line;
    final thread = _threadIdOf(entry);
    if (row.kind == PageKind.issue || _onItself(entry)) {
      final edited = quoted == null ? '' : ', ${_reads.asEdited(quoted)}';
      return '$line${_IssuePages._draftAskOf(row, entry, thread, edited)}';
    }
    // Draft comment (S258): the call that answers it, on its own line.
    return '$line\n  Draft comment: draft it for GitHub with `ruddr note '
        'draft ${row.topic}/$thread`; it waits for the owner\'s Post review.';
  }

  /// [entry], your note or write on [row], as [_watchedLineOf] starts it.
  /// A review's note in a thread of GitHub's (S258) names the thread's file
  /// and lines, then quotes its comments, a line each; one on your
  /// review's summary, the summary.
  static String _noteLineOf(Page row, Map<String, Object?> entry) {
    final said = switch (entry['text']) {
      final String text when text.isNotEmpty => ' · “$text”',
      _ => '',
    };
    final (:on, :shows) = entry['kind'] == 'write'
        ? (on: 'in ${entry['note']}', shows: '')
        : _placeOf(row, entry);
    return '${row.topic} page note ${entry['id']} $on$said$shows';
  }

  /// What [entry], your note on [row] or its agent's own, is on, as its line
  /// says it: `on lib/picker.dart:58-60 at 74271bd`; and what [shows] under
  /// it, a line each: those lines, or the comments of GitHub's thread.
  static ({String on, String shows}) _placeOf(
    Page row,
    Map<String, Object?> entry,
  ) {
    if (row.kind == PageKind.review) {
      if (_onItself(entry)) return (on: 'on the review', shows: '');
      if (entry['path'] == reviewSummaryPath) {
        return (on: 'on your review\'s summary', shows: '');
      }
      if (entry['github'] != null) {
        final quoted = '${entry['element'] ?? ''}';
        return (
          on: 'in GitHub\'s thread on ${entry['path']}',
          shows: quoted.isEmpty
              ? ''
              : '\n${quoted.split('\n').map((line) => '  $line').join('\n')}',
        );
      }
      return (
        on:
            'on ${_onWordsOf(entry)}${entry['path']} at '
            '${ReviewService._short('${entry['address']}')}',
        shows: ReviewService._linesShown(entry),
      );
    }
    if (row.kind == PageKind.issue) {
      return (on: 'on ${_IssuePages._onOf(entry)}', shows: '');
    }
    final version = entry['version'] as int? ?? row.latestVersion;
    final seen = version < row.latestVersion ? ' at v$version' : '';
    return (on: 'on ${_clickedOf(entry)}$seen', shows: '');
  }

  /// The id of the note whose thread [entry], one of yours, is in: its own,
  /// a note's; that of its note, a write's.
  static Object? _threadIdOf(Map<String, Object?> entry) =>
      entry['kind'] == 'write' ? entry['note'] : entry['id'];

  /// The element a note in [entry] was clicked on, as a watch prints it:
  /// its path, its text, at most 60 characters, and its page's address, as
  /// `#rules > li:nth-of-type(7) “Try it opens…” in #d-card`. A page's
  /// question's note from its page has it too (S64). One on words you
  /// selected in it (S409; docs.md, A note on words) quotes them first,
  /// whole: `the words “opens” in #rules > li:nth-of-type(7) “Try it
  /// opens…” in #d-card`.
  static String _clickedOf(Map<String, Object?> entry) {
    final element = onOneLine('${entry['element'] ?? ''}');
    final quoted = element.isEmpty ? '' : ' “${cutTo(element, _elementChars)}”';
    final address = switch (entry['address']) {
      final String address when address.isNotEmpty => ' in $address',
      _ => '',
    };
    return '${_onWordsOf(entry)}${entry['path']}$quoted$address';
  }

  /// The words a note in [entry] is on, before what holds them; nothing for none.
  static String _onWordsOf(Map<String, Object?> entry) =>
      switch (wordsIn(entry)) {
        final words? => '${wordsQuoted(words)} in ',
        null => '',
      };

  /// The pages with a card or a line in chat [chatId], by id, in the order they
  /// were opened: those it holds, and those a move took from it.
  List<int> _idsIn(int chatId) => {
    for (final row in _rows.inChat(chatId)) row.id!,
    ...?_left[chatId],
  }.toList()..sort();

  /// [row]'s card and lines in chat [chatId] as held ([_lines]), made of its row
  /// and its thread as they stand; null once either moved, or for none made.
  List<_Placed>? _heldLinesOf(Page row, int chatId) =>
      switch (_lines[row.id!]) {
        final held?
            when identical(held.row, row) &&
                identical(
                  held.thread,
                  _decisions._threads.now(_threadPathOf(row)),
                ) =>
          held.chats[chatId],
        _ => null,
      };

  /// [row]'s card and lines in chat [chatId], as held ([_heldLinesOf]), else made
  /// now, for that chat and that page alone, and held (S527; chat-open/p2 A).
  List<_Placed> _linesOf(Page row, int chatId) {
    if (_heldLinesOf(row, chatId) case final held?) return held;
    final thread = _decisions._threads.now(_threadPathOf(row));
    final held = switch (_lines[row.id!]) {
      final held?
          when identical(held.row, row) && identical(held.thread, thread) =>
        held,
      _ => _lines[row.id!] = (row: row, thread: thread, chats: {}),
    };
    return held.chats[chatId] = List.unmodifiable(
      _linesMade(row, thread, chatId),
    );
  }

  /// The lines chat [chatId] takes from page [row], which it holds, or held when
  /// its agent dropped it (S83), made of [thread], its thread: its card, at the
  /// time the chat took it, then a line for each of your notes and writes, each
  /// version since then, and the drop, never a copy of the talk. A note or
  /// write that waited has its line at the time it was sent, and one that
  /// waits, that you deleted (S81), or that gives its agent nothing
  /// ([_givesNothing]; S304), none; one a Send sent, with its place in the
  /// Send's batch its send entry keeps (S494). A move that took the page from
  /// it, to another chat, has its line where the page's card stood, and the
  /// move that brought it one its line on its card (S114).
  List<_Placed> _linesMade(
    Page row,
    List<Map<String, Object?>> thread,
    int chatId,
  ) {
    final lines = <_Placed>[];
    final holds = row.holder == chatId;
    if (holds && row.hasCard) lines.add((line: _cardOf(row), place: null));
    final gone = deletedIn(thread);
    final sends = DecisionService._sendsIn(thread);
    final told = <PageEntryKind, int>{};
    for (final line in thread) {
      // Most of a thread is talk, which has no line: a team's review's holds
      // thousands of findings, and what resolved each.
      if (!_linedKinds.contains(line['kind'])) continue;
      if (gone.contains(line['id']) || _givesNothing(line)) continue;
      final entry = _entryOf(line);
      told.update(entry.kind, (count) => count + 1, ifAbsent: () => 1);
      if (entry.fromChatId == chatId) {
        if (_leftLineOf(row, line, nth: told[entry.kind]!) case final item?) {
          lines.add((line: item, place: null));
        }
        continue;
      }
      if (!holds) continue;
      _Send? send;
      if (entry.kind == PageEntryKind.note ||
          entry.kind == PageEntryKind.write) {
        final number = entryNumberOf(entry.id);
        send = DecisionService._sendOf(sends, number);
        if (send == null && _waits(row, number)) continue;
      }
      if (_lineOf(row, entry, at: send?.at, nth: told[entry.kind]!)
          case final item?) {
        lines.add((line: item, place: send?.places[entry.id]));
      }
    }
    return lines;
  }

  /// [row]'s card in the chat that holds it, at the time it took it.
  static ChatItem _cardOf(Page row) => ChatItem(
    id: 'page:${row.id}',
    kind: ChatItemKind.pageCard,
    truncated: false,
    running: false,
    queued: false,
    pageId: row.id,
    at: row.heldSince,
  );

  /// Whether an entry of [kind] has a line of its own in a chat ([_lineOf],
  /// [_leftLineOf]).
  static bool _isLined(PageEntryKind kind) => switch (kind) {
    PageEntryKind.note ||
    PageEntryKind.write ||
    PageEntryKind.version ||
    PageEntryKind.drop ||
    PageEntryKind.back ||
    PageEntryKind.move ||
    PageEntryKind.commit ||
    PageEntryKind.folder ||
    PageEntryKind.close => true,
    _ => false,
  };

  /// The kinds [_isLined] says, as a thread's lines name them.
  static final _linedKinds = {
    for (final kind in PageEntryKind.values)
      if (_isLined(kind)) kind.name,
  };

  /// [entry]'s line in the chat that holds [row], at its time, or [at], the
  /// time it was sent, for a note or write that waited (S81): your note's,
  /// your write's, a version's, its drop's or its coming back's (S83), or
  /// the move's that brought it there, on its card (S114), or a review's
  /// new head's (S115), a folder's that joined it (S130) or its close's
  /// (S291), the [nth] of its kind in the thread, since the chat took it;
  /// none for a reply, a resolve, or what came before.
  static ChatItem? _lineOf(
    Page row,
    PageEntry entry, {
    DateTime? at,
    int nth = 1,
  }) {
    final key = switch (entry.kind) {
      PageEntryKind.note || PageEntryKind.write => entry.id,
      PageEntryKind.version => 'v${entry.version}',
      final kind when _isLined(kind) =>
        nth == 1 ? kind.name : '${kind.name}$nth',
      _ => null,
    };
    final time = at ?? entry.at;
    if (key == null || time.isBefore(row.heldSince)) return null;
    return _pageLineOf(row, entry, key: key, at: time);
  }

  /// The line of a move, [line] of [row]'s thread and the [nth] move in
  /// it, in the chat it left (S114): where the page's card stood there, at
  /// the time that chat took it; null for any other entry.
  static ChatItem? _leftLineOf(
    Page row,
    Map<String, Object?> line, {
    required int nth,
  }) => switch (line) {
    {'kind': 'move', 'fromChatId': int _, 'heldSince': final String since} =>
      _pageLineOf(
        row,
        _entryOf(line),
        key: nth == 1 ? 'move' : 'move$nth',
        at: DateTime.parse(since),
      ),
    _ => null,
  };

  /// [entry]'s line of [row] in a chat, as [key] among the page's, at [at].
  static ChatItem _pageLineOf(
    Page row,
    PageEntry entry, {
    required String key,
    required DateTime at,
  }) => ChatItem(
    id: 'page:${row.id}:$key',
    kind: ChatItemKind.pageLine,
    truncated: false,
    running: false,
    queued: false,
    pageId: row.id,
    pageEntry: entry,
    at: at,
  );

  /// Tells the chats' streams [line], of the chat that holds [row], or of
  /// chat [into] when given; none for a review no chat holds (S567).
  void _tellChat(Page row, ChatItem line, {int? into}) {
    final chatId = into ?? row.holder;
    if (chatId == null) return;
    _decisions._inOrder.tell(() {
      if (!_decisions._chatLines.isClosed) {
        _decisions._chatLines.add((chatId: chatId, line: line));
      }
    });
  }

  /// Yours came on [row] ([DecisionService._yoursCame]): typed into the
  /// chat that holds it. A review no chat holds keeps them (S567), given
  /// to the chat it's given to.
  void _yoursCameFor(Page row) {
    if (row.holder case final chatId?) _decisions._yoursCame(chatId);
  }

  /// Tells [get]'s streams of [row] [event], after your reply and in the
  /// order the writes stored it (S155; ToldInOrder).
  void _tell(Page row, PageViewEvent event) => _decisions._inOrder.tell(() {
    if (!_views.isClosed) _views.add((pageId: row.id!, event: event));
  });

  /// [row]'s thread, its lines in order, each of your notes and writes as
  /// your last edit of it left it (S136); none before its first.
  Future<List<Map<String, Object?>>> _threadOf(Page row) =>
      _decisions._threads.read(_threadPathOf(row));

  /// The path of [row]'s thread's file.
  String _threadPathOf(Page row) => '$_directory/${row.folder}/thread.jsonl';

  /// [row]'s thread's file, `thread.jsonl` in its folder, its writes held
  /// ([DecisionService._threads]).
  ThreadFile _threadFileOf(Page row) =>
      ThreadFile(_threadPathOf(row), held: _decisions._threads);

  /// Adds [entry] to [row]'s thread, as [_addAllToThread] adds one.
  /// Returns the entry.
  Future<PageEntry> _addToThread(Page row, Map<String, Object?> entry) async =>
      (await _addAllToThread(row, [entry])).single;

  /// Adds [entries] in order, stamped with the time, to [row]'s thread in
  /// one write of its file, written whole: all of them kept, or none
  /// (S304). A draft for GitHub, yours or its agent's, is kept as GitHub
  /// gets it, with no file by where it is and no chat's @
  /// ([DecisionService._gitHubWordsOf]; L645), so its thread shows what
  /// Post sends. Then tells of them ([_toldAdded]). Returns the entries.
  Future<List<PageEntry>> _addAllToThread(
    Page row,
    List<Map<String, Object?>> entries,
  ) async => _toldAdded(
    row,
    await _threadFileOf(row).addAll([
      for (final entry in entries)
        if (entry case {'kind': 'draft', 'text': final String text})
          {
            ...entry,
            'text': await _decisions._gitHubWordsOf(row.projectId)(text),
          }
        else
          entry,
    ], _decisions._now()),
  );

  /// Tells of [stored], entries just kept in [row]'s thread in that order:
  /// for each, [get]'s streams, and for your note or write the chat and
  /// its agent, typed in: none of them while it waits to be sent (S81),
  /// nor one that gives its agent nothing ([_givesNothing]; S304). A
  /// move's line goes to the chat it left too (S114). Then works out the
  /// threads where its agent answered you again from its [thread], read
  /// as it stands unless given (S356). Returns the entries.
  Future<List<PageEntry>> _toldAdded(
    Page row,
    List<Map<String, Object?>> stored, {
    List<Map<String, Object?>>? thread,
  }) async {
    final told = <PageEntry>[];
    for (final (index, stamped) in stored.indexed) {
      final added = _entryOf(stamped);
      told.add(added);
      _tell(row, PageViewEvent(kind: PageViewEventKind.entry, entry: added));
      final givesNothing = _givesNothing(stamped);
      final yours =
          (added.kind == PageEntryKind.note ||
              added.kind == PageEntryKind.write) &&
          !givesNothing;
      final waits = yours && _waits(row, entryNumberOf(added.id));
      if (!waits && !givesNothing) {
        // A drop's, a coming back's, a move's, a commit's, a folder's or a
        // close's line is the nth of its kind.
        final nth = switch (added.kind) {
          PageEntryKind.drop ||
          PageEntryKind.back ||
          PageEntryKind.move ||
          PageEntryKind.commit ||
          PageEntryKind.folder ||
          PageEntryKind.close => await _nthOfKind(row, stored, index),
          _ => 1,
        };
        if (_lineOf(row, added, nth: nth) case final line?) {
          _tellChat(row, line);
        }
        if (_leftLineOf(row, stamped, nth: nth) case final line?) {
          (_left[added.fromChatId!] ??= {}).add(row.id!);
          _tellChat(row, line, into: added.fromChatId);
        }
      }
      if (yours) {
        _decisions._took('page:${row.id}:${added.id}');
        _lastYours[row.id!] = entryNumberOf(added.id);
        if (!waits) _yoursCameFor(row);
      }
    }
    // Whether its agent answered you in a note's thread, read again as it
    // stands now (S356).
    _decisions._answers
      ..pageRead(_rows[row.id] ?? row, thread ?? await _threadOf(row))
      ..moved();
    // A review's groups and notes changed since read its thread (S115).
    if (row.kind == PageKind.review) {
      _decisions._inOrder.tell(
        () => _decisions.reviews._threadMoved(row.id!),
      );
    }
    return told;
  }

  /// Where the entry at [index] of [added], just kept in [row]'s thread,
  /// stands among the thread's entries of its kind, as 3 for its third.
  Future<int> _nthOfKind(
    Page row,
    List<Map<String, Object?>> added,
    int index,
  ) async {
    final kind = added[index]['kind'];
    final after = added.skip(index + 1).where((e) => e['kind'] == kind);
    final all = (await _threadOf(row)).where((e) => e['kind'] == kind);
    return all.length - after.length;
  }

  /// [row]'s [thread], as the app gets it, each note on an issue's words
  /// with where they stand now (S591).
  List<PageEntry> _entriesOf(Page row, List<Map<String, Object?>> thread) =>
      row.kind == PageKind.issue
      ? _decisions.reviews._issuePages._entriesOf(row, thread)
      : [for (final line in thread) _entryOf(line)];

  /// A line of a thread, as the app gets it.
  static PageEntry _entryOf(Map<String, Object?> line) => PageEntry(
    id: line['id'] as String?,
    kind: PageEntryKind.fromJson('${line['kind']}'),
    at: DateTime.parse(line['at'] as String),
    note: line['note'] as String?,
    deletes: line['deletes'] as String?,
    edits: line['edits'] as String?,
    version: line['version'] as int?,
    path: line['path'] as String?,
    element: line['element'] as String?,
    address: line['address'] as String?,
    words: wordsIn(line),
    text: line['text'] as String?,
    chips: MessageChips.of(line),
    images: (line['images'] as List?)?.cast<String>(),
    answers: (line['answers'] as List?)?.cast<String>(),
    questions: (line['questions'] as List?)?.cast<String>(),
    missing: (line['missing'] as List?)?.cast<String>(),
    upTo: line['upTo'] as int?,
    yours: line['yours'] as bool?,
    fromChatId: line['fromChatId'] as int?,
    toChatId: line['toChatId'] as int?,
    by: line['by'] as String?,
    round: line['round'] as int?,
    byChatId: line['byChatId'] as int?,
    draft: line['draft'] as bool?,
    github: line['kind'] == 'posted'
        ? _PullGitHub.commentOf(line)
        : line['github'] as int?,
    url: line['url'] as String?,
    sent: line['sent'] as String?,
    yourWord: line['yourWord'] as bool?,
    sendId: line['sendId'] as String?,
    goneAt: switch (line['goneAt']) {
      final String at => DateTime.parse(at),
      _ => null,
    },
    changes: switch (line['changes']) {
      final List<Object?> changes => [
        for (final change in changes)
          MarkdownChange.fromJson(change! as Map<String, dynamic>),
      ],
      _ => null,
    },
  );

  /// Writes [row]'s [columns], keeps it, and tells the watchers.
  Future<Page> _update(
    Page row,
    List<Column> Function(PageTable t) columns,
  ) async => _told(
    await _decisions.withSession(
      (session) => Page.db.updateRow(session, row, columns: columns),
    ),
  );

  /// Keeps [row] with its latest version's title ([_summed]), and tells
  /// the watchers of it ([_kept]), and the chats whose threads where its
  /// agent answered you it moved (S356): its title, its chat or its drop.
  Future<Page> _told(Page row) async {
    final summed = _kept(await _summed(row));
    _decisions._answers.moved();
    return summed;
  }

  /// Keeps [summed], and tells the watchers of it. Returns it.
  Page _kept(Page summed) {
    _rows[summed.id!] = summed;
    if (summed.kind == PageKind.review) {
      _decisions.reviews._unposted.pageMoved(summed.id!);
    }
    if (!_changes.isClosed) {
      _changes.add(PageEvent(kind: PageEventKind.changed, page: summed));
    }
    return summed;
  }

  /// [row] with its latest version's `<title>`, read from its folder; a
  /// review's (S115) its PR's title, else the branch it follows, its
  /// repository and its PR's number (L752; [ReviewService._namesOf]), and why
  /// it waits on you, and since when (A188; [ReviewService._waitsOf]); and a
  /// review's or an issue's, the line that goes after its notes ([setNotesLine]).
  Future<Page> _summed(Page row) async {
    if (row.kind == PageKind.review) {
      final reviews = _decisions.reviews;
      final review = reviews._rows[row.id];
      final waits = await reviews._pageWaitsOf(row);
      final names = review == null ? null : ReviewService._namesOf(review);
      return row.copyWith(
        notesLine: _ReviewGives.lineOf(row),
        title: review?.title ?? review?.branch,
        reviewRepository: names?.repository,
        reviewPull: names?.pull,
        waits: waits?.why,
        waitsSince: waits?.since,
      );
    }
    if (row.kind == PageKind.issue) {
      return row.copyWith(
        notesLine: _ReviewGives.lineOf(row),
        title: _decisions.reviews._issuePages._titleOf(row),
      );
    }
    return row.copyWith(
      title: await _titleHeld(
        row.folder,
        row.latestVersion,
        _openedAs(row.file),
      ),
    );
  }

  /// The `<title>` of version [number] in [folder], as held ([_titles]),
  /// else read from [file], the page the app opens of it, and held from
  /// here. A page that can't be read costs its title alone: null, logged,
  /// and not held, so that one that couldn't be for a moment has it at the
  /// next look.
  Future<String?> _titleHeld(String folder, int number, String file) async {
    if (_titles[folder] case final held? when held.number == number) {
      return held.title;
    }
    final String? title;
    try {
      title = _titleOf(
        await File('$_directory/$folder/v$number/files/$file').readAsString(),
      );
    } on FileSystemException catch (error) {
      _decisions._log(
        '$folder: the title of v$number can\'t be read: ${error.message}',
      );
      return null;
    }
    _titles[folder] = (number: number, title: title);
    return title;
  }

  /// [html]'s `<title>`, its entities read and its spaces made one; null
  /// for none or an empty one.
  static String? _titleOf(String html) {
    final match = RegExp(
      r'<title[^>]*>([\s\S]*?)</title>',
      caseSensitive: false,
    ).firstMatch(html);
    final title = onOneLine(_unescaped(match?.group(1) ?? ''));
    return title.isEmpty ? null : title;
  }

  /// [text] with HTML's common character references read.
  static String _unescaped(String text) => text
      .replaceAllMapped(
        RegExp(r'&#(x[0-9a-fA-F]+|[0-9]+);'),
        (match) {
          final code = match.group(1)!;
          final value = code.startsWith('x')
              ? int.tryParse(code.substring(1), radix: 16)
              : int.tryParse(code);
          return value == null ? match.group(0)! : String.fromCharCode(value);
        },
      )
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&amp;', '&');

  /// Version [number] of [row], as its folder keeps it.
  ///
  /// Throws [AgentException] `notFound` for no such version.
  Future<PageVersion> _versionOf(Page row, int number) async {
    if (number < 1 || number > row.latestVersion) {
      throw DecisionService._notFound('${row.topic} has no v$number');
    }
    // The latest as held, an older one as its file keeps it (S527).
    final kept = switch (_versions['$_directory/${row.folder}']) {
      final held? when held.number == number => held,
      _ => await _versionRead(row, number),
    };
    return PageVersion(
      pageId: row.id!,
      version: number,
      file: _openedAs(row.file),
      files: kept.files,
      missing: kept.missing,
    );
  }

  /// Version [number] of [row]'s files and those missing, as its
  /// `version.json` keeps them.
  ///
  /// Throws [AgentException] `notFound` for no such version.
  Future<({int number, List<String> files, List<String> missing})> _versionRead(
    Page row,
    int number,
  ) async {
    final file = File('$_directory/${row.folder}/v$number/version.json');
    if (!await file.exists()) {
      throw DecisionService._notFound('${row.topic} has no v$number');
    }
    final (:files, :missing) = _filesIn(await file.readAsString());
    return (number: number, files: files, missing: missing);
  }

  /// The files a version carries and those missing, as [text], its
  /// `version.json`, names them.
  static ({List<String> files, List<String> missing}) _filesIn(String text) {
    final read = jsonDecode(text) as Map<String, Object?>;
    return (
      files: List.unmodifiable(read['files'] as List),
      missing: List.unmodifiable(read['missing'] as List),
    );
  }

  /// Holds [version], just written, as the latest of the page in [folder]
  /// as its row moves to it ([_versions]).
  void _holdLatest(String folder, PageVersion version) =>
      _versions['$_directory/$folder'] = (
        number: version.version,
        files: List.unmodifiable(version.files),
        missing: List.unmodifiable(version.missing),
      );

  /// The number the next version in [folder] takes: one more than
  /// [latest], its row's, or than a version a write left without one.
  Future<int> _nextVersion(String folder, int latest) async {
    var last = latest;
    final directory = Directory('$_directory/$folder');
    if (await directory.exists()) {
      await for (final entry in directory.list(followLinks: false)) {
        final name = entry.path.substring(entry.path.lastIndexOf('/') + 1);
        final number = int.tryParse(
          RegExp(r'^v([1-9][0-9]*)$').firstMatch(name)?.group(1) ?? '',
        );
        if (number != null && number > last) last = number;
      }
    }
    return last + 1;
  }

  /// Writes version [number] of the page at [path], from [root], into
  /// [folder]: the file and every file it loads by a relative address,
  /// recursively ([_loadsOf]), kept under `v<N>/files/` at their paths
  /// from [root], and `v<N>/version.json` naming them and those the page
  /// names that weren't there. It's whole or none, never written twice, and
  /// takes no room for a file another version keeps ([KeptFiles.keep]).
  ///
  /// For a Markdown file, the page the server draws of it comes first, at
  /// [_openedAs]'s path, then the file, then what the drawn page loads
  /// (S93).
  Future<PageVersion> _snapshot({
    required String root,
    required String path,
    required String folder,
    required int number,
  }) async {
    final kept = <String>[];
    final missing = <String>[];
    final queue = [path];
    final opened = _openedAs(path);
    final drawn = opened == path
        ? null
        : markdownPage(await File('$root/$path').readAsString());
    if (drawn != null) {
      kept.add(opened);
      for (final address in _loadsOf(drawn, _LoadsIn.html)) {
        if (_resolved(opened, address) case final resolved?) {
          queue.add(resolved);
        }
      }
    }
    while (queue.isNotEmpty) {
      final next = queue.removeAt(0);
      if (kept.contains(next) || missing.contains(next)) continue;
      final source = File('$root/$next');
      if (!await source.exists()) {
        missing.add(next);
        continue;
      }
      kept.add(next);
      final kind = _kindOf(next);
      if (kind == null) continue;
      final text = utf8.decode(
        await source.readAsBytes(),
        allowMalformed: true,
      );
      for (final address in _loadsOf(text, kind)) {
        final resolved = _resolved(next, address);
        if (resolved != null) queue.add(resolved);
      }
    }
    await _keptFiles.keep(
      '$_directory/$folder/v$number',
      files: {
        for (final file in kept)
          if (drawn == null || file != opened) 'files/$file': '$root/$file',
      },
      texts: {'files/$opened': ?drawn},
      json: jsonEncode({'files': kept, 'missing': missing}),
    );
    return PageVersion(
      pageId: 0,
      version: number,
      file: opened,
      files: kept,
      missing: missing,
    );
  }

  /// Refuses [asked], a question pinned to [row]'s page, for a state its
  /// address, `--at`, or an option's, `{#…}` on its heading, names that the
  /// page doesn't declare (S254; decisions.md, A page is published with
  /// its decision): [states], those of the version the owner reads the
  /// question on ([_statesFor]).
  ///
  /// Throws [AgentException] `invalid` naming the states the page has, or,
  /// for one that declares none, saying to pin its question with `--on`.
  static void _drawsIn(Page row, _Asked asked, List<String>? states) {
    if (states == null) return;
    for (final (:at, :option) in _statesNamed(asked)) {
      if (states.contains(at)) continue;
      final whose = option == null ? '' : ' for option $option';
      if (states.isEmpty) {
        throw DecisionService._invalid(
          '${row.topic}\'s page declares no states (data-states on an '
          'element with an id), so it has no $at$whose: '
          '${option == null ? 'pin its question with --on instead' : 'leave its {$at} out'}',
        );
      }
      throw DecisionService._invalid(
        '${row.topic} has no $at$whose; its states: ${states.join(', ')}',
      );
    }
  }

  /// The states [asked]'s address and its options' name, each with whose it
  /// is: null for the question's own.
  static List<({String at, String? option})> _statesNamed(_Asked asked) => [
    if (asked.draft.pageAt case final at?) (at: at, option: null),
    for (final block in asked.blocks.skip(2))
      if (block.address case final at?) (at: at, option: block.id),
  ];

  /// The states [row]'s page declares in its version [version], for
  /// [asked]'s pins ([_drawsIn]): read before the write that opens it, never
  /// in it (S600). Null for a question that names none, which needs none.
  Future<List<String>?> _statesFor(Page row, _Asked asked, int version) async =>
      _statesNamed(asked).isEmpty
      ? null
      : _statesOf(await _drawnOf(row, version));

  /// The page [row]'s version [version] draws, as [_statesFor] reads its
  /// states: the file the app opens of it ([_openedAs]), the page the
  /// server drew for a Markdown file. Empty for a review's or an issue's,
  /// which has none.
  Future<String> _drawnOf(Page row, int version) async {
    if (!row.hasFile) return '';
    final file = File(
      '$_directory/${row.folder}/v$version/files/${_openedAs(row.file)}',
    );
    if (!await file.exists()) return '';
    return utf8.decode(await file.readAsBytes(), allowMalformed: true);
  }

  /// Whether the file at [path] is a page or a stylesheet, whose loads a
  /// version keeps too; null for any other.
  static _LoadsIn? _kindOf(String path) {
    final lower = path.toLowerCase();
    if (lower.endsWith('.html') || lower.endsWith('.htm')) return _LoadsIn.html;
    if (lower.endsWith('.css')) return _LoadsIn.css;
    return null;
  }

  /// The addresses [text], a page or a stylesheet as [kind] says, loads
  /// by a relative address, in the order it names them: a page's `src` and
  /// `srcset`, `<link href>` and `<object data>`, and `url()` and
  /// `@import` in its `<style>`s and `style` attributes; a stylesheet's
  /// `url()` and `@import`. Never `<a href>`, an address with a scheme, as
  /// `https:` or `data:`, one from `//` or `/`, or one of the page itself,
  /// `#…`; nothing in a script, which a version doesn't read, a comment,
  /// or the text of a textarea or another element that holds text alone
  /// ([_tagsIn]). Each without its query or fragment.
  static List<String> _loadsOf(String text, _LoadsIn kind) {
    final found = <String>[];
    for (var value in _addressesOf(text, kind)) {
      if (value.isEmpty ||
          value.startsWith('/') ||
          RegExp(r'^[a-zA-Z][a-zA-Z0-9+.-]*:').hasMatch(value)) {
        continue;
      }
      try {
        value = Uri.decodeFull(value);
      } on ArgumentError {
        // Kept as written.
      }
      if (!found.contains(value)) found.add(value);
    }
    return found;
  }

  /// Whether [text], a page or a stylesheet as [kind] says, loads the kit
  /// (S208), as [_loadsOf] reads what it loads: by a `<link href>`, as the
  /// template links it, or an `@import`, at an address from `/` that names
  /// [kitAddress], as `/ruddr/./kit.css` does.
  static bool _linksKit(String text, _LoadsIn kind) {
    for (final address in _addressesOf(text, kind)) {
      if (!address.startsWith('/') || address.startsWith('//')) continue;
      final path = Uri.tryParse(address)?.normalizePath().path;
      if (path == null) continue;
      try {
        if (Uri.decodeFull(path) == kitAddress) return true;
      } on ArgumentError {
        if (path == kitAddress) return true;
      }
    }
    return false;
  }

  /// Every address [text], a page or a stylesheet as [kind] says, loads
  /// by, as [_loadsOf] reads them, in the order it names them, each
  /// without its query or fragment: relative or not.
  static List<String> _addressesOf(String text, _LoadsIn kind) {
    final found = <String>[];
    void take(String? address) {
      if (address == null) return;
      found.add(_unescaped(address).trim().split('#').first.split('?').first);
    }

    void fromStyle(String css) {
      final withoutComments = css.replaceAll(RegExp(r'/\*[\s\S]*?\*/'), '');
      for (final match in RegExp(
        r'''url\(\s*(?:"([^"]*)"|'([^']*)'|([^)\s]*))\s*\)''',
      ).allMatches(withoutComments)) {
        take(match.group(1) ?? match.group(2) ?? match.group(3));
      }
      for (final match in RegExp(
        r'''@import\s+(?:"([^"]*)"|'([^']*)')''',
      ).allMatches(withoutComments)) {
        take(match.group(1) ?? match.group(2));
      }
    }

    if (kind == _LoadsIn.css) {
      fromStyle(text);
      return found;
    }
    final tags = _tagsIn(text).toList();
    for (final tag in tags) {
      if (tag.name == 'style') fromStyle(tag.text ?? '');
    }
    for (final (:name, :attributes, text: _) in tags) {
      for (final (key, value) in attributes) {
        if (value == null) continue;
        switch (key) {
          case 'src':
            take(value);
          case 'srcset' when name == 'img' || name == 'source':
            for (final candidate in value.split(',')) {
              take(candidate.trim().split(RegExp(r'\s+')).first);
            }
          case 'href' when name == 'link':
            take(value);
          case 'data' when name == 'object':
            take(value);
          case 'style':
            fromStyle(_unescaped(value));
        }
      }
    }
    return found;
  }

  /// The elements whose content a browser reads as text alone, never as
  /// tags: a script's, a style's, a textarea's, a title's, and those that
  /// hold markup for a browser that can't draw them.
  static const _textOnly = {
    'script',
    'style',
    'textarea',
    'title',
    'xmp',
    'iframe',
    'noembed',
    'noframes',
    'noscript',
  };

  /// Each tag that opens an element in [page], in its order, as a browser
  /// reads them: none in a comment, or in the content of an element that
  /// holds text alone ([_textOnly]), as a textarea showing markup does.
  /// Each gives its name, lowercase; its attributes as written, each name
  /// lowercase, its value as written, its character references unread,
  /// and none for an attribute with no value; and, for an element that
  /// holds text alone, that text, up to its end tag or the page's end.
  static Iterable<_Tag> _tagsIn(String page) sync* {
    final attribute = RegExp(
      r'''([^\s=/>"']+)(?:\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s"'>]+)))?''',
    );
    final tagOrComment = RegExp(
      r'<!--[\s\S]*?-->'
      r'|<([a-zA-Z][a-zA-Z0-9-]*)((?:[^>"\x27]|"[^"]*"|\x27[^\x27]*\x27)*)>',
    );
    var at = 0;
    while (true) {
      final tag = tagOrComment.allMatches(page, at).firstOrNull;
      if (tag == null) return;
      at = tag.end;
      final name = tag.group(1)?.toLowerCase();
      if (name == null) continue;
      String? text;
      if (_textOnly.contains(name)) {
        final end = RegExp(
          '</$name\\s*>',
          caseSensitive: false,
        ).allMatches(page, at).firstOrNull;
        text = page.substring(at, end?.start ?? page.length);
        at = end?.end ?? page.length;
      }
      yield (
        name: name,
        attributes: [
          for (final pair in attribute.allMatches(tag.group(2)!))
            (
              pair.group(1)!.toLowerCase(),
              pair.group(2) ?? pair.group(3) ?? pair.group(4),
            ),
        ],
        text: text,
      );
    }
  }

  /// The states [text], a page, declares (S254; decisions.md, A page is
  /// published with its decision), as their addresses, `#<id>-<state>`:
  /// each of the states in `data-states` on an element with an `id`, in
  /// the page's order, each once. Its tags are read as [_loadsOf] reads
  /// them ([_tagsIn]); of an attribute written twice, the first counts, as
  /// a browser takes it.
  static List<String> _statesOf(String text) {
    final found = <String>[];
    for (final (name: _, :attributes, text: _) in _tagsIn(text)) {
      String? valueOf(String key) => switch (attributes
          .where((attribute) => attribute.$1 == key)
          .firstOrNull) {
        (_, final value?) => _unescaped(value).trim(),
        _ => null,
      };
      final id = valueOf('id');
      final states = valueOf('data-states');
      if (id == null || id.isEmpty || states == null) continue;
      for (final state in states.split(RegExp(r'\s+'))) {
        if (state.isEmpty) continue;
        final address = '#$id-$state';
        if (!found.contains(address)) found.add(address);
      }
    }
    return found;
  }

  /// [address], as the file at [from] names it, as a path from the root
  /// ([_rootOf]); null for one outside it.
  static String? _resolved(String from, String address) {
    final parts = from.split('/')..removeLast();
    for (final part in address.split('/')) {
      if (part.isEmpty || part == '.') continue;
      if (part == '..') {
        if (parts.isEmpty) return null;
        parts.removeLast();
      } else {
        parts.add(part);
      }
    }
    return parts.isEmpty ? null : parts.join('/');
  }

  /// The root a page's path is from: [page]'s own, where it's there, as kept
  /// when it was opened ([Page.fileRoot]; S845), whatever it, or the [folder] of
  /// the chat that asks, stands in since. For a new page, or one whose own is
  /// gone, that of a chat in [folder]: the top of its own worktree of the git
  /// repository [folder] is in ([ProjectService.repositoryIn]); for a folder in
  /// none, as a chat in no project's (S355), or one in your home's own
  /// repository (S845), [folder] itself.
  ///
  /// With it, the common git folder of the repository it's the top of, whose
  /// `info/exclude` keeps [RuddrFolder] out of every worktree's status, none for
  /// one that's no repository's; and the [words] that name it in a refusal.
  Future<({String root, String? gitDir, String words})> _rootOf(
    String folder, {
    Page? page,
  }) async {
    if (page?.fileRoot case final kept? when await Directory(kept).exists()) {
      final around = await _repositories.of(kept);
      return (
        root: kept,
        gitDir: around?.worktree == await Repositories.realPath(kept)
            ? around?.gitDir
            : null,
        words: 'the page\'s folder, $kept',
      );
    }
    return switch (await _decisions._repositoryIn(folder, _repositories.of)) {
      final repository? => (
        root: repository.worktree,
        gitDir: repository.gitDir,
        words: 'your repository',
      ),
      null => (root: folder, gitDir: null, words: 'your folder'),
    };
  }

  /// [page]'s own root ([Page.fileRoot]), which its file is read from and written
  /// to. Only an open of the page takes it to another ([open]).
  ///
  /// Throws [AgentException] `notFound` where it's gone, as with its worktree.
  static Future<String> _ownRootOf(Page page) async {
    final root = page.fileRoot;
    if (root != null && await Directory(root).exists()) return root;
    throw refusal(
      AgentErrorKind.notFound,
      'the folder ${page.file} was in is gone${root == null ? '' : ': $root'}. '
      '`ruddr page open` of the file where it is now goes on with the page',
      says:
          'The folder this page\'s file was in is gone. Its agent can open the '
          'page again from where the file is now.',
    );
  }

  /// Whether [file], an absolute path that's there, is [page]'s, under its
  /// [root], each with its links read: a folder that many worktrees link to is
  /// the same through any of them.
  static Future<bool> _isFileOf(Page page, String root, String file) async {
    final own = File('$root/${page.file}');
    return await own.exists() &&
        await own.resolveSymbolicLinks() ==
            await File(file).resolveSymbolicLinks();
  }

  /// [rows], as the server starts, each page from before its root was kept with
  /// it ([Page.fileRoot]; S845): the top git says its chat's folder is under now,
  /// as its path was read from until then. One whose chat's folder is gone, or
  /// that fails, stays without.
  Future<List<Page>> _rooted(List<Page> rows) async {
    final without = [
      for (final row in rows)
        if (row.hasFile && row.fileRoot == null) row,
    ];
    if (without.isEmpty) return rows;
    try {
      final chats = await _decisions.withSession(
        (session) => Chat.db.find(
          session,
          where: (t) => t.id.inSet({for (final row in without) row.chatId}),
        ),
      );
      final roots = <String, String?>{};
      for (final folder in {for (final chat in chats) chat.cwd}) {
        if (!await Directory(folder).exists()) continue;
        roots[folder] =
            (await _repositories.saidOf(folder))?.worktree ?? folder;
      }
      final folders = {for (final chat in chats) chat.id!: chat.cwd};
      final kept = [
        for (final row in without)
          if (roots[folders[row.chatId]] case final root?)
            row.copyWith(fileRoot: root),
      ];
      if (kept.isEmpty) return rows;
      await _decisions.withSession(
        (session) =>
            Page.db.update(session, kept, columns: (t) => [t.fileRoot]),
      );
      final byId = {for (final row in kept) row.id: row};
      return [for (final row in rows) byId[row.id] ?? row];
    } on Object catch (error) {
      _decisions._log('where the pages\' files are wasn\'t kept: $error');
      return rows;
    }
  }

  /// Moves the root of each page whose is [from], a project's folder, or in it,
  /// to its place under [to] ([Page.fileRoot]; S845), as a project's rename moves
  /// its folder (ProjectRenames); with [only], those of its ids alone. Returns
  /// their ids.
  Future<List<int>> moveFolder(String from, String to, {Set<int>? only}) async {
    await _decisions._read.future;
    return _decisions._write(() async {
      final moving = [
        for (final row in _rows.values)
          if (row.fileRoot case final root?
              when (root == from || root.startsWith('$from/')) &&
                  (only?.contains(row.id) ?? true))
            row.copyWith(fileRoot: '$to${root.substring(from.length)}'),
      ];
      if (moving.isEmpty) return const <int>[];
      await _decisions.withSession(
        (session) =>
            Page.db.update(session, moving, columns: (t) => [t.fileRoot]),
      );
      for (final row in moving) {
        _rows[row.id!] = _rows[row.id!]!.copyWith(fileRoot: row.fileRoot);
      }
      return [for (final row in moving) row.id!];
    });
  }

  /// [file], an absolute path, as its path from [root], each with its
  /// links read; for one outside it reached through a link in it, as
  /// `design`, a link to a folder outside the repository (S571), its path
  /// as written from where it enters [root], made whole first, each `..`
  /// taking the folder before it, as from a package's folder
  /// `../design/x/index.html` is `design/x/index.html`, so it's the page
  /// it was before `design` became a link; null for one no link in [root]
  /// reaches.
  static Future<String?> _fromRoot(String root, String file) async {
    final real = await File(file).resolveSymbolicLinks();
    final base = await Directory(root).resolveSymbolicLinks();
    if (real.startsWith('$base/')) return real.substring(base.length + 1);
    // The path as written, made whole: each `..` takes the folder before
    // it, as the caller's folder named it.
    final parts = <String>[];
    for (final part in File(file).absolute.path.split('/')) {
      if (part == '..') {
        if (parts.isNotEmpty) parts.removeLast();
      } else if (part.isNotEmpty && part != '.') {
        parts.add(part);
      }
    }
    // Where it enters the root: its first folder whose links lead into
    // it, the rest as written; none where a folder of it isn't there, as
    // one a `..` named past a link.
    for (var at = 1; at < parts.length; at++) {
      final String entered;
      try {
        entered = await Directory(
          '/${parts.take(at).join('/')}',
        ).resolveSymbolicLinks();
      } on FileSystemException {
        return null;
      }
      if (entered == base || entered.startsWith('$base/')) {
        return [
          if (entered != base) entered.substring(base.length + 1),
          ...parts.skip(at),
        ].join('/');
      }
    }
    return null;
  }

  /// The CLI's words for [missing], the files a page names that weren't
  /// there: none for none.
  static String _missingOf(List<String> missing) => missing.isEmpty
      ? ''
      : ' · ${missing.length} missing: ${missing.join(', ')}';
}

/// What a file a version keeps is, whose own loads it keeps too.
enum _LoadsIn { html, css }

/// A tag that opens an element of a page, as [PageService._tagsIn] reads
/// it: its name, its attributes, and the text of one that holds text alone.
typedef _Tag = ({
  String name,
  List<(String, String?)> attributes,
  String? text,
});

/// One of yours, a note, an answer or a write, in a batch of yours its
/// agent is given or a Send lets go of, as they're ordered
/// ([DecisionService._inGivenOrder]): the id of its line in its chat, as
/// `page:1:n3` or `decision:4:n2`, where it stands among them
/// ([DecisionService._standOf]), and its entry in its thread.
typedef _Yours = ({
  String id,
  YoursStand stand,
  Map<String, Object?> entry,
});

/// A send in a thread, a decision's or a page's (S81): the numbers of
/// yours it sent, after `from` up to `upTo`, its time, and the place of
/// each in the order its agent was given the Send's batch, by its id
/// (S494; [DecisionService._sendsIn]).
typedef _Send = ({int from, int upTo, DateTime at, Map<String, int> places});

/// A line of a chat, and its place in the batch of the Send that sent it,
/// if one did ([DecisionService._inChatOrder]).
typedef _Placed = ({ChatItem line, int? place});

/// [Page.chatId] of a page no chat holds (S567): a PR's review opened from
/// its row (github-prs/p3 A), yours alone until you give it to a chat. The
/// field stays an `int` on the wire, as the wire only grows (startup.md),
/// and no chat has this id.
const noChat = 0;

/// Which chat holds a page (S567): every read of it goes through [holder],
/// so no list, stream or delivery takes [noChat] for a chat.
extension PageHolder on Page {
  /// The chat that holds this page, whose agent its notes go to and whose
  /// chat shows its card; null for a review no chat holds, or an issue's
  /// page no chat works on (S591).
  int? get holder => chatId == noChat ? null : chatId;

  /// Whether it's its agent's file, with versions: a review (S115) and an
  /// issue's page (S591) have neither.
  bool get hasFile => kind == PageKind.file;

  /// Whether the chat that holds it shows its card: every page's but an
  /// issue's, whose number the chat's head names (S579, S591).
  bool get hasCard => kind != PageKind.issue;

  /// What it is, as a refusal says it: `a review`.
  String get whatItIs => switch (kind) {
    PageKind.review => 'a review',
    PageKind.issue => 'an issue\'s',
    PageKind.file || PageKind.unknown => 'a page',
  };
}
