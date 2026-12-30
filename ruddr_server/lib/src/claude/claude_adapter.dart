import 'dart:math';

import 'package:ruddr_client/cli_answer.dart';

import '../generated/protocol.dart';
import '../one_line.dart';
import '../transcripts/adapter.dart';
import '../transcripts/entry.dart';
import '../transcripts/handover_note.dart' show handoverNoteIn;
import '../transcripts/launch_reads.dart' show VersionNamed, jsonTimeOf;
import '../transcripts/state_calls.dart';
import '../transcripts/team_calls.dart';
import '../transcripts/typed_images.dart' show LineImages;
import 'claude_failures.dart';
import 'claude_goals.dart';
import 'claude_reads.dart' show claudeWrites;
import 'claude_run_ends.dart' show claudeCallRun;
import 'claude_settings.dart' show claudeWindowSet;

/// Claude Code's transcript lines (SPEC §9.4), as Claude Code 2.1.319 writes
/// them: one line per message block, ids from the entries' `uuid`.
final class ClaudeAdapter implements TranscriptAdapter {
  const ClaudeAdapter({
    this.toolLimit = toolTextLimit,
    this.unread,
    this.ofSubagent = false,
  });

  /// Whether what it reads is a subagent's own transcript (S976;
  /// AgentProgram.adapter), whose every line says `isSidechain`: a chat's own
  /// leaves such a line out. What it was asked is a message of its agent's.
  final bool ofSubagent;

  /// The most of a tool's text its items carry, in UTF-8 bytes; null for
  /// all of it ([adapterFor]).
  final int? toolLimit;

  /// Hears the names its lines hold that it doesn't know (S848).
  final OnUnread? unread;

  /// The lines it leaves out, and why.
  static const _linesLeftOut = {
    'agent-name': 'what the session is called',
    'api-request': 'its request, told by the lines of what it said',
    'api-request-blob': 'its request, told by the lines of what it said',
    'api-request-route': 'its request, told by the lines of what it said',
    'api-request-shape': 'its request, told by the lines of what it said',
    'atis-latch': 'its own state',
    'call-started': 'a call, drawn by its own line',
    'cost-state': 'its own count, read from each reply instead',
    'custom-title': 'a name given in its terminal; Ruddr keeps its own',
    'data-flow-incomplete': 'its own records',
    'data-flow-records': 'its own records',
    'derived-from': 'the session it was forked from',
    'file-history-snapshot': 'its own copies of files, for its rewind',
    'last-prompt': 'your last message again',
    'mode': 'how it runs, read from its launch',
    'permission-mode': 'how it asks, read by claude_reads.dart',
    'session-owner': 'the process that has the session',
    'tools-used': 'its own count of its calls',
  };

  /// The blocks of a message that went in, all of them read.
  static const _userBlocks = {
    'image': 'read',
    'text': 'read',
    'tool_result': 'read',
  };

  /// Tells [reader] of each of [blocks] whose kind isn't among [known], whatever
  /// is read beside it.
  void _hearKinds(
    UnreadIn reader,
    Iterable<Map<dynamic, dynamic>> blocks,
    Map<String, String> known,
  ) {
    if (unread == null) return;
    for (final block in blocks) {
      passedOver(unread, reader, block['type'], known);
    }
  }

  /// A line of a message that lost its `uuid` or its `message`, as [message]
  /// is one or not: a new version's names for them, never told by its type.
  Skipped _without(Object? message) => passedOver(
    unread,
    UnreadIn.lineWithout,
    message is Map ? 'uuid' : 'message',
  );

  /// Why a message its API sent stopped, as the API's own list has them: a
  /// call's makes its words a progress note, any other's leaves them a reply.
  static const _stops = {
    'end_turn': 'its end',
    'max_tokens': 'its end, cut at its length',
    'model_context_window_exceeded': 'its end, cut at its window',
    'pause_turn': 'its end, to go on',
    'refusal': 'its end, refused',
    'stop_sequence': 'its end',
    'tool_use': 'read',
  };

  /// The attachments it leaves out, each loaded into the model's context and
  /// said by nobody, and why where it's more.
  static const _attachmentsLeftOut = {
    'agent_listing_delta': 'context',
    'auto_mode': 'context',
    'auto_mode_rules': 'context',
    'command_permissions': 'context',
    'credential_org': 'context',
    'critical_system_reminder': 'context',
    'date': 'context',
    'deferred_tools_delta': 'context',
    'deferred_tools_record': 'context',
    'environment': 'context',
    'file': 'a file your message names, which its words show',
    'hook_permission_decision': "a hook's answer, Ruddr's own Allow?",
    'hook_success': 'a hook that ran',
    'instructions': 'context',
    'mcp_instructions_delta': 'context',
    'model': 'context',
    'prompt_snapshot': 'context',
    'remote_session_change': 'context',
    'session_context': 'context',
    'session_cron_carry': 'its wakes, read by claude_reads.dart',
    'skill_listing': 'context',
    'thinking_drop': 'context',
    'total_tokens_reminder': 'context',
  };

  /// Its queue's operations, and the turn's end, where the queue is empty:
  /// every `system/turn_duration` of the 2.1.319 probes follows the dequeue
  /// or remove of each message queued in its turn.
  @override
  List<String> get queueHints => const ['queue-operation', 'turn_duration'];

  /// A user line that holds no call's output (your message, another
  /// agent's, a notice, an interrupt), a message taken mid-turn, your goal
  /// as its `goal_status` sets it (S531), the agent's words, or a turn's
  /// end.
  @override
  bool mayTellAnswer(String line) =>
      line.contains('"turn_duration"') ||
      line.contains('"queued_command"') ||
      line.contains('"goal_status"') ||
      (line.contains('"type":"user"') && !line.contains('"tool_result"')) ||
      (line.contains('"type":"assistant"') && line.contains('"type":"text"'));

  /// A user line that holds no call's output, a message taken mid-turn, your
  /// goal, the agent's words, or a call that writes to another agent ([mayWrite];
  /// [sendMessage]).
  @override
  bool maySay(String line) =>
      // First, as an output says so near its start, however long it is.
      !line.contains('"tool_result"') &&
      (line.contains('"type":"user"') ||
          line.contains('"queued_command"') ||
          line.contains('"goal_status"') ||
          line.contains('"type":"text"') ||
          mayWrite(line) ||
          line.contains(sendMessage));

  /// Its id, as its line writes it.
  @override
  String lineMarkOf(String itemId) => itemId;

  /// Its `version`, which nearly every line carries (S147).
  @override
  VersionNamed? versionOf(String line) {
    if (!line.contains('"version"')) return null;
    final json = jsonObject(line);
    final version = stringOf(json?['version']);
    return version == null ? null : (version: version, at: jsonTimeOf(json));
  }

  @override
  List<ChatItem> settle(List<ChatItem> items) => items;

  @override
  TranscriptEntry parse(String line) {
    final json = jsonObject(line);
    if (json == null || (json['isSidechain'] == true && !ofSubagent)) {
      return const Skipped();
    }
    final at = entryTime(json['timestamp']);
    return switch (json['type']) {
      'user' => _user(json, at),
      'assistant' when _ownReply(json) => const Skipped(),
      'assistant' => _failed(
        _withContext(_assistant(json, at), json, at),
        json,
        at,
      ),
      'queue-operation' => _queue(json, at),
      'attachment' => _attachment(json, at),
      'frame-link' => _frameLink(json, at),
      'ai-title' => switch (json['aiTitle']) {
        final String title when title.isNotEmpty => TitleEntry(title),
        _ => const Skipped(),
      },
      'system' => _system(json, at),
      final type => passedOver(unread, UnreadIn.line, type, _linesLeftOut),
    };
  }

  /// Whether [json] is a reply Claude Code wrote itself, its model
  /// `<synthetic>`, that tells no failure: "No response requested.", as a
  /// session it resumes after an interrupt starts (L463; S529, D4). Nobody
  /// wrote it, so it draws nothing and answers no turn. Its API error lines,
  /// `<synthetic>` too, tell their failure ([claudeFailureOf]).
  static bool _ownReply(Map<String, Object?> json) =>
      json['isApiErrorMessage'] != true &&
      switch (json['message']) {
        {'model': '<synthetic>'} => true,
        _ => false,
      };

  TranscriptEntry _user(Map<String, Object?> json, DateTime at) {
    final id = json['uuid'];
    final message = json['message'];
    if (id is! String || message is! Map) return _without(message);
    if (ofSubagent) {
      if (_askedIn(json, message['content']) case final text?) {
        return ItemEntry(
          chatItem(id: id, kind: ChatItemKind.fromAgent, at: at, text: text),
          typedIn: true,
        );
      }
    }
    // A loop's firing's prompt, or its wake's `/loop` again, is never your
    // message: its `scheduled_task_fire` opened its turn (L461; S529, D3).
    if (json['turnOrigin'] == 'scheduled') return const Skipped();
    // Another Claude session's message, which Claude marks as its own: its
    // line holds its enqueue's text, its wrapper, between words of its own
    // (S220).
    if (json['origin'] case final Map origin when _originKind(json) == _peer) {
      final entry = _peerMessage(
        id,
        origin,
        stringOf(message['content']),
        at,
      );
      return switch (_peerWrapperIn(_promptText(message['content']))) {
        final wrapper? => _sent(entry, sentText(wrapper)),
        null => entry,
      };
    }
    // Where a message's images came from, after it.
    if (json['isMeta'] == true && json['turnCompanion'] == true) {
      return _imageSources(json, message['content']);
    }
    // The compaction's summary is the agent's, never your message; the
    // compact_boundary before it draws the compaction line.
    if (json['isMeta'] == true || json['isCompactSummary'] == true) {
      return const Skipped();
    }
    final content = message['content'];
    // A notice Claude took at its prompt: it begins a turn of its own, as
    // one taken mid-turn, its queued command's attachment, doesn't. Nor does
    // one it only wrote down, as of a command that ended with the process
    // before it, which it tells as it resumes and rests on (S683's probe, on
    // Claude Code 2.1.358): its next turn reads it.
    if (_originKind(json) == _taskNotification) {
      final text = _promptText(content);
      return ItemEntry(
        _notice(id, at, text),
        startsTurn: json['queueTranscriptOnly'] != true,
        sentAs: SentAs(sentText(text)),
      );
    }
    if (content is String) {
      // Your `/loop`, which the agent takes on in its turn (S531).
      if (claudeLoopArgsOf(content) case final args?) {
        return claudeLoopEntry(args, id: id, at: at);
      }
      final command = claudeCommandIn(content);
      // A skill's or a command file's you sent, which the agent takes on in
      // its turn (S740): your message, as typed.
      if (command != null && isTakenOn(json)) {
        final (:words, :images) = claudeCommandTyped(content)!;
        if (images == 0) {
          return _sent(
            messageEntry(id: id, at: at, text: command),
            command,
          );
        }
        final prompt = stringOf(json['promptId']);
        return _imaged(
          _withImages(id, at, words, images, prompt: prompt),
          (
            id: id,
            at: at,
            text: command,
            images: null,
            prompt: prompt,
            midTurn: false,
          ),
        );
      }
      if (_isLocalCommand(content)) {
        // Its `/autocompact`'s output: the window its session runs with
        // now (S596).
        return switch (claudeWindowSet(content)) {
          (:final tokens, :final auto) => WindowEntry(
            tokens,
            at: at,
            auto: auto,
          ),
          null => _ranItself(content, at),
        };
      }
      return _sent(
        messageEntry(id: id, at: at, text: sentText(content), joins: true),
        sentText(content),
      );
    }
    if (content is! List) return const Skipped();
    final blocks = content.whereType<Map>().toList();
    _hearKinds(UnreadIn.userBlock, blocks, _userBlocks);
    final result = blocks.where((b) => b['type'] == 'tool_result').firstOrNull;
    if (result != null) return _toolResult(id, json, result, at);
    final text = _texts(blocks);
    if (claudeLoopArgsOf(text) case final args?) {
      return claudeLoopEntry(args, id: id, at: at);
    }
    if (text.startsWith('[$interruptLine')) {
      return ItemEntry(
        chatItem(
          id: id,
          kind: ChatItemKind.notice,
          at: at,
          text: text.replaceAll(RegExp(r'^\[|\]$'), ''),
        ),
      );
    }
    final images = blocks.where((b) => b['type'] == 'image').length;
    if (text.isEmpty && images == 0) return const Skipped();
    if (images == 0) {
      return _sent(
        messageEntry(id: id, at: at, text: sentText(text), joins: true),
        sentText(text),
      );
    }
    final prompt = stringOf(json['promptId']);
    return _imaged(
      _withImages(id, at, text, images, prompt: prompt),
      (
        id: id,
        at: at,
        text: sentText(text),
        images: images,
        prompt: prompt,
        midTurn: false,
      ),
    );
  }

  /// [line], a message with images, by what Ruddr keeps of those it typed, which
  /// are its images [known] (S919).
  static TranscriptEntry imagedAs(ImagedLine line, LineImages known) => _imaged(
    _withImages(
      line.id,
      line.at,
      line.text,
      known.ids.length,
      prompt: line.prompt,
      known: known,
    ),
    line,
  );

  /// [entry], the message with images of [line], as it went in.
  static TranscriptEntry _imaged(TranscriptEntry entry, ImagedLine line) =>
      switch (line.midTurn ? _takenIn(entry) : _sent(entry, line.text)) {
        final ItemEntry entry => entry.holding(line),
        Skipped(:final typedAt, :final sentAs, :final takenIn) => Skipped(
          typedAt: typedAt,
          sentAs: sentAs,
          takenIn: takenIn,
          imaged: line,
        ),
        final entry => entry,
      };

  /// [entry], the line of a message that went in, as its agent's own queue
  /// recorded it, [text] (S220): the line takes that message out of the
  /// queue, by its enqueue's text whole.
  static TranscriptEntry _sent(TranscriptEntry entry, String text) {
    final sent = SentAs(text);
    return switch (entry) {
      final ItemEntry entry => entry.sent(sent),
      Skipped(:final typedAt) => Skipped(typedAt: typedAt, sentAs: sent),
      _ => entry,
    };
  }

  /// Your message [id] whose [text] holds [images] image blocks after its
  /// words (S72): each drawn `[image]` until the server finds it, its
  /// placeholders gone. One taken at rest is named by its [prompt], which
  /// the line of its images' paths names too. The server's typed note
  /// whose notes carried images (S84) is none of yours: behind its
  /// placeholders and a paste's marks, it is the note as typed, its paths'
  /// lines gone (S84's probe), and draws nothing ([messageEntry]), several
  /// joined alike. Those Ruddr typed are its images [known], and what's left
  /// that reads as a placeholder is words (S919).
  static TranscriptEntry _withImages(
    String id,
    DateTime at,
    String text,
    int images, {
    String? prompt,
    LineImages? known,
  }) {
    // An ask of yours and a routine's run read as they do with no image,
    // whatever went in ahead of them (S918): their images are the ask's notes'
    // (S900) or the run's instructions', never yours. What's left is that of a
    // message of yours beside them.
    final others = known == null
        ? _withoutNoteImages(sentText(text), images: images)
        : (text: known.wordsIn(text), gone: const <int>{});
    final yours =
        known?.yours ??
        [
          for (var place = 0; place < images; place++)
            if (!others.gone.contains(place)) place,
        ];
    final plain = messageEntry(id: id, at: at, text: others.text, joins: true);
    if (yours.isEmpty || _isRuddrs(plain)) return plain;
    text = others.text;
    String unmarked(String text) =>
        known == null ? text.replaceFirst(leadingImagePlaceholders, '') : text;
    // Without the note of a move that came ahead of it, never yours (S650).
    final sent = handoverNoteIn(sentText(unmarked(text))).words;
    // Joined in Claude's box to other messages (L103, S697): your words,
    // their placeholders before them when a note came first, or your images
    // alone, with no words, beside another agent's message.
    final joined = joinedIn(sent, withImages: images > 0);
    final notesOwn = joined == null
        ? isTypedNote(sent)
        : !imagesAreYours(joined);
    // Its text as its enqueue records it, its placeholders first, proves
    // the turn ask that typed it (S296).
    if (notesOwn) return Skipped(typedAt: at, sentAs: SentAs(sentText(text)));
    final words = joined == null ? sent : unmarked(joined.words);
    final your = chatItem(
      id: id,
      kind: ChatItemKind.userText,
      at: at,
      text: withImageMarks(words, yours.length),
    );
    final attached = MessageImages(
      words: words,
      paths: List.filled(yours.length, null),
      prompt: prompt,
      places: yours.length == images ? null : yours,
    );
    if (joined == null) {
      return ItemEntry(your, images: attached, typedIn: true);
    }
    return joinedEntry(
      id: id,
      at: at,
      text: sentText(text),
      joined: joined,
      your: your,
      images: attached,
    );
  }

  /// Whether [entry] holds an ask as its box came or a routine's run, and no
  /// words of yours, whose images they could be.
  static bool _isRuddrs(TranscriptEntry entry) {
    if (entry is! ItemEntry) return false;
    final kinds = {
      for (final it in [entry.item, ...entry.after]) it.kind,
    };
    return !kinds.contains(ChatItemKind.userText) &&
        (kinds.contains(ChatItemKind.yourAsk) ||
            kinds.contains(ChatItemKind.routineRun));
  }

  /// [text], a message of [images] when they're known, without the placeholders
  /// of those that an ask of yours or a routine's run in it holds (S918), and
  /// the places of the [gone] among its images. Claude writes a message's before
  /// its words, a space between two and none after the last (S84's probe): so
  /// they start the text, or follow what its box held before that message
  /// (L103).
  ///
  /// Before an ask with words of yours, they're as many as its note names
  /// ([imagesNamedIn]): any more is yours, as you wrote it there.
  static ({String text, Set<int> gone}) _withoutNoteImages(
    String text, {
    int? images,
  }) {
    final gone = <int>{};
    // How many of each ask's are still to go, by how far its note is from the
    // text's end.
    final left = <int, int>{};
    final rest = text.replaceAllMapped(_messageMarks, (match) {
      final marks = _mark.allMatches(match[0]!).toList();
      final sent = sentWords(
        text.substring((match as RegExpMatch).end).trimLeft(),
      );
      final int own;
      if (_askStart.matchAsPrefix(sent) case final ask?) {
        final note = sent.substring(ask.end);
        own = ask[1] == null
            ? marks.length
            : left[note.length] ??= imagesNamedIn(
                note.split('\n</ruddr-ask>').first,
              );
        if (ask[1] != null) left[note.length] = max(0, own - marks.length);
      } else {
        own = sent.startsWith('<ruddr-routine ') ? marks.length : 0;
      }
      final goes = [
        own,
        marks.length,
        if (images != null) images - gone.length,
      ].reduce(min);
      final first = _mark.allMatches(text.substring(0, match.start)).length;
      gone.addAll([for (var n = 0; n < goes; n++) first + n]);
      return goes == marks.length ? '' : match[0]!.substring(marks[goes].start);
    });
    return (text: rest, gone: gone);
  }

  static final _mark = RegExp(r'\[Image #\d+\]');

  /// The placeholders of one message, at its start.
  static final _messageMarks = RegExp(
    r'(?<=^|</(?:hc|ruddr-[a-z]+)>\s*)'
    r'\[Image #\d+\](?: \[Image #\d+\])* ?',
  );

  /// The start of an ask of yours, as Ruddr sends it: words of yours, if any,
  /// and its note on a line after them. What the box joins to a message has no
  /// line between.
  static final _askStart = RegExp(
    r'((?:(?!</?(?:hc|ruddr-[a-z]+)[\s>])[\s\S])*\n)?<ruddr-ask>\n',
  );

  /// Claude's line after a message it took at rest whose images came from
  /// paths (S72, probe 17): `[Image: source: <path>]`, a text block for
  /// each, in order, with the message's `promptId`.
  static TranscriptEntry _imageSources(
    Map<String, Object?> json,
    Object? content,
  ) {
    final prompt = stringOf(json['promptId']);
    final paths = [
      if (content is List)
        for (final block in content.whereType<Map>())
          if (block['type'] == 'text')
            if (_imageSource.firstMatch('${block['text'] ?? ''}')
                case final match?)
              match[1]!,
    ];
    if (prompt == null || paths.isEmpty) return const Skipped();
    return ImageSources(prompt: prompt, paths: paths);
  }

  static final _imageSource = RegExp(r'^\[Image: source: (.+)\]$');

  /// What a user line of a subagent's own transcript, [json] with [content],
  /// says its agent asked of it (S974's and S975's probes, on Claude Code
  /// 2.1.358): its task, as its agent wrote it, or a message sent to it since,
  /// out of the words Claude puts around it; null for any other line, as a
  /// call's result, a notice, an interrupt or a skill it loaded.
  static String? _askedIn(Map<String, Object?> json, Object? content) {
    final text = _promptText(content);
    if (_originKind(json) == 'coordinator') {
      return _coordinatorSent.firstMatch(text)?[1] ?? text;
    }
    final isOther =
        json['origin'] != null ||
        json['isMeta'] == true ||
        json['isCompactSummary'] == true ||
        text.isEmpty ||
        text.startsWith('[$interruptLine') ||
        (content is List &&
            content.whereType<Map>().any(
              (block) => block['type'] == 'tool_result',
            ));
    return isOther ? null : text;
  }

  static final _coordinatorSent = RegExp(
    r'^The coordinator sent a message while you were working:\n([\s\S]*?)'
    r'\n\nAddress this before completing your current task\.\s*$',
  );

  TranscriptEntry _toolResult(
    String id,
    Map<String, Object?> json,
    Map<dynamic, dynamic> block,
    DateTime at,
  ) {
    final structured = json['toolUseResult'];
    String? url;
    String? title;
    String? path;
    int? version;
    if (structured is Map) {
      if (structured['url'] case final String value) url = value;
      if (structured['title'] case final String value) title = value;
      // An artifact's publish, as its result tells it (S103): its file,
      // and its number among the address's publishes, `seq`, as v3 counts
      // them (its `version` is an id).
      if (structured['path'] case final String value) path = value;
      if (structured['seq'] case final int value) version = value;
    }
    final output = switch (structured) {
      // SendMessage's refusal, as the agents' CLI words one (S49).
      {'success': false, 'message': final String message} =>
        'not sent: ${oneLine(message)}',
      _ => _resultText(block['content']),
    };
    final text = toolText(output, limit: toolLimit);
    return ItemEntry(
      chatItem(
        id: id,
        kind: ChatItemKind.toolResult,
        at: at,
        toolCallId: stringOf(block['tool_use_id']),
        text: text.text,
        result: cliAnswerOf(output),
        truncated: text.truncated,
        wholeLength: text.whole,
        artifactUrl: url,
        artifactTitle: url == null ? null : title,
        artifactPath: url == null ? null : path,
        artifactVersion: url == null ? null : version,
        ran: claudeCallRun(structured, at),
      ),
    );
  }

  TranscriptEntry _assistant(Map<String, Object?> json, DateTime at) {
    final id = json['uuid'];
    final message = json['message'];
    if (id is! String || message is! Map) return _without(message);
    final content = message['content'];
    if (content is! List) {
      return passedOver(unread, UnreadIn.lineWithout, 'message.content');
    }
    final blocks = content.whereType<Map>();
    final block = blocks.firstOrNull;
    if (block == null) return const Skipped();
    // It writes one a line: another beside it would be drawn nowhere.
    _hearKinds(UnreadIn.laterBlock, blocks.skip(1), const {});
    if (message['stop_reason'] case final stop?) {
      passedOver(unread, UnreadIn.stopReason, stop, _stops);
    }
    final messageId = stringOf(message['id']);
    ChatItem item(ChatItemKind kind, {String? text}) =>
        chatItem(id: id, kind: kind, at: at, messageId: messageId, text: text);
    final type = block['type'];
    return switch (type) {
      'text' => switch (agentWords('${block['text'] ?? ''}')) {
        null => const Skipped(saysNothing: true),
        // Its words in a message its API stopped for a call, a progress
        // note: a line of the run, never its reply, as Codex's commentary
        // (L233; other-agents.md, part 3). Every entry of a message carries
        // its stop (L233's probe). Words that end the turn, or whose stop
        // isn't written, are its reply.
        final text when message['stop_reason'] == 'tool_use' => ItemEntry(
          chatItem(
            id: id,
            kind: ChatItemKind.progressNote,
            at: at,
            text: text,
          ),
        ),
        final text => ItemEntry(item(ChatItemKind.assistantText, text: text)),
      },
      'thinking' => ItemEntry(
        item(ChatItemKind.thinking, text: '${block['thinking'] ?? ''}'),
      ),
      'redacted_thinking' => ItemEntry(item(ChatItemKind.thinking, text: '')),
      'tool_use' =>
        _peerSend(block, id, at, messageId) ??
            switch ((_teamCall(block), _stateCall(block))) {
              (final call?, _) => ItemEntry(
                chatItem(
                  id: id,
                  kind: call.kind,
                  at: at,
                  messageId: messageId,
                  toolName: stringOf(block['name']),
                  toolCallId: stringOf(block['id']),
                  text: call.text,
                  toName: call.toName,
                ),
              ),
              (_, final call?) => ItemEntry(
                chatItem(
                  id: id,
                  kind: call.kind,
                  at: at,
                  messageId: messageId,
                  toolName: stringOf(block['name']),
                  toolCallId: stringOf(block['id']),
                  text: call.line,
                  stateBlock: call.block,
                ),
              ),
              _ => _withStop(block, _call(id, block, at, messageId)),
            },
      'server_tool_use' => ItemEntry(
        _serverCall(id, block, at, messageId),
      ),
      final String result when result.endsWith('_tool_result') => _serverResult(
        id,
        block,
        at,
        messageId,
      ),
      _ => passedOver(unread, UnreadIn.assistantBlock, type),
    };
  }

  /// [entry], an assistant line's, with the context its usage tells: the
  /// input, cache creation and cache read tokens of its message (SPEC §22),
  /// on the model it names. A line that draws nothing still tells it.
  /// [entry], the item of Claude's API error line [json], with the failure
  /// it tells (S146; claudeFailureOf), told by that item in its words, and
  /// its item marked with its cause, unknown for one it maps to none, as a
  /// request too large (S549): never the agent's words to whoever's turn
  /// it is (isAgentWords). Its words still draw as the agent's, but a
  /// usage limit's, whose line the server records in their place (S204),
  /// and a lost connection's or capacity's, which its run's line stands for
  /// (S244).
  static TranscriptEntry _failed(
    TranscriptEntry entry,
    Map<String, Object?> json,
    DateTime at,
  ) => switch ((entry, claudeFailureOf(json, at))) {
    (
      ItemEntry(:final item, :final transient, :final context, :final peer),
      final failure?,
    ) =>
      ItemEntry(
        item.copyWith(
          failureCause: failure.cause ?? InterruptionCause.unknown,
        ),
        transient: transient,
        context: context,
        peer: peer,
        failure: failure.toldBy(item.id, words: item.text),
      ),
    _ => entry,
  };

  /// What Claude's reply [message] tells of its request's tokens (S357):
  /// its input, the cache's written and read included, and its output;
  /// null for one with no usage.
  static RequestUsage? usageOf(Object? message) {
    if (message is! Map) return null;
    final usage = message['usage'];
    if (usage is! Map) return null;
    int count(String field) => switch (usage[field]) {
      final int count => count,
      _ => 0,
    };
    return (
      input:
          count('input_tokens') +
          count('cache_creation_input_tokens') +
          count('cache_read_input_tokens'),
      output: count('output_tokens'),
    );
  }

  static TranscriptEntry _withContext(
    TranscriptEntry entry,
    Map<String, Object?> json,
    DateTime at,
  ) {
    final message = json['message'];
    final usage = usageOf(message);
    // An error Claude Code writes itself counts none.
    if (message is! Map || usage == null || usage.input == 0) return entry;
    final reading = ContextReading(
      tokens: usage.input,
      at: at,
      model: stringOf(message['model']),
    );
    return switch (entry) {
      ItemEntry(:final item, :final transient, :final peer) => ItemEntry(
        item,
        transient: transient,
        context: reading,
        peer: peer,
      ),
      Skipped(:final saysNothing) => ContextEntry(
        reading,
        saysNothing: saysNothing,
      ),
      _ => entry,
    };
  }

  /// The team line of a Bash call of the agents' CLI in a taught form
  /// (§19, §20), or null.
  static TeamCall? _teamCall(Map<dynamic, dynamic> block) =>
      switch ((block['name'], block['input'])) {
        ('Bash', {'command': final String command}) => teamCallOf(command),
        _ => null,
      };

  /// The state line of a Bash call of the agents' CLI in a taught form
  /// (quiet.md, The CLI), or null.
  static StateCall? _stateCall(Map<dynamic, dynamic> block) =>
      switch ((block['name'], block['input'])) {
        ('Bash', {'command': final String command}) => stateCallOf(command),
        _ => null,
      };

  TranscriptEntry _serverResult(
    String id,
    Map<dynamic, dynamic> block,
    DateTime at,
    String? messageId,
  ) {
    final output = _resultText(block['content']);
    final text = toolText(output, limit: toolLimit);
    return ItemEntry(
      chatItem(
        id: id,
        kind: ChatItemKind.toolResult,
        at: at,
        messageId: messageId,
        toolCallId: stringOf(block['tool_use_id']),
        text: text.text,
        result: cliAnswerOf(output),
        truncated: text.truncated,
        wholeLength: text.whole,
      ),
    );
  }

  /// [enqueued], by what Ruddr keeps of the messages with images it typed, which
  /// are its images [known] (S919).
  static Enqueued enqueuedAs(Enqueued enqueued, LineImages known) => _enqueued(
    enqueued.text,
    enqueued.at,
    enqueued.boxLines,
    known: known,
  );

  static Enqueued _enqueued(
    String text,
    DateTime at,
    int boxLines, {
    LineImages? known,
  }) {
    final task = _wholeNotification.hasMatch(text);
    // Your words joined in Claude's box to other messages (L103, S697)
    // show queued alone, their placeholders first.
    // Those of an ask or of a routine's run are never yours (S918).
    final others = known?.wordsIn(text) ?? _withoutNoteImages(text).text;
    final marks = switch (leadingImagePlaceholders.matchAsPrefix(others)) {
      final match? when known == null => match[0]!,
      _ => '',
    };
    final withImages = known?.yours.isNotEmpty ?? marks.isNotEmpty;
    final sent = others.substring(marks.length);
    final joined = joinedIn(sent, withImages: withImages);
    final mails = joined?.notes.any((note) => hcMessageIn(note) != null);
    // Your images alone, beside another agent's message or what Ruddr
    // had for its agent, are yours too.
    final yours =
        joined != null &&
        (joined.words.isNotEmpty || withImages && imagesAreYours(joined));
    final typed = switch (joined) {
      (:final notes, words: _) => notes.where(isTypedNote).toList(),
      null => [if (isTypedNote(sent)) sent],
    };
    final ask = yours ? askAmong(others) : null;
    return Enqueued(
      text: text,
      ask: ask,
      // An ask's words hold none: what's left before them is as you wrote it.
      images: ask != null ? const [] : known?.yourIds,
      yourWords: yours
          ? '$marks${joined.words}'
          : known != null && joined == null
          ? sent
          : null,
      joined: joined?.notes ?? const [],
      notes: typed,
      mails: [
        for (final note in joined?.notes ?? [sent]) ?hcMessageIn(note)?.text,
      ],
      at: at,
      fromAgent:
          !yours &&
          (hcMessageIn(text) != null ||
              peerMessageIn(text) != null ||
              _wholeHandBack.hasMatch(text) ||
              (mails ?? false)),
      // Its enqueue names no origin: only its text tells it. The
      // server's resume is Ruddr's (S146), and so is a routine's run
      // (S682).
      notice:
          task ||
          hcNoticeIn(text) != null ||
          isResumeNote(text) ||
          routineRunIn(sent) != null ||
          joined != null && !yours,
      taskNotice: task,
      beginsNoTurn: task && _killedTask.hasMatch(text),
      typedNote: !yours && typed.isNotEmpty,
      boxLines: boxLines,
    );
  }

  TranscriptEntry _queue(Map<String, Object?> json, DateTime at) {
    switch (json['operation']) {
      case 'enqueue':
        final recorded = _promptText(json['content']);
        return _enqueued(sentText(recorded), at, boxLines(recorded));
      case 'dequeue':
        return const Dequeued();
      // Taken mid-turn, or pulled back into the input, one line per
      // message: each names its own.
      case final operation && ('remove' || 'popAll'):
        final pulled = operation == 'popAll';
        final deliveryId = json['deliveryId'];
        return Dequeued(
          text: switch (json['content']) {
            null => null,
            final content => sentText(_promptText(content)),
          },
          pulled: pulled,
          midTurn: !pulled,
          deliveryId: deliveryId is String ? deliveryId : null,
        );
      case final operation:
        return passedOver(unread, UnreadIn.queueOperation, operation);
    }
  }

  TranscriptEntry _attachment(Map<String, Object?> json, DateTime at) {
    final attachment = json['attachment'];
    // Your goal, its checks, met or cleared (S531; L182).
    if (claudeGoalStatusOf(attachment) case final status?) {
      final id = json['uuid'];
      if (id is! String) return const Skipped();
      return claudeGoalEntry(status, id: id, at: at);
    }
    if (attachment is! Map) return const Skipped();
    if (attachment['type'] case final type when type != 'queued_command') {
      return passedOver(unread, UnreadIn.attachment, type, _attachmentsLeftOut);
    }
    // Claude going on by itself, as with a goal replaced while it works,
    // "Goal set: …": never your message (S529, D3).
    if (_originKind(attachment) == _autoContinuation) return const Skipped();
    final mode = attachment['commandMode'];
    final id = attachment['delivery_id'] ?? json['uuid'];
    if (id is! String) return const Skipped();
    if (mode == _taskNotification) {
      return ItemEntry(_notice(id, at, _promptText(attachment['prompt'])));
    }
    if (mode != null && mode != 'prompt') {
      return passedOver(unread, UnreadIn.queuedMode, mode);
    }
    final prompt = attachment['prompt'];
    if (prompt is List) {
      _hearKinds(UnreadIn.queuedBlock, prompt.whereType<Map>(), _userBlocks);
    }
    // Another Claude session's message, taken while it worked (S88).
    if (attachment['origin'] case final Map origin
        when _originKind(attachment) == _peer) {
      return _takenIn(_peerMessage(id, origin, _promptText(prompt), at));
    }
    final images = prompt is List
        ? prompt.whereType<Map>().where((b) => b['type'] == 'image').length
        : 0;
    // Taken mid-turn: its images' paths are named nowhere.
    if (images > 0) {
      final text = _promptText(prompt);
      return _imaged(_withImages(id, at, text, images), (
        id: id,
        at: at,
        text: sentText(text),
        images: images,
        prompt: null,
        midTurn: true,
      ));
    }
    return _takenIn(
      messageEntry(
        id: id,
        at: at,
        text: sentText(_promptText(prompt)),
        joins: true,
      ),
    );
  }

  /// [entry], a message Claude took into the turn under way: it goes on in
  /// that turn, never one that went in on its own, as at work reads it
  /// (S211; [turnStartOf]). The server's typed note keeps its text and
  /// time, which prove the turn ask that typed it (S296), and takes
  /// nothing out of the queue, which its `remove` did.
  static TranscriptEntry _takenIn(TranscriptEntry entry) => switch (entry) {
    ItemEntry(:final item) => entry.drawing(item, typedIn: false),
    Skipped(:final typedAt?, :final sentAs?) => Skipped(
      takenIn: (text: sentAs.text, at: typedAt),
    ),
    Skipped() => const Skipped(),
    _ => entry,
  };

  /// An artifact Claude linked to the chat (SPEC §11), as its chip, where
  /// the link went by (S105). Claude writes a frame-link at each publish,
  /// with no uuid, so each takes its artifact's address and its line's
  /// place as its id ([ItemEntry.placed]): two links to one artifact draw
  /// two chips, and none moves. One with no address, its count of the
  /// session's artifacts alone, draws nothing.
  TranscriptEntry _frameLink(Map<String, Object?> json, DateTime at) {
    final url = json['frameUrl'];
    if (url is! String || url.isEmpty) return const Skipped();
    return ItemEntry(
      chatItem(
        id: 'frame-link:$url',
        kind: ChatItemKind.artifact,
        at: at,
        artifactUrl: url,
        artifactTitle: stringOf(json['title']),
        artifactPath: stringOf(json['path']),
      ),
      placed: true,
    );
  }

  TranscriptEntry _system(Map<String, Object?> json, DateTime at) {
    final id = json['uuid'];
    switch (json['subtype']) {
      case 'turn_duration':
        final ms = json['durationMs'];
        return TurnFinished(
          at: at,
          duration: ms is int ? Duration(milliseconds: ms) : null,
        );
      case 'compact_boundary':
        if (id is! String) return const Skipped();
        final metadata = json['compactMetadata'];
        // The trigger, `manual` or `auto`, tells the cause (§22).
        return ItemEntry(
          chatItem(id: id, kind: ChatItemKind.compaction, at: at).copyWith(
            text: metadata is Map ? stringOf(metadata['trigger']) : null,
            contextBefore: metadata is Map
                ? _count(metadata['preTokens'])
                : null,
            contextAfter: metadata is Map
                ? _count(metadata['postTokens'])
                : null,
          ),
        );
      // Every turn's hook summary: Claude Code's own record.
      case 'stop_hook_summary':
        return const Skipped();
      // A local command, or its output.
      case 'local_command':
        return _ranItself(stringOf(json['content']) ?? '', at);
      // A loop's firing opens its turn (S531; L461).
      case 'scheduled_task_fire':
        if (id is! String) return const Skipped();
        return claudeFiredEntry(json, id: id, at: at);
    }
    final content = json['content'];
    // One with words draws them, whatever its subtype.
    if (id is! String || content is! String) {
      return passedOver(unread, UnreadIn.systemSubtype, json['subtype']);
    }
    final text = withoutAnsi(content).trim();
    if (text.isEmpty) return const Skipped();
    if (json['subtype'] == 'informational' && text.startsWith(_limitNotice)) {
      return const Skipped();
    }
    return ItemEntry(
      chatItem(id: id, kind: ChatItemKind.notice, at: at, text: text),
      // Its informational line names the line it tells of as its parent:
      // 2.1.353's of a usage limit, "Usage limit reached · set to continue
      // automatically at 11am", its API error line's (S549).
      parentLine: switch ((json['subtype'], json['parentUuid'])) {
        ('informational', final String parent) => parent,
        _ => null,
      },
    );
  }

  /// How Claude Code's informational line of a usage limit begins (L689):
  /// 2.1.358's "Usage limit reached · set to continue automatically at
  /// 11am", after its API error line, and "Usage limit reached again · …",
  /// before the one of a turn the same limit refused, so neither names the
  /// error in one way. Ruddr's own lines of the limit and its wait say what
  /// both do.
  static const _limitNotice = 'Usage limit reached';

  static int? _count(Object? value) =>
      value is int && value >= 0 ? value : null;

  /// What Claude Code names a background task's notice by: a user line's
  /// `origin.kind`, a queued command's `commandMode` (2.1.319).
  static const _taskNotification = 'task-notification';

  /// A background task's notice, the whole message (2.1.319): one
  /// `<task-notification>` block, its task's ids, output file and status,
  /// and the line it shows, `<summary>`. Nothing outside it, and no second
  /// block in it: words of yours between two examples stay yours.
  static final _wholeNotification = RegExp(
    r'^<task-notification>'
    r'(?:(?!</?task-notification>)[\s\S])*'
    r'</task-notification>$',
  );

  /// A task's notice that says it was killed, before the line it shows.
  static final _killedTask = RegExp(
    r'^<task-notification>(?:(?!<summary>)[\s\S])*<status>killed</status>',
  );

  /// A background sub-agent's hand-back, the whole message, as its enqueue
  /// holds it (2.1.329, L176's probe): one `<agent-message>` block naming
  /// its task in `from`, its report on lines of its own, and no second
  /// block in it. Its enqueue names no origin, so only this tells it from
  /// a message of yours, which it never shows as, even queued; the line
  /// where it went in names it as another agent's (`origin.kind: peer`).
  static final _wholeHandBack = RegExp(
    r'^<agent-message from="[^"]+">'
    r'(?:(?!</?agent-message[\s>])[\s\S])*'
    r'</agent-message>$',
  );

  /// What Claude Code names what it queued to go on with by itself (L182):
  /// a queued command's `origin.kind`, as a goal set while it worked.
  static const _autoContinuation = 'auto-continuation';

  /// What Claude Code names another session's message by: its user line's
  /// `origin.kind` (2.1.322, S49's probe), or, taken while the agent
  /// worked, its queued command's (L78's probe).
  static const _peer = 'peer';

  /// The SendMessage tool, which messages another Claude session.
  static const sendMessage = peerMessageTool;

  /// Another Claude session's message [id], at rest (S49) or taken while
  /// the agent worked (S88), its [origin] the line's or its attachment's,
  /// [content] its `<cross-session-message>` wrapper: from another agent,
  /// its text `origin.body` (else its wrapper's), its sender's name
  /// `origin.name`, and its process `origin.verifiedPeerPid` (else its
  /// socket's), for the server to find its chat.
  static TranscriptEntry _peerMessage(
    String id,
    Map<dynamic, dynamic> origin,
    String? content,
    DateTime at,
  ) {
    final wrapper = _peerWrapperIn(content);
    final wrapped = wrapper == null ? null : peerMessageIn(wrapper);
    final socket = stringOf(origin['from']) ?? wrapped?.socket;
    return ItemEntry(
      chatItem(
        id: id,
        kind: ChatItemKind.fromAgent,
        at: at,
        text: (stringOf(origin['body']) ?? wrapped?.text ?? '').trim(),
        fromName: stringOf(origin['name']) ?? wrapped?.name,
      ),
      peer: (
        pid: switch (origin['verifiedPeerPid']) {
          final int pid => pid,
          _ => peerPidOf(socket),
        },
        socket: socket,
      ),
      typedIn: true,
    );
  }

  /// The `<cross-session-message>` wrapper of another session's message in
  /// [content], whole, as Claude's queue recorded it; null for none.
  static String? _peerWrapperIn(String? content) {
    final start = content?.indexOf('<cross-session-message') ?? -1;
    const close = '</cross-session-message>';
    final end = start < 0 ? -1 : content!.indexOf(close, start);
    return end < 0 ? null : content!.substring(start, end + close.length);
  }

  /// A call of its API's own tool (`server_tool_use`), as `web_search`,
  /// running until its result comes.
  static ChatItem _serverCall(
    String id,
    Map<dynamic, dynamic> block,
    DateTime at,
    String? messageId,
  ) {
    final name = stringOf(block['name']);
    final words = toolWordsOf(name, block['input']);
    return chatItem(
      id: id,
      kind: ChatItemKind.toolCall,
      at: at,
      messageId: messageId,
      toolName: name,
      toolKind: claudeToolKind(name),
      toolAsCalled: name,
      toolCallId: stringOf(block['id']),
      toolSummary: words.text,
      toolSummaryCode: words.code,
      running: true,
    );
  }

  /// A tool's call, running until its result comes, with the files it names
  /// ([toolFilesOf]), which lead its line (L272). One that names several,
  /// as Artifact's upload of a few, draws a line for each, as a Codex
  /// patch's files do (L220): the first is the call's, under its id, and
  /// each after it is under the id and its place, `<id>:2`, by its path.
  static ItemEntry _call(
    String id,
    Map<dynamic, dynamic> block,
    DateTime at,
    String? messageId,
  ) {
    final name = stringOf(block['name']);
    final files = toolFilesOf(name, block['input']);
    final kind = claudeToolKind(name);
    final words = toolWordsOf(name, block['input']);
    return ItemEntry(
      chatItem(
        id: id,
        kind: ChatItemKind.toolCall,
        at: at,
        messageId: messageId,
        toolName: name,
        toolKind: kind,
        toolAsCalled: name,
        toolCallId: stringOf(block['id']),
        toolSummary: words.text,
        toolSummaryCode: words.code,
        toolFiles: files.isEmpty ? null : [files.first],
        running: true,
      ),
      after: [
        for (final (index, path) in files.indexed.skip(1))
          chatItem(
            id: '$id:${index + 1}',
            kind: ChatItemKind.toolCall,
            at: at,
            messageId: messageId,
            toolName: name,
            toolKind: kind,
            toolAsCalled: name,
            toolCallId: '$id:${index + 1}',
            toolSummary: path,
            toolFiles: [path],
          ),
      ],
    );
  }

  /// [call], a tool's, or for a CronDelete or a ScheduleWakeup that stops
  /// a loop, the line of that stop in its place (S531; L461), as a team
  /// line stands for its call.
  static ItemEntry _withStop(Map<dynamic, dynamic> block, ItemEntry call) =>
      claudeStopsLoop(block) ? ItemEntry(claudeStopLine(call.item)) : call;

  /// This agent's own message to another Claude session (S49): a line to
  /// it, in place of its tool's card, naming it as the call did when that
  /// was a name; a reply to a socket names its session for the server to
  /// find. Null for any other call.
  static ItemEntry? _peerSend(
    Map<dynamic, dynamic> block,
    String id,
    DateTime at,
    String? messageId,
  ) {
    if (block['name'] != sendMessage) return null;
    final input = block['input'];
    if (input is! Map) return null;
    final to = stringOf(input['to']) ?? stringOf(input['recipient']);
    if (to == null) return null;
    final socket = to.startsWith('uds:') ? to : null;
    return ItemEntry(
      chatItem(
        id: id,
        kind: ChatItemKind.toAgent,
        at: at,
        messageId: messageId,
        toolName: sendMessage,
        toolCallId: stringOf(block['id']),
        text: stringOf(input['message']) ?? stringOf(input['content']) ?? '',
        toName: socket == null ? to : null,
      ),
      peer: socket == null ? null : (pid: peerPidOf(socket), socket: socket),
    );
  }

  /// The kind of [json]'s `origin`: a line's, or a queued command's.
  static String? _originKind(Map<dynamic, dynamic> json) =>
      switch (json['origin']) {
        final Map<dynamic, dynamic> origin => stringOf(origin['kind']),
        _ => null,
      };

  /// The notice a background task's [text] draws: its summary, as
  /// `Background command "…" completed (exit code 0)`, else its status;
  /// carrying the call that left its task running, its `<tool-use-id>`,
  /// when it names one (S69; quiet.md, Whose turn it is).
  static ChatItem _notice(String id, DateTime at, String text) {
    String? tag(String name) => switch (RegExp(
      '<$name>([\\s\\S]*?)</$name>',
    ).firstMatch(text)?[1]?.trim()) {
      final String value when value.isNotEmpty => value,
      _ => null,
    };
    final status = tag('status');
    return chatItem(
      id: id,
      kind: ChatItemKind.notice,
      at: at,
      toolCallId: tag('tool-use-id'),
      text:
          tag('summary') ??
          (status == null
              ? 'A background task ended'
              : 'A background task $status'),
    );
  }

  /// The line of a [command] Claude Code ran itself, written [at], such as
  /// `/context` or `/compact`: it draws nothing and begins no turn, but
  /// proves the message of yours that typed it ([Skipped.ran]; S740). A
  /// `/goal` that sets, pauses or clears one is proven by the goal's own
  /// line ([claudeGoalEntry]). [Skipped] alone for a line that names none.
  static Skipped _ranItself(String content, DateTime at) =>
      switch (claudeCommandTyped(content)) {
        (:final words, :final images) when !words.startsWith('/goal ') =>
          Skipped(ran: (text: withImageMarks(words, images), at: at)),
        _ => const Skipped(),
      };

  /// A local command's echo, caveat or output, such as `/clear`'s, written
  /// as a user line: Claude Code's own record, not your message.
  static bool _isLocalCommand(String content) => RegExp(
    r'^\s*<(command-name|command-message|command-args|local-command-stdout|'
    r'local-command-stderr|local-command-caveat|bash-input|bash-stdout|'
    r'bash-stderr)>',
  ).hasMatch(content);

  static String _texts(List<Map<dynamic, dynamic>> blocks) => [
    for (final block in blocks)
      if (block['type'] == 'text' && block['text'] is String) block['text'],
  ].join('\n');

  static String _resultText(Object? content) => switch (content) {
    final String text => text,
    final List<Object?> blocks => [
      for (final block in blocks.whereType<Map>())
        if (block['type'] == 'text')
          '${block['text'] ?? ''}'
        else if (block['type'] == 'image')
          '[image]',
    ].join('\n'),
    _ => '',
  };

  static String _promptText(Object? prompt) => switch (prompt) {
    final String text => text,
    final List<Object?> blocks => _texts(blocks.whereType<Map>().toList()),
    _ => '',
  };
}

/// A Claude call's kind, by its tool's name, as Claude's cell of the
/// contract's row names it (S424; other-agents.md, *A call's kind*): Run
/// `Bash`; Read `Read`; Edit each call that writes a file
/// ([claudeWrites]), `Write`, `Edit`, `MultiEdit` and `NotebookEdit`;
/// Search `Grep` and `Glob`; Web `WebFetch` and `WebSearch`, and its API's
/// own `web_search` and `web_fetch` (`server_tool_use`); Agent `Agent` and
/// `Task`; Plan `TodoWrite`; Skill `Skill`, its words the skill it takes up
/// ([toolWordsOf]). Any other is Other, by its name, an MCP server's
/// `mcp__…` and its API's other tools among them.
ToolKind claudeToolKind(String? name) => switch (name) {
  'Bash' => ToolKind.run,
  'Read' => ToolKind.read,
  final String tool when claudeWrites.containsKey(tool) => ToolKind.edit,
  'Grep' || 'Glob' => ToolKind.search,
  'WebFetch' || 'WebSearch' || 'web_search' || 'web_fetch' => ToolKind.web,
  'Agent' || 'Task' => ToolKind.agent,
  'TodoWrite' => ToolKind.plan,
  'Skill' => ToolKind.skill,
  _ => ToolKind.other,
};

/// The files a Claude tool call names by their paths, in order (L272;
/// chat.md, *A file's line leads with its name*): Read's, Write's, Edit's
/// and MultiEdit's `file_path`, NotebookEdit's `notebook_path`, and
/// Artifact's `file_path`, or each of its `file_paths`. None for any other.
List<String> toolFilesOf(String? name, Object? input) {
  if (input is! Map) return const [];
  String? field(Object? value) => switch (value) {
    final String path when path.trim().isNotEmpty => path,
    _ => null,
  };
  return switch (name) {
    'Read' || 'Write' || 'Edit' || 'MultiEdit' => [?field(input['file_path'])],
    'NotebookEdit' => [?field(input['notebook_path'])],
    'Artifact' => [
      ?field(input['file_path']),
      if (input['file_paths'] case final List<Object?> paths)
        for (final path in paths) ?field(path),
    ],
    _ => const [],
  };
}

/// A Claude call's words, what it works on, for its card, and whether
/// they're code (S426; other-agents.md, *A call's name*): Bash's command,
/// when it gives no description, which names it else; Glob's pattern, a
/// path's; WebFetch's URL, and its API's own `web_fetch`'s
/// (`server_tool_use`); and the skill Skill takes up, set as the box's
/// lists set a skill (tool-icons/p1 A). Any other's are words: Bash's
/// description, a file's path, which its line draws as a file (L272),
/// Grep's pattern and the query of WebSearch and of its API's
/// `web_search`, a search's, a task's description, and the first text of
/// a tool it doesn't know.
({String text, bool code}) toolWordsOf(Object? name, Object? input) {
  if (input is! Map) return (text: '', code: false);
  String? field(String key) => switch (input[key]) {
    final String value when value.trim().isNotEmpty => value,
    _ => null,
  };
  final (summary, code) = switch (name) {
    'Bash' => switch (field('description')) {
      final description? => (description, false),
      null => (field('command'), true),
    },
    'Read' || 'Write' || 'Edit' || 'MultiEdit' => (field('file_path'), false),
    'NotebookEdit' => (field('notebook_path'), false),
    'Grep' => (field('pattern'), false),
    'Glob' => (field('pattern'), true),
    'WebFetch' || 'web_fetch' => (field('url'), true),
    'WebSearch' || 'web_search' => (field('query'), false),
    'Task' || 'Agent' => (field('description'), false),
    'Skill' => (field('skill') ?? field('command'), true),
    _ => (null, false),
  };
  return summary == null
      ? (text: firstStringOf(input), code: false)
      : (text: oneLine(summary), code: code);
}
