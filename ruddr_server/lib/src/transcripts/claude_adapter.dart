import '../generated/protocol.dart';
import 'adapter.dart';
import 'entry.dart';
import 'state_calls.dart';
import 'team_calls.dart';

/// Claude Code's transcript lines (SPEC §9.4), as Claude Code 2.1.319 writes
/// them: one line per message block, ids from the entries' `uuid`.
final class ClaudeAdapter implements TranscriptAdapter {
  const ClaudeAdapter();

  /// Its queue's operations, and the turn's end, where the queue is empty:
  /// every `system/turn_duration` of the 2.1.319 probes follows the dequeue
  /// or remove of each message queued in its turn.
  @override
  List<String> get queueHints => const ['queue-operation', 'turn_duration'];

  @override
  List<ChatItem> settle(List<ChatItem> items) => items;

  @override
  TranscriptEntry parse(String line) {
    final json = jsonObject(line);
    if (json == null || json['isSidechain'] == true) return const Skipped();
    final at = entryTime(json['timestamp']);
    return switch (json['type']) {
      'user' => _user(json, at),
      'assistant' => _withContext(_assistant(json, at), json, at),
      'queue-operation' => _queue(json, at),
      'attachment' => _attachment(json, at),
      'frame-link' => _frameLink(json, at),
      'ai-title' => switch (json['aiTitle']) {
        final String title when title.isNotEmpty => TitleEntry(title),
        _ => const Skipped(),
      },
      'system' => _system(json, at),
      _ => const Skipped(),
    };
  }

  TranscriptEntry _user(Map<String, Object?> json, DateTime at) {
    final id = json['uuid'];
    final message = json['message'];
    if (id is! String || message is! Map) return const Skipped();
    // The compaction's summary is the agent's, never your message; the
    // compact_boundary before it draws the compaction line.
    if (json['isMeta'] == true || json['isCompactSummary'] == true) {
      return const Skipped();
    }
    final content = message['content'];
    if (_originKind(json) == _taskNotification) {
      return ItemEntry(
        _notice(
          id,
          at,
          switch (content) {
            final String text => text,
            final List<Object?> blocks => _texts(
              blocks.whereType<Map>().toList(),
            ),
            _ => '',
          },
        ),
      );
    }
    if (content is String) {
      if (_isLocalCommand(content)) return const Skipped();
      return messageEntry(id: id, at: at, text: sentText(content));
    }
    if (content is! List) return const Skipped();
    final blocks = content.whereType<Map>().toList();
    final result = blocks.where((b) => b['type'] == 'tool_result').firstOrNull;
    if (result != null) return _toolResult(id, json, result, at);
    final text = _texts(blocks);
    if (text.startsWith('[Request interrupted by user')) {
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
      return messageEntry(id: id, at: at, text: sentText(text));
    }
    return ItemEntry(
      chatItem(
        id: id,
        kind: ChatItemKind.userText,
        at: at,
        text: [
          sentText(text),
          for (var i = 0; i < images; i++) '[image]',
        ].where((part) => part.isNotEmpty).join('\n'),
      ),
    );
  }

  TranscriptEntry _toolResult(
    String id,
    Map<String, Object?> json,
    Map<dynamic, dynamic> block,
    DateTime at,
  ) {
    final structured = json['toolUseResult'];
    String? url;
    String? title;
    if (structured is Map) {
      if (structured['url'] case final String value) url = value;
      if (structured['title'] case final String value) title = value;
    }
    final text = toolText(_resultText(block['content']));
    return ItemEntry(
      chatItem(
        id: id,
        kind: ChatItemKind.toolResult,
        at: at,
        toolCallId: stringOf(block['tool_use_id']),
        text: text.text,
        truncated: text.truncated,
        artifactUrl: url,
        artifactTitle: url == null ? null : title,
      ),
    );
  }

  TranscriptEntry _assistant(Map<String, Object?> json, DateTime at) {
    final id = json['uuid'];
    final message = json['message'];
    if (id is! String || message is! Map) return const Skipped();
    final content = message['content'];
    final block = content is List ? content.whereType<Map>().firstOrNull : null;
    if (block == null) return const Skipped();
    final messageId = stringOf(message['id']);
    ChatItem item(ChatItemKind kind, {String? text}) =>
        chatItem(id: id, kind: kind, at: at, messageId: messageId, text: text);
    final type = block['type'];
    return switch (type) {
      'text' => ItemEntry(
        item(ChatItemKind.assistantText, text: '${block['text'] ?? ''}'),
      ),
      'thinking' => ItemEntry(
        item(ChatItemKind.thinking, text: '${block['thinking'] ?? ''}'),
      ),
      'redacted_thinking' => ItemEntry(item(ChatItemKind.thinking, text: '')),
      'tool_use' => switch ((_teamCall(block), _stateCall(block))) {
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
        _ => ItemEntry(
          chatItem(
            id: id,
            kind: ChatItemKind.toolCall,
            at: at,
            messageId: messageId,
            toolName: stringOf(block['name']),
            toolCallId: stringOf(block['id']),
            toolSummary: toolSummary(block['name'], block['input']),
            running: true,
          ),
        ),
      },
      'server_tool_use' => ItemEntry(
        chatItem(
          id: id,
          kind: ChatItemKind.toolCall,
          at: at,
          messageId: messageId,
          toolName: stringOf(block['name']),
          toolCallId: stringOf(block['id']),
          toolSummary: toolSummary(block['name'], block['input']),
          running: true,
        ),
      ),
      final String result when result.endsWith('_tool_result') => _serverResult(
        id,
        block,
        at,
        messageId,
      ),
      _ => const Skipped(),
    };
  }

  /// [entry], an assistant line's, with the context its usage tells: the
  /// input, cache creation and cache read tokens of its message (SPEC §22),
  /// on the model it names. A line that draws nothing still tells it.
  static TranscriptEntry _withContext(
    TranscriptEntry entry,
    Map<String, Object?> json,
    DateTime at,
  ) {
    final message = json['message'];
    if (message is! Map) return entry;
    final usage = message['usage'];
    if (usage is! Map) return entry;
    var tokens = 0;
    for (final field in const [
      'input_tokens',
      'cache_creation_input_tokens',
      'cache_read_input_tokens',
    ]) {
      if (usage[field] case final int count) tokens += count;
    }
    // An error Claude Code writes itself counts none.
    if (tokens == 0) return entry;
    final reading = ContextReading(
      tokens: tokens,
      at: at,
      model: stringOf(message['model']),
    );
    return switch (entry) {
      ItemEntry(:final item, :final transient) => ItemEntry(
        item,
        transient: transient,
        context: reading,
      ),
      Skipped() => ContextEntry(reading),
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
    final text = toolText(_resultText(block['content']));
    return ItemEntry(
      chatItem(
        id: id,
        kind: ChatItemKind.toolResult,
        at: at,
        messageId: messageId,
        toolCallId: stringOf(block['tool_use_id']),
        text: text.text,
        truncated: text.truncated,
      ),
    );
  }

  TranscriptEntry _queue(Map<String, Object?> json, DateTime at) {
    switch (json['operation']) {
      case 'enqueue':
        final text = sentText(_promptText(json['content']));
        return Enqueued(
          text: text,
          at: at,
          fromAgent: hcMessageIn(text) != null,
          // Its enqueue names no origin: only its text tells it.
          notice: _wholeNotification.hasMatch(text) || hcNoticeIn(text) != null,
          typedNote: isTypedNote(text),
        );
      case 'dequeue' || 'remove':
        return const Dequeued();
      default:
        return const Skipped();
    }
  }

  TranscriptEntry _attachment(Map<String, Object?> json, DateTime at) {
    final attachment = json['attachment'];
    if (attachment is! Map || attachment['type'] != 'queued_command') {
      return const Skipped();
    }
    final mode = attachment['commandMode'];
    final id = attachment['delivery_id'] ?? json['uuid'];
    if (id is! String) return const Skipped();
    if (mode == _taskNotification) {
      return ItemEntry(_notice(id, at, _promptText(attachment['prompt'])));
    }
    if (mode != null && mode != 'prompt') return const Skipped();
    return messageEntry(
      id: id,
      at: at,
      text: sentText(_promptText(attachment['prompt'])),
    );
  }

  TranscriptEntry _frameLink(Map<String, Object?> json, DateTime at) {
    final url = json['frameUrl'];
    final id = json['uuid'];
    if (url is! String || id is! String) return const Skipped();
    return ItemEntry(
      chatItem(
        id: id,
        kind: ChatItemKind.artifact,
        at: at,
        artifactUrl: url,
        artifactTitle: stringOf(json['title']),
      ),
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
      // Every turn's hook summary, and a local command's output: Claude
      // Code's own records.
      case 'stop_hook_summary' || 'local_command':
        return const Skipped();
    }
    final content = json['content'];
    if (id is! String || content is! String) return const Skipped();
    final text = withoutAnsi(content).trim();
    if (text.isEmpty) return const Skipped();
    return ItemEntry(
      chatItem(id: id, kind: ChatItemKind.notice, at: at, text: text),
    );
  }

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

  static String? _originKind(Map<String, Object?> json) =>
      switch (json['origin']) {
        final Map<dynamic, dynamic> origin => stringOf(origin['kind']),
        _ => null,
      };

  /// The notice a background task's [text] draws: its summary, as
  /// `Background command "…" completed (exit code 0)`, else its status.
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
      text:
          tag('summary') ??
          (status == null
              ? 'A background task ended'
              : 'A background task $status'),
    );
  }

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

/// What a Claude tool call works on, for its card: the command's
/// description, the file, the pattern, the URL or the query.
String toolSummary(Object? name, Object? input) {
  if (input is! Map) return '';
  String? field(String key) => switch (input[key]) {
    final String value when value.trim().isNotEmpty => value,
    _ => null,
  };
  final summary = switch (name) {
    'Bash' => field('description') ?? field('command'),
    'Read' || 'Write' || 'Edit' || 'MultiEdit' => field('file_path'),
    'NotebookEdit' => field('notebook_path'),
    'Grep' || 'Glob' => field('pattern'),
    'WebFetch' => field('url'),
    'WebSearch' => field('query'),
    'Task' || 'Agent' => field('description'),
    'Skill' => field('skill') ?? field('command'),
    _ => null,
  };
  return oneLine(
    summary ?? input.values.whereType<String>().firstOrNull ?? '',
  );
}
