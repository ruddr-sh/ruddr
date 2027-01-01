import 'package:flutter/foundation.dart';
import 'package:ruddr_client/message_words.dart' show lineWordsOf;
import 'package:ruddr_client/pictures.dart'
    show pictureKey, pictureKeyOf, pictureNameOf;

import 'background_opened.dart' show CallRun;
import 'chat.dart';
import 'chat_map.dart';
import 'chat_thread.dart';
import 'decision.dart';
import 'goals.dart' show GoalLine, GoalStep;
import 'machine.dart' show UsageWindowKind;
import 'page.dart';
import 'picture.dart';
import 'project.dart' show ProjectId;
import 'routine.dart' show RoutineStep, RoutineTimes;
import 'shortcuts.dart' show MessageChip;

export 'web_address.dart' show webAddressOf;

// A token of [imageToken]'s in a message's words, its number the group,
// which a message's words read too (A386).
export 'package:ruddr_client/message_words.dart' show imageTokens;

/// An item of a chat's thread: what one line of its agent's transcript draws
/// (SPEC §9.4, §9.5).
@immutable
sealed class ThreadItem {
  const ThreadItem({
    required this.id,
    required this.at,
    this.wholeAt,
    this.runId,
    this.runAt,
  });

  /// Stable across pages and the live tail, so an item that changes, such as
  /// a call whose result came, replaces the one with its id.
  final String id;

  final DateTime at;

  /// Where its whole text is, when the chat's model or a page of its
  /// history holds it cut at 1,024 characters (S154), which the server
  /// reads it whole from as it opens (`chat.item`); null for one held
  /// whole.
  final String? wholeAt;

  /// The run it's a place of, by the id of the run's first line, as the
  /// agent's transcript counts them (S238; A174): your message, Ruddr's
  /// resume and the transcript's compaction bound a run, and every other
  /// line the thread draws of the transcript is a place, the agent's words
  /// included. Null for one that is no place, as what Ruddr adds to a chat
  /// is, drawn by its time, but a line under a transcript line's id, which
  /// takes that line's place.
  final String? runId;

  /// Its place in its run [runId], from 0: the same on every page, in the
  /// turn, the fill and the live tail. A run's rest stands for places of
  /// it ([RunRest]); a line with no place no rest stands for.
  final int? runAt;
}

/// A message you sent.
final class YourMessage extends ThreadItem {
  const YourMessage({
    required super.id,
    required super.at,
    super.runId,
    super.runAt,
    required this.text,
    this.images = const [],
    this.queued = false,
    this.held = false,
    this.heldFor,
    this.notSent,
    this.chips = const [],
    this.sending,
    this.sendId,
    this.was,
    this.fromAsk = false,
    this.goal,
  });

  /// Its words, which may be none when it carried images alone.
  final String text;

  /// The goal or the loop it set (S531; goals.md, *The thread tells each
  /// step*): its kind, and a loop's interval, which its time line says,
  /// "Goal · 14:30", "Every 5 minutes · 14:30"; null for a message.
  final GoalLine? goal;

  /// The id of the send of yours it is, as the server says of a message it
  /// typed or keeps (S307), by which it takes that send's place, never
  /// another's by its words; none from a server before it, or for one of
  /// yours that came another way, as from the terminal.
  final String? sendId;

  /// The id it stood under until the server put it back in its agent's queue,
  /// as Up took another box's words out of it (S934): it stands where that one
  /// did. Null for any other.
  final String? was;

  /// Whether it's an ask you sent from a review's or an issue's sheet, while it
  /// waits, [queued] (S934): it was written in that sheet's box, so no box of
  /// the chat takes it back.
  final bool fromAsk;

  /// The images it carried, in order, by the ids the server keeps them by
  /// in its chat's folder, which `chat.image` serves (S72): none for most.
  /// One on its way shows its own until the server's message takes its
  /// place ([Sending.images]).
  final List<String> images;

  /// Whether it waits for the agent to take it: you sent it while the agent
  /// worked (shell.md, *Send as in the TUI*). It goes, and the message comes
  /// again where the agent took it.
  final bool queued;

  /// Whether the server keeps it, [queued], until an agent is up (SPEC §21):
  /// its chat's, paused or starting, or [heldFor]'s. Cancel takes it back
  /// until it goes in.
  final bool held;

  /// The chat of the paused agent it waits for, when that isn't its chat's:
  /// one an @ in it names, which resumes for it (the shell page, pauseone,
  /// note 3).
  final ChatId? heldFor;

  /// Why it never went in, in the server's words, `its agent ended`, when it
  /// waited, [held], for an agent that ended first (S766): it waits no more,
  /// and stands as Not sent on every device, still [held] and [queued] by the
  /// same id, until you send it again or take it back to edit; null for any
  /// other.
  final String? notSent;

  /// Whether it waits to go in: [queued], and not left by the agent it
  /// waited for ([notSent]).
  bool get waiting => queued && notSent == null;

  /// The skills, commands and files you picked in it while the server keeps
  /// it, [held], each where it stands in [text], which Edit brings back as
  /// your picks on any device (S766); none on any other.
  final List<MessageChip> chips;

  /// Those of its images this window holds, as it sends it, which show in
  /// place of the ones the server keeps by their ids, [images]; null where
  /// none does, as for one that goes again as the server kept it
  /// ([Sending.kept]).
  List<YourImage>? get ownImages => switch (sending) {
    Sending(kept: null, images: final own) => own,
    _ => null,
  };

  /// What a line that stands for it says: its words, or with none that it's
  /// a picture, or how many (L682).
  String get lineText => lineWordsOf(text, ownImages?.length ?? images.length);

  /// It, which the server says wasn't sent, for [why].
  YourMessage notSentFor(String why) => YourMessage(
    id: id,
    at: at,
    text: text,
    images: images,
    queued: queued,
    held: held,
    notSent: why,
    chips: chips,
    sendId: sendId,
    goal: goal,
  );

  /// Where it stands while it is on its way from this window, before the
  /// agent's transcript or the server has it: null for one they brought.
  final Sending? sending;
}

/// A message of yours on its way from this window, which shows as you send
/// it, dimmed as a queued one is, until the first of yours with its words
/// comes after it: the transcript's message, its queued one, or the one the
/// server keeps (chat.md, *Your message shows as you send it*). Only the
/// window holds it, in memory.
@immutable
final class Sending {
  const Sending({
    required this.behind,
    this.notSent = false,
    this.waits = false,
    this.images = const [],
    this.words,
    this.chips = const [],
    this.sendId,
    this.keepsDraft = false,
    this.kept,
  });

  /// Whether it waits under the line of what the agent does now, with what
  /// you queued, as a message sent while the agent works lands; one sent
  /// while it is idle lands at the thread's end, over that line.
  final bool behind;

  /// Whether none came in the 10 s after the send went through, so that its
  /// line says so, and Send again sends it as it was.
  final bool notSent;

  /// Whether it waits for the server, out of reach or its answer lost, for
  /// its pictures to go up (A585), or for one before it that does, so that
  /// its line says it's on its way,
  /// and Cancel takes it back (A515): it goes by itself once the server is
  /// back.
  final bool waits;

  /// The images it carries, as you added them, which it shows, and which
  /// Send again sends again.
  final List<YourImage> images;

  /// Your words as they went to the server, and the chips you picked in
  /// them (A175), which Send again sends again; its text is them as the
  /// agent gets them. None where its text is what went.
  final String? words;
  final List<MessageChip> chips;

  /// The id it went to the server with, which Send again sends again, for
  /// the server to type it once (S301); none for one sent with none.
  final String? sendId;

  /// Whether it went leaving its chat's draft as it was, as a note sent to
  /// the chat does, which Send again does too.
  final bool keepsDraft;

  /// The id of the message it goes again as, one the server keeps as Not
  /// sent ([YourMessage.notSent]; S766): the server sends what it kept of it,
  /// its images by the ids it keeps them by ([YourMessage.images]), and
  /// refused, it stands there again; null for one this window alone holds.
  final String? kept;

  /// It as it stands now, [behind] what the agent does, [notSent] or
  /// [waits].
  Sending standing({bool? behind, bool? notSent, bool? waits}) => Sending(
    behind: behind ?? this.behind,
    notSent: notSent ?? this.notSent,
    waits: waits ?? this.waits,
    images: images,
    words: words,
    chips: chips,
    sendId: sendId,
    keepsDraft: keepsDraft,
    kept: kept,
  );
}

/// What became of a send of yours, by its id, as the server says once its
/// chat is caught up (S307; startup.md, *A message is on its way until a
/// caught-up server confirms or refuses it*).
sealed class SendFate {
  const SendFate();
}

/// The server typed it, as its own line in the transcript proves: it is
/// the chat's item [item], which takes its place by its id.
final class SendTyped extends SendFate {
  const SendTyped(this.item);

  final String item;
}

/// The server got it, and hasn't typed it yet: it stays on its way.
final class SendSaved extends SendFate {
  const SendSaved();
}

/// The server refused it, for [reason]: it goes back to its box.
final class SendRefused extends SendFate {
  const SendRefused(this.reason);

  final String reason;
}

/// You took it back before it went in, with Cancel on this device or
/// another (SPEC §21): it leaves, its words with it (A228).
final class SendCanceled extends SendFate {
  const SendCanceled();
}

/// The server, caught up, holds no record of it: it never got it, and it
/// says it wasn't sent, with Send again, under the same id.
final class SendUnknown extends SendFate {
  const SendUnknown();
}

/// An image you send with a message (S72; shell.md, *The composer*): the
/// name it goes by, as its chip shows it, such as `pasted-1432.png`, and its
/// bytes, a PNG, JPEG, GIF or WebP. Two with the same name and bytes are
/// equal; each chip is its own, as a paste twice makes two.
@immutable
final class YourImage {
  const YourImage({
    required this.name,
    required this.bytes,
    this.id,
    this.refused,
    this.placement,
  }) : at = const InBoxes();

  /// One the server keeps by [id], [at] a place of yours, as a draft from
  /// another device brings it (S748), or a note (A585): its bytes are the
  /// server's to give.
  YourImage.kept({
    required String this.id,
    required this.name,
    this.at = const InBoxes(),
    this.placement,
  }) : bytes = Uint8List(0),
       refused = null;

  final String name;

  /// Its bytes; empty for one this device hasn't read yet ([read]).
  final Uint8List bytes;

  /// Its id among your drafts' pictures (S748), which it goes by in place of
  /// its bytes once the server keeps it; null until then.
  final String? id;

  /// Where the server has it, by its [id].
  final PictureAt at;

  /// Why the server never takes it, in its words, for one it refused: it
  /// stands in its box, dimmed, its clip saying why, and isn't put up again
  /// by itself (A585). Null for any other.
  final String? refused;

  /// Which of its note's pictures it is, by an id this app gave it as you put
  /// it there, or the server read off it: a picture in a note twice is two
  /// (A608). Null for one in no note of a project's.
  final String? placement;

  /// Whether this device has its bytes.
  bool get read => bytes.isNotEmpty;

  /// What its bytes are known by ([pictureKey]), in any box and on any device,
  /// two of one name apart: as its [id] says, or read off them, once. Null for
  /// one kept by an id that doesn't say, whose bytes this device hasn't read.
  String? get key => switch (id) {
    final id? when pictureKeyOf(id) != null => pictureKeyOf(id),
    _ when read => _keys[bytes] ??= pictureKey(bytes),
    _ => null,
  };

  static final _keys = Expando<String>();

  /// It as the server keeps it by [id], or, with none, as one it doesn't.
  YourImage withId(String? id) =>
      YourImage(name: name, bytes: bytes, id: id, placement: placement);

  /// It with no bytes, as what something else here keeps them for names it.
  YourImage get named =>
      YourImage(name: name, bytes: Uint8List(0), id: id, placement: placement);

  /// It as its note's picture [placement]; with none, as it leaves its note
  /// for a box of another kind, which knows it by its [id] (A635).
  YourImage placedAs(String? placement) => YourImage(
    name: name,
    bytes: bytes,
    id: id,
    refused: refused,
    placement: placement,
  );

  /// It as one the server never takes, for [why].
  YourImage refusedFor(String why) =>
      YourImage(name: name, bytes: bytes, refused: why, placement: placement);

  @override
  bool operator ==(Object other) =>
      other is YourImage &&
      other.name == name &&
      listEquals(other.bytes, bytes) &&
      (read || other.id == id);

  @override
  int get hashCode => Object.hash(name, bytes.length);

  @override
  String toString() => 'YourImage($name, ${bytes.length} bytes)';
}

/// The name the image [id], one of a message of yours that the server
/// keeps ([YourMessage.images]), was sent by, after the time the server
/// saved it at (S72), as `pasted-1432.png`: what a screen reader calls it,
/// and its chip once Up brings it back.
String imageNameOf(String id) => pictureNameOf(id);

/// The token that stands where the image [number] stood in your words, as
/// the agent gets them: `[image 1]`, which the server can't take for
/// Claude's own `[Image #1]`, its paths after the words in the same order.
String imageToken(int number) => '[image $number]';

/// One message of yours that Up took back from a box's queue (S934;
/// shell.md, *Up takes the queue back*), known by [id] as its thread knows
/// it: its words, and the images it carried, by their ids, in order.
@immutable
final class PulledMessage {
  const PulledMessage({
    required this.id,
    this.was = const [],
    required this.text,
    this.images = const [],
  });

  final String id;

  /// Each id it stood under in the queue before [id], the oldest first, as it
  /// was put back there ([YourMessage.was]); none for most.
  final List<String> was;

  final String text;
  final List<String> images;

  /// Whether it's the message its thread shows, or showed, as [id].
  bool stoodAs(String id) => id == this.id || was.contains(id);

  @override
  bool operator ==(Object other) =>
      other is PulledMessage &&
      other.id == id &&
      listEquals(other.was, was) &&
      other.text == text &&
      listEquals(other.images, images);

  @override
  int get hashCode =>
      Object.hash(id, Object.hashAll(was), text, Object.hashAll(images));

  @override
  String toString() => 'PulledMessage($id, $was, $text, $images)';
}

/// Your messages Up took back from a chat's queue (shell.md, *Up takes the
/// queue back*): their words, the oldest first, a line apart, as Claude's
/// box holds them, and the images they carried, by their ids, in order
/// (S72).
@immutable
final class PulledMessages {
  const PulledMessages({required this.text, this.images = const []});

  /// [messages] as one text, in their order.
  PulledMessages.of(List<PulledMessage> messages)
    : text = [for (final each in messages) each.text].join('\n'),
      images = [for (final each in messages) ...each.images];

  final String text;
  final List<String> images;

  @override
  bool operator ==(Object other) =>
      other is PulledMessages &&
      other.text == text &&
      listEquals(other.images, images);

  @override
  int get hashCode => Object.hash(text, Object.hashAll(images));

  @override
  String toString() => 'PulledMessages($text, $images)';
}

/// A block of the agent's reply. The blocks of one message share
/// [messageId].
final class AgentMessage extends ThreadItem {
  const AgentMessage({
    required super.id,
    required super.at,
    super.runId,
    super.runAt,
    required this.text,
    this.messageId,
    this.progress = false,
    this.fromMemory = false,
    this.toYou = false,
  });

  final String text;
  final String? messageId;

  /// Whether these are the agent's words between its steps, as it labels
  /// them, Codex's progress notes (L220; other-agents.md, part 3): a line
  /// of the run, as its words are in a turn you didn't start, never its
  /// reply.
  final bool progress;

  /// Whether the server holds them in memory alone, as its disk takes no
  /// writes (S749; A536): the same words come again without it once kept.
  final bool fromMemory;

  /// Whether they're a message to you in a turn you didn't start, as the server
  /// says: they end one that a note or an answer of yours began (S941;
  /// quiet.md, *Whose turn it is*).
  final bool toYou;
}

/// What the machine's disk cost the chat while it took no writes (S749;
/// loading.md, *A disk that takes no writes*): from when, [since], to when
/// it took none, [until]; or, while it lasts, the server's own [words] of
/// it, as "Stopped as your PC's disk took no writes", which go with it.
final class DiskOutage extends ThreadItem {
  const DiskOutage({
    required super.id,
    required super.at,
    this.since,
    this.until,
    this.words,
  });

  final DateTime? since;
  final DateTime? until;
  final String? words;
}

/// What the agent thought, folded; empty when the agent keeps it to itself,
/// as Haiku's and Codex's are.
final class Thinking extends ThreadItem {
  const Thinking({
    required super.id,
    required super.at,
    super.runId,
    super.runAt,
    this.text = '',
    super.wholeAt,
  });

  final String text;
}

/// What a call did, as its agent's adapter gives it from the agents'
/// contract's row (S424; other-agents.md, *A call's kind*), whose icon its
/// line leads with (tool-icons/p1 A; shell.md, *A call leads with its
/// kind's icon*), so that every agent's calls draw the same icons.
enum ToolKind {
  /// A command, and a poll of one.
  run,

  /// A file or an image read.
  read,

  /// A file written, edited or deleted.
  edit,

  /// Words in files, and files by name.
  search,

  /// A page fetched, a web search.
  web,

  /// A helper agent it starts.
  agent,

  /// Its to-dos.
  plan,

  /// A skill it takes up, its words the skill's name.
  skill,

  /// Any other tool, by its name.
  other,
}

/// A tool the agent called, with what it was called on.
final class ToolCall extends ThreadItem {
  const ToolCall({
    required super.id,
    required super.at,
    super.runId,
    super.runAt,
    super.wholeAt,
    required this.name,
    this.kind,
    this.asCalled,
    this.summary,
    this.summaryCode,
    this.files,
    this.callId,
    this.running = false,
    this.noStep = false,
    this.waitsOn,
    this.waitsOnCode,
    this.starts,
  });

  /// Its tool's name, as its line says it: `command` for any agent's
  /// shell, `probe · echo` for Codex's MCP call.
  final String name;

  /// What it did, its line's icon; null for a kind the app doesn't know,
  /// or none, as a server before S424 sends, which draws as [ToolKind.other].
  final ToolKind? kind;

  /// Its tool as its agent called it, which its icon's tip names on the
  /// desktop (S424): Claude's `Bash`, Codex's `exec_command`; null when the
  /// server sends none, [name] standing for it.
  final String? asCalled;

  final String? summary;

  /// Whether [summary], its words, is code, as its adapter marks them
  /// (S426; other-agents.md, *A call's name*): a command, a path's pattern,
  /// a URL or a patch, which its line sets as code; else words, set in the
  /// line's own (chat.md, *A line's words in Geist*), as Claude's
  /// description of a Bash call, a search's query, or those of a tool no
  /// adapter knows. Null from a server before S426, which marks none: its
  /// line reads it as it did before (chat.md, *One machine decides it*, 3).
  final bool? summaryCode;

  /// The files it names by their paths, as the server marks them (L272):
  /// its line leads with the first's name (chat.md, *A file's line leads
  /// with its name*). Null for a call that names none.
  final List<String>? files;

  /// The id of its call, which its result names.
  final String? callId;

  /// Whether it runs still: no result of it has come.
  final bool running;

  /// Whether it is no step of its agent's, as the server marks it (S321),
  /// drawn as any call in the run: a poll of a command its agent left
  /// running (S58), [running] while it polls, the line naming the command
  /// it waits on ([waitsOn]); or, ended, a command's record that landed
  /// once its agent took another step since its call's output, or since
  /// its latest poll of it, the line naming that step still. A record that
  /// lands before any other step stands for its call, or its poll, a step.
  final bool noStep;

  /// The command it waits on, as a poll ([polls]), as the call that left
  /// it running names it, when the server knows that call (S321); null
  /// for any other call.
  final String? waitsOn;

  /// Whether [waitsOn] is code, as the call that left its command running
  /// marks its words ([summaryCode]; S426); null from a server before it.
  final bool? waitsOnCode;

  /// The subagent it started, or wrote to, whose run its line opens (A766);
  /// null for any other call, and from a server that doesn't tell it.
  final CallRun? starts;

  /// Whether it polls a command its agent left running ([noStep]): a poll
  /// is drawn only while it runs, as a record is never.
  bool get polls => noStep && running;

  /// It once its result has come.
  ToolCall get ended => answered();

  /// It ended, and opens the run of the subagent it [ran], where its result says
  /// so, with all that either says of that ([CallRun.and]): itself, when it says
  /// it already.
  ToolCall answered({CallRun? ran}) {
    final now = ran == null ? starts : starts?.and(ran) ?? ran;
    if (!running && now == starts) return this;
    return ToolCall(
      id: id,
      at: at,
      wholeAt: wholeAt,
      runId: runId,
      runAt: runAt,
      name: name,
      kind: kind,
      asCalled: asCalled,
      summary: summary,
      summaryCode: summaryCode,
      files: files,
      callId: callId,
      noStep: noStep,
      waitsOn: waitsOn,
      waitsOnCode: waitsOnCode,
      starts: now,
    );
  }
}

/// Where the agent's context was compacted. The chat keeps all that came
/// before it (shell.md, *Compaction keeps the history*).
final class Compaction extends ThreadItem {
  const Compaction({
    required super.id,
    required super.at,
    super.runId,
    super.runAt,
    this.cause,
    this.unit,
    this.focus,
    this.seen = true,
    this.before,
    this.after,
  });

  /// Why it ran, when the server can tell (SPEC §22).
  final CompactionCause? cause;

  /// The unit it compacted for, as `S163`, a unit's (compaction.md, Each
  /// compactor).
  final String? unit;

  /// Its coordinator's focus, when it asked with one.
  final String? focus;

  /// False for one that wasn't seen within its limit: the server's own
  /// line, with no figures (compaction-path/p2 A).
  final bool seen;

  /// The agent's context before it and after it, in tokens, when the
  /// transcript tells: Codex's gives no after.
  final int? before;
  final int? after;
}

/// Why a compaction ran (SPEC §22; compaction.md, Each compactor).
enum CompactionCause {
  /// The idle rule: over 150k and idle 50 min.
  idle,

  /// You: Compact now, or `/compact` typed in its terminal.
  you,

  /// Pause, which compacts what it pauses.
  pause,

  /// Its coordinator's ask, `ruddr agent compact`.
  agent,

  /// The agent's own, as the context filled its window.
  fullWindow,

  /// A unit, before it's handed to its member.
  unit,

  /// A pick, before its commands.
  pick,

  /// A Codex role, as a resumed session takes it.
  role,

  /// A resume after more than an hour, before its agent's first turn.
  resume,
}

/// Where an agent paused, or resumed (SPEC §21), from the server's records,
/// in its own chat.
final class Pause extends ThreadItem {
  const Pause({
    required super.id,
    required super.at,
    super.runId,
    super.runAt,
    this.resumed = false,
    this.fresh = false,
    this.starting = false,
    this.why,
  });

  /// Whether it is where the agent resumed, rather than where it paused.
  final bool resumed;

  /// Whether it is where the agent started fresh (S101; agents.md, *Start
  /// fresh*): a new session, which has none of what's above it.
  final bool fresh;

  /// Whether it stands where your Start fresh's line comes, from the frame
  /// you ask it until the server's line takes its place (A426): the
  /// window's own, which no transcript holds.
  final bool starting;

  /// What stopped its terminal, when a restart paused it (S233; design page
  /// 41, section 4), as the server words it: "WSL restarted"; null for any
  /// other pause, and for a resume.
  final String? why;
}

/// Where the agent came to run on what you picked (picker.md, *When a pick
/// applies*): at once while idle, at its turn's end while working, at its
/// resume while paused.
final class RunsOnChange extends ThreadItem {
  const RunsOnChange({
    required super.id,
    required super.at,
    super.runId,
    super.runAt,
    required this.runsOn,
  });

  final RunsOn runsOn;
}

/// Where a chat moved to another agent with your message (S650, A458;
/// other-agents.md, *A chat moves to another agent*): [from] wrote what's
/// above it, and [to] what's below, on [runsOn], none where it isn't known.
final class AgentSwitch extends ThreadItem {
  const AgentSwitch({
    required super.id,
    required super.at,
    super.runId,
    super.runAt,
    required this.from,
    required this.to,
    this.runsOn,
  });

  final AgentKind from;
  final AgentKind to;
  final RunsOn? runsOn;
}

/// Which agent wrote each of [items], a chat's thread in its order, by its
/// id (A458; other-agents.md, *A chat moves to another agent*: "Claude
/// wrote what's above it, and Codex what's below"): above a move's line,
/// the agent it moved from; below the last, [now], the chat's agent. A
/// message of yours is the agent's it went to, by the same rule; an id
/// [items] doesn't hold, [now]'s.
AgentKind Function(String id) writersOf(List<ThreadItem> items, AgentKind now) {
  final above = <String, AgentKind>{};
  AgentKind? writer;
  for (final item in items.reversed) {
    if (item is AgentSwitch) {
      writer = item.from;
    } else if (writer != null) {
      above[item.id] = writer;
    }
  }
  return (id) => above[id] ?? now;
}

/// A line of a chat's subscription, from the server's records (S204, S221;
/// subscriptions.md, *The switch, at the limit*, *Pin a subscription*):
/// with [ranOut], a usage limit that stopped its turn on [subscription],
/// which [window] ran out, none for a usage limit alone, and when it
/// [resetsAt], in place of the agent's own words of it; with [pinned],
/// where it was pinned to [subscription], or unpinned from it; with
/// [picked], where it was picked to move to [subscription] at its next
/// rest; with [waitsFor], what a usage limit's hold waited for as its rules
/// decided it, [subscription]'s [window], and when it [goesOnAt]; else
/// where its process came back on [subscription], on [runsOn] when known.
final class SubscriptionChange extends ThreadItem {
  const SubscriptionChange({
    required super.id,
    required super.at,
    super.runId,
    super.runAt,
    required this.ranOut,
    required this.subscription,
    this.window,
    this.resetsAt,
    this.runsOn,
    this.pinned,
    this.picked = false,
    this.by,
    this.waitsFor,
    this.goesOnAt,
    this.model,
    this.went,
    this.runsNextOn,
  });

  final bool ranOut;
  final String subscription;
  final UsageWindowKind? window;

  /// A limit's or a wait's, with a [window] of [UsageWindowKind.model]
  /// (S502): the model whose own week it is, by the name that week goes
  /// by, "its Fable week"; null for the others, and from a server before
  /// S502.
  final String? model;
  final DateTime? resetsAt;
  final RunsOn? runsOn;

  /// A pin's: true where the chat was pinned to [subscription], false
  /// where it was unpinned from it; null for every other line.
  final bool? pinned;

  /// Whether it is a pick's, where the chat was picked to move to
  /// [subscription] at its next rest.
  final bool picked;

  /// A pin's or a pick's: who chose it, `coordinator` for a member's
  /// coordinator; null for you.
  final String? by;

  /// A wait's: what the hold waited for, [subscription] its own for
  /// [LimitWait.itsReset], the one it moves to for [LimitWait.moveAt], and
  /// the one it runs on for [LimitWait.room], which names none; null for
  /// every other line.
  final LimitWait? waitsFor;

  /// A wait's: when it goes on, or moves; null for none known.
  final DateTime? goesOnAt;

  /// How [subscription] went from under the chat (S779); null for every
  /// other line.
  final SubscriptionWent? went;

  /// The subscription the chat runs on from its next launch, by its name,
  /// where [subscription] [went]; null while a usage limit holds the chat,
  /// whose own line says where it goes.
  final String? runsNextOn;
}

/// How a chat's subscription went (S779): you removed it, the chat's pin
/// going with it; or its agent refused its token after it was added.
enum SubscriptionWent { removed, refused }

/// Where the agent moved onto a newer Claude Code or Codex (S147; agents.md,
/// Onto a new Claude Code or Codex), Ruddr's line: what it runs from here,
/// [onto], as `Claude Code 2.1.330`; or, with [failure], why it couldn't
/// come back on it, paused on its session since.
final class NewVersion extends ThreadItem {
  const NewVersion({
    required super.id,
    required super.at,
    super.runId,
    super.runAt,
    required this.onto,
    this.failure,
  });

  final String onto;
  final String? failure;
}

/// Why a run of Ruddr's tries of a lost connection or capacity ended (S244;
/// [LostConnection.endedFor]); [unknown] for one a newer server tells.
enum LostConnectionEnd {
  back,
  paused,
  archived,
  fresh,
  ended,
  interrupted,
  usageLimit,
  login,
  failed,
  gaveUp,
  unknown,
}

/// A lost connection or capacity, Ruddr's one line where the turn stopped
/// (S244; agents.md, *Auto resume*, *In the chat, once*): one run of its
/// tries, in place of what each try drew, told again in place as each try
/// fails, and closed once one gets through.
final class LostConnection extends ThreadItem {
  const LostConnection({
    required super.id,
    required super.at,
    required this.cause,
    this.since,
    this.tries = 0,
    this.words,
    this.wordsAt,
    this.backAt,
    this.backOn,
    this.endedAt,
    this.endedFor,
  });

  /// Why its turn stopped, as its latest failure tells it: a lost
  /// connection or capacity.
  final InterruptionCause cause;

  /// When the turn stopped: the run's first failure.
  final DateTime? since;

  /// How many tries Ruddr made so far.
  final int tries;

  /// The agent's own words of the run's latest failure, its tip, and when
  /// it told them; null for none told.
  final String? words;
  final DateTime? wordsAt;

  /// Once a try got through: when it went in, and which try it was.
  final DateTime? backAt;
  final int? backOn;

  /// When the run ended, and why; null while Ruddr tries.
  final DateTime? endedAt;
  final LostConnectionEnd? endedFor;
}

/// What the agent's program says outside the conversation, such as a turn
/// cut short or a finished job, or the server says of the chat, such as that
/// its session waits to come in.
final class Notice extends ThreadItem {
  const Notice({
    required super.id,
    required super.at,
    super.runId,
    super.runAt,
    super.wholeAt,
    required this.text,
    this.live = false,
    this.callId,
    this.resume = false,
    this.goal,
    this.sendId,
  });

  final String text;

  /// The step of a goal's or a loop's it tells (S531; goals.md, *The
  /// thread tells each step*), which draws it with its own icon and words:
  /// a check not met, a goal's turn, a firing, a clear, a stop, met. Null
  /// for any other notice.
  final GoalLine? goal;

  /// Whether it is Ruddr's resume, "Continue where you stopped.", as the
  /// server labels it (S146; A165): the first line of the work it goes on
  /// with, in the turn it cut short (team/p29 A), with its own icon, itself
  /// never news.
  final bool resume;

  /// Whether only the live tail brings it, as it brings the server's lines
  /// (SPEC §12.3): no page holds it, so none can bring it back.
  final bool live;

  /// The id of the call that left running the job it says ended, as a
  /// finished job's notice names it (S69); null for another notice, or one
  /// that names none.
  final String? callId;

  /// The id the app sent the command with whose line it is, as a goal's clear
  /// by the strip's Clear (S534), so that it's told from the clear Codex
  /// writes itself; null for any other notice, and from a server before it.
  final String? sendId;
}

/// A transcript line too large to read.
final class TooLarge extends ThreadItem {
  const TooLarge({
    required super.id,
    required super.at,
    super.runId,
    super.runAt,
  });
}

/// The lines of a run the chat's model, or its fill, doesn't hold (A170;
/// chat.md, *A chat opens filled*): the run there holds its last four
/// lines, what it shows open, and this stands for the [count] lines
/// before them, from the run's first, [firstId]. It names them by their
/// run, [runId], and their places in it, [count] of them from its own,
/// [runAt] (A174). Its run counts them, and reads them as it shows them
/// all, from its [wholeAt], as a cut item reads its whole
/// ([runRestProvider]); the turns stand after them as [lead] says.
final class RunRest extends ThreadItem {
  const RunRest({
    required super.id,
    required super.at,
    required this.count,
    required this.firstId,
    super.wholeAt,
    super.runId,
    super.runAt,
    this.lead,
  });

  /// How many lines it stands for.
  final int count;

  /// The id of the first of them.
  final String firstId;

  /// Where the turns stand after them; null where the server can't tell.
  final PageLead? lead;

  /// Whether it stands for the place [at] of [run]: one of its run's in its
  /// range (A174).
  bool holds(String? run, int? at) => switch ((runId, runAt, run, at)) {
    (final own?, final from?, final run?, final at?) =>
      run == own && at >= from && at < from + count,
    _ => false,
  };

  /// Whether it stands for [line], a line of its run whose place falls in
  /// its range (A174): the one cover a rest has. A line with no place, as
  /// everything Ruddr adds to a chat is, it never stands for, nor another
  /// rest.
  bool covers(ThreadItem line) =>
      line is! RunRest && holds(line.runId, line.runAt);

  /// It, standing for only those of its places [free] keeps, each stretch
  /// of them one rest, in order: as it is when it keeps them all, and none
  /// when it keeps none (A174).
  List<RunRest> keeping(bool Function(int at) free) {
    final from = runAt;
    if (runId == null || from == null) return [this];
    final pieces = <RunRest>[];
    var start = -1;
    for (var at = from; at <= from + count; at++) {
      if (at < from + count && free(at)) {
        if (start < 0) start = at;
      } else if (start >= 0) {
        pieces.add(stretch(start, at));
        start = -1;
      }
    }
    return pieces;
  }

  /// It, standing for its places from [start] up to [end] alone (A174): as
  /// it is for all of them; else named for the place it starts at, but
  /// where that's its own.
  RunRest stretch(int start, int end) {
    final from = runAt ?? start;
    if (start == from && end == from + count) return this;
    return RunRest(
      id: start == from ? id : '$id@$start',
      at: at,
      count: end - start,
      firstId: start == from ? firstId : '',
      wholeAt: wholeAt,
      runId: runId,
      runAt: start,
      lead: lead,
    );
  }
}

/// A message another agent sent this one through hc, such as a member's
/// report (shell.md, *Messages from other agents*): never yours.
final class FromAgent extends ThreadItem {
  const FromAgent({
    required super.id,
    required super.at,
    super.wholeAt,
    super.runId,
    super.runAt,
    required this.text,
    required this.terminal,
    this.name,
    this.chat,
    this.held = false,
    this.encrypted = false,
  });

  /// Whether the server keeps it until its chat's agent is up, as yours is
  /// ([YourMessage.held]): it goes, and its line comes where that agent took
  /// it.
  final bool held;

  /// Whether its agent's program keeps what it says encrypted, as Codex does
  /// what it asks a subagent (A766): its [text] is empty, and its line says so.
  final bool encrypted;

  /// The whole message.
  final String text;

  /// The hc terminal that sent it, such as t7.
  final String terminal;

  /// That terminal's hc name, when it has one.
  final String? name;

  /// The chat whose agent sent it, when the app started that agent.
  final ChatId? chat;
}

/// What the agent did through the agents' CLI (SPEC §20; the shell page's
/// team state), drawn as one information line in place of its tool call: a
/// member it started, a message it sent one of its team, or a worktree it
/// made.
final class TeamCall extends ThreadItem {
  const TeamCall({
    required super.id,
    required super.at,
    super.runId,
    super.runAt,
    super.wholeAt,
    required this.kind,
    required this.text,
    this.callId,
    this.toName,
    this.toChat,
    this.refusal,
    this.path,
  });

  final TeamCallKind kind;

  /// The id of its tool call, which its result names.
  final String? callId;

  /// The task a start pipes in, the message a send does, or the branch of a
  /// worktree.
  final String text;

  /// The member it names, as the call typed it: `coordinator` for a member's
  /// coordinator.
  final String? toName;

  /// The chat of the member it started or reached, once the server can tell.
  final ChatId? toChat;

  /// What the agents' CLI printed as it didn't do it, such as `refused: no
  /// role designer` or `not sent: …`; null while it did, or hasn't said.
  final String? refusal;

  /// Where the worktree it made is, as the agents' CLI printed it; null for
  /// another call, or until the CLI says.
  final String? path;

  /// It with what the agents' CLI answered it: whether it refused it, and
  /// where a worktree it made is.
  TeamCall answered({String? refusal, String? path}) => TeamCall(
    id: id,
    at: at,
    wholeAt: wholeAt,
    runId: runId,
    runAt: runAt,
    kind: kind,
    text: text,
    callId: callId,
    toName: toName,
    toChat: toChat,
    refusal: this.refusal ?? refusal,
    path: this.path ?? (kind == TeamCallKind.worktree ? path : null),
  );

  /// Why the agents' CLI didn't do it, after what it printed first.
  String? get reason => switch (refusal) {
    final refusal? => switch (refusal.indexOf(': ')) {
      final colon when colon >= 0 => refusal.substring(colon + 2).trim(),
      _ => refusal,
    },
    null => null,
  };
}

/// What a call's result answered it with: that it ended, by coming at all;
/// for a call of the agents' CLI, what refused it and where the worktree is
/// that it made, as the result printed them; and the subagent it started, or
/// wrote to, where the result alone names it (A766).
typedef CliAnswer = ({String? refusal, String? path, CallRun? ran});

/// [item] with what its call's result answered it, if [answers] has that
/// call, by its id: a call that ran has ended, and opens the subagent's run its
/// answer names, and a team line takes what the agents' CLI said. Else [item]
/// itself, as when it has that answer already.
ThreadItem answeredBy(ThreadItem item, Map<String, CliAnswer> answers) {
  switch (item) {
    case ToolCall(:final callId?) when answers.containsKey(callId):
      return item.answered(ran: answers[callId]!.ran);
    case TeamCall(:final callId):
      final answer = answers[callId];
      if (answer == null) return item;
      final told = item.answered(refusal: answer.refusal, path: answer.path);
      return told.refusal == item.refusal && told.path == item.path
          ? item
          : told;
    default:
      return item;
  }
}

/// What an agent's call of the agents' CLI does.
enum TeamCallKind {
  /// It starts a member: `ruddr agent start`.
  started,

  /// It sends a member, or a member's coordinator, a message: `ruddr agent
  /// send`.
  sent,

  /// It makes a worktree beside the repository: `ruddr worktree add`.
  worktree,

  /// It starts a member fresh, in a new session: `ruddr agent fresh`
  /// (S178), its line in the coordinator's chat where the member's own
  /// chat shows where it started fresh.
  fresh,
}

/// An artifact the agent published: its title, and its address, which its
/// line opens (decisions.md, *Any page by its address*).
final class Artifact extends ThreadItem {
  const Artifact({
    required super.id,
    required super.at,
    super.runId,
    super.runAt,
    required this.title,
    this.url,
  });

  final String title;

  /// Its address on the web; null for one the server sent without one.
  final Uri? url;
}

/// An Allow? the agent waits on, drawn as its card at the end of the thread.
/// The transcript doesn't hold it: the window draws it from the chat's
/// approvals, live only, and once it went, its [ApprovalLine] takes its
/// place (motion.md, *Cards*).
final class Asked extends ThreadItem {
  Asked(this.approval)
    : super(id: 'ask:${approval.id}', at: approval.requestedAt);

  final Approval approval;
}

/// An Allow? that went, from the server's records (S31): the line that takes
/// its card's place, saying what became of it. It stands at the time the
/// server first listed the Allow? pending, under the call it asked about
/// (SPEC §10), so that it stays where its card was whenever the chat opens.
final class ApprovalLine extends ThreadItem {
  const ApprovalLine({
    required super.id,
    required super.at,
    super.runId,
    super.runAt,
    required this.approval,
    required this.end,
  });

  /// The Allow? as its card showed it.
  final Approval approval;

  final ApprovalEnd end;
}

/// A stop of the agent, drawn as its card while it lasts, the window's own,
/// as [Asked] is, and then as its information line, which the server keeps
/// (S747): [kept], under the card's id, it takes the card's place where the
/// stop began.
final class Stopped extends ThreadItem {
  const Stopped({
    required super.id,
    required super.at,
    super.runId,
    super.runAt,
    required this.stop,
    this.agent,
    this.kept = false,
    this.screen,
    this.forward,
    this.went = false,
    this.interruption,
    this.startLimit,
  });

  /// The id of a stop that began [at], which its card and the server's line
  /// of it share.
  static String idOf(DateTime at) => 'stop:${at.millisecondsSinceEpoch}';

  final AgentStop stop;

  /// The agent that stopped, whose name its line says, whatever its chat
  /// runs since (S650); null for its chat's own.
  final AgentKind? agent;

  /// Whether it's the server's line of it, which the thread's pages hold;
  /// false for the window's own.
  final bool kept;

  /// What the agent's screen showed.
  final String? screen;

  /// Why a member's stop reaches you, while it lasts ([Chat.stopForward]).
  final String? forward;

  /// Whether the agent runs again, whoever restarted it.
  final bool went;

  /// The interruption Ruddr gave up on, for [AgentStop.interrupted] (S146),
  /// which its card and its line word it by.
  final Interruption? interruption;

  /// How long its start was given, for [AgentStop.noStatus]
  /// ([Chat.startLimit]; S677), which its card and its line word it by.
  final Duration? startLimit;
}

/// A decision its agent opened in this chat, at its open time, from the
/// server's records: its card, which the window keeps current from the
/// decision itself (the decisions page's *From the card*, and *Thread and
/// patch*, How it behaves 3).
final class DecisionCard extends ThreadItem {
  const DecisionCard({
    required super.id,
    required super.at,
    super.runId,
    super.runAt,
    required this.decision,
  });

  final DecisionId decision;
}

/// A line for one of your notes or answers on this chat's decision, or for
/// one of its patches, at its time, from the decision's thread: never a copy
/// of the talk (the decisions page's *Thread and patch*, How it behaves 5).
final class DecisionLine extends ThreadItem {
  const DecisionLine({
    required super.id,
    required super.at,
    super.runId,
    super.runAt,
    required this.decision,
    required this.entry,
  });

  final DecisionId decision;

  /// The note, the answer or the patch it stands for.
  final DecisionEntry entry;

  /// Whether it stands for words of yours, a note or an answer. Typed in
  /// after the agent's words, it starts a turn you didn't start, as a
  /// member's mail does ([entriesOf]).
  bool get yours =>
      entry.kind == DecisionEntryKind.note ||
      entry.kind == DecisionEntryKind.answer;
}

/// A page its agent put on this chat (decisions.md, *A page in the app*), at
/// the time it did, from the server's records: its card, which the window
/// keeps current from the page itself.
final class PageCard extends ThreadItem {
  const PageCard({
    required super.id,
    required super.at,
    super.runId,
    super.runAt,
    required this.page,
  });

  final PageId page;
}

/// An issue of its project's you gave this chat by Start, at the time you
/// pressed it, from the server's records (A688): its card, for as long as the
/// chat has the issue.
final class IssueCard extends ThreadItem {
  const IssueCard({
    required super.id,
    required super.at,
    super.runId,
    super.runAt,
    required this.project,
    required this.repository,
    required this.number,
    required this.title,
  });

  final ProjectId project;

  /// The repository it's an issue of, as `owner/name` in lower case.
  final String repository;

  final int number;

  /// Its title as you pressed Start.
  final String title;
}

/// A line for one of your notes on this chat's page, for your words in one
/// of them, or for a version its agent published, at its time, from the
/// page's thread (pages.md, *S52's rule* 8): never a copy of the talk, which
/// the note's thread holds.
final class PageLine extends ThreadItem {
  const PageLine({
    required super.id,
    required super.at,
    super.runId,
    super.runAt,
    required this.page,
    required this.entry,
  });

  final PageId page;

  /// The note, the words in one, or the version it stands for.
  final PageEntry entry;

  /// Whether it stands for words of yours. Typed in after the agent's
  /// words, it starts a turn you didn't start, as a decision's note does
  /// ([entriesOf]).
  bool get yours => entry.yours;
}

/// A thread of this chat (threads.md, *The chat shows its line alone*), at
/// the time of the message it started from, else when it was started,
/// from the server's records (S94): its line, which the window keeps
/// current from the thread itself, under that message, or under who
/// started it.
final class ThreadLine extends ThreadItem {
  const ThreadLine({
    required super.id,
    required super.at,
    super.runId,
    super.runAt,
    required this.thread,
  });

  final ChatThreadId thread;
}

/// A change the agent made to its chat's state through the agents' CLI
/// (quiet.md, *Only your words and the agent's replies to them are
/// bubbles*), drawn as one information line in place of its tool call:
/// Updated, the block and the line it gave it, or Dropped, the block and
/// its last line.
final class StateChange extends ThreadItem {
  const StateChange({
    required super.id,
    required super.at,
    super.runId,
    super.runAt,
    required this.block,
    this.line,
    this.dropped = false,
  });

  /// The block's id, as `s24`, or `now`, the headline's.
  final String block;

  /// The line it gave the block; null for a blank one.
  final String? line;

  /// Whether it dropped the block, rather than updating it.
  final bool dropped;
}

/// A change of your housekeeping the agent made on your ask (SPEC §20,
/// *Your housekeeping, when you ask*; design page 46, house a), from the
/// server's records of what it changed (S358), drawn as one information
/// line of its run, as a team line or a change to the chat's state is.
final class HouseChange extends ThreadItem {
  const HouseChange({
    required super.id,
    required super.at,
    super.runId,
    super.runAt,
    required this.kind,
    required this.text,
    this.toName,
    this.toChat,
  });

  final HouseKind kind;

  /// The chat's or the project's name, as the app showed it just before the
  /// change; a made project's folder. Null for the chat's own.
  final String? toName;

  /// The chat it changed, the chat's own included.
  final ChatId? toChat;

  /// A chat's or a project's new name, a made project's name, empty for
  /// its folder's; a project's colour, `#rrggbb`; a note's title; empty for
  /// an archive or a delete.
  final String text;
}

/// A chat's routine set, changed, turned off or on, or deleted (S682;
/// routines.md, *Setting one*), from the server's records: its [name] and
/// when it runs, [runs], in Ruddr's words, their days and [times] apart as a
/// routine has them ([Routine.times]), and whether you did it, [yours],
/// by its switch or Delete, rather than the chat's agent. It stands alone,
/// behind the clock, and a click on it opens the routine.
final class RoutineLine extends ThreadItem {
  const RoutineLine({
    required super.id,
    required super.at,
    super.runId,
    super.runAt,
    required this.step,
    required this.name,
    this.runs = '',
    this.times,
    this.yours = false,
  });

  final RoutineStep step;
  final String name;
  final String runs;
  final RoutineTimes? times;
  final bool yours;
}

/// A run of a chat's routine [name], which opens its turn (S682;
/// routines.md, *A run*): the agent was given its instructions at [at],
/// never as your message. [dueAt] is when it was due, where that's another
/// moment, as for a run its PC was off for. A click on it opens the
/// routine.
final class RoutineRun extends ThreadItem {
  const RoutineRun({
    required super.id,
    required super.at,
    super.runId,
    super.runAt,
    required this.name,
    this.dueAt,
  });

  final String name;
  final DateTime? dueAt;
}

/// An ask of yours that went in with the words its box came with (S900;
/// github.md, *Ask an agent*): a review, one of its checks or an issue you
/// gave the chat's agent. You wrote none of it, so it draws nothing; it opens
/// a turn of yours, as a message of yours does.
final class YourAsk extends ThreadItem {
  const YourAsk({required super.id, required super.at});
}

/// The agent's lone `·`, by which it says that it has nothing for you (S966;
/// quiet.md, The lone `·`). It draws nothing and never ends a run, but it ends
/// its turn, as the agent's words do: what comes next may start another.
final class QuietEnd extends ThreadItem {
  const QuietEnd({required super.id, required super.at});
}

/// What went into the agent with no line of its own in the chat (S966; quiet.md,
/// *Whose turn it is*): what Ruddr typed by itself, as a unit's step, or a note or
/// an answer of yours that a page or a decision holds; or the end of a job whose
/// agent draws none. It draws nothing and never ends a run, but it may start a
/// turn, one you didn't, as a member's mail does.
final class QuietStart extends ThreadItem {
  const QuietStart({required super.id, required super.at});
}

/// What an agent changed on your ask (SPEC §20): the app's own Rename,
/// Archive and Delete of a chat, and New project, a project's Rename…,
/// Colour… and a note on it.
enum HouseKind {
  /// `ruddr chat rename`.
  renamedChat,

  /// `ruddr chat archive`.
  archivedChat,

  /// `ruddr chat delete`.
  deletedChat,

  /// `ruddr project new`.
  madeProject,

  /// `ruddr project rename`.
  renamedProject,

  /// `ruddr project colour`.
  recolouredProject,

  /// `ruddr project archive`.
  archivedProject,

  /// `ruddr project reopen`.
  reopenedProject,

  /// `ruddr project delete`.
  deletedProject,

  /// `ruddr project note`.
  wroteNote,
}

/// What a chat's thread gains and loses at once (SPEC §12.4).
@immutable
class ThreadChange {
  const ThreadChange({
    this.items = const [],
    this.answers = const {},
    this.gone = const [],
    this.pulled = const [],
    this.resync = false,
    this.reread = false,
    this.start = false,
    this.lines = const [],
    this.expiry,
    this.draft,
    this.map,
    this.dropped = false,
    this.threaded = const {},
  });

  /// Whether the stream dropped, and opens again: nothing comes until its
  /// next start or `resync` (L100).
  final bool dropped;

  /// Each new item, and each item that changed, oldest first.
  final List<ThreadItem> items;

  /// Those of the chat's threads, each oldest first, by its thread (S94):
  /// your messages tagged with one, the turns they started, and its
  /// agent's replies there, which the chat leaves out and the thread
  /// holds.
  final Map<ChatThreadId, List<ThreadItem>> threaded;

  /// The lines of the chat's Allow?s that went, its newest 200, oldest
  /// first, as the stream's start brings them (S31): each takes its place by
  /// its time among what the thread holds, so that one that went while the
  /// window couldn't hear comes back where its card was.
  final List<ApprovalLine> lines;

  /// What the change's results answered their calls with, by the call's id:
  /// each of those calls takes its answer, the thread's and those that come
  /// later.
  final Map<String, CliAnswer> answers;

  /// The ids of the items that went: queued messages the agent took.
  final List<String> gone;

  /// Those of [gone] pulled back into the agent's input to edit, by Up in
  /// the window or in the TUI (S57): no message of theirs comes to take
  /// their places, so they leave at once.
  final List<String> pulled;

  /// Whether [items] are every message queued now, as the `resync` after a
  /// dropped connection holds them: one queued before that isn't among them
  /// went while the window couldn't hear.
  final bool resync;

  /// Whether the thread reads its newest page again, as after a dropped
  /// connection, or once the agent's transcript changed.
  final bool reread;

  /// Whether it is the stream's start, as the thread opens: what the chat
  /// holds then, every message queued, the lines of its Allow?s that went,
  /// the history's expiry and a draft. None of it is news, so it takes its
  /// place at once, whether it comes before the newest page or after it
  /// (A63); what comes after it opens in.
  final bool start;

  /// When Claude starts deleting the chat's history, as the stream's start
  /// says it, and again each time it moves; null when this change doesn't
  /// say.
  final HistoryExpiry? expiry;

  /// What you're writing in the chat, as the server keeps it: in the
  /// stream's start, and again each time a device writes it or a send of
  /// yours clears it; null when this change doesn't say.
  final ChatDraft? draft;

  /// What changed in the chat's map (S119), as the chat grows; null when
  /// this change doesn't say.
  final ChatMapChange? map;
}

/// When Claude starts deleting a chat's history (SPEC §9.1): the soonest day
/// it deletes one of its transcripts, the file's last write plus
/// `cleanupPeriodDays`.
@immutable
class HistoryExpiry {
  const HistoryExpiry(this.at);

  /// That day, or null when Claude deletes none of it, as for a Codex chat.
  final DateTime? at;

  @override
  bool operator ==(Object other) => other is HistoryExpiry && other.at == at;

  @override
  int get hashCode => at.hashCode;
}

/// A page of a chat's thread (SPEC §9.2).
@immutable
class ThreadPage {
  const ThreadPage({
    required this.items,
    this.before,
    this.answers = const {},
    this.lead,
  });

  /// Its items, the oldest first.
  final List<ThreadItem> items;

  /// Where the page before it ends, or null at the chat's start.
  final String? before;

  /// What its results answered their calls with, by the call's id. Its own
  /// calls have theirs already; a call on a page before it, or one the
  /// stream brought, takes its answer from here.
  final Map<String, CliAnswer> answers;

  /// Where the turns stand as it begins, as the server read them from the
  /// lines before it (S74). Null where it can't tell, as when that lies
  /// further back than a page scans, and from a server before S74, which
  /// tells none: the thread then waits for a turn's start it can tell (K2,
  /// [entriesOf]).
  final PageLead? lead;
}

/// Where the turns stand as a page of a chat's thread begins, in
/// [entriesOf]'s own terms, as the server reads them from the lines before
/// the page (S74).
@immutable
class PageLead {
  const PageLead({
    required this.yours,
    required this.turnEnded,
    this.yourCalls = const {},
  });

  /// Whether the turn the page's first items are in is yours.
  final bool yours;

  /// Whether the agent's words come last before the page, past what changes
  /// nothing, so that a mail, a notice, or a note or answer of yours first
  /// on it starts a turn.
  final bool turnEnded;

  /// The ids of the calls made in turns of yours, before the page, that its
  /// notices name: a finished job's notice whose call is one of them starts
  /// a turn of yours.
  final Set<String> yourCalls;
}

/// What the thread draws as one piece: a bubble, a run of information lines,
/// or a line that stands alone.
@immutable
sealed class ThreadEntry {
  const ThreadEntry();

  /// Its first item's id.
  String get id => items.first.id;

  /// Its items, the oldest first.
  List<ThreadItem> get items;

  /// The same as another of its kind that holds the same items, so that a
  /// piece whose items stand as they did is drawn as it was (A524).
  @override
  bool operator ==(Object other) =>
      other is ThreadEntry &&
      other.runtimeType == runtimeType &&
      listEquals(other.items, items);

  @override
  int get hashCode => Object.hash(runtimeType, Object.hashAll(items));
}

/// One message: yours, or the agent's blocks of one message in a turn of
/// yours, or to you in another ([AgentMessage.toYou]).
final class Bubble extends ThreadEntry {
  const Bubble(this.blocks);

  final List<ThreadItem> blocks;

  bool get yours => blocks.first is YourMessage;

  /// Whether it is a message of yours that waits for the agent to take it,
  /// or waited until that agent ended ([YourMessage.notSent]).
  bool get queued => switch (blocks.first) {
    YourMessage(:final queued) => queued,
    _ => false,
  };

  /// Whether it's an ask of yours, queued from a review's or an issue's sheet
  /// ([YourMessage.fromAsk]).
  bool get fromAsk => switch (blocks.first) {
    YourMessage(:final fromAsk) => fromAsk,
    _ => false,
  };

  /// The message of yours it is when the server keeps it until an agent is
  /// up (SPEC §21).
  YourMessage? get held => switch (blocks.first) {
    final YourMessage message when message.held => message,
    _ => null,
  };

  /// Where it stands when it is a message of yours on its way from this
  /// window.
  Sending? get sending => switch (blocks.first) {
    YourMessage(:final sending) => sending,
    _ => null,
  };

  /// Whether it waits at the thread's foot, under the line of what the agent
  /// does now: a message of yours the agent hasn't taken, or one on its way
  /// behind them.
  bool get waits => switch (blocks.first) {
    YourMessage(:final waiting, :final sending) =>
      waiting || (sending?.behind ?? false),
    _ => false,
  };

  @override
  List<ThreadItem> get items => blocks;
}

/// Information lines one after another: the agent's calls, its thinking,
/// its program's notices, what other agents send it and what it does with
/// its team (shell.md, *Information lines pass by*), the lines for your
/// notes and answers on a decision and for its patches, and the words it
/// writes in a turn you didn't start, but those to you ([AgentMessage.toYou];
/// quiet.md, *Only your words and the agent's replies to them are bubbles*).
/// A compaction among them is a step like any other (chat.md, *A compaction is
/// a step of its run*), and one at rest, with no run beside it, a run of one.
final class Run extends ThreadEntry {
  const Run(this.lines);

  final List<ThreadItem> lines;

  /// How many lines it has, a rest among them as many as it stands for
  /// (A170).
  int get count => lines.fold(
    0,
    (count, line) => count + (line is RunRest ? line.count : 1),
  );

  /// The line it rests in, folded: its last that is no compaction, while it has
  /// one.
  ThreadItem get lead =>
      lines.lastWhere((line) => line is! Compaction, orElse: () => lines.last);

  @override
  List<ThreadItem> get items => lines;
}

/// An agent's pause or resume, which stands alone.
final class PauseLine extends ThreadEntry {
  const PauseLine(this.item);

  final Pause item;

  @override
  List<ThreadItem> get items => [item];
}

/// Where a pick came to apply, standing alone, as a pause's line does.
final class RunsOnLine extends ThreadEntry {
  const RunsOnLine(this.item);

  final RunsOnChange item;

  @override
  List<ThreadItem> get items => [item];
}

/// What the machine's disk cost the chat, standing alone (A536).
final class DiskOutageLine extends ThreadEntry {
  const DiskOutageLine(this.item);

  final DiskOutage item;

  @override
  List<ThreadItem> get items => [item];
}

/// Where the chat moved to another agent, standing alone, as a pick's line
/// does (A458): it parts what each agent wrote.
final class AgentSwitchLine extends ThreadEntry {
  const AgentSwitchLine(this.item);

  final AgentSwitch item;

  @override
  List<ThreadItem> get items => [item];
}

/// A line of a chat's subscription (S204, S221), alone: a limit, a switch,
/// a pin, a pick or a wait.
final class SwitchLine extends ThreadEntry {
  const SwitchLine(this.item);

  final SubscriptionChange item;

  @override
  List<ThreadItem> get items => [item];
}

/// A routine's line, standing alone, so that it never folds out of sight
/// (S682): one of its steps, or a run of it, which opens a turn.
final class RoutinePiece extends ThreadEntry {
  const RoutinePiece(this.item);

  /// A [RoutineLine] or a [RoutineRun].
  final ThreadItem item;

  @override
  List<ThreadItem> get items => [item];
}

/// Where the agent moved onto a newer version, standing alone, as a pick's
/// line does (S147).
final class NewVersionLine extends ThreadEntry {
  const NewVersionLine(this.item);

  final NewVersion item;

  @override
  List<ThreadItem> get items => [item];
}

/// A lost connection's line, standing alone where the turn stopped, as a
/// pick's line does (S244).
final class LostConnectionPiece extends ThreadEntry {
  const LostConnectionPiece(this.item);

  final LostConnection item;

  @override
  List<ThreadItem> get items => [item];
}

/// A decision's card, which stands alone, as an Allow?'s does, and never
/// folds into a run (quiet.md, *A check is a decision whose one answer is
/// Done*: it sits where it was raised), settled or not (decisions.md, *The
/// agent settles*).
final class DecisionCardPiece extends ThreadEntry {
  const DecisionCardPiece(this.item);

  final DecisionCard item;

  @override
  List<ThreadItem> get items => [item];
}

/// A thread's line, which stands alone under what started it, as a
/// page's card does (threads.md, *The chat shows its line alone*).
final class ThreadLinePiece extends ThreadEntry {
  const ThreadLinePiece(this.item);

  final ThreadLine item;

  @override
  List<ThreadItem> get items => [item];
}

/// A page's card, which stands alone, as a decision's does.
final class PageCardPiece extends ThreadEntry {
  const PageCardPiece(this.item);

  final PageCard item;

  @override
  List<ThreadItem> get items => [item];
}

/// An issue's card, which stands alone, as a page's does.
final class IssueCardPiece extends ThreadEntry {
  const IssueCardPiece(this.item);

  final IssueCard item;

  @override
  List<ThreadItem> get items => [item];
}

/// An Allow? or a stop of the agent: a card, then a line of its own, which
/// for an Allow? is its [ApprovalLine].
final class Attention extends ThreadEntry {
  const Attention(this.item);

  /// An [Asked], an [ApprovalLine] or a [Stopped].
  final ThreadItem item;

  @override
  List<ThreadItem> get items => [item];
}

/// What names a chat's live line while its agent works on a turn, as the
/// server's one machine decides it from the agent's lines in order, live,
/// after a restart and from any page alike (S336; chat.md, *One machine
/// decides it*, 3): its words ([StepWords]), the call it runs or ran last
/// ([StepCall]), the command a poll waits on ([StepWaits]), or, before its
/// first step since it went to work, Thinking ([StepThinking]) or Working
/// ([StepWorking]); and the side thread whose turn it is, [thread], null
/// for the chat's own (S94), whose view draws the line (rule 6).
@immutable
sealed class LiveStep {
  const LiveStep({this.thread, this.since});

  final ChatThreadId? thread;

  /// Since when its agent is on it (S699), which Pause all's sheet counts
  /// from; null from a server before it.
  final DateTime? since;
}

/// Its agent's words for what it does now: its newest progress note, as
/// Codex labels them, or what it reports to hc, as Claude does.
final class StepWords extends LiveStep {
  const StepWords(this.text, {super.thread, super.since});

  final String text;

  @override
  bool operator ==(Object other) =>
      other is StepWords &&
      other.text == text &&
      other.thread == thread &&
      other.since == since;

  @override
  int get hashCode => Object.hash(text, thread, since);
}

/// The call it runs, or ran last, until its next step, as the thread draws
/// it, with no output: a [ToolCall], or the line drawn in place of its call
/// of the agents' CLI, a [StateChange] or a [TeamCall] (quiet.md).
final class StepCall extends LiveStep {
  const StepCall(this.item, {this.run, super.thread, super.since});

  final ThreadItem item;

  /// The subagent it started, by its id among what its agent runs beside its
  /// turn ([Chat.background]); null for a call of none, for one whose subagent
  /// doesn't work, and from a server that doesn't tell it.
  final String? run;

  @override
  bool operator ==(Object other) =>
      other is StepCall &&
      other.item == item &&
      other.run == run &&
      other.thread == thread &&
      other.since == since;

  @override
  int get hashCode => Object.hash(item, run, thread, since);
}

/// A poll of a command it left running: that command, as the call that
/// left it running names it (S58), and marks it, code or words ([code];
/// S426).
final class StepWaits extends LiveStep {
  const StepWaits(
    this.command, {
    this.code,
    this.run,
    super.thread,
    super.since,
  });

  final String command;

  /// Which of what its agent runs beside its turn that command is, by its id
  /// ([Chat.background]), so that its line isn't said twice
  /// ([Chat.besideStep]); null from a server that doesn't tell it.
  final String? run;

  /// Whether [command] is code, as its call's adapter marks its words
  /// ([ToolCall.summaryCode]); null from a server before S426.
  final bool? code;

  @override
  bool operator ==(Object other) =>
      other is StepWaits &&
      other.command == command &&
      other.code == code &&
      other.run == run &&
      other.thread == thread &&
      other.since == since;

  @override
  int get hashCode => Object.hash(command, code, run, thread, since);
}

/// Thinking, before its first step since it went to work.
final class StepThinking extends LiveStep {
  const StepThinking({super.thread, super.since});

  @override
  bool operator ==(Object other) =>
      other is StepThinking && other.thread == thread && other.since == since;

  @override
  int get hashCode => Object.hash(StepThinking, thread, since);
}

/// Working, before its first step since it went to work, or once it gave
/// its answer.
final class StepWorking extends LiveStep {
  const StepWorking({super.thread, super.since});

  @override
  bool operator ==(Object other) =>
      other is StepWorking && other.thread == thread && other.since == since;

  @override
  int get hashCode => Object.hash(StepWorking, thread, since);
}

/// Where the thread's line of what the agent does now stands, which ends the
/// thread while it works, above what you queued (chat.md, *Thinking*): a line
/// of no item of its own. What it says is the line's own to read ([LiveSays];
/// A524), so that a step moves no piece of the thread.
final class NowLine extends ThreadEntry {
  const NowLine();

  @override
  String get id => 'now';

  @override
  List<ThreadItem> get items => const [];
}

/// What a thread's line of what the agent does now says ([liveSaysOf]):
/// Thinking while the agent's latest step is a thinking, or the call it runs,
/// or ran last, until its next step (chat.md, *Its next step*).
@immutable
class LiveSays {
  const LiveSays({
    this.thinking = false,
    this.call,
    this.waitsOn,
    this.waitsOnCode,
    this.words,
  });

  /// It says nothing, as once its agent rests.
  static const nothing = LiveSays();

  /// Whether the agent thinks now.
  final bool thinking;

  /// The agent's own words for what it does now: its step's ([StepWords]),
  /// or, from a server that sends no step, the chat's row's, as hc has them
  /// from the agent ([Chat.status]).
  final String? words;

  /// The agent's latest step, a call, once the thread has it: running, or
  /// ended since the agent went to work, as a call's end changes nothing
  /// (chat.md, *Its next step*, 3; S321); or the line drawn in place of its
  /// call of the agents' CLI, a [StateChange] or a [TeamCall] (quiet.md).
  /// The line draws it as its run would, but for its tool's name and its
  /// glyph.
  final ThreadItem? call;

  /// The command the agent's poll waits on (S58; [ToolCall.polls]), as the
  /// chat's row names it, while its latest call is a poll, which is no step
  /// of its own (S321).
  final String? waitsOn;

  /// Whether [waitsOn] is code, as its call's adapter marks its words
  /// (S426); null from a server before it.
  final bool? waitsOnCode;

  /// What it goes on saying as it folds away: its words, but none of a call
  /// it named, which has joined its run, or which the line opening in under a
  /// message you queued names now.
  LiveSays get leaving => LiveSays(thinking: thinking, words: words);

  @override
  bool operator ==(Object other) =>
      other is LiveSays &&
      other.thinking == thinking &&
      other.words == words &&
      other.call == call &&
      other.waitsOn == waitsOn &&
      other.waitsOnCode == waitsOnCode;

  @override
  int get hashCode => Object.hash(thinking, words, call, waitsOn, waitsOnCode);
}

/// What the line of what the agent does now says in a [thread], its items the
/// oldest first, while its agent works on a turn now, nothing underway: its
/// latest step from the whole thread, what waits below what's drawn too, its
/// calls counted since it went to work, [since], and a poll naming the
/// command it waits on as the chat's row names it, [command] (S321), code as
/// its adapter marks it, [commandCode] (S426), else words; its words the
/// row's, [status].
///
/// Never the agent's state: only the thread tells what it runs within its
/// turn, so that the line names a call once, in one form, and never one that
/// ended, nor one its run shows, such as Codex's whose line went as its
/// execution came.
///
/// With the [step] the server's one machine decides (S336; chat.md, *One
/// machine decides it*), it says that step alone, read from no item, nor
/// [status], [command] or [since]: the step of the thread whose view it is,
/// the chat's when [sideThread] is null, a side thread's own in that thread's
/// view, and Working while the turn is another thread's (rule 6). No step,
/// from a server before S336, or one whose kind the app doesn't know, leaves
/// it to the items, as above (rule 3; startup.md, *The wire only grows*).
LiveSays liveSaysOf(
  List<ThreadItem> thread, {
  LiveStep? step,
  ChatThreadId? sideThread,
  DateTime? since,
  String? command,
  bool? commandCode,
  String? status,
}) {
  if (step != null) {
    return switch (step) {
      _ when step.thread != sideThread => LiveSays.nothing,
      StepThinking() => const LiveSays(thinking: true),
      StepCall(:final item) => LiveSays(call: item),
      StepWaits(:final command, :final code) => LiveSays(
        waitsOn: command,
        waitsOnCode: code,
      ),
      StepWords(:final text) => LiveSays(words: text),
      StepWorking() => LiveSays.nothing,
    };
  }
  // The agent's latest step at the foot of the thread, a poll or a late
  // record no step of its own (S321): the call the line names, running, or
  // ended since the agent went to work, until its next step (chat.md, *Its
  // next step*, 3), or the line drawn in place of its call of the agents'
  // CLI, a change to its chat's state or a call of its team (quiet.md).
  // Before its first since then, the line says Working.
  final foot = thread.reversed.where((item) => !_waitsAtFoot(item));
  final now = switch (foot.where((item) => !_noStep(item)).firstOrNull) {
    final ToolCall call when call.running => call,
    final ThreadItem step
        when (step is ToolCall || step is StateChange || step is TeamCall) &&
            (since == null || !step.at.isBefore(since)) =>
      step,
    _ => null,
  };
  // While a poll of a command it left running is its latest call, among
  // what is no step since its latest step, the line names that command:
  // the one the poll names, else the chat's row's, the newest it left
  // running (S58), [command], as when the call that left it running came
  // before the server read the transcript, as after a restart.
  final (waitsOn, waitsOnCode) = switch (foot
      .takeWhile(_noStep)
      .whereType<ToolCall>()
      .where((call) => call.polls)
      .firstOrNull) {
    ToolCall(waitsOn: final waits?, :final waitsOnCode) => (waits, waitsOnCode),
    _? => (command, commandCode),
    null => (null, null),
  };
  return LiveSays(
    // Its latest step, with only your queued messages, those the server
    // keeps and those on their way, after it.
    thinking:
        thread.reversed
                .where(
                  (item) =>
                      !_noStep(item) &&
                      (item is! YourMessage ||
                          (!item.queued && item.sending == null)),
                )
                .firstOrNull
            is Thinking,
    call: now,
    waitsOn: waitsOn,
    waitsOnCode: waitsOnCode,
    words: status,
  );
}

/// Whether the step [items]' line at [index] tells of a goal is said by the one
/// beside it already (S534): Codex writes a turn of its own as your goal is set
/// or resumed, and a clear of the goal before as you set another. One you asked
/// for by the strip's Clear carries its send's id, and has its line whatever
/// you set after it, and however soon. One typed in Codex's own terminal
/// carries none, as Codex's own does, which comes 18 to 30 ms before your goal
/// as recorded: within [_sameMoment] of it, it's Codex's.
bool _goalStepSaid(List<ThreadItem> items, int index) {
  final step = switch (items[index]) {
    Notice(goal: GoalLine(loop: false, :final step)) => step,
    _ => null,
  };
  return switch (step) {
    GoalStep.goalTurn when index > 0 => switch (items[index - 1]) {
      YourMessage(goal: GoalLine(loop: false)) ||
      Notice(goal: GoalLine(step: GoalStep.resumed)) => true,
      _ => false,
    },
    GoalStep.cleared when index + 1 < items.length => switch ((
      items[index],
      items[index + 1],
    )) {
      (
        Notice(sendId: null, at: final cleared),
        YourMessage(goal: GoalLine(loop: false), at: final set),
      ) =>
        set.difference(cleared) < _sameMoment,
      _ => false,
    },
    _ => false,
  };
}

/// How soon after the clear Codex writes itself your goal comes (S534;
/// [_goalStepSaid]): sooner than anyone types one after a clear of their own.
const _sameMoment = Duration(milliseconds: 250);

/// [items], the oldest first, as the thread draws them: each of your messages
/// a bubble, the blocks of one agent message one bubble, the information
/// lines between them runs, a message from another agent and the lines for
/// your notes and answers on a decision and for its patches among them, a
/// compaction too (A797), and each pause, Allow?, stop and decision card a
/// piece of its own, a decision's card whether its decision settled or not
/// (decisions.md, *The agent settles*). Your queued messages, and those the
/// server keeps, wait at the end, as the agent's queue does, and so does one
/// on its way behind them, where it will land.
/// While the agent is [working], what it does now ends the rest,
/// above them: a [NowLine]. A thinking is never a line of the history: it
/// shows only on that line, while it is the agent's latest step (chat.md,
/// *Thinking*).
///
/// Neither is a call it runs (chat.md, *Its next step*): one with no result
/// yet at the foot, after its latest step that is no call, shows only on
/// that line while the agent works, and joins its run once it ends.
///
/// Once its turn ended with a command left running in the [background]
/// (S58), the line shows too, under the turn's last words, until it reports
/// back.
///
/// While a pause or a compaction of the agent is [underway], the line says
/// that over all else (S50), working or not: a call it runs joins its run as
/// one that ended does. While its turn that ended short is [interrupted],
/// and Ruddr resumes it (S146; agents.md, *Auto resume*), the line shows
/// too, saying why and when it tries again; and so it does while its agent
/// is [starting] (A487).
///
/// This places the line alone (A524), and what it says is the line's own to
/// read ([liveSaysOf]). The two part while you read further up (A185):
/// [working], [background], [underway], [interrupted] and [starting] are as
/// the view kept them at the foot, so that the line opens or folds only once
/// you're back there, and it says what the agent does now.
///
/// Only your words and the agent's replies to them are bubbles (quiet.md,
/// *Whose turn it is*): in a turn you didn't start, its words are lines of
/// its run, but those the server says are to you, as they end one your note
/// began ([AgentMessage.toYou]; S941), a bubble that parts that run from the
/// next. A turn belongs to whoever wrote its first user line. Nothing
/// read marks where a turn ends, and a message the agent reads between two
/// steps comes as one that starts a turn does, so a mail from another
/// agent, a notice the transcript holds, hc's or a finished job's, or your
/// note or answer on a decision, which the server types in, starts a turn
/// you didn't start only where the agent's latest step before it is its
/// words, or, when the [items] begin at the chat's start ([fromStart]),
/// where nothing came before it. After a call, or another user line, the
/// agent read it within its turn, which stays whose it was. So the run goes
/// on across the turns you didn't start, as the agent answers in a
/// decision's thread (the owner, 2026-11-10: "a thread should not interrupt
/// the folding of new events until my next message on the chat itself").
/// Your message, once it goes in, makes the rest of the turn yours, wherever
/// it comes; queued, kept or on its way, it changes nothing yet.
///
/// A turn that starts before the chat was made, [createdAt], is yours,
/// whatever started it: a session brought in reads as yours up to when it
/// came in, as you read it in its terminal (quiet.md, *Only your words and
/// the agent's replies to them are bubbles*).
///
/// So is a turn a finished job's notice starts when the call that left the
/// job running, its [Notice.callId], was made in a turn of yours: the job
/// answers you as it ends (quiet.md, the same rule). One whose call's turn
/// the [items] don't tell, as when the call is on a page not read yet,
/// starts a turn you didn't start.
///
/// Where the page the [items] begin with says where the turns stand as it
/// begins ([lead], S74), they are drawn as it says at once: in a turn of
/// yours or not, a mail, a notice or a note or answer of yours first on it
/// starting a turn when the agent's words come last before it, and a
/// finished job's notice starting a turn of yours when the page names its
/// call as made in one. So nothing is drawn again as the pages before it
/// come in. Where it doesn't say, as a turn too long for the server to
/// tell, they are drawn as a turn of yours at once, as nothing that may
/// answer you should fold away: nothing waits undrawn for a page before
/// them (A131).
///
/// When the pages before one that says don't say, as one whose turn began
/// further back than the server scans, [lead] holds from past the last of
/// the items those pages brought, by their ids, [untold], and only what
/// comes up to there is read as K2 reads items with no lead: what was drawn
/// from the page that says on stays as it was, whatever the stream takes
/// from it or brings after it.
///
/// A subagent's run [answersMail] (A766): what it was asked is its agent's mail,
/// which stands by itself, and no turn of it is anyone else's, so all its words
/// are bubbles.
List<ThreadEntry> entriesOf(
  List<ThreadItem> items, {
  bool working = false,
  bool background = false,
  bool underway = false,
  bool interrupted = false,
  bool starting = false,
  bool fromStart = false,
  PageLead? lead,
  Set<String> untold = const {},
  DateTime? createdAt,
  bool answersMail = false,
}) {
  final entries = <ThreadEntry>[];
  final queued = <ThreadEntry>[];
  // The calls running at the foot of what's drawn, which its run leaves to
  // the line while the agent works on a turn as kept, so that what's drawn
  // stays as it is while you read further up (A185).
  final running = _runningAtFoot(working && !underway ? items : const []);
  // Where [lead] holds from: the first item, or past what K2 reads.
  final leadAt = lead == null ? items.length : leadPast(items, untold);
  // Where the turns stand as the items begin, as their page says: the chat's
  // first page too, which may leave out what came before its first item drawn
  // (S966).
  final before = leadAt > 0 ? null : lead;
  // Whether the turn is yours.
  var yours = answersMail || (before?.yours ?? true);
  // The ids of the calls made in turns of yours, whose jobs answer you.
  final yourCalls = <String>{...?lead?.yourCalls};
  // Whether a user line now starts a turn: the agent's latest step is its
  // words or its lone `·`, before the items too as their page says, or nothing
  // came before it in the chat, or it is the turn's start the thread begins with.
  var turnEnded = before?.turnEnded ?? fromStart;
  // How many entries came before the latest ask that draws nothing: what
  // comes right after it is none of the run, or the words, before it.
  int? askedAt;
  // Each run here grows in place, so that a long one, its compactions no
  // longer parting it, copies none of its lines (A797).
  void addLine(ThreadItem item) {
    if (entries.lastOrNull case final Run last when entries.length != askedAt) {
      last.lines.add(item);
    } else {
      entries.add(Run([item]));
    }
  }

  for (final (index, item) in items.indexed) {
    // From the item the lead holds from, the turns stand as it says.
    if (index == leadAt && leadAt > 0 && lead != null) {
      yours = answersMail || lead.yours;
      turnEnded = lead.turnEnded;
    }
    final last = entries.lastOrNull;
    if (_goalStepSaid(items, index)) continue;
    switch (item) {
      case YourMessage(waiting: true) ||
          YourMessage(sending: Sending(behind: true)):
        queued.add(Bubble([item]));
      case YourMessage(sending: _?) || YourMessage(notSent: _?):
        entries.add(Bubble([item]));
      case YourMessage():
        entries.add(Bubble([item]));
        yours = true;
        turnEnded = false;
      // A progress note is a step of the turn, as a call is (L220).
      case AgentMessage(progress: true):
        addLine(item);
        turnEnded = false;
      case AgentMessage(toYou: false) when !yours:
        addLine(item);
        turnEnded = true;
      case AgentMessage(:final messageId?)
          when last is Bubble &&
              entries.length != askedAt &&
              switch (last.blocks.last) {
                AgentMessage(messageId: final previous) =>
                  previous == messageId,
                _ => false,
              }:
        entries.last = Bubble([...last.blocks, item]);
        turnEnded = true;
      case AgentMessage():
        entries.add(Bubble([item]));
        turnEnded = true;
      case Pause():
        entries.add(PauseLine(item));
      case RunsOnChange():
        entries.add(RunsOnLine(item));
      case DiskOutage():
        entries.add(DiskOutageLine(item));
      case AgentSwitch():
        entries.add(AgentSwitchLine(item));
      case SubscriptionChange():
        entries.add(SwitchLine(item));
      case NewVersion():
        entries.add(NewVersionLine(item));
      case RoutineLine():
        entries.add(RoutinePiece(item));
      // A routine's run opens a turn you asked for as you had it set, so
      // that what its agent answers is its reply, as in a turn of yours.
      case RoutineRun():
        entries.add(RoutinePiece(item));
        yours = true;
        turnEnded = false;
      case LostConnection():
        entries.add(LostConnectionPiece(item));
      case Asked() || ApprovalLine() || Stopped():
        entries.add(Attention(item));
      case DecisionCard():
        entries.add(DecisionCardPiece(item));
      case PageCard():
        entries.add(PageCardPiece(item));
      case IssueCard():
        entries.add(IssueCardPiece(item));
      case ThreadLine():
        entries.add(ThreadLinePiece(item));
      case Thinking():
        break;
      case QuietEnd():
        turnEnded = true;
      // An ask you sent as its box came opens a turn of yours, as a message
      // of yours does, and draws nothing (S900).
      case YourAsk():
        yours = true;
        turnEnded = false;
        askedAt = entries.length;
      // A user line that isn't yours: one only the live tail brings, such as
      // the server's, is the window's own, and none. Your note or your
      // answer on a decision, or your note on a page, which the server types
      // in once the agent's words end its turn, starts a turn you didn't
      // start, as a member's mail does; one the agent waited for in a call
      // stays in its turn. One from before the chat was made starts a turn
      // of yours, and so does a finished job's notice whose call was made
      // in one. Your note or answer is a line of its run, as the agent's
      // own lines are: the decision or the page holds it, and what the agent
      // opened keeps its card (A139; the owner on design page 27, n3: "This
      // is a system message to the agent and already registered properly on
      // the discussion/page/thread, so there is no need to highlight it back
      // here").
      //
      // Ruddr's resume, "Continue where you stopped.", goes on with the
      // turn it cut short, whoever's it was: a turn of yours stays yours,
      // its reply your bubble (team/p29 A; quiet.md, *Whose turn it is*).
      // It starts a run of its own: it's the first line of the work it
      // goes on with, which folds into it, never a line of the run before
      // it, as the answer to a limit's question (A165; the limits page's
      // `#desk`, pin 8). A compaction at rest before it, as the one that
      // resumes it, is no such work, and it joins that one's line (A797).
      case Notice(live: false, resume: true):
        turnEnded = false;
        if (last case Run(lead: Compaction())) {
          addLine(item);
        } else {
          entries.add(Run([item]));
        }
      // What a subagent was asked stands by itself: the steps it took fold under
      // it, never over it.
      case FromAgent() when answersMail:
        turnEnded = false;
        entries.add(Run([item]));
        askedAt = entries.length;
      case FromAgent() ||
          Notice(live: false) ||
          DecisionLine(yours: true) ||
          PageLine(yours: true) ||
          QuietStart():
        if (turnEnded) {
          yours =
              answersMail ||
              (createdAt != null && item.at.isBefore(createdAt)) ||
              (item is Notice && yourCalls.contains(item.callId));
        }
        turnEnded = false;
        if (item is! QuietStart) addLine(item);
      // A change the agent made on your ask is a line of its run, from the
      // server's records, which neither starts a turn nor goes on with one, and
      // so is a compaction, whether it came within a turn or at rest.
      case Notice() ||
          TooLarge() ||
          DecisionLine() ||
          PageLine() ||
          HouseChange() ||
          Compaction():
        addLine(item);
      // A run's rest (A170): its lines, and the turns standing after them
      // as it says.
      case RunRest(:final lead):
        addLine(item);
        if (lead != null) {
          yours = answersMail || lead.yours;
          turnEnded = lead.turnEnded;
          yourCalls.addAll(lead.yourCalls);
        }
      case ToolCall() || Artifact() || TeamCall() || StateChange():
        if (!running.contains(item.id)) addLine(item);
        turnEnded = false;
        if (item case ToolCall(:final callId?) when yours) {
          yourCalls.add(callId);
        }
    }
  }
  return [
    ...entries,
    if (underway || interrupted || starting || working || background)
      const NowLine(),
    ...queued,
  ];
}

/// Where a page's lead holds from among [items] ([entriesOf]): past the last
/// of them that pages which don't say where their turns stand brought,
/// [untold], by their ids, or from the first when there are none. Only
/// those pages' items set it, so that it stays where it was as the stream
/// takes away, puts back or brings what comes after it.
int leadPast(List<ThreadItem> items, Set<String> untold) => untold.isEmpty
    ? 0
    : items.lastIndexWhere((item) => untold.contains(item.id)) + 1;

/// Whether [item] waits at the thread's foot whatever turn it is in: your
/// message queued, kept or on its way, or a card that waits for you.
/// The ids of the calls running at the foot of [items], after their latest
/// step that is no call, past what waits at the foot and the changes the
/// server recorded while they ran ([HouseChange], [RoutineLine]).
Set<String> _runningAtFoot(List<ThreadItem> items) => {
  for (final item
      in items.reversed
          .where((item) => !_waitsAtFoot(item))
          .takeWhile(
            (item) =>
                item is ToolCall || item is HouseChange || item is RoutineLine,
          ))
    if (item case ToolCall(running: true, :final id)) id,
};

/// Whether [item] is no step of its agent's ([ToolCall.noStep]; S321): a
/// poll, a record that landed after its call's output, or a change the
/// server recorded, on your ask (S358) or to a routine (S682), which lands
/// while the call that asked for it runs.
bool _noStep(ThreadItem item) =>
    item is HouseChange ||
    item is RoutineLine ||
    (item is ToolCall && item.noStep);

/// Whether [item] is the window's own piece of a chat's thread, live only: an
/// Allow? that waits, or a stop but the server's line of it
/// ([Stopped.kept]).
bool isWindows(ThreadItem item) => switch (item) {
  Asked() => true,
  Stopped(:final kept) => !kept,
  _ => false,
};

/// Whether [item] waits on the server for its chat's agent: a message of
/// yours in that agent's queue, or one the server keeps until the agent is
/// up, yours ([YourMessage.held]) or another agent's ([FromAgent.held];
/// A525). It has no line yet, so no page holds it, and what the server lists
/// as queued now says all of them.
bool isQueued(ThreadItem item) => switch (item) {
  YourMessage(:final queued) => queued,
  FromAgent(:final held) => held,
  _ => false,
};

/// Whether no page holds [item], which the live stream alone brings: a message
/// that waits for its agent ([isQueued]), one of yours on its way, or a line the
/// server stands for a while, such as that the chat's session waits to come in.
bool isLiveOnly(ThreadItem item) =>
    isQueued(item) ||
    (item is YourMessage && item.sending != null) ||
    (item is Notice && item.live);

bool _waitsAtFoot(ThreadItem item) => switch (item) {
  _ when isQueued(item) => true,
  YourMessage(:final sending) => sending != null,
  Asked() || Stopped(went: false) => true,
  _ => false,
};

/// Where a chat's view stood as you left it (L191): the piece at its foot,
/// by an item of it, [at], and how far up the view that piece's foot
/// stood, [edge], as a share of the view's height; [at] is null at the
/// chat's foot. Its [top] is an item of
/// the piece at the view's top, from which the window keeps what the
/// thread holds, so that the chat opens with the view as full as it was.
@immutable
class ThreadPlace {
  const ThreadPlace({required this.top, this.at, this.edge = 0});

  final String top;
  final String? at;
  final double edge;

  @override
  bool operator ==(Object other) =>
      other is ThreadPlace &&
      other.top == top &&
      other.at == at &&
      other.edge == edge;

  @override
  int get hashCode => Object.hash(top, at, edge);
}

/// Whether [item] is what you'd stop to read when it comes in below, which
/// a thread's To the latest marks with its dot, the chat's and a card's
/// alike (chat.md, *Scrolled up*; threads.md, *One core*): the agent's
/// message, another agent's mail, or what asks you, a decision's card, or,
/// while it waits, an Allow? or a stop. Lines that pass by, as a working
/// agent's calls, its progress notes (L220) and thinking, its notices and
/// the stream's end, don't call you back.
bool callsYou(ThreadItem item) => switch (item) {
  AgentMessage(progress: false) ||
  FromAgent() ||
  DecisionCard() ||
  PageCard() => true,
  Asked() || Stopped(went: false) => true,
  _ => false,
};
