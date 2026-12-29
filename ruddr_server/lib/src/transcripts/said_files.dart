import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../agents/agent_programs.dart' show programOf;
import '../agents/no_effort.dart' show runsOnWords;
import '../agents/send_once.dart' show SendOnce;
import '../chats/chat_images.dart';
import '../generated/protocol.dart';
import '../whole_file.dart';
import 'adapter.dart' show isQuietEnd, oneLine, sentText;
import 'transcript_service.dart';

/// Where a chat's said file stands once it's written (S649): its path, its
/// size in bytes, and how many lines of it settled, the mark of where it
/// ends, which the agent that leaves the chat keeps: what it missed starts
/// on the line after it. What a call still running may change stands past
/// it, and is written again ([SaidFiles]).
typedef SaidMark = ({String path, int size, int lines});

/// What was said in each chat, as a file of its own for the agent that
/// takes the chat over (S649; other-agents.md, *What was said is a file
/// that Ruddr writes*; design page 112, `#gets-a`): `<chat>.md` in
/// [directory], Ruddr's data folder's `said/`, yours alone to read, written
/// whole and put in place at once. No model writes it.
///
/// It reads the chat through the readers that draw it, the same for every
/// agent: the chat's pages ([TranscriptService.readOn]), what was said there
/// that only Ruddr's record holds among them (S805), its threads'
/// ([threadPage]), and its recorded lines.
///
/// - **Whole,** each under who wrote it and when, as `**You, 14:02**`, the
///   first of each day naming the day too, `**You, 23 December, 14:02**`,
///   in this machine's time: your messages, your images by their paths
///   after them; the agent's answers and its progress notes, among its
///   calls where it wrote them, each agent's under its own name in a chat
///   that moved to another (S656); what other agents wrote to the chat; and a
///   watch's lines of your words, your notes, answers, writes and
///   questions, with what they answer, as the server writes them
///   ([_yourLine]). A thread's messages stand where they were said, each
///   with its thread's name: `**You, 14:02, in the thread *Loading
///   history***`.
/// - **A line each:** every call of the agent's, `- ran dart test`, by its
///   kind's verb and the files it names, else its words, as its run's line
///   reads; and each message of Ruddr's own, `- Ruddr: <its first line>`:
///   a notice, the rest of a watch, a model you picked, a move to another
///   agent, a routine's run, after its routine's name (S682).
/// - **Left out:** thinking, the lone `·` an agent ends a quiet turn with,
///   the summaries it writes for itself as it compacts, its calls' output,
///   and what its program puts around a message, which its reader drops.
///
/// [write] writes it whole the first time, and from then on tops it up with
/// what came since, from what's kept beside it, `<chat>.json`, across
/// restarts too; one chat's writes go one at a time. What a call still
/// running may change, from its page on, stands at the file's end, past
/// its mark, and is written again with the next write, settled or not, as
/// the chat's map cuts its pages only once they settle.
final class SaidFiles {
  SaidFiles({
    required this.directory,
    required this.transcripts,
    this.threadsOf,
    this.threadPage,
    this.threadsRead,
    void Function(String message)? log,
  }) : _log = log ?? ((_) {});

  /// Ruddr's data folder's `said/`.
  final String directory;

  final TranscriptService transcripts;

  /// Chat `chatId`'s threads now (ThreadService.threadsOf); none without
  /// it.
  final List<ChatThread> Function(int chatId)? threadsOf;

  /// Thread `threadId`'s page ending at the cursor `before`, or its newest
  /// (ThreadService.page).
  final Future<ChatPage> Function(int threadId, {String? before})? threadPage;

  /// Done once the threads were read (ThreadService.ready), which a write
  /// waits for: before, [threadsOf] knows none, and the chat's pages would
  /// hold their lines as its own.
  final Future<void> Function()? threadsRead;

  final void Function(String message) _log;

  /// How many of the items a write ended with it keeps, so that the next
  /// one writes none of them again ([_once]).
  static const _recentKept = 100;

  /// Each chat's write under way, the next one waiting for it.
  final _writes = <int, Future<void>>{};

  /// What's kept of each chat's file, as last written.
  final _kept = <int, _Kept>{};

  /// The file of chat [chatId].
  String pathOf(int chatId) => '$directory/$chatId.md';

  String _keptPathOf(int chatId) => '$directory/$chatId.json';

  /// Brings chat [chatId]'s file up to what was said by now: whole the
  /// first time, or when what's kept of it no longer holds, as when its
  /// transcript was replaced; else what came since its last write alone.
  /// Waits for a write of it under way first. Null for a chat this server
  /// doesn't have.
  ///
  /// Throws [FileSystemException] for a file it couldn't write.
  Future<SaidMark?> write(int chatId) {
    final before = _writes[chatId] ?? Future<void>.value();
    final done = before.then((_) => _write(chatId));
    _writes[chatId] = done.then<void>((_) {}, onError: (Object _) {});
    return done;
  }

  /// Forgets chat [chatId]'s file and what's kept of it, once a write
  /// under way ended, as its chat is deleted.
  Future<void> forget(int chatId) async {
    await _writes.remove(chatId);
    _kept.remove(chatId);
    for (final path in [pathOf(chatId), _keptPathOf(chatId)]) {
      try {
        final file = File(path);
        if (await file.exists()) await file.delete();
      } on FileSystemException catch (error) {
        _log('could not forget chat $chatId\'s said file: $error');
      }
    }
  }

  Future<SaidMark?> _write(int chatId) async {
    final chat = transcripts.chatOf(chatId);
    if (chat == null) return null;
    await threadsRead?.call();
    final kept = await _keptOf(chatId) ?? _Kept.none();
    var from = kept;
    var read = await transcripts.readOn(
      chatId,
      from: kept.ends,
      told: kept.recorded,
    );
    if (read == null && kept.ends.isNotEmpty) {
      // What it kept is another chat's file now: written anew, whole.
      from = _Kept.none();
      read = await transcripts.readOn(chatId, from: from.ends);
    }
    if (read == null) return null;
    // The chat's own lines, as its pages draw them, the oldest first: those
    // that settled, and those from a call still running on, which the file
    // holds past its mark until they settle.
    final settled = <_Said>[];
    final held = <_Said>[];
    final settledNotes = <_Said>[];
    final heldNotes = <_Said>[];
    final writerAt = _writersOf(read.recorded, chat.agentKind);
    for (final page in read.pages.reversed) {
      (page.settled ? settled : held).addAll([
        for (final (:item, :agent) in page.items)
          ?_saidOf(
            item,
            chatId: chatId,
            agent: agent == null ? writerAt(item.at) : _nameOf(agent),
            cwd: chat.cwd,
          ),
      ]);
      for (final note in page.notes) {
        (page.settled ? settledNotes : heldNotes).addAll(
          _watchOf(note.text, note.at),
        );
      }
    }
    final heldFrom =
        [
              ...held,
              ...heldNotes,
            ]
            .map((one) => one.at)
            .fold<DateTime?>(
              null,
              (first, at) => first == null || at.isBefore(first) ? at : first,
            );
    bool settles(DateTime at) => heldFrom == null || at.isBefore(heldFrom);
    final threads = await _threadsSince(
      chatId,
      from,
      settles,
      writerAt: writerAt,
    );
    final picks = [
      for (final line in read.recorded)
        if ((line.kind == ChatItemKind.runsOn ||
                line.kind == ChatItemKind.switchedAgent) &&
            !from.recorded.contains(line.id))
          line,
    ];
    final settledPicks = [
      for (final pick in picks)
        if (settles(pick.at)) pick,
    ];
    final once = _once(settled, held, from.recent);
    final said = _merged(once.settled, [
      ...settledNotes,
      ...threads.settled,
      for (final pick in settledPicks) ?_pickOf(pick),
    ]);
    final unsettled = _merged(once.held, [
      ...heldNotes,
      ...threads.held,
      for (final pick in picks)
        if (!settles(pick.at)) ?_pickOf(pick),
    ]);
    final (:text, :last) = _render(said, from.last);
    final (text: tail, last: _) = _render(unsettled, last);
    final before = from.size == 0
        ? ''
        : utf8.decode(
            (await File(pathOf(chatId)).readAsBytes()).sublist(0, from.size),
          );
    final kept0 = '$before$text';
    await writeFileWhole(pathOf(chatId), '$kept0$tail', yoursAlone: true);
    final size = utf8.encode(kept0).length;
    final whole = await File(pathOf(chatId)).length();
    final lines = '\n'.allMatches(kept0).length;
    final now = _Kept(
      recent: {
        ...said.reversed
            .map((one) => one.id)
            .whereType<String>()
            .take(_recentKept),
        ...from.recent,
      }.take(_recentKept).toSet(),
      ends: read.ends,
      threads: {...from.threads, ...threads.upTo},
      recorded: {
        ...from.recorded,
        ...threads.recorded,
        for (final pick in settledPicks) pick.id,
        for (final page in read.pages)
          if (page.settled)
            for (final (:item, :agent) in page.items)
              if (agent == null) item.id,
      },
      last: last,
      size: size,
      whole: whole,
      lines: lines,
    );
    _kept[chatId] = now;
    await writeFileWhole(
      _keptPathOf(chatId),
      jsonEncode(now.toJson()),
      yoursAlone: true,
    );
    return (path: pathOf(chatId), size: whole, lines: lines);
  }

  /// What chat [chatId]'s threads said since [kept]'s write, each thread's
  /// items newer than the newest it wrote of it, but the line of a message
  /// it wrote from the record alone ([TranscriptService.isTold]): those
  /// whose time [settles], and those after, written again with the next
  /// write; and among the first, where each thread stands now, and the ids
  /// of those that only the record holds. An agent's stand under
  /// the name of the one that had the chat then, [writerAt]: a thread's
  /// messages are in no transcript of its own (S656).
  Future<
    ({
      List<_Said> settled,
      List<_Said> held,
      Map<int, _ThreadUpTo> upTo,
      Set<String> recorded,
    })
  >
  _threadsSince(
    int chatId,
    _Kept kept,
    bool Function(DateTime at) settles, {
    required String Function(DateTime at) writerAt,
  }) async {
    final threadsOf = this.threadsOf;
    final threadPage = this.threadPage;
    final settled = <_Said>[];
    final held = <_Said>[];
    final upTo = <int, _ThreadUpTo>{};
    final recorded = <String>{};
    if (threadsOf == null || threadPage == null) {
      return (settled: settled, held: held, upTo: upTo, recorded: recorded);
    }
    final chat = transcripts.chatOf(chatId)!;
    for (final thread in threadsOf(chatId)) {
      final id = thread.id!;
      final since = kept.threads[id];
      bool isNew(ChatItem item) =>
          item.id != thread.fromItem &&
          !transcripts.isTold(item, kept.recorded) &&
          (since == null ||
              item.at.isAfter(since.at) ||
              (item.at == since.at && !since.ids.contains(item.id)));
      final items = <ChatItem>[];
      String? before;
      do {
        final page = await threadPage(id, before: before);
        items.insertAll(0, page.items.where(isNew));
        final oldest = page.items.firstOrNull?.at;
        before = since != null && oldest != null && oldest.isBefore(since.at)
            ? null
            : page.before;
      } while (before != null);
      for (final item in items) {
        if (_saidOf(
              item,
              chatId: chatId,
              agent: writerAt(item.at),
              cwd: chat.cwd,
              thread: thread.topic,
            )
            case final one?) {
          (settles(item.at) ? settled : held).add(one);
        }
      }
      final taken = [
        for (final item in items)
          if (settles(item.at)) item,
      ];
      if (taken.isEmpty) continue;
      final newest = taken
          .map((item) => item.at)
          .reduce((a, b) => b.isAfter(a) ? b : a);
      recorded.addAll([
        for (final item in taken)
          if (SendOnce.isUnseenItem(item.id)) item.id,
      ]);
      upTo[id] = (
        at: newest,
        ids: {
          if (since?.at == newest) ...since!.ids,
          for (final item in taken)
            if (item.at == newest) item.id,
        },
      );
    }
    return (settled: settled, held: held, upTo: upTo, recorded: recorded);
  }

  /// [settled] and then [held], with each item a later line tells again
  /// by its id, as Grok's note does its words, once, where it first stood,
  /// as it was told last, as the thread draws it; and none of the items
  /// the last write ended with, [written], which a line read since told
  /// again. Each stands with those it first stood among.
  static ({List<_Said> settled, List<_Said> held}) _once(
    List<_Said> settled,
    List<_Said> held,
    Set<String> written,
  ) {
    final first = <String, int>{};
    final once = <_Said>[];
    var settledCount = 0;
    for (final (index, one) in [...settled, ...held].indexed) {
      final id = one.id;
      if (id != null && written.contains(id)) continue;
      if (id != null && first[id] != null) {
        once[first[id]!] = one;
        continue;
      }
      if (id != null) first[id] = once.length;
      once.add(one);
      if (index < settled.length) settledCount = once.length;
    }
    return (
      settled: once.sublist(0, settledCount),
      held: once.sublist(settledCount),
    );
  }

  /// [items], the chat's said in its order, with [others], its watches',
  /// its threads' and its picks', each among them by its time: before the
  /// first of [items] that came after it. Those of one time, as a watch's
  /// notes, keep their order.
  static List<_Said> _merged(List<_Said> items, List<_Said> others) {
    if (others.isEmpty) return items;
    final placed = [
      for (final (_, one)
          in others.indexed.toList()..sort((a, b) {
            final byTime = a.$2.at.compareTo(b.$2.at);
            return byTime != 0 ? byTime : a.$1.compareTo(b.$1);
          }))
        one,
    ];
    final merged = <_Said>[];
    var next = 0;
    for (final item in items) {
      while (next < placed.length && !placed[next].at.isAfter(item.at)) {
        merged.add(placed[next++]);
      }
      merged.add(item);
    }
    merged.addAll(placed.skip(next));
    return merged;
  }

  /// What [item] says in the file, as [agent]'s, the agent that wrote it, in
  /// chat [chatId], whose folder is [cwd], in the thread named [thread], if
  /// any; null for what's left out.
  _Said? _saidOf(
    ChatItem item, {
    required int chatId,
    required String agent,
    required String cwd,
    String? thread,
  }) {
    final text = (item.text ?? '').trim();
    _Said said(String who, String text, {bool own = false}) => _Said(
      id: item.id,
      at: item.at,
      who: who,
      thread: thread,
      text: text,
      own: own,
    );
    _Said line(String words) => _Said(
      id: item.id,
      at: item.at,
      who: agent,
      thread: thread,
      text: words,
      line: true,
    );
    _Said ruddrs(String words) => _Said(
      id: item.id,
      at: item.at,
      who: null,
      thread: thread,
      text: words,
    );
    return switch (item.kind) {
      ChatItemKind.userText => switch (_withImages(chatId, item, text)) {
        '' => null,
        final words => said('You', words, own: true),
      },
      ChatItemKind.assistantText when text.isEmpty || isQuietEnd(text) => null,
      ChatItemKind.assistantText || ChatItemKind.progressNote => said(
        agent,
        text,
      ),
      ChatItemKind.fromAgent when text.isNotEmpty => said(
        item.fromName ?? item.fromTerminal ?? 'Another agent',
        text,
        own: true,
      ),
      ChatItemKind.toolCall => line(_callOf(item, cwd)),
      ChatItemKind.artifact => line(
        'published ${item.artifactTitle ?? item.artifactUrl ?? 'an artifact'}',
      ),
      ChatItemKind.toAgent => line(
        'wrote to ${item.toName ?? 'chat ${item.toChatId}'}'
        '${text.isEmpty ? '' : ': ${oneLine(text)}'}',
      ),
      ChatItemKind.startedAgent => line('started ${item.toName ?? 'an agent'}'),
      ChatItemKind.freshAgent => line('started ${item.toName} fresh'),
      ChatItemKind.madeWorktree => line('made the worktree $text'),
      ChatItemKind.stateUpdated => line(
        'updated ${item.stateBlock == 'now' ? 'the headline' : item.stateBlock}'
        '${text.isEmpty ? '' : ': ${oneLine(text)}'}',
      ),
      ChatItemKind.stateDropped => line('dropped ${item.stateBlock}'),
      ChatItemKind.notice when oneLine(text).isNotEmpty => ruddrs(
        oneLine(text),
      ),
      ChatItemKind.routineRun => ruddrs(
        '${item.routine?.name} · ${oneLine(text)}',
      ),
      _ => null,
    };
  }

  /// [item]'s words, a message of yours, its images after them by their
  /// paths, as its agent got them.
  String _withImages(int chatId, ChatItem item, String text) {
    final images = transcripts.images;
    final ids = item.images ?? const <String>[];
    if (images == null || ids.isEmpty) return text;
    return ChatImages.messageWith(text, [
      for (final id in ids) images.pathOf(chatId, id),
    ]).trim();
  }

  /// [call]'s line: its kind's verb, then the files it names, each from
  /// the chat's folder [cwd], else its words, as its run's line reads; a
  /// tool of no kind by its name.
  static String _callOf(ChatItem call, String cwd) {
    final files = [
      for (final path in call.toolFiles ?? const <String>[])
        path.startsWith('$cwd/') ? path.substring(cwd.length + 1) : path,
    ];
    final words = files.isNotEmpty
        ? files.join(', ')
        : oneLine(call.toolSummary ?? '');
    // Words of the agent's own, as Claude's description of its command,
    // follow a colon; a command, a pattern, a path or a URL follows the
    // verb.
    final colon = files.isEmpty && call.toolSummaryCode == false;
    final verb = switch (call.toolKind) {
      ToolKind.run => 'ran',
      ToolKind.read => 'read',
      ToolKind.edit => 'edited',
      ToolKind.search => 'searched',
      ToolKind.web => 'fetched',
      ToolKind.agent => 'started an agent',
      ToolKind.plan => 'planned',
      ToolKind.skill => 'used the skill',
      _ => 'used ${call.toolName ?? 'a tool'}',
    };
    return words.isEmpty
        ? verb
        : colon
        ? '$verb: $words'
        : '$verb $words';
  }

  /// Who had the chat at a time, by its name, in a chat whose agent is
  /// [now] (S656; other-agents.md, *A line in the chat parts the two*),
  /// by the lines of its moves to another agent among [recorded]: before
  /// the first, the agent it moved from; from each on, the agent it moved
  /// to; [now] in a chat that never moved.
  static String Function(DateTime at) _writersOf(
    List<ChatItem> recorded,
    AgentKind now,
  ) {
    final moves = [
      for (final line in recorded)
        if (line.agentSwitch case final change?
            when line.kind == ChatItemKind.switchedAgent)
          (at: line.at, change: change),
    ]..sort((a, b) => a.at.compareTo(b.at));
    return (at) {
      var kind = moves.isEmpty ? now : moves.first.change.from;
      for (final move in moves) {
        if (at.isBefore(move.at)) break;
        kind = move.change.to;
      }
      return _nameOf(kind);
    };
  }

  /// [kind]'s agent by its name, as the chat names it.
  static String _nameOf(AgentKind kind) => programOf(kind)?.name ?? kind.name;

  /// [pick]'s line, a model you picked, as the chat's says it: `Opus ·
  /// high from here`; or a move to another agent, as its line says it
  /// (S656): `Switched from Claude to Codex · sol, high`.
  static _Said? _pickOf(ChatItem pick) {
    if (pick.agentSwitch case final change?
        when pick.kind == ChatItemKind.switchedAgent) {
      final words =
          'Switched from ${_nameOf(change.from)} to ${_nameOf(change.to)}';
      return _Said(
        at: pick.at,
        who: null,
        text: switch (change.runsOn) {
          final runsOn? =>
            '$words · ${runsOnWords(runsOn.model, runsOn.effort, between: ', ')}',
          null => words,
        },
      );
    }
    final runsOn = pick.runsOn;
    if (runsOn == null) return null;
    final label = runsOn.effort.isEmpty
        ? runsOn.model
        : '${runsOn.model} · ${runsOn.effort}';
    return _Said(at: pick.at, who: null, text: '$label from here');
  }

  /// The tags a watch's lines stand between, and those of what went with an
  /// ask of yours (S900; askNote).
  static const _opens = {'<ruddr-watch>', '<ruddr-ask>'};
  static const _closes = {'</ruddr-watch>', '</ruddr-ask>'};

  /// The said of a watch, or of an ask's note, [text] as its agent recorded
  /// it, which went in at [at]: each of its lines of your words whole under You ([_yourLine]),
  /// and the rest by its first line with words, Ruddr's, where it stands
  /// among them.
  static List<_Said> _watchOf(String text, DateTime at) {
    final lines = sentText(text).trim().split('\n');
    if (lines.isNotEmpty && _opens.contains(lines.first.trim())) {
      lines.removeAt(0);
    }
    if (lines.isNotEmpty && _closes.contains(lines.last.trim())) {
      lines.removeLast();
    }
    final said = <_Said>[];
    var rest = false;
    for (var at0 = 0; at0 < lines.length;) {
      final line = lines[at0];
      if (_yourLine.hasMatch(line)) {
        final closes = _closesOn(lines, at0);
        final block = lines.sublist(at0, closes + 1);
        at0 = closes + 1;
        // What the server writes after them, a line each: their images'
        // paths, and a page's lines or GitHub's comments, indented.
        while (at0 < lines.length &&
            !_yourLine.hasMatch(lines[at0]) &&
            (lines[at0].startsWith('  ') || lines[at0].startsWith('/'))) {
          block.add(lines[at0++]);
        }
        said.add(_Said(at: at, who: 'You', text: block.join('\n'), own: true));
        continue;
      }
      if (!rest && line.trim().isNotEmpty) {
        rest = true;
        said.add(_Said(at: at, who: null, text: oneLine(line)));
      }
      at0++;
    }
    return said;
  }

  /// The line of [lines] that your words, quoted on their line [start],
  /// close on, as the server quotes them: ` · “`, your words, and `”` at
  /// that line's end or before what the server writes after them on it,
  /// ` · `, their images' names or the command that settles an answer;
  /// the quotes your words hold paired within them, as “Settings” in
  /// “Rename “Settings” to Options.”. [start] for a line that quotes none.
  /// Words that never close so end before the next line of yours, or with
  /// the watch.
  static int _closesOn(List<String> lines, int start) {
    final open = lines[start].indexOf(' · “');
    if (open < 0) return start;
    var depth = 0;
    for (var index = start; index < lines.length; index++) {
      final line = lines[index];
      if (index > start && _yourLine.hasMatch(line)) return index - 1;
      for (var at = index == start ? open + 3 : 0; at < line.length; at++) {
        switch (line[at]) {
          case '“':
            depth++;
          case '”':
            depth--;
            if (depth <= 0 &&
                (at == line.length - 1 || line.startsWith(' · ', at + 1))) {
              return index;
            }
        }
      }
    }
    return lines.length - 1;
  }

  /// The start of a watch's line of your words, as the server writes each:
  /// a decision's note or answer (DecisionService), `handover/p1 note n2 on
  /// A · “…”` and `handover/p1 answer n3: A`; a page's note or write
  /// (PageService), `review-picker page note n3 on …`; a block's question
  /// (StateService), `S24 question q1 · “…”`. What it quotes, the images
  /// it names by their paths, and a GitHub thread's or a review's lines,
  /// indented, go on on the lines after it.
  static final _yourLine = RegExp(
    r'^\S+ (?:page note|note|answer|question) [a-z]\d+(?=[ :]|$)',
  );

  /// [said] as the file's text after what [last] says it ended with, and
  /// where it ends then.
  static ({String text, _Last last}) _render(List<_Said> said, _Last last) {
    final out = StringBuffer();
    var (:who, :thread, :day, :piece) = last;
    void gap() {
      if (piece != null) out.writeln();
    }

    for (final one in said) {
      final local = one.at.toLocal();
      final today = '${local.year}-${local.month}-${local.day}';
      if (one.who == null) {
        if (piece != _Piece.ruddr) gap();
        out.writeln('- Ruddr: ${one.text}');
        (who, thread, piece) = (null, null, _Piece.ruddr);
        continue;
      }
      if (one.own || one.who != who || one.thread != thread) {
        gap();
        final time =
            '${local.hour.toString().padLeft(2, '0')}:'
            '${local.minute.toString().padLeft(2, '0')}';
        final when = today == day
            ? time
            : '${local.day} ${_months[local.month - 1]}, $time';
        final where = one.thread == null
            ? ''
            : ', in the thread *${one.thread}*';
        out.writeln('**${one.who}, $when$where**');
        (who, thread, day, piece) = (one.who, one.thread, today, _Piece.head);
      }
      // A run's lines stand together, apart from words before and after
      // them, which would read as one of its lines else.
      if (one.line) {
        if (piece == _Piece.text) out.writeln();
        out.writeln('- ${one.text}');
        piece = _Piece.line;
      } else {
        if (piece == _Piece.text || piece == _Piece.line) out.writeln();
        out.writeln(one.text);
        piece = _Piece.text;
      }
    }
    return (
      text: '$out',
      last: (who: who, thread: thread, day: day, piece: piece),
    );
  }

  static const _months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  /// What's kept of chat [chatId]'s file, from memory or beside it; null
  /// for none, or one its file no longer matches.
  Future<_Kept?> _keptOf(int chatId) async {
    final kept = _kept[chatId] ?? await _load(chatId);
    if (kept == null) return null;
    final file = File(pathOf(chatId));
    if (!await file.exists() || await file.length() != kept.whole) {
      return null;
    }
    return kept;
  }

  Future<_Kept?> _load(int chatId) async {
    final file = File(_keptPathOf(chatId));
    if (!await file.exists()) return null;
    try {
      return _Kept.fromJson(jsonDecode(await file.readAsString()));
    } on Object catch (error) {
      _log('could not read what chat $chatId\'s said file kept: $error');
      return null;
    }
  }
}

/// One thing said, as the file writes it: the item it is, when, by whom,
/// null for Ruddr's own line, in which thread, its words, whether it's a
/// line of its run, and whether it takes a heading of its own each time,
/// as a message does.
final class _Said {
  const _Said({
    this.id,
    required this.at,
    required this.who,
    this.thread,
    required this.text,
    this.line = false,
    this.own = false,
  });

  /// The item it is, by its id; none for a watch's or a pick's.
  final String? id;
  final DateTime at;
  final String? who;
  final String? thread;
  final String text;
  final bool line;
  final bool own;
}

/// What the file last wrote: a heading, a line, words, or Ruddr's line.
enum _Piece { head, line, text, ruddr }

/// Where the file ends: whose heading stands last, in which thread, on
/// which day, and what it last wrote; nothing for an empty file.
typedef _Last = ({String? who, String? thread, String? day, _Piece? piece});

/// The newest time of a thread's that the file holds, and the ids of its
/// items of that time.
typedef _ThreadUpTo = ({DateTime at, Set<String> ids});

/// What's kept beside a chat's file as it was written: where each of its
/// transcripts' reads ended, each thread's newest item written, the lines of
/// Ruddr's record written, where the file ends, and the size and the lines of what
/// settled in it, with its whole size, which tells a file that isn't the
/// one kept.
final class _Kept {
  const _Kept({
    required this.recent,
    required this.ends,
    required this.threads,
    required this.recorded,
    required this.last,
    required this.size,
    required this.whole,
    required this.lines,
  });

  _Kept.none()
    : recent = const {},
      ends = const {},
      threads = const {},
      recorded = const {},
      last = (who: null, thread: null, day: null, piece: null),
      size = 0,
      whole = 0,
      lines = 0;

  /// The ids of the items the file ends with ([_recentKept]).
  final Set<String> recent;
  final Map<String, ({String path, int offset})> ends;
  final Map<int, _ThreadUpTo> threads;

  /// The lines of the chat's record that the file holds, by their ids: the
  /// picks, and what was said that no transcript holds, in the chat itself or
  /// in a thread (S805). Kept as
  /// `picks`, all it held before S805.
  final Set<String> recorded;
  final _Last last;

  /// The bytes of what settled in the file, which the next write keeps.
  final int size;

  /// The file's size in bytes, what a call still running may change too.
  final int whole;

  final int lines;

  Map<String, Object?> toJson() => {
    'recent': recent.toList(),
    'ends': {
      for (final MapEntry(:key, :value) in ends.entries)
        key: {'path': value.path, 'offset': value.offset},
    },
    'threads': {
      for (final MapEntry(:key, :value) in threads.entries)
        '$key': {
          'at': value.at.microsecondsSinceEpoch,
          'ids': value.ids.toList(),
        },
    },
    'picks': recorded.toList(),
    'last': {
      'who': last.who,
      'thread': last.thread,
      'day': last.day,
      'piece': last.piece?.name,
    },
    'size': size,
    'whole': whole,
    'lines': lines,
  };

  static _Kept? fromJson(Object? json) {
    if (json case {
      'recent': final List<Object?> recent,
      'ends': final Map<String, Object?> ends,
      'threads': final Map<String, Object?> threads,
      'picks': final List<Object?> picks,
      'last': final Map<String, Object?> last,
      'size': final int size,
      'whole': final int whole,
      'lines': final int lines,
    }) {
      return _Kept(
        recent: recent.whereType<String>().toSet(),
        ends: {
          for (final MapEntry(:key, :value) in ends.entries)
            if (value case {
              'path': final String path,
              'offset': final int offset,
            })
              key: (path: path, offset: offset),
        },
        threads: {
          for (final MapEntry(:key, :value) in threads.entries)
            if (value case {'at': final int at, 'ids': final List<Object?> ids})
              int.parse(key): (
                at: DateTime.fromMicrosecondsSinceEpoch(at, isUtc: true),
                ids: ids.whereType<String>().toSet(),
              ),
        },
        recorded: picks.whereType<String>().toSet(),
        last: (
          who: last['who'] as String?,
          thread: last['thread'] as String?,
          day: last['day'] as String?,
          piece: switch (last['piece']) {
            final String name => _Piece.values.asNameMap()[name],
            _ => null,
          },
        ),
        size: size,
        whole: whole,
        lines: lines,
      );
    }
    return null;
  }
}
