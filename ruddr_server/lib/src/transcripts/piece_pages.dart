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
  Future<ChatPage?> _piecesPage(Chat chat, int chatId, String before) async {
    final rows = await _shownOf(chatId);
    final map = await _keptMapFor(
      chat,
      chatId,
      rows,
      await _recordedLinesOf(chatId),
    );
    if (map == null || map.pieces == null) return null;
    final view = fillView?.call();
    var above = <Held>[];
    ChatPageLead? lead;
    String? next = before;
    while (next != null) {
      final read = await _piecesBefore(
        chat,
        chatId,
        map,
        rows: rows,
        cursor: next,
        count: piecesPerPage,
        leadAt: lead,
      );
      if (read == null) break;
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
  /// it couldn't place, or a run whose place at the cursor its lead
  /// doesn't tell. [leadAt], where known, is where the turns and the run
  /// stand at the cursor, the newer page's lead, which a run the cursor
  /// falls in reads its places above it from; else it is read there.
  /// [heldBelow], where known, is how many of that run's places the pages
  /// below the cursor hold: its last four lines are read above the cursor
  /// only as far as those don't hold them.
  Future<_PiecesRead?> _piecesBefore(
    Chat chat,
    int chatId,
    KeptMap map, {
    required List<ChatTranscript> rows,
    required String cursor,
    required int count,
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
    final newerCut = _partFiles(chatId, rows)
        .skip(path.length)
        .any(
          (file) => switch (map.cutTo[file.key]) {
            final cut? => file.from == 0 || cut.offset > file.from,
            null => false,
          },
        );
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
    // starts where it does.
    var top = max(0, stop - count);
    while (top > 0 &&
        (pieces[top].place == null ||
            pieces[top].place!.skip > 0 ||
            spotOf(pieces[top - 1].place) == spotOf(pieces[top].place))) {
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
    final lines = await _recordedLinesOf(chatId);
    final byId = {for (final line in lines) line.id: line};
    final ledgerOf = _ledgerOf(chat);
    // A piece's lines are read whole, from where it starts to where the
    // next does, as far as a page scans, each by its agent's (S648).
    final (pager: paged, :adapterOf) = _pagerOf(chat, _adaptersOf(chat));
    final pager = TranscriptPager(
      adapter: paged.adapter,
      window: paged.window,
      maxWindow: paged.maxWindow,
      minItems: 1 << 62,
      maxScan: paged.maxScan,
      lookAhead: paged.lookAhead,
      firstWindow: paged.firstWindow,
    );
    var reads = 0;

    // The items of the lines from [from] to [to], as a page draws them, the
    // first [from]'s skip of its line's and those from [to]'s skip on of
    // its line's left out, as other pieces' items; a lost connection's
    // tries' lines left out (S244).
    Future<List<ChatItem>> spanOf(LinePlace from, _Spot to, int toSkip) async {
      final start = spotOf(from)!;
      if (!_spotBefore(start, to) && toSkip == 0) return const [];
      var stopAt = to.offset;
      if (toSkip > 0) {
        final text = await TranscriptService._lineAt(
          files[to.file].path,
          to.offset,
          max: pager.maxWindow,
        );
        if (text == null) return const [];
        stopAt = to.offset + utf8.encode(text).length + 1;
      }
      final drawnAt =
          Map<ChatItem, ({int file, int offset, int index})>.identity();
      final read = <ChatItem>[];
      PagePosition? before = PagePosition(to.file, stopAt);
      final untilAt = PagePosition(start.file, start.offset);
      while (before != null &&
          (before.index != untilAt.index || before.offset != untilAt.offset)) {
        reads++;
        final page = await pager.page(
          files,
          before: before,
          ledgerOf: ledgerOf,
          until: untilAt,
          adapterOf: adapterOf,
          drawnAt: (key, offset, items) {
            final file = TranscriptService._fileHolding(files, key, offset);
            if (file < 0) return;
            for (final (index, item) in items.indexed) {
              drawnAt[item] = (file: file, offset: offset, index: index);
            }
          },
        );
        read.insertAll(0, page.items);
        before = page.before;
      }
      // Whether [item] is another piece's, drawn by the first line before
      // the piece's or by the last from the next's on.
      bool others(ChatItem item) => switch (drawnAt[item]) {
        null => false,
        final line =>
          (line.file == start.file &&
                  line.offset == start.offset &&
                  line.index < from.skip) ||
              (line.file == to.file &&
                  line.offset == to.offset &&
                  line.index >= toSkip),
      };
      return withoutTries([
        for (final item in read)
          if (!others(item)) item,
      ], lines);
    }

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

    final held = <Held>[];
    for (var index = top; index < stop; index++) {
      final piece = pieces[index];
      final from = cursorBefore(lineAfter(index));
      final span = endOf(index);
      final items = <ChatItem>[
        if (piece.recorded case final id?) ?byId[id],
      ];
      if (piece.kind != PieceKind.run) {
        if (piece.place case final place?) {
          final read = await spanOf(place, span.spot, span.skip);
          items.addAll(RunStamper(piece.lead.run).stampAll(read));
        }
        final joined = TranscriptService._byTime([
          for (final id in piece.joined) ?byId[id],
        ]);
        held.addAll([
          for (final item in TranscriptService._merged(items, joined))
            (item: item, from: from),
        ]);
        continue;
      }
      final run = await _runOf(
        chat,
        chatId,
        piece,
        files: files,
        rows: rows,
        at: at,
        cursorAt: cursorAt,
        whole: index < stop - 1 || aligned,
        spotOf: spotOf,
        span: span,
        spanOf: spanOf,
        restAt: from,
        byId: byId,
        lines: lines,
        told: index == stop - 1 ? leadAt : null,
        heldBelow: index == stop - 1 ? heldBelow : null,
      );
      if (run == null) return null;
      held.addAll([for (final item in run) (item: item, from: from)]);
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
      reads: reads,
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

  /// What a page holds of [piece], a run of chat [chatId], read where its
  /// [files] hold it (S598): its last four lines, read from where the
  /// first starts to where the next piece does, [span], and a rest for its
  /// places before them, read back from [restAt]; or, not [whole], what
  /// lies above the cursor [at] in it, which stands at [cursorAt]: its
  /// lines there of its last four, and a rest for its places before them.
  /// Ruddr's own lines among its lines, [byId] by their ids, come between
  /// the places around them. Where the turns and the run stand at the
  /// cursor is [told] where the page below it told them, else read there;
  /// how many of its places the pages below hold, [heldBelow] where known.
  /// Null where its place at the cursor isn't told.
  Future<List<ChatItem>?> _runOf(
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
    required ({_Spot spot, int skip}) span,
    required Future<List<ChatItem>> Function(
      LinePlace from,
      _Spot to,
      int toSkip,
    )
    spanOf,
    required String restAt,
    required Map<String, ChatItem> byId,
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
      final lead = await _leadOf(
        chat,
        chatId,
        rows: rows,
        files: files,
        start: PagePosition(cursorAt.file, at.offset),
        page: const [],
        lines: [
          for (final line in lines)
            if (at.until == null || line.at.isBefore(at.until!)) line,
        ],
        chatLines: lines,
        readBack: () => _leadBefore(
          chat,
          files,
          PagePosition(cursorAt.file, at.offset),
          const [],
          told: at.turn,
          lines: [
            for (final line in lines)
              if (at.until == null || line.at.isBefore(at.until!)) line,
          ],
          transcript: const [],
          runAfter: at.run,
        ),
      );
      final runAt = lead.lead?.runAt;
      if (lead.lead == null ||
          runAt == null ||
          lead.lead!.runId != piece.runId ||
          runAt < piece.from ||
          runAt > piece.from + piece.places) {
        return null;
      }
      places = runAt - piece.from;
      atCursor = lead.lead;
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
    final placed = open.where((line) => line.place != null).toList();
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
    final read = placed.isEmpty
        ? const <ChatItem>[]
        : RunStamper((
            id: piece.runId,
            at: piece.from + before,
          )).stampAll(
            await spanOf(
              placed.first.place!,
              whole ? span.spot : cursorAt,
              whole ? span.skip : 0,
            ),
          );
    final ruddrs = [
      for (final line in piece.ruddrs)
        if (openIds.contains(line.id)) line,
    ];
    var next = 0;
    for (final item in read) {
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
  /// map holds no such run, or its start where a cursor can't tell it.
  Future<Filled> _wholeTop(
    Chat chat,
    int chatId,
    Filled filled,
    KeptMap? map,
    List<ChatTranscript> rows,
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
    final piece = pieces[index];
    final place = piece.place;
    final before = runAt - piece.from;
    if (before <= 0 ||
        place == null ||
        place.skip > 0 ||
        (index > 0 && pieces[index - 1].place == place)) {
      return filled;
    }
    final byId = {
      for (final line in await _recordedLinesOf(chatId)) line.id: line,
    };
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
    // The part of its transcript it starts in (S648), where a cursor above
    // it reads on from.
    final file = index == 0
        ? null
        : TranscriptService._fileHolding(
            _partFiles(chatId, rows),
            place.session,
            place.offset,
          );
    if (file != null && file < 0) return filled;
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
      before: file == null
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
