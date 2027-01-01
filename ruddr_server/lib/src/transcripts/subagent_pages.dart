part of 'transcript_service.dart';

/// A subagent of a chat's (S976), as its own record tells it: that [record];
/// the subagent it was [startedBy], null for the chat's agent; the transcript
/// that tells its start, [startedIn]; the chat's own whose session's it is,
/// [transcript]; and the [agent] whose it is.
typedef ChatSubagent = ({
  SubagentRecord record,
  String? startedBy,
  String startedIn,
  String transcript,
  AgentKind agent,
});

/// A command a chat's agent left running, or a subagent of its (S976): it, as
/// its transcript told its start, [run], with what its own ledger tells of it,
/// [ran], null for an agent whose commands' only record is their end's; and
/// that transcript, [toldIn], with where that record starts there, [recordAt],
/// null until it lands and for an agent that keeps none; the chat's own whose
/// session's it is, [transcript]; and the [agent].
typedef CommandRan = ({
  LeftRun run,
  RanRun? ran,
  String toldIn,
  int? recordAt,
  String transcript,
  AgentKind agent,
});

/// How a run ended, with its tokens and its time, each null where none tells
/// (S976).
typedef RunEnded = ({RunEnd end, int? tokens, Duration? took});

/// The runs of a chat's subagents, each read out of its own transcript as the
/// chat's is (S976; design page 150, *What a click opens*): the same pager, the
/// same tail and its agent's own adapter, made for a subagent's lines
/// ([adapterFor]); and what became of what a chat's agent ran beside its turns,
/// by each transcript's own ledger ([RunLedger]).
extension SubagentPages on TranscriptService {
  /// Chat [chatId]'s subagent [id], of any of its transcripts, the newest
  /// first, or started by another of its subagents; null for one none of them
  /// started, or whose record is gone.
  Future<ChatSubagent?> subagentOf(int chatId, String id) async {
    final chat = chatOf(chatId);
    if (chat == null) return null;
    for (final row in (await transcriptsOf(chatId)).reversed) {
      final agent = row.writtenBy(chat.agentKind);
      final records = programOf(agent)?.subagentRecordsOf(row.path);
      if (records == null) continue;
      final record = await _recordOf(records, id);
      if (record == null) continue;
      bool isAgents(SubagentRecord record) => switch (record.startedBy) {
        final by? => by == row.sessionId,
        null => true,
      };
      if (isAgents(record)) {
        return (
          record: record,
          startedBy: null,
          startedIn: row.path,
          transcript: row.path,
          agent: agent,
        );
      }
      // One a subagent of its started, however deep.
      final by = await _recordOf(records, record.startedBy!);
      var above = by;
      for (var deep = 0; above != null && deep < _deepest; deep++) {
        if (isAgents(above)) {
          return (
            record: record,
            startedBy: by!.id,
            startedIn: by.path,
            transcript: row.path,
            agent: agent,
          );
        }
        above = await _recordOf(records, above.startedBy!);
      }
    }
    return null;
  }

  /// How many subagents one started another through, at most.
  static const _deepest = 16;

  static Future<SubagentRecord?> _recordOf(
    SubagentRecords records,
    String id,
  ) => records.of(
    LeftRun(
      id: id,
      kind: BackgroundRunKind.subagent,
      since: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
    ),
  );

  /// The page of [subagent]'s run, chat [chatId]'s, ending at the cursor
  /// [before], or its newest, as [page] reads a chat's: from its own first line,
  /// past the copy of its agent's history it may begin with. Each call of its
  /// that started a subagent says what became of it.
  ///
  /// Throws [FormatException] for a cursor this server did not make.
  Future<ChatPage> subagentPage(
    int chatId,
    ChatSubagent subagent, {
    String? before,
  }) async {
    final chat = chatOf(chatId);
    if (chat == null) return ChatPage(items: [], before: null);
    final record = subagent.record;
    final at = before == null ? null : _decodeSubagent(before, record.id);
    final aside = _asideOfSubagent(subagent);
    final reader = _subagentReader(subagent);
    final page =
        await _pager(
          _subagentAdapter(chatId, subagent, aside: aside),
        ).page(
          [
            TranscriptFile(
              key: record.id,
              path: record.path,
              from: await _ownStartOf(subagent),
            ),
          ],
          before: at == null ? null : PagePosition(0, at),
          ledgerOf: (_) => reader.ledger(),
          aside: aside,
        );
    final items = await _marked(
      chatId,
      page.items,
      own: (ran: await reader.ran(), subagent: subagent),
    );
    return ChatPage(
      items: items,
      lead: page.before == null
          ? LeadReader(items, createdAt: chat.createdAt).atStart()
          : null,
      before: switch (page.before?.offset) {
        final offset? => base64Url.encode(
          utf8.encode('subagent:${record.id}:$offset'),
        ),
        null => null,
      },
    );
  }

  /// [subagent]'s own transcript to where its whole lines end, as a search reads
  /// it (FindScan); null for one that's gone.
  Future<TranscriptFile?> subagentFile(ChatSubagent subagent) async {
    final path = subagent.record.path;
    final to = await FileTail.wholeToOf(path);
    return to == null
        ? null
        : TranscriptFile(
            key: subagent.record.id,
            path: path,
            from: await _ownStartOf(subagent),
            to: to,
            agent: subagent.agent,
          );
  }

  static int _decodeSubagent(String cursor, String id) {
    try {
      if (utf8.decode(base64Url.decode(cursor)).split(':') case [
        'subagent',
        final of,
        final offset,
      ] when of == id) {
        return int.parse(offset);
      }
    } on FormatException {
      // Said below, as for any other.
    }
    throw FormatException('not a page cursor of this subagent', cursor);
  }

  /// The live tail of [subagent]'s own transcript, chat [chatId]'s, from its
  /// end, its open turn read back, as [follow] gives a chat's. Close it when
  /// done.
  ChatTail subagentTail(int chatId, ChatSubagent subagent) {
    final record = subagent.record;
    final aside = _asideOfSubagent(subagent, by: readRowsAside);
    final reader = _subagentReader(subagent);
    return ChatTail(
      adapter: _subagentAdapter(chatId, subagent, aside: aside),
      aside: aside,
      key: record.id,
      path: record.path,
      log: _log,
      ledgerOf: (_) => reader.ledger(),
    );
  }

  /// What the end of [subagent]'s own transcript tells: its context's tokens,
  /// and with [ending], how its last turn ended, where it did.
  Future<({int? tokens, TurnEnding? ending})> subagentAtEnd(
    int chatId,
    ChatSubagent subagent, {
    bool ending = false,
  }) async => _pager(_subagentAdapter(chatId, subagent)).atEnd(
    TranscriptFile(
      key: subagent.record.id,
      path: subagent.record.path,
      from: await _ownStartOf(subagent),
    ),
    ending: ending,
  );

  /// The item of [subagent]'s run, chat [chatId]'s, that starts at [at], whole
  /// ([item]).
  Future<ChatItem?> _subagentItem(
    int chatId,
    ChatSubagent subagent,
    ({String key, int offset, String id}) at,
  ) => _wholeIn(
    _subagentAdapter(chatId, subagent, wholeToolText: true),
    subagent.record.path,
    at,
  );

  /// [subagent]'s record of what it ran itself.
  Future<RunLedger?> ranBySubagent(ChatSubagent subagent) =>
      _subagentReader(subagent).ran();

  /// The ledger that tells [subagent]'s start and end: its chat's agent's, or
  /// the one of the subagent that started it.
  Future<RunLedger?> ranWith(int chatId, ChatSubagent subagent) async {
    final chat = chatOf(chatId);
    if (chat == null) return null;
    return subagent.startedBy == null
        ? _ranAt(chat, subagent.startedIn)
        : readerOfSubagentAt(subagent.startedIn, subagent.agent).ran();
  }

  /// The subagents that chat [chatId]'s agent started last in its newest
  /// transcript, oldest first, those that ended too ([LeftRunning.ran]).
  Future<List<RanRun>> newestRan(int chatId) async {
    final chat = chatOf(chatId);
    final newest = (await transcriptsOf(chatId)).lastOrNull;
    if (chat == null || newest == null) return const [];
    return (await _ranAt(chat, newest.path))?.newestSubagents(ranKept) ??
        const [];
  }

  /// The command [id] that chat [chatId]'s agent left running, in any of its
  /// transcripts, the newest first, or that its subagent [by] did; null for
  /// none.
  Future<CommandRan?> commandOf(
    int chatId,
    String id, {
    ChatSubagent? by,
  }) async {
    final chat = chatOf(chatId);
    if (chat == null) return null;
    if (by != null) {
      final reader = _subagentReader(by);
      return _commandIn(
        id,
        toldIn: by.record.path,
        transcript: by.transcript,
        agent: by.agent,
        ran: await reader.ran(),
        ledger: await reader.ledger(),
      );
    }
    for (final row in (await transcriptsOf(chatId)).reversed) {
      // One no reader holds is as its scan was kept, never read for this.
      final reader = _heldReader(chatId, row.path);
      final command = _commandIn(
        id,
        toldIn: row.path,
        transcript: row.path,
        agent: row.writtenBy(chat.agentKind),
        ran: await _ranAt(chat, row.path),
        ledger: await reader?.ledger(),
      );
      if (command != null) return command;
    }
    return null;
  }

  static CommandRan? _commandIn(
    String id, {
    required String toldIn,
    required String transcript,
    required AgentKind agent,
    required RunLedger? ran,
    required CommandLedger? ledger,
  }) {
    if (ran?.latest(id) case final command? when !command.run.isSubagent) {
      return (
        run: command.run,
        ran: command,
        toldIn: toldIn,
        transcript: transcript,
        recordAt: null,
        agent: agent,
      );
    }
    return switch (ledger?.ranAs(id)) {
      (:final run, :final recordAt) => (
        run: run,
        ran: null,
        toldIn: toldIn,
        transcript: transcript,
        recordAt: recordAt,
        agent: agent,
      ),
      null => null,
    };
  }

  /// What the record of [command] tells once it ended ([CommandRan.recordAt]);
  /// null until then, and for a line that holds none any more.
  Future<CommandRecord?> recordOf(CommandRan command) async {
    final at = command.recordAt;
    if (at == null) return null;
    final line = await TranscriptService._lineAt(
      command.toldIn,
      at,
      max: _pager(agentAdapter(command.agent)).maxWindow,
    );
    return line == null
        ? null
        : programOf(command.agent)?.commandRecordOf(line);
  }

  /// How [ran], a run of a subagent of chat [chatId]'s, ended: as its agent's
  /// transcript tells it, else as its own does, where its agent's says nothing,
  /// as Codex's of one that failed; and with neither, once it isn't at work any
  /// more ([TranscriptService.isAtWork]), its process's end cut it, unless its
  /// record says that it's over ([SubagentRecord]), and nothing how. Null for one
  /// at work, and while nothing tells whether it is. [on] is the chat's own
  /// transcript whose session's it is, the newest for none.
  ///
  /// The tokens it took are its agent's count, else its own context's, which are
  /// the last run's of that id alone ([isLast]).
  Future<RunEnded?> runEndOf(
    int chatId,
    RanRun ran, {
    String? on,
    bool isLast = true,
  }) async {
    final RanRun(:run, :end, :tokens, :took) = ran;
    if (end != null && (tokens != null || !isLast)) {
      return (end: end, tokens: tokens, took: took ?? _between(run.since, end));
    }
    final atWork = end != null ? false : isAtWork?.call(chatId, run, on: on);
    if (atWork ?? false) return null;
    final key = (run.id, run.since, end?.how, tokens);
    if (_runEnds[key] case (
      :final path,
      :final length,
      :final ended,
    ) when length == await _lengthOf(path)) {
      return ended;
    }
    final known = switch (run.id) {
      final id? => await subagentOf(chatId, id),
      null => null,
    };
    final subagent = isLast ? known : null;
    final path = subagent?.record.path;
    final length = await _lengthOf(path);
    final own = subagent == null
        ? (tokens: null, ending: null)
        : await subagentAtEnd(chatId, subagent, ending: end == null);
    final how =
        end ??
        switch (own.ending) {
          final ending? when !ending.at.isBefore(run.since) => _runEndBy(
            ending,
          ),
          _ when atWork == null => null,
          _ => RunEnd(
            how: known?.record.isOver ?? false
                ? RunEnding.unknown
                : RunEnding.restart,
          ),
        };
    if (how == null) return null;
    final ended = (
      end: how,
      tokens: tokens ?? own.tokens,
      took: took ?? _between(run.since, how),
    );
    _runEnds[key] = (path: path, length: length, ended: ended);
    if (_runEnds.length > TranscriptService._endsKept) {
      _runEnds.remove(_runEnds.keys.first);
    }
    return ended;
  }

  /// How [subagent] of chat [chatId]'s ended by its own transcript alone, for one
  /// its agent's tells nothing of, as one from before its scan told subagents
  /// (S990): that it ended, and no more, where its own doesn't say either.
  Future<RunEnded> ownEndOf(int chatId, ChatSubagent subagent) async {
    final own = await subagentAtEnd(chatId, subagent, ending: true);
    return (
      end: switch (own.ending) {
        final ending? => _runEndBy(ending),
        null => RunEnd(how: RunEnding.unknown),
      },
      tokens: own.tokens,
      took: null,
    );
  }

  /// The end of a subagent's run that its own transcript tells by its last
  /// turn's, [ending].
  static RunEnd _runEndBy(TurnEnding ending) => RunEnd(
    how: switch (ending.kind) {
      TurnEndKind.through => RunEnding.done,
      TurnEndKind.interrupted => RunEnding.stopped,
      TurnEndKind.failed => RunEnding.failed,
    },
    at: ending.at,
    why: ending.failure?.words,
  );

  static Future<int?> _lengthOf(String? path) async =>
      path == null ? null : (await transcriptAt(path).stat()).size;

  static Duration? _between(DateTime since, RunEnd end) => switch (end.at) {
    // A run told from its end on alone (RunLedger.startedBefore) has no start.
    final at? when at.isAfter(since) => at.difference(since),
    _ => null,
  };

  /// What became of the subagent call [call] started, or wrote to, by [ledger],
  /// that of a session of transcript [on], as that call's line has it
  /// ([ChatItem.ran]): with how it ended, wherever that's told ([runEndOf]).
  /// Null for a call that did neither.
  Future<CallRun?> _callRunOf(
    int chatId,
    String call,
    RunLedger ledger, {
    required String on,
  }) async {
    final told = ledger.runOf(call);
    final ran = ledger.startedBy(call);
    if (told == null || ran == null) return told;
    try {
      final ended = await runEndOf(
        chatId,
        ran,
        on: on,
        isLast: identical(ledger.latest(told.id), ran),
      );
      return ended == null
          ? told
          : told.copyWith(
              end: ended.end,
              tokens: ended.tokens,
              took: ended.took,
            );
    } on FileSystemException catch (error) {
      _log('could not read how a subagent ended: $error');
      return told;
    }
  }

  /// [items], a page's, a turn's or a fill's of chat [chatId], each call of
  /// theirs that started a subagent, or wrote to one, with what became of it
  /// ([_callRunOf]), as the ledgers of its transcripts tell, the newest
  /// first, or its subagent's [own]. One they don't hold is known by its result,
  /// and which subagent it started by that one's own file, however old the page
  /// ([SubagentRecords.startedBy]), which may say that it's over too.
  Future<List<ChatItem>> _marked(
    int chatId,
    List<ChatItem> items, {
    ({RunLedger? ran, ChatSubagent subagent})? own,
  }) async {
    final results = <String, CallRun>{
      for (final item in items)
        if (item case ChatItem(
          kind: ChatItemKind.toolResult,
          :final toolCallId?,
          :final ran?,
        ))
          toolCallId: ran,
    };
    final calls = {
      for (final item in items)
        if (item case ChatItem(:final toolCallId?, :final kind)
            when kind != ChatItemKind.toolResult &&
                (item.toolKind == ToolKind.agent ||
                    item.ran != null ||
                    results.containsKey(toolCallId)))
          toolCallId,
    };
    if (calls.isEmpty) return items;
    final found = <String, CallRun>{};
    Future<void> look(RunLedger? ledger, String on) async {
      if (ledger == null) return;
      // Each of its own transcript, once it isn't known.
      await Future.wait([
        for (final call in calls)
          if (!found.containsKey(call))
            _callRunOf(chatId, call, ledger, on: on).then((run) {
              if (run != null) found[call] = run;
            }),
      ]);
    }

    final linked = <String, SubagentRecord>{};
    Future<void> link(String transcript, AgentKind agent) async {
      final left = calls.difference({...linked.keys});
      if (left.isEmpty) return;
      try {
        linked.addAll(
          await _recordsAt(transcript, agent)?.startedBy(left) ?? const {},
        );
      } on FileSystemException catch (error) {
        _log('could not read the subagents of $transcript: $error');
      }
    }

    final chat = chatOf(chatId);
    if (own case (:final ran, :final subagent)?) {
      await look(ran, subagent.transcript);
      await link(subagent.transcript, subagent.agent);
    } else if (chat != null) {
      for (final row in (await transcriptsOf(chatId)).reversed) {
        await link(row.path, row.writtenBy(chat.agentKind));
        if (found.length == calls.length) break;
        await look(await _ranAt(chat, row.path), row.path);
      }
    }
    CallRun? runOf(String call) {
      final record = linked[call];
      final run =
          found[call] ??
          results[call] ??
          (record == null
              ? null
              : CallRun(id: record.id, agentType: record.agentType));
      // Its own file says that it's over, and nothing how: its agent may not
      // have been told yet.
      return run != null && run.end == null && (record?.isOver ?? false)
          ? run.copyWith(end: RunEnd(how: RunEnding.unknown))
          : run;
    }

    return [
      for (final item in items)
        switch (item.toolCallId) {
          final call? when calls.contains(call) => switch (runOf(call)) {
            final ran? when item.kind != ChatItemKind.toolResult =>
              item.copyWith(ran: ran),
            _ => item,
          },
          _ => item,
        },
    ];
  }

  /// The records [agent] keeps of the subagents of the session whose transcript
  /// is at [path], holding what was read of them for the newest
  /// [TranscriptService._ranKeptOf] asked; null for an agent that keeps none.
  SubagentRecords? _recordsAt(String path, AgentKind agent) {
    final kept =
        _subagentRecords.remove(path) ??
        programOf(agent)?.subagentRecordsOf(path);
    if (kept == null) return null;
    _subagentRecords[path] = kept;
    if (_subagentRecords.length > TranscriptService._ranKeptOf) {
      _subagentRecords.remove(_subagentRecords.keys.first);
    }
    return kept;
  }

  /// What [chat]'s agent ran in its transcript at [path], as its reader tells
  /// it now, or, for one no reader holds, as its scan was kept: nothing waits
  /// for a transcript to be read whole for this. Null for none known.
  Future<RunLedger?> _ranAt(Chat chat, String path) async {
    if (_heldReader(chat.id!, path) case final reader?) {
      try {
        return await reader.ran();
      } on FileSystemException {
        return null;
      }
    }
    if (_ranKept.containsKey(path)) return _ranKept[path];
    final RunLedger? ran;
    try {
      ran = switch (await scans?.keptAt(path)) {
        final scan? when scan.ran != null => RunLedger.keptIn(scan),
        _ => null,
      };
    } on Object catch (error) {
      _log('could not read what ran in $path: $error');
      return null;
    }
    // Its reader reads on from there, where it's written still.
    if (_heldReader(chat.id!, path) != null) return ran;
    _ranKept[path] = ran;
    if (_ranKept.length > TranscriptService._ranKeptOf) {
      _ranKept.remove(_ranKept.keys.first);
    }
    return ran;
  }

  /// The reader that holds chat [chatId]'s transcript at [path] and has read it;
  /// null for none.
  BackgroundReader? _heldReader(int chatId, String path) {
    final current = _background[chatId];
    final reader = current?.path == path ? current : _otherReaders[path];
    return reader != null && reader.hasRead ? reader : null;
  }

  BackgroundReader _subagentReader(ChatSubagent subagent) =>
      readerOfSubagentAt(subagent.record.path, subagent.agent);

  /// The reader of what a subagent of [agent]'s ran, by its own transcript at
  /// [path]: kept for a while, never its scan, whose own lines are read again.
  BackgroundReader readerOfSubagentAt(String path, AgentKind agent) {
    final reader =
        _subagentReaders.remove(path) ?? BackgroundReader.of(agent, path)!;
    _subagentReaders[path] = reader;
    if (_subagentReaders.length > TranscriptService._keptSubagentReaders) {
      _subagentReaders.remove(_subagentReaders.keys.first);
    }
    return reader;
  }

  /// [left], what the agent whose transcript [reader] reads left running, without
  /// each subagent whose own transcript tells that its turn was over since its
  /// agent had it work, where its agent's may never say so (S977;
  /// AgentProgram.subagentsMayEndUntold): it runs no more, so it holds no launch,
  /// and no restart ended it. One given a task after that is at work since then.
  Future<LeftRunning> _endedAsTheyTell(
    LeftRunning left,
    BackgroundReader reader,
    AgentKind agent,
  ) async {
    final program = programOf(agent);
    if (program == null ||
        !program.subagentsMayEndUntold ||
        !left.runs.any((run) => run.isSubagent)) {
      return left;
    }
    final runs = <LeftRun>[];
    for (final run in left.runs) {
      final over = run.isSubagent ? await _overAtOf(run, reader, agent) : null;
      if (over == null || over.isBefore(run.since)) {
        runs.add(run);
      } else if (over.isBefore(run.newestAt)) {
        runs.add(run.copyWith(since: run.newestAt));
      }
    }
    return (
      commands: [
        for (final run in runs)
          if (run.counted) run.command,
      ],
      wakes: left.wakes,
      runs: runs,
      ran: left.ran,
    );
  }

  /// When the newest turn of subagent [run] was over that its own transcript told
  /// of, now or before; null for none, or where it can't be read. What it told is
  /// kept with the scan of its agent's, by [reader] (S1016): one over since its
  /// agent had it work last isn't opened again, after a restart too.
  Future<DateTime?> _overAtOf(
    LeftRun run,
    BackgroundReader reader,
    AgentKind agent,
  ) async {
    final id = run.id;
    if (id == null) return null;
    final known = reader.overAtOf(id);
    if (known != null && !known.isBefore(run.newestAt)) return known;
    try {
      final record =
          _subagentsFound.remove(id) ??
          await programOf(agent)?.subagentRecordsOf(reader.path)?.of(run);
      if (record == null) return known;
      _subagentsFound[id] = record;
      if (_subagentsFound.length > TranscriptService._ranKeptOf) {
        _subagentsFound.remove(_subagentsFound.keys.first);
      }
      final over = await overAtNow(record, agent);
      if (over == null || (known != null && !over.isAfter(known))) return known;
      // One from before this start of it says nothing of it.
      if (!over.isBefore(run.since)) await reader.noteOver(id, over);
      return over;
    } on FileSystemException catch (error) {
      _log('could not read a subagent\'s end: $error');
      return known;
    }
  }

  /// When the newest turn of the subagent of [agent]'s that keeps [record] was
  /// over, as the end of its own transcript tells now ([turnOverOf]); null for
  /// one at work, and for an agent whose own transcript tells each end.
  Future<DateTime?> overAtNow(SubagentRecord record, AgentKind agent) async {
    if (!(programOf(agent)?.subagentsMayEndUntold ?? false)) return null;
    final path = record.path;
    final read = await turnOverOf(
      record,
      agentAdapter(agent, ofSubagent: true, ownFrom: record.ownFrom),
      told: _turnsOver[path],
    );
    _turnsOver.remove(path);
    if (read == null) return null;
    _turnsOver[path] = read;
    if (_turnsOver.length > TranscriptService._ranKeptOf) {
      _turnsOver.remove(_turnsOver.keys.first);
    }
    return read.at;
  }

  /// Where [subagent]'s own lines begin in its transcript.
  Future<int> _ownStartOf(ChatSubagent subagent) async =>
      await programOf(
        subagent.agent,
      )?.subagentRecordsOf(subagent.startedIn)?.startOf(subagent.record) ??
      0;

  /// What reads [subagent]'s own lines, chat [chatId]'s, and none of the copy of
  /// its agent's history before them, on every path.
  TranscriptAdapter _subagentAdapter(
    int chatId,
    ChatSubagent subagent, {
    LinesAside? aside,
    bool wholeToolText = false,
  }) {
    final own = agentAdapter(
      subagent.agent,
      wholeToolText: wholeToolText,
      ofSubagent: true,
      ownFrom: subagent.record.ownFrom,
    );
    return _AskedByChat(aside?.over(own) ?? own, chatId);
  }

  LinesAside _asideOfSubagent(ChatSubagent subagent, {ReadAside? by}) {
    final agent = subagent.agent;
    final ownFrom = subagent.record.ownFrom;
    return LinesAside(
      by ?? readAside,
      (_) => TranscriptService._madeThere(
        agent,
        homes[agent],
        loginsOf?.call(agent),
        ofSubagent: true,
        ownFrom: ownFrom,
      ),
    );
  }
}

/// A subagent's own adapter (S976), what it was asked said to be from its
/// chat's agent: the chat whose agent, or whose agent's subagent, asked it.
final class _AskedByChat implements TranscriptAdapter {
  _AskedByChat(this.inner, this.chatId);

  final TranscriptAdapter inner;
  final int chatId;

  @override
  List<String> get queueHints => inner.queueHints;

  @override
  bool mayTellAnswer(String line) => inner.mayTellAnswer(line);

  @override
  bool maySay(String line) => inner.maySay(line);

  @override
  String lineMarkOf(String itemId) => inner.lineMarkOf(itemId);

  @override
  VersionNamed? versionOf(String line) => inner.versionOf(line);

  @override
  List<ChatItem> settle(List<ChatItem> items) => inner.settle(items);

  @override
  TranscriptEntry parse(String line) => switch (inner.parse(line)) {
    final ItemEntry entry
        when entry.item.kind == ChatItemKind.fromAgent &&
            entry.item.fromTerminal == null =>
      entry.drawing(entry.item.copyWith(fromChatId: chatId)),
    final entry => entry,
  };
}
