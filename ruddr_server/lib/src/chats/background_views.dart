import 'dart:async';
import 'dart:io';

import '../agents/agent_programs.dart';
import '../agents/agent_service.dart';
import '../generated/protocol.dart';
import '../reads_aside.dart' show CouldNot, ReadsOver;
import '../serial.dart';
import '../tells_in_order.dart';
import '../transcripts/chat_tail.dart';
import '../transcripts/command_output.dart';
import '../transcripts/launch_reads.dart' show CommandRecord, LeftRun;
import '../transcripts/packed_transcript.dart';
import '../transcripts/transcript_service.dart';
import 'chat_list.dart';
import 'chat_models.dart' show ChatModels;
import 'tail_told.dart';

/// What runs beside a chat's turns, as you look at it (S976; design page 150,
/// *What a click opens*): where each of its subagents is, a subagent's run, as a
/// thread of its own, and what a command left running printed so far.
///
/// Each is a stream an app holds while it shows it, and nothing is read for one
/// nobody holds: a subagent's own transcript is followed only while it's at work
/// and somebody looks, once however many do, and a command's file is read as it
/// grows, at most once [every]. What a chat's row says of them, whoever looks,
/// is the list's ([ChatListRow.background]).
final class BackgroundViews {
  BackgroundViews({
    required this.agents,
    required this.list,
    required this.transcripts,
    this.every = const Duration(seconds: 1),
    void Function(String message)? log,
  }) : _log = log ?? ((_) {});

  final AgentService agents;
  final ChatList list;
  final TranscriptService transcripts;

  /// The least between two words of what moves on its own, a step, a count of
  /// tokens or what a command prints. A start and an end are told at once.
  final Duration every;

  final void Function(String message) _log;

  final _watches = <_Watch<Object>>{};

  /// The subagents followed now, by their own transcripts.
  final _looks = <String, _Look>{};

  /// How many subagents are followed now.
  int get followed => _looks.length;

  /// Where each of chat [chatId]'s subagents is: those at work, those they
  /// started among them, and the newest its session's agent started that ended;
  /// first as they stand, then whole each time that moves.
  ///
  /// Throws [AgentException] `notFound` for a chat this server doesn't have.
  Stream<SubagentsNow> watchSubagents(int chatId) =>
      _SubagentsWatch(this, chatId).told;

  /// The run of chat [chatId]'s subagent [id]: what it says of itself, then its
  /// newest page, then what comes. One that ended opens for as long as its
  /// agent's program keeps its transcript, and one that goes on after its end
  /// brings its page whole again.
  ///
  /// Throws [AgentException] `notFound` for a chat this server doesn't have.
  Stream<SubagentEvent> watchSubagent(int chatId, String id) =>
      _RunWatch(this, chatId, id).told;

  /// The page of the run of chat [chatId]'s subagent [id] that ends at the
  /// cursor [before], or its newest, each item as a chat's history sends it
  /// ([ChatModels.cut]).
  ///
  /// Throws [AgentException]: `notFound` for a chat this server doesn't have, or
  /// a subagent whose transcript is gone; `invalid` for a cursor it didn't make.
  Future<ChatPage> page(int chatId, String id, {String? before}) async {
    if (!agents.isLoaded) await agents.loaded;
    _chat(chatId);
    final subagent = await transcripts.subagentOf(chatId, id);
    if (subagent == null ||
        !await transcriptAt(subagent.record.path).exists()) {
      throw _none('subagent', id, chatId);
    }
    try {
      return _sent(
        await transcripts.subagentPage(chatId, subagent, before: before),
      );
    } on FormatException catch (error) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: 'not a page cursor of subagent $id: ${error.message}',
      );
    }
  }

  /// What the command [id] that chat [chatId]'s agent left running, or one of
  /// its subagents, printed so far: first as it stands, then whole each time it
  /// moves, until it ended.
  ///
  /// Throws [AgentException] `notFound` for a chat this server doesn't have, and
  /// for a command it doesn't know.
  Stream<CommandPrinted> watchCommand(int chatId, String id) =>
      _CommandWatch(this, chatId, id).told;

  Future<void> close() async {
    for (final watch in [..._watches]) {
      await watch._end();
    }
    for (final look in [..._looks.values]) {
      await look.close();
    }
  }

  Chat _chat(int chatId) =>
      agents.chat(chatId) ??
      (throw AgentException(
        kind: AgentErrorKind.notFound,
        message: 'no chat $chatId',
      ));

  static AgentException _none(String what, String id, int chatId) =>
      AgentException(
        kind: AgentErrorKind.notFound,
        message: 'no $what $id in chat $chatId',
      );

  /// [page] as an app gets it, each item as a chat's history has it.
  static ChatPage _sent(ChatPage page) => page.copyWith(
    items: [for (final item in page.items) ChatModels.cut(item)],
  );

  /// [subagent] of chat [chatId] followed, by one more that looks at it.
  _Look _lookAt(int chatId, ChatSubagent subagent) =>
      (_looks[subagent.record.path] ??= _Look(this, chatId, subagent))
        ..holders += 1;
}

/// One subagent at work, its own transcript followed for whoever looks at it.
final class _Look {
  _Look(this.views, int chatId, ChatSubagent subagent)
    : path = subagent.record.path,
      tail = views.transcripts.subagentTail(chatId, subagent) {
    tail.events.listen((event) {
      if (event case TailContext(:final reading)) tokens = reading.tokens;
      _events.add(event);
    });
    ready = _begin(chatId, subagent);
  }

  final BackgroundViews views;
  final String path;
  final ChatTail tail;

  /// Its context's tokens, as its newest line that counts them does.
  int? tokens;

  /// Done once its open turn is read back, and what its transcript held.
  late final Future<void> ready;

  /// How many look at it.
  var holders = 0;

  /// What its tail tells, for each of them.
  Stream<TailEvent> get events => _events.stream;
  final _events = TellsInOrder<TailEvent>();

  ChatStep? get step => tail.step;

  Future<void> _begin(int chatId, ChatSubagent subagent) async {
    try {
      final atStart = await views.transcripts.subagentAtEnd(chatId, subagent);
      tokens ??= atStart.tokens;
      await tail.settled();
    } on Object catch (error) {
      views._log.couldNot('follow a subagent\'s transcript', error);
    }
  }

  /// One looks at it no more: the last lets it go.
  Future<void> letGo() async {
    if (--holders > 0) return;
    await close();
  }

  Future<void> close() async {
    if (identical(views._looks[path], this)) views._looks.remove(path);
    await tail.close();
    await _events.close();
  }
}

/// One stream of what runs beside chat [chatId]'s turns: [_tell] says what it
/// tells as things stand, one at a time, each time something of it moved.
abstract base class _Watch<T extends Object> {
  _Watch(this.views, this.chatId);

  final BackgroundViews views;
  final int chatId;

  late final _out = StreamController<T>(onListen: _begin, onCancel: _end);
  final _heard = <StreamSubscription<Object?>>[];
  final _tells = Serial('a background view');
  final _since = Stopwatch();
  Timer? _due;
  var _isDueNow = false;
  var _isOver = false;

  /// Why it couldn't tell as it tried last, logged once however often it tries;
  /// null once it could.
  String? _couldNot;

  Stream<T> get told => _out.stream;

  Future<void> _begin() async {
    views._watches.add(this);
    try {
      if (!views.agents.isLoaded) await views.agents.loaded;
      await views.list.ready;
      views._chat(chatId);
    } on AgentException catch (error, stack) {
      // The server stopped before it read its chats, or it has none such.
      if (_isOver) return;
      if (views.agents.isLoaded) _out.addError(error, stack);
      return _close();
    } on Object catch (error, stack) {
      if (_isOver) return;
      _out.addError(error, stack);
      return _close();
    }
    if (_isOver) return;
    _heard
      ..add(
        views.list.runsMoved
            .where((moved) => moved == chatId)
            .listen((_) => _runsMoved()),
      )
      ..add(
        views.list.changes
            .where((change) => change.row?.chatId == chatId)
            .listen((_) => _runsMoved()),
      );
    _moved(now: true);
  }

  /// What was at work as its chat's row or what it runs moved last.
  String? _atWork;

  /// Its chat's row or what it runs moved: a start or an end tells at once.
  void _runsMoved() {
    final atWork = [
      for (final run in views.list.runsOf(chatId)?.atWork ?? const <LeftRun>[])
        '${run.id} ${run.newestAt}',
    ].join(',');
    final isStartOrEnd = atWork != _atWork;
    _atWork = atWork;
    _moved(now: isStartOrEnd);
  }

  /// Something of it moved: it tells at once with [now], else once
  /// [BackgroundViews.every] passed since it told last.
  void _moved({bool now = false}) {
    if (_isOver || (_due != null && (_isDueNow || !now))) return;
    _due?.cancel();
    _isDueNow = now;
    final wait = now || !_since.isRunning
        ? Duration.zero
        : views.every - _since.elapsed;
    _due = Timer(wait.isNegative ? Duration.zero : wait, () {
      _due = null;
      _since
        ..reset()
        ..start();
      unawaited(
        _tells.run(() async {
          if (_isOver) return;
          try {
            await _tell();
            _couldNot = null;
          } on Object catch (error, stack) {
            if (_isOver) return;
            if ('$error' != _couldNot) {
              _couldNot = '$error';
              views._log.couldNot('tell what chat $chatId runs', error);
            }
            if (error is AgentException) {
              _out.addError(error, stack);
              await _close();
            } else if (error is! ReadsOver) {
              // Nothing says as what it couldn't read can be again (S1035).
              _moved();
            }
          }
        }),
      );
    });
  }

  /// Tells it as it stands. Whatever it throws but an [AgentException], it's
  /// asked again once [BackgroundViews.every] passed.
  Future<void> _tell();

  /// Lets go of what it follows.
  Future<void> _letGo() async {}

  void _add(T event) {
    if (!_isOver) _out.add(event);
  }

  Future<void> _close() async {
    final ended = _out.close();
    await _end();
    await ended;
  }

  Future<void> _end() async {
    if (_isOver) return;
    _isOver = true;
    views._watches.remove(this);
    _due?.cancel();
    for (final heard in _heard) {
      await heard.cancel();
    }
    await _letGo();
    if (!_out.isClosed) unawaited(_out.close());
  }
}

/// [BackgroundViews.watchSubagents].
final class _SubagentsWatch extends _Watch<SubagentsNow> {
  _SubagentsWatch(super.views, super.chatId);

  /// Those it follows, by their ids, each with what hears it.
  final _looks = <String, (_Look, StreamSubscription<TailEvent>)>{};
  String? _last;

  @override
  Future<void> _tell() async {
    final runs = views.list.runsOf(chatId);
    final atWork = [
      for (final run in runs?.atWork ?? const <LeftRun>[])
        if (run.isSubagent && run.id != null) run,
    ];
    await _follow({for (final run in atWork) run.id!});
    final ran = switch (runs?.ran) {
      final ran? when ran.isNotEmpty => ran,
      _ => await views.transcripts.newestRan(chatId),
    };
    final told = <(DateTime, SubagentAt)>[
      for (final run in atWork)
        (
          run.since,
          SubagentAt(
            id: run.id!,
            call: run.call,
            step: _looks[run.id!]?.$1.step,
            tokens: _looks[run.id!]?.$1.tokens,
          ),
        ),
    ];
    for (final each in ran) {
      final id = each.id;
      if (id == null || atWork.any((run) => run.isSameRun(each.run))) continue;
      // One with no end yet may be at work, where nothing says.
      final ended = await views.transcripts.runEndOf(
        chatId,
        each,
        isLast: identical(ran.lastWhere((it) => it.id == id), each),
      );
      told.add((
        each.run.since,
        SubagentAt(
          id: id,
          call: each.run.call,
          tokens: ended?.tokens,
          end: ended?.end,
          took: ended?.took,
        ),
      ));
    }
    // Those of one time in the order they're told.
    final inOrder = told.indexed.toList()
      ..sort(
        (a, b) => switch (a.$2.$1.compareTo(b.$2.$1)) {
          0 => a.$1.compareTo(b.$1),
          final order => order,
        },
      );
    final now = SubagentsNow(
      subagents: [for (final (_, (_, at)) in inOrder) at],
    );
    final text = '$now';
    if (text == _last) return;
    _last = text;
    _add(now);
  }

  /// Follows [atWork], and none other any more.
  Future<void> _follow(Set<String> atWork) async {
    for (final id in _looks.keys.toList()) {
      if (atWork.contains(id)) continue;
      final (look, heard) = _looks.remove(id)!;
      await heard.cancel();
      await look.letGo();
    }
    for (final id in atWork) {
      if (_looks.containsKey(id)) continue;
      final subagent = await views.transcripts.subagentOf(chatId, id);
      if (subagent == null) continue;
      if (_isOver) return;
      final look = views._lookAt(chatId, subagent);
      _looks[id] = (
        look,
        look.events.listen((event) {
          if (event is TailWords || event is TailContext) _moved();
        }),
      );
      await look.ready;
    }
  }

  @override
  Future<void> _letGo() async {
    for (final (look, heard) in [..._looks.values]) {
      await heard.cancel();
      await look.letGo();
    }
    _looks.clear();
  }
}

/// [BackgroundViews.watchSubagent].
final class _RunWatch extends _Watch<SubagentEvent> {
  _RunWatch(super.views, super.chatId, this.id);

  final String id;

  _Look? _look;
  StreamSubscription<TailEvent>? _lines;

  /// What it holds of its run's items, from its page on; null before that.
  TailTold? _items;

  /// What came while its page was read, told after it.
  final _waiting = <TailEvent>[];
  SubagentRun? _last;

  @override
  Future<void> _tell() async {
    final runs = views.list.runsOf(chatId);
    final run = runs?.atWork
        .where((run) => run.isSubagent && run.id == id)
        .lastOrNull;
    final subagent = await views.transcripts.subagentOf(chatId, id);
    final readable =
        subagent != null && await transcriptAt(subagent.record.path).exists();
    if (_isOver) return;
    final opens = readable && _items == null;
    final goesOn = readable && run != null && _look == null;
    if (goesOn) {
      _items = null;
      final look = _look = views._lookAt(chatId, subagent);
      _lines = look.events.listen(_took);
      await look.ready;
    }
    if (run == null) {
      // What it wrote last, before nobody follows it any more.
      await _look?.tail.caughtUp();
      await _letGo();
    }
    await _tellRun(runs == null, run, subagent, readable: readable);
    if (!opens && !goesOn) return;
    final page = await views.transcripts.subagentPage(chatId, subagent);
    if (_isOver) return;
    final items = TailTold()..holds(page.items);
    _add(SubagentEvent(page: BackgroundViews._sent(page)));
    _items = items;
    _waiting
      ..forEach(_took)
      ..clear();
  }

  /// Takes [event] of its transcript's: a line, or a move of where it is.
  void _took(TailEvent event) {
    if (event is TailWords || event is TailContext) return _moved();
    final items = _items;
    if (items == null) {
      _waiting.add(event);
      return;
    }
    if (items.of(event) case final told?) {
      _add(
        SubagentEvent(
          event: told.copyWith(
            items: [
              for (final item in told.items ?? const <ChatItem>[])
                ChatModels.cut(item),
            ],
          ),
        ),
      );
    }
  }

  /// Tells what it says of itself, where that moved: [run] while it's at work;
  /// and with [unknown], as while the server starts, nothing says whether it is.
  Future<void> _tellRun(
    bool unknown,
    LeftRun? run,
    ChatSubagent? subagent, {
    required bool readable,
  }) async {
    final ran = subagent == null
        ? (await views.transcripts.newestRan(
            chatId,
          )).where((ran) => ran.id == id).lastOrNull
        : (await views.transcripts.ranWith(chatId, subagent))?.latest(id);
    final ended = run != null || unknown
        ? null
        : switch ((ran, subagent)) {
            (final ran?, _) => await views.transcripts.runEndOf(
              chatId,
              ran,
              on: subagent?.transcript,
            ),
            // Its agent's transcript tells none of it any more, or never did.
            (null, final subagent?) when readable =>
              await views.transcripts.ownEndOf(chatId, subagent),
            _ => (
              end: RunEnd(how: RunEnding.unknown),
              tokens: null,
              took: null,
            ),
          };
    final chat = views._chat(chatId);
    final kind = subagent?.agent ?? chat.agentKind;
    final told = run ?? ran?.run;
    final record = subagent?.record;
    final now = SubagentRun(
      id: id,
      words: told?.words ?? record?.words ?? _last?.words,
      agentType: told?.agentType ?? record?.agentType ?? _last?.agentType,
      model: switch (told?.model ?? record?.model) {
        final model? => views.agents.modelNameOf(kind, model),
        null => _last?.model,
      },
      startedBy: run?.startedBy ?? subagent?.startedBy ?? _last?.startedBy,
      since: told?.since ?? _last?.since,
      step: run == null ? null : _look?.step,
      tokens: run == null ? ended?.tokens : _look?.tokens,
      end: ended?.end,
      record: readable
          ? RunRecord.live
          // Its own is looked for by its program's records, where it keeps any.
          : programOf(kind)?.subagentRecordsOf('') == null
          ? RunRecord.unread
          : RunRecord.gone,
    );
    if ('$now' == '$_last') return;
    _last = now;
    _add(SubagentEvent(run: now));
  }

  @override
  Future<void> _letGo() async {
    final look = _look;
    _look = null;
    await _lines?.cancel();
    _lines = null;
    await look?.letGo();
  }
}

/// [BackgroundViews.watchCommand].
final class _CommandWatch extends _Watch<CommandPrinted> {
  _CommandWatch(super.views, super.chatId, this.id);

  final String id;

  /// The subagent that left it running, once one did.
  ChatSubagent? _by;
  CommandPrinted? _last;

  /// How long its file was, and when it was written, as it was read last.
  (int, DateTime)? _read;

  @override
  Future<void> _tell() async {
    final runs = views.list.runsOf(chatId);
    final run = runs?.atWork
        .where((run) => !run.isSubagent && run.id == id)
        .lastOrNull;
    if (run?.startedBy case final by?) {
      _by ??= await views.transcripts.subagentOf(chatId, by);
    }
    final command = await views.transcripts.commandOf(chatId, id, by: _by);
    if (command == null && run == null && _last == null) {
      throw BackgroundViews._none('command', id, chatId);
    }
    final record = command == null
        ? null
        : await views.transcripts.recordOf(command);
    final isOver = runs != null && run == null;
    final end =
        command?.ran?.end ??
        record?.end ??
        (isOver
            ? RunEnd(
                how: command == null ? RunEnding.unknown : RunEnding.restart,
              )
            : null);
    ({String text, int from, RunRecord record}) printed;
    (Object, StackTrace)? couldNot;
    try {
      printed = await _printed(command, record, isOver: end != null);
    } on FileSystemException catch (error, stack) {
      if (end == null) rethrow;
      // Its end is told all the same, with what was read of it before (S1035).
      couldNot = (error, stack);
      printed = (
        text: _last?.printed ?? '',
        from: _last?.from ?? 0,
        record: _last?.record ?? RunRecord.unread,
      );
    }
    final told = run ?? command?.run;
    final whole = command?.ran?.command ?? record?.command;
    final now = CommandPrinted(
      id: id,
      words: told?.words ?? _last?.words,
      code: told?.words == null ? _last?.code : told?.code,
      command: whole == told?.words ? null : whole ?? _last?.command,
      since: told?.since ?? _last?.since,
      startedBy: run?.startedBy ?? _by?.record.id,
      printed: printed.text,
      from: printed.from,
      end: end,
      record: printed.record,
    );
    if ('$now' != '$_last') {
      _last = now;
      _add(now);
    }
    if (couldNot case (final error, final stack)?) {
      Error.throwWithStackTrace(error, stack);
    }
    // Nothing says as its file grows, or is back.
    if (end == null &&
        (now.record == RunRecord.live || now.record == RunRecord.gone)) {
      _moved();
    }
  }

  /// The end of what [command] printed: of its file, only where its agent's
  /// record names it and only inside the folder that agent's program writes
  /// these in (AgentProgram.commandsPrintIn), else of its [record]; and what can
  /// be read of it.
  Future<({String text, int from, RunRecord record})> _printed(
    CommandRan? command,
    CommandRecord? record, {
    required bool isOver,
  }) async {
    if (record != null) {
      final (:text, :from) = printedEndOf(record.printed);
      return (text: text, from: from, record: RunRecord.live);
    }
    const none = (text: '', from: 0);
    final named = command?.ran?.printsTo;
    if (command == null || (command.ran != null && named == null)) {
      return (text: none.text, from: none.from, record: RunRecord.unread);
    }
    if (named == null) {
      // Its record holds it all, once it lands: never, for one that was cut.
      return (
        text: none.text,
        from: none.from,
        record: isOver ? RunRecord.gone : RunRecord.atItsEnd,
      );
    }
    final root = programOf(
      command.agent,
    )?.commandsPrintIn(named, transcript: command.transcript);
    final file = root == null ? null : await outputFileIn(root, named);
    if (file == null) {
      final isGone = root != null && !await File(named).exists();
      return (
        text: isGone ? _last?.printed ?? '' : '',
        from: isGone ? _last?.from ?? 0 : 0,
        record: isGone ? RunRecord.gone : RunRecord.unread,
      );
    }
    final stat = await file.stat();
    final read = (stat.size, stat.modified);
    if (_last case final last? when read == _read) {
      return (text: last.printed, from: last.from, record: RunRecord.live);
    }
    final (:text, :from) = await printedEndIn(file, stat.size);
    _read = read;
    return (text: text, from: from, record: RunRecord.live);
  }
}
