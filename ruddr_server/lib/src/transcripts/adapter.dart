import 'dart:convert';

import '../agents/agent_programs.dart';
import '../agents/taught_skills.dart' show TaughtSkills;
import '../agents/unread_names.dart' show OnUnread, UnreadIn;
import '../cron.dart' show localOffsetAt;
import '../generated/protocol.dart';
import '../one_line.dart';
import 'entry.dart';
import 'handover_note.dart' show handoverNoteIn;
import 'launch_reads.dart' show VersionNamed;

export '../agents/unread_names.dart' show OnUnread, UnreadIn;

/// Reads one agent's transcript lines (SPEC §9.4, §9.5). Each line is at most
/// one chat item, and the same line always gives the same entry, so pages and
/// the live tail agree on every id.
abstract interface class TranscriptAdapter {
  /// The entry for [line], a whole line without its newline. A line that is
  /// not JSON is [Skipped]. A tool's result, or a call that holds its own,
  /// tells in [ChatItem.result] the lines the app reads of the whole output
  /// (`cliAnswerOf`), before its text is cut at [toolTextLimit] (S615).
  TranscriptEntry parse(String line);

  /// What a line that queues a message, takes one from the queue, or shows
  /// the queue empty holds, at least one of: a cheap test before [parse].
  /// Empty for an agent whose transcript has no queue.
  List<String> get queueHints;

  /// Whether [line] may tell whether a turn answers you (S82; TurnAnswers):
  /// a message that went in, the agent's words, an interrupt or a turn's
  /// end; and, for an agent whose words are its progress notes, a call it
  /// makes, which ends them (S321; ChatTail.words). A cheap test before
  /// [parse]: a line it says no to is none of them, such as a call's
  /// output.
  bool mayTellAnswer(String line);

  /// Whether [line] may hold what was said (S758; FindScan): your words, the
  /// agent's, its progress notes' too, or a message to or from another
  /// agent. A cheap test before [parse]: a line it says no to holds none,
  /// such as a tool's output, however many of its bytes read like them.
  bool maySay(String line);

  /// What a line that holds item [itemId], or an item after its first,
  /// holds as written: a cheap test before [parse] when an item is sought
  /// by its id (TranscriptService.messageAt, S94: the message a thread starts
  /// from). Its id, where its line writes it, as Claude's uuid or Codex's
  /// item's id; Antigravity's, which it makes of its step's time and
  /// index, the time alone.
  String lineMarkOf(String itemId);

  /// The version of its program [line] names, and when it was written
  /// (S147): Claude's on nearly every line, Codex's on its session's first;
  /// null for a line that names none.
  VersionNamed? versionOf(String line);

  /// [items], [parse]d from lines read together (a page's window, newest
  /// window first, or the lines a live tail got at once), as they are
  /// drawn. An item a later line tells more of, such as a start's line and
  /// the member its result names (§20), comes here as it is now, and one
  /// given before comes again, by its id, once that line is read.
  List<ChatItem> settle(List<ChatItem> items);
}

/// The entry of a line, or of a part of one, that its reader passes over by its
/// [name], in its default branch alone (S848): nothing, and [unread] hears of
/// it where [leftOut], each name the [reader] leaves out on purpose and why,
/// holds none such.
Skipped passedOver(
  OnUnread? unread,
  UnreadIn reader,
  Object? name, [
  Map<String, String> leftOut = const {},
]) {
  if (unread != null && !leftOut.containsKey(name)) unread(reader, name);
  return const Skipped();
}

/// The adapter for [kind]'s transcripts; one whose items carry each tool's
/// text whole when [wholeToolText], as a chat's links read every address a
/// command printed (S103), where the pages show its first [toolTextLimit]
/// bytes; [home] and [logins], its agent's own, where the server knows them
/// ([AgentProgram.adapter]; TranscriptService.agentAdapter); one of a subagent's
/// own transcript with [ofSubagent] (S976), whose lines before the ordinal
/// [ownFrom] are a copy of its agent's; [unread] hears the
/// names its lines hold that it doesn't know (S848), from the one that reads
/// each line as it comes. Each agent's program gives its own (S180); a kind the
/// server doesn't know reads nothing.
TranscriptAdapter adapterFor(
  AgentKind kind, {
  bool wholeToolText = false,
  String? home,
  String? logins,
  OnUnread? unread,
  bool ofSubagent = false,
  int? ownFrom,
}) =>
    programOf(kind)?.adapter(
      wholeToolText: wholeToolText,
      home: home,
      logins: logins,
      unread: unread,
      ofSubagent: ofSubagent,
      ownFrom: ownFrom,
    ) ??
    const _NoAdapter();

/// An agent's own home, Main's, and the folder its subscriptions' own are in,
/// each null where the server knows none ([adapterFor]).
typedef AgentFolders = ({String? home, String? logins});

/// The adapter a read of several transcripts reads those of [agent] by
/// (S648): each the agent's that wrote it, as a chat's may hold two
/// agents'.
typedef AdapterOf = TranscriptAdapter Function(AgentKind agent);

/// [make]'s adapter of each agent, made once for a read, as it first
/// reaches a transcript of that agent's: a read reads all of one agent's
/// transcripts by one, as it did before a chat could hold two agents'
/// (S648).
AdapterOf eachOnce(TranscriptAdapter Function(AgentKind agent) make) {
  final made = <AgentKind, TranscriptAdapter>{};
  return (agent) => made[agent] ??= make(agent);
}

/// The tool an adapter names a message to another session of its agent's
/// by (S57), which a team line never is: Claude's `SendMessage`.
const peerMessageTool = 'SendMessage';

final class _NoAdapter implements TranscriptAdapter {
  const _NoAdapter();

  @override
  TranscriptEntry parse(String line) => const Skipped();

  @override
  List<String> get queueHints => const [];

  @override
  bool mayTellAnswer(String line) => false;

  @override
  bool maySay(String line) => false;

  @override
  String lineMarkOf(String itemId) => itemId;

  @override
  VersionNamed? versionOf(String line) => null;

  @override
  List<ChatItem> settle(List<ChatItem> items) => items;
}

/// What Claude's interrupt draws, an information line (claude/main.jsonl's
/// probe), as `Request interrupted by user` or `… for tool use`.
const interruptLine = 'Request interrupted by user';

/// Whether [item] is Claude's interrupt ([interruptLine]): the turn it
/// stops ends there, with no turn end of its own (S82).
bool isInterrupt(ChatItem item) =>
    item.kind == ChatItemKind.notice &&
    (item.text?.startsWith(interruptLine) ?? false);

/// When [entry]'s line starts its agent's turn, as at work reads it (S211;
/// AgentRecord.atWork, rule 1): a message that went in, yours, a mail, or
/// the server's watch line or note, or the end of a job whose agent draws none
/// ([ItemEntry.typedIn]), or a background job's completion notice
/// ([ItemEntry.startsTurn]). Null for every other line: Claude's local
/// commands, a compaction's summary, a message Claude takes into the turn
/// under way, and what the agent does in it.
DateTime? turnStartOf(TranscriptEntry entry) => switch (entry) {
  ItemEntry(:final item, failure: null, :final startsTurn, :final typedIn)
      when (startsTurn || typedIn) && !isInterrupt(item) =>
    item.at,
  _ => null,
};

/// Whether the turn [entry]'s line starts ([turnStartOf]) is one your own
/// message starts (S685): yours ([isYours]), typed in Ruddr or in its agent's
/// own terminal, never another agent's, the server's note or a background
/// job's notice.
bool startsYours(TranscriptEntry entry) => switch (entry) {
  ItemEntry(:final item, typedIn: true) => isYours(item),
  _ => false,
};

/// Whether [item] is yours, and so makes its turn yours: a message you wrote,
/// or an ask you sent as its box came, which draws nothing (S900;
/// [ChatItemKind.yourAsk]).
bool isYours(ChatItem item) =>
    item.kind == ChatItemKind.userText || item.kind == ChatItemKind.yourAsk;

/// Whether [entry]'s line ends its agent's turn, as at work reads it
/// (S211; AgentRecord.atWork, rule 1): the turn's end ([turnEndIn]), an
/// interrupt, Claude's or Codex's, or a failure's line.
bool endsTurn(TranscriptEntry entry) => switch (entry) {
  _ when turnEndIn(entry) != null => true,
  TurnAborted() => true,
  ItemEntry(failure: _?) => true,
  ItemEntry(:final item) => isInterrupt(item),
  _ => false,
};

/// How a turn ended, as the line that ends it tells ([endingOf]).
enum TurnEndKind {
  /// Its end, unfailed: it got through.
  through,

  /// Your interrupt: Claude's interrupt line, or Codex's abort.
  interrupted,

  /// A failure's line, or an end that tells its failure, as Codex's.
  failed,
}

/// How a turn ended, and when, as the line that ends it tells (S346;
/// [endingOf]).
final class TurnEnding {
  const TurnEnding(this.at, this.kind, {this.failure});

  final DateTime at;
  final TurnEndKind kind;

  /// A failed one's failure, as its line tells it: its cause, its words
  /// and a usage limit's reset, as the tail tells it ([TurnFailure]).
  final TurnFailure? failure;
}

/// When [entry]'s line ends its agent's turn, and how, as [endsTurn]
/// reads it (S346): its end ([turnEndIn]), unfailed or failed, a
/// failure's line, or an interrupt. Null for a line that ends none, and
/// for an abort that tells no time.
TurnEnding? endingOf(TranscriptEntry entry) {
  if (turnEndIn(entry) case TurnFinished(:final at, :final failure)) {
    return failure == null
        ? TurnEnding(at, TurnEndKind.through)
        : TurnEnding(at, TurnEndKind.failed, failure: failure);
  }
  return switch (entry) {
    ItemEntry(:final failure?) => TurnEnding(
      failure.at,
      TurnEndKind.failed,
      failure: failure,
    ),
    TurnAborted(:final at?) => TurnEnding(at, TurnEndKind.interrupted),
    ItemEntry(:final item) when isInterrupt(item) => TurnEnding(
      item.at,
      TurnEndKind.interrupted,
    ),
    _ => null,
  };
}

/// Decodes [line] as a JSON object, or null.
Map<String, Object?>? jsonObject(String line) {
  try {
    final value = jsonDecode(line);
    return value is Map<String, Object?> ? value : null;
  } on FormatException {
    return null;
  }
}

/// [value] when it is a string; a field of another type reads as absent.
String? stringOf(Object? value) => value is String ? value : null;

/// The time an entry was written, or the epoch when it has none.
DateTime entryTime(Object? timestamp) =>
    (timestamp is String ? DateTime.tryParse(timestamp)?.toUtc() : null) ??
    DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);

/// A chat item with the flags the adapters rarely set: the one maker of
/// the items an agent's transcript holds, each marked as its transcript's
/// (S242; [ChatItem.fromTranscript]), which Ruddr's own lines never are.
/// A call's words are words unless its adapter marks them code
/// ([toolSummaryCode]; S426), as a tool it doesn't know gives.
ChatItem chatItem({
  required String id,
  required ChatItemKind kind,
  required DateTime at,
  String? messageId,
  String? text,
  bool truncated = false,
  int? wholeLength,
  String? toolName,
  ToolKind? toolKind,
  String? toolAsCalled,
  String? toolCallId,
  String? toolSummary,
  bool toolSummaryCode = false,
  List<String>? toolFiles,
  String? artifactUrl,
  String? artifactTitle,
  String? artifactPath,
  int? artifactVersion,
  bool running = false,
  bool? noStep,
  bool queued = false,
  String? fromTerminal,
  String? fromName,
  String? toName,
  String? result,
  String? stateBlock,
  bool? ruddrResume,
  CallRun? ran,
  bool? encrypted,
}) => ChatItem(
  id: id,
  kind: kind,
  messageId: messageId,
  text: text,
  truncated: truncated,
  wholeLength: wholeLength,
  toolName: toolName,
  toolKind: toolKind,
  toolAsCalled: toolAsCalled,
  toolCallId: toolCallId,
  toolSummary: toolSummary,
  toolSummaryCode: kind == ChatItemKind.toolCall ? toolSummaryCode : null,
  toolFiles: toolFiles,
  artifactUrl: artifactUrl,
  artifactTitle: artifactTitle,
  artifactPath: artifactPath,
  artifactVersion: artifactVersion,
  running: running,
  noStep: noStep,
  queued: queued,
  fromTerminal: fromTerminal,
  fromName: fromName,
  toName: toName,
  result: result,
  stateBlock: stateBlock,
  ruddrResume: ruddrResume,
  ran: ran,
  encrypted: encrypted,
  at: at,
  fromTranscript: true,
);

/// A message another agent sent through hc (SPEC §9.4): the terminal that
/// sent it, its hc name when it has one, and the text inside the wrapper.
typedef HcMessage = ({String terminal, String? name, String text});

/// hc's wrapper around what one agent's terminal sends another, the whole
/// message: `<hc from="t7 review">…</hc>`, or `<hc from="t2">…</hc>` from a
/// terminal with no name, with any attributes after `from`, such as
/// `reach`. The server writes it around each mail it types ([hcMessage]),
/// as `<hc from="chat:7 Docs pass">…</hc>` from a chat with no terminal.
final _hcWrapper = RegExp(
  r'^<hc from="([^\s"]+)(?: ([^"\n]+))?"((?: [a-z_]+="[^"]*")*)>([\s\S]*)</hc>$',
);

/// [text] as an agent reads another's message, in hc's own form
/// ([hcMessageIn]; S684): [from], its sender's address, `t7` or `chat:7`,
/// then its [name], when it has one, on one line and with no `"`.
///
/// The server writes it, and never leaves it to hc's `caller`: hc types the
/// words bare, as yours, for a sender whose terminal it doesn't have, or
/// that hasn't told its status yet, for an agent that hasn't, and with its
/// `notes` off, on 0.1.18 and 0.1.23 alike.
String hcMessage(String text, {required String from, String? name}) {
  final shown = name?.replaceAll('"', "'").replaceAll(_whiteSpace, ' ').trim();
  final who = shown == null || shown.isEmpty ? from : '$from $shown';
  return '<hc from="$who">$text</hc>';
}

/// [text] as a message from another agent, or null when it isn't one whole
/// hc wrapper naming its sender: one that goes on after `</hc>`, or whose
/// `from` is empty, stays yours.
HcMessage? hcMessageIn(String text) {
  final match = _hcWrapper.firstMatch(text);
  if (match == null) return null;
  return (terminal: match[1]!, name: match[2], text: match[4]!);
}

/// A message another Claude session sent this one with its SendMessage
/// tool (S49): its sender's socket and name, as its wrapper names them, and
/// the text inside.
typedef PeerMessage = ({String? socket, String? name, String text});

/// The wrapper Claude puts around another session's message, the whole
/// message, as its enqueue holds it: `<cross-session-message …>` with its
/// sender's socket in `from` and its name in `from-name`, the text on
/// lines of its own, then `</cross-session-message>`.
final _peerWrapper = RegExp(
  r'^<cross-session-message((?: [a-z-]+="[^"]*")*)>\n?([\s\S]*?)\n?'
  r'</cross-session-message>$',
);

final _peerAttribute = RegExp(r' ([a-z-]+)="([^"]*)"');

/// [text] as another Claude session's message, when it is one whole
/// wrapper; else null.
PeerMessage? peerMessageIn(String text) {
  final match = _peerWrapper.firstMatch(text.trim());
  if (match == null) return null;
  final attributes = {
    for (final attribute in _peerAttribute.allMatches(match[1]!))
      attribute[1]!: attribute[2]!,
  };
  return (
    socket: attributes['from'],
    name: attributes['from-name'],
    text: match[2]!,
  );
}

/// The process of the Claude session at [socket], as its name tells it:
/// `uds:…/cc-socks/1803501.sock`.
int? peerPidOf(String? socket) => switch (socket) {
  final String path => int.tryParse(
    _peerSocket.firstMatch(path)?[1] ?? '',
  ),
  null => null,
};

final _peerSocket = RegExp(r'/cc-socks/(\d+)\.sock$');

/// hc's own notice, which it types into a terminal with no sender (SPEC
/// §9.4), the whole message: `<hc>t4 reviewer hit an error: …</hc>`, with
/// no hc tag inside it. One that goes on after `</hc>`, or holds a second
/// tag, such as two notices with words between them, stays yours.
final _hcNotice = RegExp(r'^<hc>((?:(?!</?hc[\s>])[\s\S])*)</hc>$');

/// The text inside hc's own notice, when [text] is one whole notice; else
/// null.
String? hcNoticeIn(String text) => _hcNotice.firstMatch(text)?[1];

/// One paste in a Claude message, as Claude Code 2.1.319 records a long
/// one (SPEC §9.4), as hc's every send is: what was pasted on lines of its
/// own between `<pasted_content id="…">` and its closing tag, which name
/// the same id, one for every paste of the session. A blank line comes
/// before the marks, and after them another when words follow, else a line
/// break; a message the agent queued while it worked has neither at its ends.
///
/// The line breaks between two pastes in a row are all Claude's, however many:
/// two where they share the blank line between them (S697), three where one
/// message's end meets the next's start (L710). None of them is yours.
final _paste = RegExp(
  r'(?:^|\n\n|(?<=</pasted_content id="[^"\n]+">\n+))'
  r'<pasted_content id="([^"]+)">\n([\s\S]*?)\n'
  r'</pasted_content id="\1">'
  r'(?:\n+(?=<pasted_content id="\1">\n)|\n\n|\n?$)',
);

/// A Claude message's text as it was sent: [text] with each paste's text in
/// place of Claude's marks around it. Codex records what was sent as it was
/// (SPEC §9.5).
String sentText(String text) =>
    text.replaceAllMapped(_paste, (paste) => paste[2]!);

/// The lines a Claude message as its transcript records it, [text], takes
/// in Claude's input box once Up pulls it back (S57's probe): each paste
/// one, as `[Pasted text #1 +5 lines]`, on a line of its own, and each of
/// its other lines.
int boxLines(String text) {
  final shown = text.replaceAllMapped(
    _paste,
    (paste) =>
        '${paste[0]!.startsWith('\n') ? '\n' : ''}P'
        '${paste.end == text.length ? '' : '\n'}',
  );
  return '\n'.allMatches(shown).length + 1;
}

/// The server's typed note (SPEC §25; decisions.md): your notes and answers
/// on the chat's decisions, and the other lines its agent is owed, typed
/// in as one message, `<ruddr-watch>`, then each line, then
/// `</ruddr-watch>`, each on a line of its own.
///
/// A tag that hc or the server's note opens or closes with, quoted in a
/// line, such as a member's question that mentions `<ruddr-watch>` or
/// `</hc>`, goes in harmless, its angle brackets as `‹` and `›`
/// (`‹ruddr-watch›`, `‹/hc›`): it reads the same, and the block always
/// holds, whole, for [isTypedNote] and [joinedIn], whose tags it counts
/// (L201).
String typedNote(Iterable<String> lines) =>
    '<ruddr-watch>\n'
    '${lines.map((line) => _quoted(line, _quotedTag)).join('\n')}\n'
    '</ruddr-watch>';

/// The first line of the server's typed note that gives an agent back the focus
/// its compaction was asked with (S165, S483): the lines after it are that focus.
const compactedFocus = 'compacted as asked, to carry on from this focus:';

/// [text] with each of [tags] in it harmless, as [_quotedTag] those of hc's
/// and of the server's typed note: `<` as `‹`, and the `>` that closes it,
/// when on the line, as `›`.
String _quoted(String text, RegExp tags) => text.replaceAllMapped(
  tags,
  (tag) => '‹${tag[1]}${tag[2]!.isEmpty ? '' : '›'}',
);

/// A tag [_noteTags] counts, with what follows its name up to its `>`.
final _quotedTag = RegExp(
  r'<(/?(?:hc|ruddr-watch|ruddr-ask)(?=[\s>])[^<>\n]*)(>?)',
);

/// [typedNote]'s block, or [askNote]'s, the whole message, with no such tag
/// inside it.
final _typedNote = RegExp(
  r'^<(ruddr-watch|ruddr-ask)>\n(?:(?!</?\1>)[\s\S])*\n</\1>$',
);

/// Whether [text] is the server's typed note ([typedNote]), or that of an ask
/// of yours ([isAskNote]): one whole block. One that goes on after it, or
/// holds a second block, stays yours.
bool isTypedNote(String text) => _typedNote.hasMatch(text);

/// What goes with an ask you send an agent from a review's or an issue's
/// sheet (S900; askSent), [text], as the server types it: a note of its own,
/// `<ruddr-ask>`, then the text, then `</ruddr-ask>`, each on a line of its
/// own, whose tag says the ask is yours. So the turn it starts is yours, as a
/// routine's run's is (S682), where [typedNote]'s is nobody's. The tags it
/// quotes go in harmless, as [typedNote]'s do.
String askNote(String text) =>
    '<ruddr-ask>\n${_quoted(text, _quotedTag)}\n</ruddr-ask>';

/// Whether [text] is that note alone ([askNote]): an ask sent as its box
/// came, with no words of your own.
bool isAskNote(String text) =>
    text.startsWith('<ruddr-ask>\n') && isTypedNote(text);

/// An ask of yours as its agent got it (S900; askSent), in one message: your
/// own [words], then, on the lines after them, all that went with it, its
/// [note] ([askNote]). Null for any other text, that note alone among them
/// ([isAskNote]).
({String words, String note})? askIn(String text) {
  final whole = text.trimRight();
  final open = whole.lastIndexOf('\n<ruddr-ask>\n');
  if (open < 0) return null;
  final words = whole.substring(0, open).trim();
  final note = whole.substring(open + 1);
  return words.isEmpty || _noteTags.hasMatch(words) || !isAskNote(note)
      ? null
      : (words: words, note: note);
}

/// The ask of yours with words of your own in [text], one message that Claude's
/// box may have joined others into (L103), [whole] as it was sent, and its
/// [note]; null for none (S918). A line parts those words from their note, as
/// Ruddr sends them: what the box joins to a message has nothing between.
({String whole, String note})? askAmong(String text) {
  if (askIn(text) case (words: _, :final note)) {
    return (whole: text, note: note);
  }
  for (final match in _askAmong.allMatches(text)) {
    final words = match[1]!.trimLeft();
    if (words.isNotEmpty) return (whole: '$words${match[2]}', note: match[2]!);
  }
  return null;
}

final _askAmong = RegExp(
  r'(?<=^|</(?:hc|ruddr-[a-z]+)>)'
  r'((?:(?!</?(?:hc|ruddr-[a-z]+)[\s>])[\s\S])*\n)'
  r'(<ruddr-ask>\n(?:(?!</?ruddr-ask>)[\s\S])*\n</ruddr-ask>)',
);

/// All of [text], an ask of yours, with words of your own ([askIn]) or none
/// ([isAskNote]), without its note's tags (S900), as one that couldn't be sent
/// shows: nothing else stands for it. Any other text as it is.
String askWhole(String text) {
  final note = askIn(text)?.note ?? (isAskNote(text) ? text : null);
  if (note == null) return text;
  final lines = note.split('\n');
  return [
    ?askIn(text)?.words,
    lines.sublist(1, lines.length - 1).join('\n'),
  ].join('\n\n');
}

/// The server's typed skills (S45): the skills' text a Codex agent's
/// session lacks (TaughtSkills), typed in once as one message,
/// `<ruddr-skills>`, then the text, then `</ruddr-skills>`, each on a line
/// of its own.
String skillsNote(String text) => '<ruddr-skills>\n$text\n</ruddr-skills>';

/// [skillsNote]'s block, the whole message, with no such tag inside it.
final _skillsNote = RegExp(
  r'^<ruddr-skills>\n(?:(?!</?ruddr-skills>)[\s\S])*\n</ruddr-skills>$',
);

/// Whether [text] is the server's typed skills ([skillsNote]): one whole
/// block. One that goes on after it, or holds a second block, stays yours.
bool isSkillsNote(String text) => _skillsNote.hasMatch(text);

/// The line the server's typed skills read as in their chat: an
/// information line, never your bubble.
const skillsLine = "Ruddr's skills, taught at its relaunch";

/// The server's typed role (other-agents/p8 B): the role's body an agent
/// that takes it as text is given, its session's first message and again
/// after each summary (AgentProgram.takesRoleAsText), typed in as one
/// message, `<ruddr-role>`, then the body, then `</ruddr-role>`, each on a
/// line of its own; for an agent that takes Ruddr's [skills] as text too,
/// as Antigravity's (S259), their block after it, in the same message
/// ([skillsNote]).
String roleNote(String body, {String? skills}) => [
  '<ruddr-role>\n${body.trim()}\n</ruddr-role>',
  if (skills != null) skillsNote(skills),
].join('\n');

/// [roleNote]'s blocks, the whole message: its role's, then its skills'
/// where it holds them, with no tag of either inside them.
final _roleNote = RegExp(
  r'^<ruddr-role>\n(?:(?!</?ruddr-role>)[\s\S])*\n</ruddr-role>'
  r'(?:\n<ruddr-skills>\n(?:(?!</?ruddr-(?:role|skills)>)[\s\S])*'
  r'\n</ruddr-skills>)?$',
);

/// Whether [text] is the server's typed role ([roleNote]): its role's
/// block, and its skills' after it where it holds them. One that goes on
/// after them, or holds another block, stays yours.
bool isRoleNote(String text) => _roleNote.hasMatch(text);

/// The line the server's typed role reads as in its chat: an information
/// line, never your bubble.
const roleLine = 'Its role, given in a message';

/// What Ruddr had for an agent that goes ahead of its next work, in the same
/// message (S782; AgentService): its role's or its skills' block
/// ([roleNote], [skillsNote]), or the typed note that says which of its
/// skills changed (TaughtSkills.changedLine), then the work, on the line
/// after it.
final _owedAhead = RegExp(
  r'^(<ruddr-role>\n(?:(?!</?ruddr-role>)[\s\S])*\n</ruddr-role>'
  r'(?:\n<ruddr-skills>\n(?:(?!</?ruddr-(?:role|skills)>)[\s\S])*'
  r'\n</ruddr-skills>)?'
  r'|<ruddr-skills>\n(?:(?!</?ruddr-skills>)[\s\S])*\n</ruddr-skills>'
  r'|<ruddr-watch>\n((?:(?!</?ruddr-watch>)[\s\S])*)\n</ruddr-watch>)\n+',
);

/// [text], a message as it went into an agent, without what Ruddr had for
/// that agent [ahead] of it (S782), null for none: the work alone, as it was
/// sent. A role, skills or a typed note with nothing after it is a message of
/// its own, as an agent from before S782 got it; but [withImages], whose
/// paths are out of its text, it's ahead of them, as none of the three
/// carries any.
({String? ahead, String work}) owedAheadIn(
  String text, {
  bool withImages = false,
}) {
  final match = _owedAhead.matchAsPrefix(withImages ? '$text\n' : text);
  final lines = match?[2];
  if (match == null ||
      match.end == text.length && !withImages ||
      (lines != null && !TaughtSkills.isChanged(lines))) {
    return (ahead: null, work: text);
  }
  return (
    ahead: match[1],
    work: match.end < text.length ? text.substring(match.end) : '',
  );
}

/// The words of [text], a message as it went into an agent, as it was sent,
/// without what the server put ahead of it, never yours: what Ruddr had for
/// its agent ([owedAheadIn]), and the note of a chat's move to it (S650;
/// [handoverNoteIn]). [withImages], it may be none but those.
String sentWords(String text, {bool withImages = false}) =>
    handoverNoteIn(owedAheadIn(text, withImages: withImages).work).words;

/// The note a chat's move brings its next agent (S650; handoverNote), typed in
/// by itself, ahead of a command of yours, which is none under it (S791): as one
/// message between `<ruddr-move>` and `</ruddr-move>`, each on a line of its
/// own, so it reads as Ruddr's, never yours.
String moveNote(String note) => '<ruddr-move>\n$note\n</ruddr-move>';

/// Whether [text] is the server's note of a move by itself ([moveNote]), whole.
bool isMoveNote(String text) => _moveNote.hasMatch(text);

final _moveNote = RegExp(
  r'^<ruddr-move>\n(?:(?!</?ruddr-move>)[\s\S])*\n</ruddr-move>$',
);

/// The line that note reads as in its chat: an information line, never your
/// bubble.
const moveLine = 'What was said before, given in a message';

/// What the server's resume asks of an agent whose turn ended short
/// (S146; agents.md, Auto resume), and the line it reads as in its chat:
/// Ruddr's information line, never your bubble.
const resumeLine = 'Continue where you stopped.';

/// The server's resume (S146; AutoResume): [resumeLine], typed in as one
/// message between `<ruddr-resume>` and `</ruddr-resume>`, each on a line
/// of its own, so it reads as Ruddr's, never yours. Both agents go on with
/// the turn it stopped (S146's probe).
const resumeNote = '<ruddr-resume>\n$resumeLine\n</ruddr-resume>';

/// The server's resume of [line], as [resumeNote] types [resumeLine]: a
/// restart's names what it ended in its own line (S452; restartLine).
String resumeNoteOf(String line) => '<ruddr-resume>\n$line\n</ruddr-resume>';

/// The line of the server's resume [text] is, whole ([resumeNoteOf]):
/// one line between its tags; null for any other text.
String? resumeLineIn(String text) => _resumeNote.firstMatch(text.trim())?[1];

final _resumeNote = RegExp(r'^<ruddr-resume>\n([^\n]+)\n</ruddr-resume>$');

/// Whether [text] is the server's resume ([resumeNoteOf]), whole.
bool isResumeNote(String text) => resumeLineIn(text) != null;

/// A run of a routine (S682; routines.md, *A run*), as its agent gets it:
/// the routine's [instructions] whole, typed in as one message between
/// `<ruddr-routine name="…">` and `</ruddr-routine>`, each on a line of its
/// own, so it reads as Ruddr's, never yours. One that comes at another
/// moment than it was [due] says when that was, on the PC's clock, its
/// offset from UTC [offsetAt]'s: `due="2026-12-27T10:00+01:00"`; and one
/// that goes on in the conversation where its routine starts its chat fresh
/// says why, in the words of [notFresh] (S705; notFreshWords):
/// `not-fresh="You set this routine to start fresh, …"`. Its own tag, quoted
/// in the instructions, goes in harmless, as [typedNote]'s do.
String routineNote({
  required String name,
  required String instructions,
  DateTime? due,
  String? notFresh,
  Duration Function(DateTime at) offsetAt = localOffsetAt,
}) => [
  [
    '<ruddr-routine name="${_attribute(name)}"',
    if (due != null) ' due="${_shownAt(due, offsetAt(due))}"',
    if (notFresh != null) ' not-fresh="${_attribute(notFresh)}"',
    '>',
  ].join(),
  _quoted(instructions, _routineTag),
  '</ruddr-routine>',
].join('\n');

/// [text], the server's run of a routine ([routineNote]), whole: its
/// routine's name, its instructions as they went in, and when it was due,
/// for one that came at another moment. Null for any other text.
({String name, String instructions, DateTime? dueAt})? routineRunIn(
  String text,
) => switch (_routineNote.firstMatch(text.trim())) {
  final match? => (
    name: _unattribute(match[1]!),
    instructions: match[3]!,
    dueAt: switch (match[2]) {
      final due? => DateTime.tryParse(due)?.toUtc(),
      null => null,
    },
  ),
  null => null,
};

final _routineNote = RegExp(
  r'^<ruddr-routine name="([^"\n]*)"(?: due="([^"\n]*)")?'
  r'(?: not-fresh="[^"\n]*")?>\n'
  r'((?:(?!</?ruddr-routine[\s>])[\s\S])*)\n</ruddr-routine>$',
);

/// A routine's own tag, with what follows its name up to its `>`.
final _routineTag = RegExp(r'<(/?ruddr-routine(?=[\s>])[^<>\n]*)(>?)');

String _attribute(String text) => text
    .replaceAll('&', '&amp;')
    .replaceAll('"', '&quot;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;');

String _unattribute(String text) => text
    .replaceAll('&gt;', '>')
    .replaceAll('&lt;', '<')
    .replaceAll('&quot;', '"')
    .replaceAll('&amp;', '&');

/// [at] on a clock [offset] from UTC, to the minute, with its offset.
String _shownAt(DateTime at, Duration offset) {
  String two(int n) => n.abs().toString().padLeft(2, '0');
  final shown = at.toUtc().add(offset).toIso8601String().substring(0, 16);
  final minutes = offset.inMinutes;
  return '$shown${minutes < 0 ? '-' : '+'}'
      '${two(minutes ~/ 60)}:${two(minutes.remainder(60))}';
}

/// What [text], an agent's message, says, for every reader of it: without the
/// quiet skill's mark, a line that holds `·` (U+00B7) alone, first or last in
/// it, and the empty lines beside that (L751). Null for the mark with no words
/// beside it, the skill's end of a turn the owner didn't start (quiet.md, The
/// lone `·`). Its item ([ChatItemKind.quietEnd]) draws no line or bubble and is
/// no row's latest message, and ends its turn as words do (S966).
///
/// A `•`, a `.`, a `·` in a line of words or indented, as a list's or a
/// code's is, and one between two paragraphs stay as written.
String? agentWords(String text) {
  if (!text.contains(_quietMark)) return text;
  if (text.trim() == _quietMark) return null;
  final lines = text.split('\n');
  bool isMark(String line) => line.trimRight() == _quietMark;
  bool isWords(String line) => line.trim().isNotEmpty && !isMark(line);
  final first = lines.indexWhere(isWords);
  if (first < 0) return null;
  final after = lines.lastIndexWhere(isWords) + 1;
  // Empty lines go with a mark alone.
  return lines
      .sublist(
        lines.take(first).any(isMark) ? first : 0,
        lines.skip(after).any(isMark) ? after : null,
      )
      .join('\n');
}

const _quietMark = '\u00b7';

/// The entry of a message that went into the agent, [text] as it was sent: the
/// server's typed note ([isTypedNote]) draws nothing, since the decision's lines in
/// the chat stand for it, but its text proves the turn ask that typed it, for
/// every agent (S296; [typedNoteEntry]); any other is its item ([messageItem]).
///
/// With [joins], for Claude, whose box joins what's typed into it while it
/// holds a message whose Enter it lost or hasn't taken, a message made of
/// several ([joinedIn]) reads as each of them. Codex took every Enter
/// (L103's probe), and its such text stays yours, as written.
TranscriptEntry messageEntry({
  required String id,
  required DateTime at,
  required String text,
  bool joins = false,
}) {
  // What Ruddr had for its agent went ahead of it in one message (S782):
  // each reads as it would by itself.
  if (owedAheadIn(text) case (:final ahead?, :final work)) {
    final sent = handoverNoteIn(work).words;
    final joined =
        _joinedAsk(sent) ??
        (joins ? joinedIn(sent) : null) ??
        (isTypedWhole(sent)
            ? (words: '', notes: [sent])
            : (words: sent, notes: const <String>[]));
    return joinedEntry(
      id: id,
      at: at,
      text: text,
      joined: (words: joined.words, notes: [...joined.notes, ahead]),
    );
  }
  // The note a chat's move to its agent put ahead of the message that
  // moved it is the server's, never yours (S650): the message reads as it
  // would have alone.
  text = handoverNoteIn(text).words;
  // An ask of yours, with what went with it, which draws nothing (S900).
  if (_joinedAsk(text) case final asked?) {
    return joinedEntry(id: id, at: at, text: text, joined: asked);
  }
  if (joins) {
    if (joinedIn(text) case final joined?) {
      return joinedEntry(id: id, at: at, text: text, joined: joined);
    }
  }
  return isTypedNote(text)
      ? joinedEntry(
          id: id,
          at: at,
          text: text,
          joined: (words: '', notes: [text]),
        )
      : ItemEntry(messageItem(id: id, at: at, text: text), typedIn: true);
}

/// What Claude's box joined into one message: your [words] in it, empty for
/// none, and each of the [notes] beside them, whole as it was typed, in
/// their order: another agent's message, or one of the server's or hc's.
typedef Joined = ({String words, List<String> notes});

/// [text], an ask of yours ([askIn]), as [Joined] has what one message holds.
Joined? _joinedAsk(String text) => switch (askIn(text)) {
  (:final words, :final note) => (words: words, notes: [note]),
  null => null,
};

/// The messages that Claude's box joined into [text], one message as it was
/// sent; null for a message that is one, as it was typed (L103, S697;
/// docs/probes/l103-probe.txt). Claude Code loses the Enter of a message
/// whose image is big while it pastes it, and takes one late while it's
/// slow: what's typed next joins what its box holds, with nothing between,
/// and its next Enter takes it all.
///
/// Each note is whole: another agent's message in hc's wrapper
/// ([hcMessageIn]), the server's typed note ([isTypedNote]), its resume, a
/// routine's run, its skills or its role, or hc's own notice. What's left
/// are your words, and hold no tag of hc's or of the typed note's: a note
/// cut short, or quoted in part, leaves the message as written. So do your
/// words around a single note, which quote it, and beside a notice of hc's.
///
/// One note is joined to your words, or to a message [withImages], your
/// images with no words, for another agent's, or for what Ruddr had for its
/// agent ahead of them (S782): the server's other typed notes carry their
/// own images first (S84; [imagesAreYours]).
Joined? joinedIn(String text, {bool withImages = false}) {
  final notes = <String>[];
  final words = <String>[];
  var before = 0;
  void wordsTo(int end) {
    final said = text.substring(before, end).trim();
    if (said.isNotEmpty) words.add(said);
  }

  // Where the next note may start: past a tag that opens none.
  var from = 0;
  while (true) {
    final open = _typedTag
        .allMatches(text, from)
        .where((tag) => tag[1]!.isEmpty)
        .firstOrNull;
    if (open == null) break;
    final end = _closeOf(text, open);
    if (end != null && isTypedWhole(text.substring(open.start, end))) {
      wordsTo(open.start);
      notes.add(text.substring(open.start, end));
      before = from = end;
    } else {
      from = open.end;
    }
  }
  if (notes.isEmpty) return null;
  wordsTo(text.length);
  if (words.any(_noteTags.hasMatch)) return null;
  if (words.isEmpty) {
    final alone =
        notes.length > 1 ||
        withImages && imagesAreYours((words: '', notes: notes));
    // The role an agent takes as text is one note, its skills' block after
    // it ([roleNote]).
    return alone && !isRoleNote(text) ? (words: '', notes: notes) : null;
  }
  if (notes.any((note) => hcNoticeIn(note) != null)) return null;
  if (notes.length == 1 && words.length == 2) return null;
  return (words: words.join('\n\n'), notes: notes);
}

/// Whether the images of a message Claude's box [joined] are yours: with
/// words of yours, beside another agent's message, or behind what Ruddr had
/// for its agent, and nothing else (S782; [owedAheadIn]). The server's typed
/// note about yours carries its own (S84).
bool imagesAreYours(Joined joined) =>
    joined.words.isNotEmpty ||
    joined.notes.any((note) => hcMessageIn(note) != null) ||
    joined.notes.every(
      (note) => owedAheadIn(note, withImages: true).ahead != null,
    );

/// A tag that opens or closes a note typed into an agent: hc's wrapper or
/// notice, or one of the server's own.
final _typedTag = RegExp(
  r'<(/?)(hc|ruddr-[a-z]+)(?: [a-z_-]+="[^"\n]*")*>',
);

/// Where the note that [open] opens in [text] ends, past the tag of its own
/// that closes it, those of the same name inside it paired; null for one
/// that none closes.
int? _closeOf(String text, Match open) {
  var depth = 0;
  for (final tag in _typedTag.allMatches(text, open.start)) {
    if (tag[2] != open[2]) continue;
    depth += tag[1]!.isEmpty ? 1 : -1;
    if (depth == 0) return tag.end;
  }
  return null;
}

/// Whether [text] is one whole note that hc or the server types into an
/// agent, another agent's message among them.
bool isTypedWhole(String text) =>
    hcMessageIn(text) != null ||
    hcNoticeIn(text) != null ||
    isTypedNote(text) ||
    isResumeNote(text) ||
    routineRunIn(text) != null ||
    isSkillsNote(text) ||
    isRoleNote(text) ||
    isMoveNote(text);

/// The tags of hc's wrapper and notices and of the server's typed note.
final _noteTags = RegExp(r'</?(?:hc|ruddr-watch|ruddr-ask)[\s>]');

/// The entry of message [id], [text] as it was sent, that Claude's box
/// [joined] of several: your words first, as the line's own item, then each
/// note as it reads by itself, in their order. The server's typed notes
/// draw nothing, as the decision's lines in the chat stand for them, but
/// each proves the turn ask that typed it ([noteLinesOf]).
///
/// Your message with [images], its words and marks as [your] item, stands
/// for its words.
TranscriptEntry joinedEntry({
  required String id,
  required DateTime at,
  required String text,
  required Joined joined,
  ChatItem? your,
  MessageImages? images,
}) {
  final typed = joined.notes.where(isTypedNote).toList();
  final others = [
    for (final note in joined.notes)
      if (!isTypedNote(note)) note,
  ];
  final asked = joined.notes.where(isAskNote).firstOrNull;
  final yours =
      your ??
      switch (joined.words) {
        // An ask with no words of yours is yours all the same (S900).
        '' => asked == null ? null : messageItem(id: id, at: at, text: asked),
        final words => chatItem(
          id: id,
          kind: ChatItemKind.userText,
          at: at,
          text: words,
        ),
      };
  if (yours == null && others.isEmpty) {
    return typedNoteEntry(id: id, at: at, text: text);
  }
  final items = [
    ?yours,
    for (final (index, note) in others.indexed)
      messageItem(
        id: switch (index + (yours == null ? 0 : 1)) {
          0 => id,
          1 => '$id:joined',
          final place => '$id:joined$place',
        },
        at: at,
        text: note,
      ),
  ];
  return ItemEntry(
    items.first,
    after: items.skip(1).toList(),
    images: images,
    notes: typed,
    typedIn: true,
    ends: wakesEndedIn(typed),
  );
}

/// The entry of the server's typed notes alone that went in as message [id],
/// [text] as its agent recorded it: its item draws nothing and may begin a turn
/// that isn't yours ([ChatItemKind.quietStart]; S966), and its line proves the
/// turn asks that typed them ([noteLinesOf]).
ItemEntry typedNoteEntry({
  required String id,
  required DateTime at,
  required String text,
}) {
  final notes = typedNotesIn(text);
  return ItemEntry(
    chatItem(id: id, kind: ChatItemKind.quietStart, at: at),
    notes: notes,
    typedIn: true,
    sentAs: SentAs(text),
    ends: wakesEndedIn(notes),
  );
}

/// The wakes that [printed], what a command of its agent's printed, says it asked
/// Ruddr for (S966), each by the name its line comes back with ([wakesEndedIn]):
/// `w5` of `w5 · wakes you at 11:00` (Wakes), and `try 12` of a run of its tests,
/// which wakes it as one ends, `try 12 · on GitHub · wakes you once it ends`.
List<String> wakesSetIn(String printed) => [
  if (printed.contains(' · wakes you '))
    for (final wake in _wakeSet.allMatches(printed)) wake[1]!,
];

final _wakeSet = RegExp(
  r'^(w\d+|try \d+) · (?:.* · )?wakes you ',
  multiLine: true,
);

/// The wakes whose lines the server's typed [notes] hold, by the names they were
/// asked under ([wakesSetIn]): `w5` of `wake w5 · it's 11:00`, and `try 12` of
/// `wake w6 · try 12 passed`. The focus a compaction was asked with is its agent's
/// own, whatever it quotes ([compactedFocus]).
List<String> wakesEndedIn(Iterable<String> notes) => [
  for (final note in notes)
    for (final line in note.split('\n').takeWhile((it) => it != compactedFocus))
      if (_wakeEnded.firstMatch(line) case final wake?) wake[2] ?? wake[1]!,
];

final _wakeEnded = RegExp(r'^wake (w\d+) · (?:(try \d+) )?');

/// The server's typed notes [entry]'s line holds, which draw nothing
/// (S296, S697): each as its agent recorded it, and when it went in. One
/// alone is the line's whole message ([noteLineOf]), and each of several
/// that Claude's box joined, beside other messages or not, is its own.
List<({String text, DateTime at})> noteLinesOf(TranscriptEntry entry) =>
    switch (entry) {
      ItemEntry(:final item, :final notes) => [
        for (final note in notes) (text: note, at: item.at),
      ],
      _ => [
        if (noteLineOf(entry) case (:final text, :final at))
          for (final note in typedNotesIn(text)) (text: note, at: at),
      ],
    };

/// The server's typed notes in [text], one message of its typed notes
/// alone as its agent recorded it, its images' placeholders before it or
/// not: itself, or each of those Claude's box joined ([joinedIn]), without
/// those placeholders, which were never typed (S740).
List<String> typedNotesIn(String text) {
  final typed = text.replaceFirst(leadingImagePlaceholders, '');
  return switch (joinedIn(typed)) {
    (:final notes, words: _) => notes.where(isTypedNote).toList(),
    null => [typed],
  };
}

/// The item of a message that went into the agent, [text] as it was sent:
/// one from another agent ([ChatItemKind.fromAgent], SPEC §9.4), its text
/// inside hc's wrapper; hc's own notice, an information line
/// ([ChatItemKind.notice]) with the text inside; the server's typed
/// skills ([skillsNote]), an information line saying so ([skillsLine]);
/// the server's resume ([resumeNoteOf]), Ruddr's information line of what
/// it asked ([resumeLineIn]), labelled as its resume ([ChatItem.ruddrResume])
/// so the app knows it by that label; the server's run of a routine
/// ([routineNote]), its line, which opens its turn
/// ([ChatItemKind.routineRun]); an ask you sent as its box came ([askNote]),
/// which draws nothing and opens a turn of yours ([ChatItemKind.yourAsk]);
/// else yours, as written.
ChatItem messageItem({
  required String id,
  required DateTime at,
  required String text,
}) {
  text = sentWords(text);
  if (askIn(text) case (:final words, note: _)) text = words;
  if (isAskNote(text)) {
    return chatItem(
      id: id,
      kind: ChatItemKind.yourAsk,
      at: at,
      text: askWhole(text),
    );
  }
  if (isSkillsNote(text)) {
    return chatItem(
      id: id,
      kind: ChatItemKind.notice,
      at: at,
      text: skillsLine,
    );
  }
  if (isRoleNote(text)) {
    return chatItem(id: id, kind: ChatItemKind.notice, at: at, text: roleLine);
  }
  if (isMoveNote(text)) {
    return chatItem(id: id, kind: ChatItemKind.notice, at: at, text: moveLine);
  }
  if (resumeLineIn(text) case final line?) {
    return chatItem(
      id: id,
      kind: ChatItemKind.notice,
      at: at,
      text: line,
      ruddrResume: true,
    );
  }
  if (routineRunIn(text) case final run?) {
    return chatItem(
      id: id,
      kind: ChatItemKind.routineRun,
      at: at,
      text: run.instructions,
    ).copyWith(
      routine: RoutineLine(name: run.name, dueAt: run.dueAt),
    );
  }
  if (hcNoticeIn(text) case final notice?) {
    return chatItem(id: id, kind: ChatItemKind.notice, at: at, text: notice);
  }
  final from = hcMessageIn(text);
  if (from == null) {
    return chatItem(id: id, kind: ChatItemKind.userText, at: at, text: text);
  }
  return chatItem(
    id: id,
    kind: ChatItemKind.fromAgent,
    at: at,
    // hc wraps another agent's message whole, the note of a move ahead of
    // it too (S650).
    text: handoverNoteIn(from.text).words,
    fromTerminal: from.terminal,
    fromName: from.name,
  );
}

/// What an image of a message of yours stands as in its text while the
/// server can't show it (S72): one that isn't the chat's own, or not yet
/// found.
const imageMark = '[image]';

/// A message's text: its [words], then [marks] [imageMark]s, each on a line
/// of its own.
String withImageMarks(String words, int marks) => [
  if (words.isNotEmpty) words,
  for (var i = 0; i < marks; i++) imageMark,
].join('\n');

/// The placeholders Claude writes before a message's words for the images
/// it attached, `[Image #1] [Image #2]` (S72, probe 17).
final leadingImagePlaceholders = RegExp(r'^(?:\[Image #\d+\] ?)+');

/// How many of those placeholders [marks] holds.
int imagePlaceholdersIn(String marks) =>
    RegExp(r'\[Image #\d+\]').allMatches(marks).length;

/// How many images [notes], the lines of an ask's note, name as their
/// message's, as ChatImages.watchLineWith writes them: the place of the last,
/// 0 for none.
int imagesNamedIn(String notes) =>
    int.parse(_namedImages.allMatches(notes).lastOrNull?[1] ?? '0');

final _namedImages = RegExp(
  r"\[image \d+\] (?:is this message's image|"
  r"are this message's images(?: \d+,)*(?: \d+,?)? and) (\d+)(?= · |$)",
  multiLine: true,
);

/// [line], a message as its line reads, in the form a message typed and
/// its line are compared in (S335, S340): its words, without what Claude's
/// line of it keeps none of, `\r`, as its `\r\n` reads `\n`, and the
/// default-ignorable characters, such as a mark or a zero-width space
/// (docs/probes/s335-probe.txt); and each run of white space as one space,
/// none at its ends, as Claude's line lays a message's white space out its
/// own way: one it attached an image to from its path loses every blank
/// line, and the white space after its words where no paste's marks hold
/// it, as Claude Code 2.1.337 does (docs/probes/s340-probe.txt). Both sides
/// read so, whichever agent's line it is, so two messages are one only
/// when their words are.
String lineForm(String line) =>
    line.replaceAll(_unkeptInLine, '').replaceAll(_whiteSpace, ' ').trim();

/// [line] in the form a message typed and its line were compared in
/// before S340 ([lineForm]): its white space within as it was. Only what a
/// record kept from before then reads so: the digest of a turn ask asked
/// then (AgentService's formDigest) whose words the server didn't keep, as
/// its typed note's or another agent's message's, which carry no image, so
/// Claude's line keeps their white space and proves them in this form. One
/// of your messages, whose words its send keeps, is known by the form now
/// from its start on (AgentService's _sendFormsNow).
String spacedLineForm(String line) => line.replaceAll(_unkeptInLine, '').trim();

/// What Claude's line of a message keeps none of ([lineForm]).
final _unkeptInLine = RegExp(
  r'[\r\p{Default_Ignorable_Code_Point}]',
  unicode: true,
);

/// A run of white space, which a message's line reads as one space
/// ([lineForm]).
final _whiteSpace = RegExp(r'\s+');

/// The most of a tool's text a chat item carries, in UTF-8 bytes.
const toolTextLimit = 4096;

/// A tool's text cut to [limit] bytes at a character's edge, and whether it
/// was cut; whole when [limit] is null. With its whole length in
/// characters when it was cut (S154: `ChatItem.wholeLength`), else null.
({String text, bool truncated, int? whole}) toolText(
  String text, {
  int? limit = toolTextLimit,
}) {
  // A UTF-16 unit is at most three bytes of UTF-8.
  if (limit == null || text.length * 3 <= limit) {
    return (text: text, truncated: false, whole: null);
  }
  final bytes = utf8.encode(text);
  if (bytes.length <= limit) return (text: text, truncated: false, whole: null);
  var end = limit;
  while (end > 0 && bytes[end] & 0xC0 == 0x80) {
    end--;
  }
  return (
    text: utf8.decode(bytes.sublist(0, end)),
    truncated: true,
    whole: text.length,
  );
}

/// What a call [input] works on, for a tool no rule of its own reads: its
/// first string, on one line. Claude's other tools and MCP calls take it,
/// and Codex's MCP calls, as Claude's do (L220).
String firstStringOf(Map<dynamic, dynamic> input) =>
    oneLine(input.values.whereType<String>().firstOrNull ?? '');

/// [title], a chat's as its agent titled it or its first message names it,
/// without the full stop that closes it (L605): a sentence's own, as a name
/// has none. "?", "!" and "…" stay, as do "..." and the last point of
/// letters with one each, as "e.g.".
String withoutStop(String title) {
  final text = title.trimRight();
  if (text.length < 2 || !text.endsWith('.') || _pointed.hasMatch(text)) {
    return title;
  }
  return text.substring(0, text.length - 1);
}

/// A title whose last "." isn't a sentence's: after another, or after
/// single letters with a point each.
final _pointed = RegExp(
  r'(\.\.|(?<!\p{L})(\p{L}\.){2,})$',
  unicode: true,
);

/// [text] without its ANSI escape sequences.
String withoutAnsi(String text) =>
    text.replaceAll(RegExp(r'\x1B\[[0-9;?]*[ -/]*[@-~]'), '');
