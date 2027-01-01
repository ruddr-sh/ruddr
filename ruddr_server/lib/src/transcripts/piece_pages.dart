part of 'transcript_service.dart';

/// A place in a chat's transcripts as a page reads them: the transcript,
/// by its place among the page's files, oldest first, and an offset there,
/// a line's start.
typedef _Spot = ({int file, int offset});

/// Whether [a] comes before [b].
bool _spotBefore(_Spot a, _Spot b) =>
    a.file < b.file || (a.file == b.file && a.offset < b.offset);

/// What a page of a chat's history read by its map's pieces holds (S598):
/// its items as the thread draws them, each with the cursor whose pages,
/// read back, reach it; where the turns stand as they begin; and the
/// cursor of the page above, null at the chat's start.
/// With how many times it read the transcripts.
typedef _PiecesRead = ({
  List<Held> held,
  ChatPageLead? lead,
  String? before,
  int reads,
});

/// Where an item a page draws stands (S727): the line that draws it, and
/// its place among the items that line draws.
typedef _DrawnPlace = ({_Spot spot, int index});

/// Whether [a] comes before the item [skip] of the line at [spot].
bool _drawnBefore(_DrawnPlace a, _Spot spot, int skip) =>
    _spotBefore(a.spot, spot) || (a.spot == spot && a.index < skip);

/// What a page shows of a run (S598): how many of its places lie above the
/// cursor, its lines there of its last four, oldest first, those of them
/// the transcripts hold, and where the turns and the run stand at a cursor
/// that falls in it, null for a run the page holds whole.
typedef _RunShown = ({
  int places,
  List<RunLine> open,
  List<RunLine> placed,
  ChatPageLead? atCursor,
});

/// How many pieces a page of a chat's history holds where no device told
/// its view (S598): a tall view's.
const piecesPerPage = 12;

/// A chat's history read by the pieces its kept map holds (S598): what the
/// thread draws, a piece at a time, each read from where the map says it
/// starts, a run as its last four lines and a rest for the places before
/// them.
extension _PiecePages on TranscriptService {
  /// The page of chat [chatId]'s history above the cursor [before], read
  /// by its kept map's pieces (S598): enough to fill the devices' view and
  /// a piece more, or, where none told it, [piecesPerPage] pieces; each
  /// whole, so none grows as the next page comes. Null where its map
  /// can't tell it: none kept with pieces, or the cursor past where the
  /// map is cut, which a page of the transcripts' items reads as before.
  /// The chat's own [lines] are as they stand now.
  Future<ChatPage?> _piecesPage(
    Chat chat,
    int chatId,
    String before,
    List<ChatItem> lines,
  ) async {
    final rows = await _shownOf(chatId);
    final map = await _keptMapFor(chat, chatId, rows, lines);
    if (map == null || map.pieces == null) return null;
    final view = fillView?.call();
    var above = <Held>[];
    ChatPageLead? lead;
    String? next = before;
    // One read for all of it, however many pieces the view takes (S727).
    final pass = PagesPass.ofOnePage();
    while (next != null) {
      final read = await _piecesBefore(
        chat,
        chatId,
        map,
        rows: rows,
        lines: lines,
        cursor: next,
        count: piecesPerPage,
        pass: pass,
        leadAt: lead,
      );
      if (read == null) {
        // The map was read whole again, a transcript above gone (S922).
        if (!identical(map, _maps[chatId])) {
          return _piecesPage(chat, chatId, before, lines);
        }
        break;
      }
      above = [...read.held, ...above];
      lead = read.lead;
      next = read.before;
      if (view == null) break;
      final filled = fillAbove(
        above: above,
        lead: lead,
        before: next,
        turn: const [],
        turnBefore: before,
        view: view,
        createdAt: chat.createdAt,
        wholeTop: true,
      );
      if (filled.filled) {
        return ChatPage(
          items: [for (final held in filled.held) held.item],
          lead: filled.lead,
          before: filled.before,
        );
      }
    }
    if (lead == null) return null;
    return ChatPage(
      items: [for (final held in above) held.item],
      lead: lead,
      before: next,
    );
  }

  /// Up to [count] pieces of chat [chatId]'s history above [cursor], read
  /// by its kept [map]'s pieces (S598), each as the thread draws it whole,
  /// the one the cursor falls in up to the cursor: a message from where it
  /// starts to where the next piece does; a run as its last four lines,
  /// read from where the first of them starts, and before them a rest for
  /// its places (A170), each of Ruddr's own lines among those held on its
  /// own between the rests of the places around it. Ruddr's own lines come
  /// where the map placed them, those it didn't hold by their time. Null
  /// where the map can't tell them: a cursor past where it's cut, a piece
  /// it couldn't place, a run whose place at the cursor its lead doesn't
  /// tell, or a transcript of theirs that's gone or was written anew, the
  /// chat's map then read whole again (S922; [_holdsAcross]). [leadAt],
  /// where known, is where the turns and the run stand at the cursor, the
  /// newer page's lead, which a run the cursor falls in reads its places
  /// above it from; else it is read there.
  /// [heldBelow], where known, is how many of that run's places the pages
  /// below the cursor hold: its last four lines are read above the cursor
  /// only as far as those don't hold them.
  ///
  /// Its pieces are read newest first through [pass], as the map's own cut
  /// reads (S475): those that follow on one another as one, the places a
  /// rest stands for left out, each line read and parsed once (S727). The
  /// pieces above these go on through the same [pass]. All of their lines
  /// are read in one go off the server's loop (S808; [LinesAside.take]), as
  /// the map says where each starts. The chat's own [lines] are as its page
  /// asked for them.
  Future<_PiecesRead?> _piecesBefore(
    Chat chat,
    int chatId,
    KeptMap map, {
    required List<ChatTranscript> rows,
    required List<ChatItem> lines,
    required String cursor,
    required int count,
    required PagesPass pass,
    ChatPageLead? leadAt,
    int? heldBelow,
  }) async {
    final pieces = map.pieces;
    if (pieces == null) return null;
    final at = TranscriptService._decode(cursor, rows);
    final path = at.path;
    final files = _partFiles(
      chatId,
      path.reversed.toList(),
      current: rows.lastOrNull,
    );
    final last = files.length - 1;
    final cut = map.cutTo[files[last].key];
    final end =
        at.offset ??
        files[last].to ??
        await TranscriptService._lineEndOf(files[last].path);
    if (cut == null || cut.offset < end) return null;
    final cursorAt = (file: last, offset: end);
    // Where a piece's line is: in the part of its transcript that holds it
    // (S648).
    _Spot? spotOf(LinePlace? place) => switch (place) {
      null => null,
      final place => switch (TranscriptService._fileHolding(
        files,
        place.session,
        place.offset,
      )) {
        < 0 => null,
        final file => (file: file, offset: place.offset),
      },
    };
    // Whether a newer transcript is cut too, or a newer part of one: the
    // map's pieces then go on past the cursor's.
    final newerCut = _partFiles(
      chatId,
      rows,
    ).skip(path.length).any((file) => TranscriptService._isCutInto(map, file));
    final atCutEnd = end == cut.offset && !newerCut;
    final until = at.until;
    bool aboveCursor(KeptPiece piece) {
      final spot = spotOf(piece.place);
      final timed = until == null || piece.at.isBefore(until);
      if (piece.place == null) return atCutEnd && timed;
      if (spot == null) return false;
      if (_spotBefore(spot, cursorAt)) return true;
      return spot == cursorAt && piece.recorded != null && timed;
    }

    var stop = pieces.length;
    while (stop > 0 && !aboveCursor(pieces[stop - 1])) {
      stop--;
    }
    if (stop == 0) {
      return (held: const <Held>[], lead: null, before: null, reads: 0);
    }
    // Whether the cursor stands where the next piece starts, the newest
    // piece above it whole; else it falls in that piece. At the map's
    // end, a run may go on past where it's cut, its last four lines
    // there: it's read as one the cursor falls in.
    final aligned = stop < pieces.length
        ? spotOf(pieces[stop].place) == cursorAt
        : atCutEnd && pieces.last.kind != PieceKind.run;
    // The top, a piece that starts a line, and with every piece that
    // starts where it does; a run across compactions from its first (S1032).
    var top = max(0, stop - count);
    while (top > 0 &&
        (pieces[top].place == null ||
            pieces[top].place!.skip > 0 ||
            spotOf(pieces[top - 1].place) == spotOf(pieces[top].place) ||
            _goesOnFromAbove(pieces, top))) {
      top--;
    }
    for (var index = top; index < stop; index++) {
      final piece = pieces[index];
      // One of the transcripts' that its cut couldn't place.
      if (piece.place == null && piece.recorded == null) return null;
      if (piece.place != null && spotOf(piece.place) == null) return null;
      for (final line in piece.open) {
        if (line.place == null && line.recorded == null) return null;
        if (line.place != null && spotOf(line.place) == null) return null;
      }
    }
    final first = [
      for (final piece in pieces.getRange(top, stop))
        ?spotOf(piece.place)?.file,
    ].firstOrNull;
    if (!await _holdsAcross(chatId, map, [
      for (final file in files.skip(first ?? last)) file.key,
    ])) {
      return null;
    }
    final byId = {for (final line in lines) line.id: line};
    // Where the piece after [index] starts, the cursor's place for the
    // newest piece above it.
    ({_Spot spot, int skip}) endOf(int index) {
      for (var next = index + 1; next < stop; next++) {
        if (spotOf(pieces[next].place) case final spot?) {
          return (spot: spot, skip: pieces[next].place!.skip);
        }
      }
      return (spot: cursorAt, skip: 0);
    }

    // The cursor a page reads back from to reach the pieces before the
    // one at [index]: where it starts.
    String cursorBefore(int index) {
      if (index == stop) return cursor;
      final piece = pieces[index];
      // One of Ruddr's own at the map's end starts at the cursor.
      final place = piece.place;
      return TranscriptService._encode(
        place?.offset ?? end,
        // From the part it starts in on (S648): [path] is newest first.
        place == null ? path : path.sublist(last - spotOf(place)!.file),
        until: piece.at,
        turn: (yours: piece.lead.yours, start: piece.lead.start),
        run: piece.lead.run,
      );
    }

    // The first piece after the one at [index] a cursor can start at: one
    // that starts a line of the transcripts, not one in a line a piece
    // before it starts, as Claude writes your message and the mail it took
    // on one line. A cursor holds no place within a line, so a page read
    // back from that one's start reaches the whole line.
    int lineAfter(int index) {
      var next = index + 1;
      while (next < stop && (pieces[next].place?.skip ?? 0) > 0) {
        next++;
      }
      return next;
    }

    // What it shows of each run, and where the lines it reads of each piece
    // start: one of Ruddr's own the transcripts end with reads none, nor
    // does a run whose lines above the cursor are the rest's.
    final runs = <int, _RunShown>{};
    final starts = <int, LinePlace>{};
    for (var index = top; index < stop; index++) {
      final piece = pieces[index];
      if (piece.kind == PieceKind.run) {
        final run = await _runShown(
          chat,
          chatId,
          piece,
          files: files,
          rows: rows,
          at: at,
          cursorAt: cursorAt,
          whole: index < stop - 1 || aligned,
          spotOf: spotOf,
          lines: lines,
          told: index == stop - 1 ? leadAt : null,
          heldBelow: index == stop - 1 ? heldBelow : null,
        );
        if (run == null) return null;
        runs[index] = run;
        if (run.placed.firstOrNull?.place case final place?) {
          starts[index] = place;
        }
      } else if (piece.place case final place?) {
        starts[index] = place;
      }
    }
    // Each line read whole, by its agent's adapter (S648), as far as a page
    // scans at once.
    final aside = _linesAsideOf(chat);
    final (pager: paged, :adapterOf) = _pagerOf(
      chat,
      _adaptersOf(chat, pass: pass, aside: aside),
    );
    final pager = TranscriptPager(
      adapter: paged.adapter,
      window: paged.window,
      maxWindow: paged.maxWindow,
      minItems: 1 << 62,
      maxScan: paged.maxScan,
      lookAhead: paged.lookAhead,
      firstWindow: paged.firstWindow,
    );
    // The stretches of lines they read, newest first.
    final stretches = <({_Spot from, _Spot to})>[];
    for (var index = stop - 1; index >= top; index--) {
      final start = starts[index];
      if (start == null) continue;
      final from = spotOf(start)!;
      final (spot: to, :skip) = endOf(index);
      if (!_drawnBefore((spot: from, index: start.skip), to, skip)) continue;
      final newer = stretches.lastOrNull;
      if (newer != null && !_spotBefore(to, newer.from)) {
        stretches.last = (
          from: _spotBefore(from, newer.from) ? from : newer.from,
          to: newer.to,
        );
      } else {
        stretches.add((
          from: from,
          to: skip == 0
              ? to
              : await _lineEndAt(files, to, max: pager.maxWindow),
        ));
      }
    }
    await aside.take(files, [
      for (final (:from, :to) in stretches)
        (
          from: PagePosition(from.file, from.offset),
          to: PagePosition(to.file, to.offset),
        ),
    ], pager);
    final ledgerOf = _ledgerOf(chat);
    final pages = <({List<ChatItem> items, Map<String, _DrawnPlace> at})>[];
    for (final (:from, :to) in stretches) {
      final until = PagePosition(from.file, from.offset);
      PagePosition? before = PagePosition(to.file, to.offset);
      while (before != null &&
          (before.index != until.index || before.offset != until.offset)) {
        final drawn = <String, _DrawnPlace>{};
        final page = await pager.page(
          files,
          before: before,
          ledgerOf: ledgerOf,
          pass: pass,
          aside: aside,
          until: until,
          adapterOf: adapterOf,
          drawnAt: (key, offset, items) {
            final file = TranscriptService._fileHolding(files, key, offset);
            if (file < 0) return;
            for (final (index, item) in items.indexed) {
              drawn[item.id] = (
                spot: (file: file, offset: offset),
                index: index,
              );
            }
          },
        );
        pages.add((items: page.items, at: drawn));
        before = page.before;
      }
    }
    // Once all of it is read, a compaction's context among it.
    await pager.endPass(files, pass, adapterOf: adapterOf);
    final read = [
      for (final (:items, :at) in pages.reversed)
        for (final item in items)
          if (at[item.id] case final at?) (item: item, at: at),
    ];
    // The items of the piece at [index], from where its lines start to where
    // the next piece does, a line they share cut where that one's items
    // start; a lost connection's tries' lines left out (S244).
    List<ChatItem> itemsOf(int index) {
      final start = starts[index];
      if (start == null) return const [];
      final from = spotOf(start)!;
      final (spot: to, :skip) = endOf(index);
      return withoutTries(
        [
          for (final (:item, :at) in read)
            if (!_drawnBefore(at, from, start.skip) &&
                _drawnBefore(at, to, skip))
              item,
        ],
        lines,
        limits: _limitsOf(chatId),
      );
    }

    final held = <Held>[];
    for (var index = top; index < stop; index++) {
      final piece = pieces[index];
      final from = cursorBefore(lineAfter(index));
      if (runs[index] case final run?) {
        held.addAll([
          for (final item in _runOf(
            piece,
            run,
            read: itemsOf(index),
            restAt: from,
            byId: byId,
          ))
            (item: item, from: from),
        ]);
        continue;
      }
      final items = <ChatItem>[
        if (piece.recorded case final id?) ?byId[id],
        ...RunStamper(piece.lead.run).stampAll(
          // The agent's words that are a message of their own in a turn that
          // isn't yours are to you, as its map read them (S941).
          piece.kind == PieceKind.message && !piece.lead.yours
              ? [
                  for (final item in itemsOf(index))
                    isAgentWords(item) ? item.copyWith(toYou: true) : item,
                ]
              : itemsOf(index),
        ),
      ];
      final joined = TranscriptService._byTime([
        for (final id in piece.joined) ?byId[id],
      ]);
      held.addAll([
        for (final item in TranscriptService._merged(items, joined))
          (item: item, from: from),
      ]);
    }
    // Ruddr's own lines the map didn't hold, by their time, and each that
    // stands for one of the transcripts' items in that item's place, with
    // its stamp (S204, S238).
    final served = {for (final held in held) held.item.id: held.item};
    final unheld = <ChatItem>[];
    for (final line in lines) {
      final item = served[line.id];
      if (item != null) {
        if (item.fromTranscript == true) {
          unheld.add(line.copyWith(runId: item.runId, runAt: item.runAt));
        }
      } else if (!map.recorded.contains(line.id) &&
          !line.at.isBefore(pieces[top].at) &&
          (until == null || line.at.isBefore(until))) {
        unheld.add(line);
      }
    }
    final merged = unheld.isEmpty
        ? held
        : _heldMerged(held, TranscriptService._byTime(unheld), from: cursor);
    return (
      held: merged,
      lead: _leadOfPiece(
        pieces[top],
        [for (final held in merged) held.item],
        pieces.sublist(top, stop),
      ),
      before: top == 0 ? null : cursorBefore(top),
      reads: pages.length,
    );
  }

  /// [held], with [lines], Ruddr's own, among them by time, each that
  /// stands for one of their items by its id in that item's place, as
  /// [TranscriptService._merged] merges them; each read back from the
  /// cursor of the item after it, [from] after the last.
  List<Held> _heldMerged(
    List<Held> held,
    List<ChatItem> lines, {
    required String from,
  }) {
    final items = TranscriptService._merged([
      for (final each in held) each.item,
    ], lines);
    final fromOf = {for (final each in held) each.item.id: each.from};
    final out = <Held>[];
    for (var index = items.length - 1; index >= 0; index--) {
      final item = items[index];
      final at = fromOf[item.id] ?? out.firstOrNull?.from ?? from;
      out.insert(0, (item: item, from: at));
    }
    return out;
  }

  /// Whether the one of [pieces] at [index] is of the run the thread draws the
  /// one above it in (S1032): a compaction under a run or another, or a run under
  /// a compaction. Ruddr's resume there may begin a run of its own, which no
  /// piece tells.
  static bool _goesOnFromAbove(List<KeptPiece> pieces, int index) =>
      _isCompaction(pieces, index)
      ? pieces[index - 1].kind == PieceKind.run ||
            _isCompaction(pieces, index - 1)
      : pieces[index].kind == PieceKind.run && _isCompaction(pieces, index - 1);

  /// Whether the one of [pieces] at [index] is a compaction: of the transcripts'
  /// own lines alone, the one that starts no turn of yours, as a routine's run
  /// does.
  static bool _isCompaction(List<KeptPiece> pieces, int index) {
    final piece = pieces[index];
    if (piece.kind != PieceKind.alone || piece.recorded != null) return false;
    final after = pieces.elementAtOrNull(index + 1)?.lead;
    return after == null || !after.yours || after.start == piece.lead.start;
  }

  /// Where the line of [files] at [at] ends, just past its newline; [at]
  /// itself where none starts there, or one longer than [max].
  static Future<_Spot> _lineEndAt(
    List<TranscriptFile> files,
    _Spot at, {
    required int max,
  }) async {
    final text = await TranscriptService._lineAt(
      files[at.file].path,
      at.offset,
      max: max,
    );
    if (text == null) return at;
    return (file: at.file, offset: at.offset + utf8.encode(text).length + 1);
  }

  /// What a page shows of [piece], a run of chat [chatId], of its [files]
  /// (S598): all of its places and its last four lines; or, not [whole],
  /// what lies above the cursor [at] in it, which stands at [cursorAt].
  /// Where the turns and the run stand at the cursor is [told] where the
  /// page below it told them, else read there; how many of its places the
  /// pages below hold, [heldBelow] where known. Null where its place at the
  /// cursor isn't told.
  Future<_RunShown?> _runShown(
    Chat chat,
    int chatId,
    KeptPiece piece, {
    required List<TranscriptFile> files,
    required List<ChatTranscript> rows,
    required ({
      int? offset,
      List<ChatTranscript> path,
      DateTime? until,
      _Told? turn,
      OpenRun? run,
    })
    at,
    required _Spot cursorAt,
    required bool whole,
    required _Spot? Function(LinePlace? place) spotOf,
    required List<ChatItem> lines,
    ChatPageLead? told,
    int? heldBelow,
  }) async {
    // Its places above the cursor, and where the turns stand there.
    var places = piece.places;
    ChatPageLead? atCursor;
    if (!whole && told != null && told.runId == piece.runId) {
      final runAt = told.runAt;
      if (runAt == null ||
          runAt < piece.from ||
          runAt > piece.from + piece.places) {
        return null;
      }
      places = runAt - piece.from;
      atCursor = told;
    } else if (!whole) {
      final start = PagePosition(cursorAt.file, at.offset);
      final above = [
        for (final line in lines)
          if (at.until == null || line.at.isBefore(at.until!)) line,
      ];
      final (:lead, turn: _) = await _leadOf(
        chat,
        chatId,
        rows: rows,
        files: files,
        start: start,
        page: const [],
        lines: above,
        chatLines: lines,
        readBack: () => _leadBefore(
          chat,
          files,
          start,
          const [],
          told: at.turn,
          lines: above,
          transcript: const [],
          runAfter: at.run,
        ),
      );
      final runAt = lead?.runAt;
      if (lead == null ||
          runAt == null ||
          lead.runId != piece.runId ||
          runAt < piece.from ||
          runAt > piece.from + piece.places) {
        return null;
      }
      places = runAt - piece.from;
      atCursor = lead;
    }
    // Its last four lines above the cursor: those of the transcripts by
    // their places, the newest of its places; Ruddr's own by theirs. Above
    // the cursor, only those of its last four that the pages below don't
    // hold, [heldBelow] of its places, or as many as it holds below there.
    var open = [
      for (final line in piece.open)
        if (whole ||
            (line.place != null &&
                _spotBefore(spotOf(line.place)!, cursorAt)) ||
            (line.recorded != null && _ruddrAt(piece, line.recorded!) < places))
          line,
    ];
    if (!whole) {
      final below = heldBelow ?? piece.places - places;
      var need = max(0, runOpenLines - below);
      var from = open.length;
      for (var index = open.length - 1; index >= 0 && need > 0; index--) {
        if (open[index].place == null) continue;
        need--;
        from = index;
      }
      open = open.sublist(from);
    }
    return (
      places: places,
      open: open,
      placed: [
        for (final line in open)
          if (line.place != null) line,
      ],
      atCursor: atCursor,
    );
  }

  /// What a page holds of [piece], a run it shows [run] of (S598): its open
  /// lines, whose items are [read], and a rest for its places before them,
  /// read back from [restAt]. Ruddr's own lines among its lines, [byId] by
  /// their ids, come between the places around them.
  static List<ChatItem> _runOf(
    KeptPiece piece,
    _RunShown run, {
    required List<ChatItem> read,
    required String restAt,
    required Map<String, ChatItem> byId,
  }) {
    final (:places, :open, :placed, :atCursor) = run;
    final before = places - placed.length;
    final openIds = {for (final line in open) ?line.recorded};
    final items = <ChatItem>[];
    // The rests for its places before them, each of Ruddr's own lines
    // among those between the rests around it.
    var restFrom = 0;
    final starts = (
      yours: piece.lead.yours,
      turnEnded: piece.lead.turnEnded,
      start: piece.lead.start,
    );
    ChatPageLead leadAt(int place, TurnStand stand) => ChatPageLead(
      yours: stand.yours,
      turnEnded: stand.turnEnded,
      yourCalls: const [],
      runId: piece.runId,
      runAt: piece.from + place,
    );
    void restTo(int to, {required ChatPageLead after}) {
      if (to <= restFrom || piece.runId == null) return;
      final first = piece.from + restFrom;
      items.add(
        ChatItem(
          id: _restId(piece, first),
          kind: ChatItemKind.runRest,
          truncated: false,
          running: false,
          queued: false,
          wholeLength: to - restFrom,
          wholeAt: restAt,
          lead: after,
          at: restFrom == 0 ? piece.at : items.lastOrNull?.at ?? piece.at,
          runId: piece.runId,
          runAt: first,
          // It stands for its transcript's places (S242).
          fromTranscript: true,
        ),
      );
      restFrom = to;
    }

    // Where the turns stand among its places before its open lines: as
    // its lines after its first leave them, or, where they don't all,
    // as they stand at its open lines.
    final inner = piece.steady ? piece.inner : null;
    final hidden = inner ?? open.firstOrNull?.stand ?? starts;
    // One at the rest's end stands between it and the open lines.
    for (final line in piece.ruddrs) {
      if (line.at > before || openIds.contains(line.id)) continue;
      restTo(line.at, after: leadAt(line.at, hidden));
      if (byId[line.id] case final item?) items.add(item);
    }
    restTo(
      before,
      after: open.isEmpty && atCursor != null
          ? atCursor
          : leadAt(before, open.firstOrNull?.stand ?? hidden),
    );
    // Its open lines, each of Ruddr's own before the first place after it.
    final stamped = RunStamper((
      id: piece.runId,
      at: piece.from + before,
    )).stampAll(read);
    final ruddrs = [
      for (final line in piece.ruddrs)
        if (openIds.contains(line.id)) line,
    ];
    var next = 0;
    for (final item in stamped) {
      while (next < ruddrs.length &&
          item.runAt != null &&
          item.runId == piece.runId &&
          piece.from + ruddrs[next].at <= item.runAt!) {
        if (byId[ruddrs[next].id] case final line?) items.add(line);
        next++;
      }
      items.add(item);
    }
    for (final line in ruddrs.skip(next)) {
      if (byId[line.id] case final item?) items.add(item);
    }
    final joined = TranscriptService._byTime([
      for (final id in piece.joined)
        if (byId[id] case final line?)
          if (placed.isEmpty || !line.at.isBefore(placed.first.at)) line,
    ]);
    return joined.isEmpty ? items : TranscriptService._merged(items, joined);
  }

  /// [filled], chat [chatId]'s fill, whose top, a run, it holds from its
  /// last four lines, with that run held whole where its kept [map]'s
  /// pieces hold its start (S598): a rest for its places above them, each
  /// of Ruddr's own lines among those between the rests around it, read
  /// back from where the fill's next page reads on; and the cursor above
  /// the run, so a scroll up reads on from above it. As it is where the
  /// map holds no such run, or its start where a cursor can't tell it; null
  /// where the run goes on above a compaction (S1032), whose pieces are to be
  /// read for it. The chat's own [lines] are as its fill asked for them.
  Future<Filled?> _wholeTop(
    Chat chat,
    int chatId,
    Filled filled,
    KeptMap? map,
    List<ChatTranscript> rows,
    List<ChatItem> lines,
  ) async {
    final pieces = map?.pieces;
    final first = filled.held.firstOrNull?.item;
    final lead = filled.lead;
    final runAt = first?.runAt;
    // Its top, a run it holds from a line after the run's first.
    if (pieces == null ||
        first == null ||
        lead == null ||
        runAt == null ||
        first.runId == null ||
        lead.runId != first.runId ||
        lead.runAt != runAt ||
        ThreadFold.at(lead, createdAt: chat.createdAt).take(first) !=
            FoldStep.run) {
      return filled;
    }
    // The map's run it is a line of: its last, which may go on past where
    // the map is cut, or one that holds the line's place.
    var index = pieces.length - 1;
    while (index >= 0 &&
        !(pieces[index].kind == PieceKind.run &&
            pieces[index].runId == first.runId &&
            pieces[index].from <= runAt &&
            (index == pieces.length - 1 ||
                runAt < pieces[index].from + pieces[index].places))) {
      index--;
    }
    if (index < 0) return filled;
    if (index > 0 && _goesOnFromAbove(pieces, index)) return null;
    final piece = pieces[index];
    final place = piece.place;
    final before = runAt - piece.from;
    if (before <= 0 ||
        place == null ||
        place.skip > 0 ||
        (index > 0 && pieces[index - 1].place == place)) {
      return filled;
    }
    // The part of its transcript it starts in (S648), where a cursor above
    // it reads on from.
    final files = _partFiles(chatId, rows);
    final file = TranscriptService._fileHolding(
      files,
      place.session,
      place.offset,
    );
    if (index > 0 && file < 0) return filled;
    final above = switch (filled.before) {
      final before? => TranscriptService._decode(before, rows).path.length,
      null => 0,
    };
    if (!await _holdsAcross(chatId, map!, [
      place.session,
      for (final each in files.take(above).skip(max(file, 0))) each.key,
    ])) {
      final now = await _keptMapFor(chat, chatId, rows, lines);
      return _wholeTop(chat, chatId, filled, now, rows, lines);
    }
    final byId = {for (final line in lines) line.id: line};
    final rests = <ChatItem>[];
    var restFrom = 0;
    final hidden =
        (piece.steady ? piece.inner : null) ??
        (yours: lead.yours, turnEnded: lead.turnEnded, start: null);
    void restTo(int to, ChatPageLead after) {
      if (to <= restFrom) return;
      rests.add(
        ChatItem(
          id: _restId(piece, piece.from + restFrom),
          kind: ChatItemKind.runRest,
          truncated: false,
          running: false,
          queued: false,
          wholeLength: to - restFrom,
          wholeAt: filled.before,
          lead: after,
          at: restFrom == 0 ? piece.at : rests.lastOrNull?.at ?? piece.at,
          runId: piece.runId,
          runAt: piece.from + restFrom,
          // It stands for its transcript's places (S242).
          fromTranscript: true,
        ),
      );
      restFrom = to;
    }

    // One at the rest's end stands between it and the fill's lines, unless
    // the fill holds it.
    final shown = {for (final held in filled.held) held.item.id};
    for (final line in piece.ruddrs) {
      if (line.at > before) break;
      if (shown.contains(line.id)) continue;
      restTo(
        line.at,
        ChatPageLead(
          yours: hidden.yours,
          turnEnded: hidden.turnEnded,
          yourCalls: const [],
          runId: piece.runId,
          runAt: piece.from + line.at,
        ),
      );
      if (byId[line.id] case final item?) rests.add(item);
    }
    restTo(before, lead);
    final path = rows.reversed.toList();
    return (
      held: [
        for (final item in rests) (item: item, from: filled.before),
        ...filled.held,
      ],
      lead: ChatPageLead(
        yours: piece.lead.yours,
        turnEnded: piece.lead.turnEnded,
        yourCalls: lead.yourCalls,
        runId: piece.lead.run.id,
        runAt: piece.lead.run.at,
      ),
      before: index == 0
          ? null
          : TranscriptService._encode(
              place.offset,
              path.sublist(path.length - 1 - file),
              until: piece.at,
              turn: (yours: piece.lead.yours, start: piece.lead.start),
              run: piece.lead.run,
            ),
      filled: true,
    );
  }

  /// The id of a rest of [piece], a run, from its place [first] in its
  /// run: named by the first line it stands for, as a fill's rests are
  /// ([restFirstId]), at the piece's first place; else by the run and
  /// that place, as no line names it.
  static String _restId(KeptPiece piece, int first) =>
      first == piece.from && piece.firstId != null
      ? '$restPrefix${piece.firstId}'
      : '$restPrefix${piece.runId}@$first';

  /// How many of [piece]'s places come before its own line [id].
  static int _ruddrAt(KeptPiece piece, String id) =>
      piece.ruddrs.firstWhere((line) => line.id == id).at;

  /// Where the turns stand as [piece] begins, a page's lead whose [items]
  /// begin with it (S598): with the calls of yours made before it that a
  /// notice among them names, where none of them made it, as [pieces], the
  /// page's, keep them.
  static ChatPageLead _leadOfPiece(
    KeptPiece piece,
    List<ChatItem> items,
    List<KeptPiece> pieces,
  ) {
    final made = {
      for (final item in items)
        if (item.kind == ChatItemKind.toolCall) ?item.toolCallId,
    };
    final yours = {for (final piece in pieces) ...piece.calls};
    return ChatPageLead(
      yours: piece.lead.yours,
      turnEnded: piece.lead.turnEnded,
      yourCalls: [
        for (final item in items)
          if (item.kind == ChatItemKind.notice)
            if (item.toolCallId case final call?
                when !made.contains(call) && yours.contains(call))
              call,
      ],
      runId: piece.lead.run.id,
      runAt: piece.lead.run.at,
    );
  }
}
