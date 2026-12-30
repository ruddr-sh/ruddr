part of 'agent_machine.dart';

/// Who asks a move (S156): you, through the app or `ruddr`; the server, by
/// its own rules and timers; the agent, through hc's reports and its
/// transcripts; or hc, answering what the server asked of it.
enum Asker { you, server, agent, hc }

/// Who asked a move, and why, in a few words, as "Pause all" or "new CLI
/// 2.1.330" (S156): every state the record enters and every row of its log
/// keeps one.
final class Cause {
  const Cause(this.who, this.why);

  final Asker who;
  final String why;

  Map<String, Object?> toJson() => {'who': who.name, 'why': why};

  static Cause fromJson(Map<String, Object?> json) => Cause(
    _asker(json['who']),
    json['why']! as String,
  );

  @override
  bool operator ==(Object other) =>
      other is Cause && other.who == who && other.why == why;

  @override
  int get hashCode => Object.hash(who, why);

  @override
  String toString() => '${who.name}: $why';
}

/// Why a pause was asked, and so why a paused agent is paused (S156).
enum PauseCause {
  /// Your Pause or Pause now.
  you,

  /// Pause all, which holds it until Resume all.
  pauseAll,

  /// Your Archive: a running agent pauses first.
  archive,

  /// The server's weekly pause of a resting team, which a turn calls off.
  weekly,

  /// A project's rename, which resumes it once its folder moved.
  rename,

  /// Its coordinator's pause, which takes its members first.
  team,

  /// A move of the server's whose new process ended or was refused: it
  /// waits for you, its line saying why.
  server,
}

/// What a resume is for (S156).
enum ResumeCause {
  /// Your Resume.
  you,

  /// Resume all: only what Pause all holds, and every interrupted agent.
  all,

  /// The server's restart, which found a message waiting to wake it.
  restart,

  /// The rename that paused it, once its folder moved.
  rename,

  /// Your message, which woke it from its end (S111): its pause at its end
  /// stored first, its resume after ([Wake]).
  message,

  /// Your note or answer on its decision, page or review, which woke it
  /// from its end as your message does (S462; [YourNote]).
  note,

  /// A unit that waits for it, a member (S344): a write to it, which wakes
  /// it as another agent's message does ([TheirMessage]), and nothing
  /// else.
  unit,

  /// Its move to another agent failed after it stopped (S650): it comes
  /// back on its own session, as it was.
  handback,

  /// A run of a routine its agent set (S682; routines.md, *A run*): it ends
  /// Ruddr's own pause, the weekly one's and a restart's, and nobody
  /// else's.
  routine,

  /// Work owed to one at rest with no process (S783;
  /// [AgentRecord.asleep]): a member's ask, a unit's line or a wake's.
  work;

  /// Whether it's your word, which brings one back while Pause all stands
  /// (S696; §21): Ruddr's own resumes wait for Resume all.
  bool get isYours => switch (this) {
    you || all || message || note => true,
    restart || rename || unit || handback || routine || work => false,
  };
}

/// Why the server relaunches a running agent at its next rest (S156).
enum RelaunchCause {
  /// A new CLI (§8.6).
  newCli,

  /// Another subscription was picked for it (S221): its next launch runs
  /// on that one.
  subscription,
}

/// A launch Ruddr has for a running agent, which nobody asked for: it goes
/// with the agent's next work, ahead of it, and never at a rest of its own
/// (S782; startup.md, *The agents after a restart*).
enum OwedLaunch {
  /// Its launch is behind what its role or the server launches now (§8.6).
  behind('its launch is behind'),

  /// Its role's file leaves out other than it did (S121).
  leftOut('its role leaves out other than it did'),

  /// The latest of the tab its model follows moved (S568): its next launch
  /// runs on it.
  latest("its tab's latest moved"),

  /// Its role starts it fresh for the skills its session lacks (S125).
  fresh('its role starts fresh');

  const OwedLaunch(this.why);

  /// Why it launches, as its log says.
  final String why;
}

/// A move asked of an agent's record (S156): each is applied whole, or
/// refused there and then with its reason.
sealed class AgentMove {
  const AgentMove();

  /// Who asked it, and why.
  Cause get cause;

  /// Whether it comes with work for the agent that its record doesn't hold
  /// (S782), a note, a unit or a routine's run, which what Ruddr has for the
  /// agent goes in with: a message is held as it comes
  /// ([AgentRecord.workHeld]), and a Resume alone brings none.
  bool get bringsWork => false;

  /// One of the agent's own turn's moves, kept in memory only: what hc and
  /// its transcripts say of a running agent, told again after a restart.
  /// The log keeps one only when it moves the record to another state.
  bool get turn => false;

  /// Whether it says only what a read of its transcripts found, which the next
  /// start would find there too (S983): refused once the server's stop cuts the
  /// reads, as the one it was asked by may have been ([AgentMoves.ask]). Never
  /// one that says too what hc told, or what Ruddr did.
  bool get tellsRead => false;

  /// The pull of Pause all it was asked under ([AgentWorld.pull]; S776), for
  /// one that brings an agent back in its order, some time after what asked
  /// it: a later pull overtakes it. Null for any other.
  int? get answers => null;

  /// Its name in the log.
  String get name;
}

/// A move of the agent's own turn, about the terminal [terminal] (S156):
/// refused as stale when that's no longer its terminal.
sealed class TerminalMove extends AgentMove {
  const TerminalMove(this.terminal);

  /// The hc address of the terminal it's about.
  final String terminal;

  /// Where the line of its transcript that tells it stands (S674); null for
  /// one no line tells, which stands where its transcript was read to
  /// ([AgentWorld.readTo]).
  TranscriptPlace? get place => null;

  @override
  bool get turn => true;
}

/// An outcome of what the record's latest passing move asked, or of its
/// timer (S156): refused as stale for any other attempt.
sealed class AttemptMove extends AgentMove {
  const AttemptMove(this.attempt);

  /// The attempt it answers.
  final int attempt;
}

// The agent's.

/// What hc reports of terminal [terminal]: its status word, whether an
/// Allow? or its own dialog asks something of you, and whether its turn's
/// background shells still run ([shells], as hc's "2 shells still
/// running": compaction-path/p1 A).
final class Reported extends TerminalMove {
  const Reported(
    super.terminal,
    this.status, {
    this.asks = false,
    this.shells = false,
    this.ownBlock = false,
    this.since,
    this.waitsFor,
  });

  final AgentState status;
  final bool asks;

  /// What it waits on you to allow (S744; [TerminalRec.waitsFor]).
  final WaitedFor? waitsFor;
  final bool shells;

  /// When its status began, as hc's word dates it (its `status_ms`): what
  /// a stop it begins is called by (S213; [TerminalRec.blockedAt]).
  final DateTime? since;

  /// Whether what blocks it is what no Allow? answers (S213): its own
  /// question, a sign-in, or Codex's permission.
  final bool ownBlock;

  @override
  Cause get cause => Cause(Asker.agent, status.name);

  @override
  String get name => 'reported';
}

/// Something went into the agent: the typing the machine asked as [ask]
/// ([TypeIn]: your message, a mail, a watch line, the held ones, the try's
/// note), or, with no [ask], what came another way, as your keys in its
/// terminal or a background task's notice Claude took at its prompt
/// ([at]). A turn begins; with no [ask], it resolves no ask.
final class Typed extends TerminalMove {
  const Typed(super.terminal, {this.ask, this.at, this.place});

  /// The ask it resolves, as its [TypeIn] named it.
  final int? ask;

  /// When its transcript began the turn, for one it tells (TailTurnStarted):
  /// a turn's end from before that line is an earlier turn's.
  final DateTime? at;

  @override
  final TranscriptPlace? place;

  @override
  Cause get cause => const Cause(Asker.agent, 'typed');

  @override
  String get name => 'typed';
}

/// The typing the machine asked as [ask] ([TypeIn]) didn't go in, as when
/// hc refused the send: its ask's mark goes, and no turn begins for it. A
/// `/compact` of yours, its coordinator's or its role's is asked again
/// (S168, today's behaviour): at the next ready when hc refused it
/// ([waits]), else at once, as when the server took it back before it went
/// in or its lost answer settled with no evidence.
final class NotTyped extends TerminalMove {
  const NotTyped(
    super.terminal, {
    required this.ask,
    this.waits = true,
    this.blocked = false,
  });

  /// The ask it resolves, as its [TypeIn] named it.
  final int ask;

  /// Whether what it typed waits for the next ready to go in again.
  final bool waits;

  /// Whether hc refused it as its agent waits on you (S755): what was held
  /// goes in again once it doesn't ([HeldBatch.blocked]).
  final bool blocked;

  @override
  Cause get cause => const Cause(Asker.agent, 'not typed');

  @override
  String get name => 'notTyped';
}

/// The message of yours the machine typed as turn ask [ask] ([TypeIn])
/// stayed in its agent's box, its Enter never taken, as the server
/// stopped watching it go in (S335): it began no turn, whatever hc
/// answered. Its ask closes refused, and the turn its typing began, if
/// open, ends with it; its message says Not sent.
final class LeftInBox extends TerminalMove {
  const LeftInBox(
    super.terminal, {
    required this.ask,
    this.stays = false,
    this.again = false,
  });

  /// The ask it resolves, as its [TypeIn] named it.
  final int ask;

  /// Whether its box holds it still, so its Enter, pressed in its terminal,
  /// sends it yet ([AskRec.awaits]).
  final bool stays;

  /// Whether it went nowhere, and its words wait in a row to go in again (S853):
  /// what they give goes with them ([AskRec.gives]), never owed a second time.
  final bool again;

  @override
  Cause get cause => const Cause(Asker.server, 'left in its box');

  @override
  String get name => 'leftInBox';
}

/// What turn ask [ask] typed waits again, held for its agent's resume (S699,
/// S853): a pause ends its terminal, and no line shows it took it. Its words
/// are that held message's from here, so the ask closes as pulled back, and
/// nothing takes them from it too once its terminal ended.
final class WaitsAgain extends TerminalMove {
  const WaitsAgain(super.terminal, {required this.ask});

  /// The ask it closes, as its [TypeIn] named it.
  final int ask;

  @override
  Cause get cause => const Cause(Asker.server, 'held for its resume');

  @override
  String get name => 'waitsAgain';
}

/// What turn ask [ask] typed is held message [held] from here, by its row's id
/// ([AskRec.held]; S857): sent straight, it waits in its agent's box for its
/// Enter, or hc's answer to it was lost. Its row goes as its line shows it went
/// in ([WentIn]).
final class HeldAs extends TerminalMove {
  const HeldAs(super.terminal, {required this.ask, required this.held});

  /// The ask that typed it, as its [TypeIn] named it.
  final int ask;
  final int held;

  @override
  Cause get cause => const Cause(Asker.server, 'held as it goes in');

  @override
  String get name => 'heldAs';
}

/// What turn ask [ask] typed, a held message, is your send [send] from here
/// (S857), as its row goes: it stands in its chat with no line of its own, or
/// was left in its agent's box. A line of it, come late, proves that send typed
/// ([SendTyped]).
final class SentAs extends TerminalMove {
  const SentAs(super.terminal, {required this.ask, required this.send});

  /// The ask that typed it, as its [TypeIn] named it.
  final int ask;
  final String send;

  @override
  Cause get cause => const Cause(Asker.server, 'sent as yours');

  @override
  String get name => 'sentAs';
}

/// Its transcripts were read to their end since its terminal ended (S857): what
/// it was typed that no line of them shows never went in, as far as anyone can
/// tell, and waits for its line no more ([AskRec.unread]).
final class ReadToEnd extends TerminalMove {
  const ReadToEnd(super.terminal);

  @override
  bool get tellsRead => true;

  @override
  Cause get cause => const Cause(Asker.server, 'read to its end');

  @override
  String get name => 'readToEnd';
}

/// Its agent stands at rest since turn ask [ask] was typed, its box without
/// it, and its transcript, read to its end, holds no line of it (S752): it
/// took it and wrote none, as Codex's `/ps`. Its ask closes as taken, and
/// the turn its typing began with it.
final class TookUnseen extends TerminalMove {
  const TookUnseen(super.terminal, {required this.ask});

  /// The ask it resolves, as its [TypeIn] named it.
  final int ask;

  @override
  Cause get cause => const Cause(Asker.agent, 'took with no line');

  @override
  String get name => 'tookUnseen';
}

/// hc answered the lane's typing of [ask]; before its [Typed], the answer
/// tells it went in. With no [ask], one that came another way: it resolves
/// none.
final class LaneAnswered extends TerminalMove {
  const LaneAnswered(super.terminal, {this.ask, this.unsure = false});

  /// The ask it resolves, as its [TypeIn] named it.
  final int? ask;

  /// Whether that answer was lost, or can't tell: it may have gone in, or
  /// not (S750, S752; [AskRec.unsure]).
  final bool unsure;

  @override
  Cause get cause => const Cause(Asker.agent, 'lane answered');

  @override
  String get name => 'laneAnswered';
}

/// The lane is about to type turn ask [ask] (S207), whose line its
/// transcript will know by [form]: the text as that line reads, digested;
/// a message of yours the app sent as [send] (S307), its line proves that
/// send typed ([SendTyped]).
final class Sending extends TerminalMove {
  const Sending(
    super.terminal, {
    required this.ask,
    required this.form,
    this.send,
    this.said,
    this.held,
    this.moveNote = false,
  });

  /// The ask it types, as its [TypeIn] named it.
  final int ask;
  final String form;

  /// Its words, where nothing else keeps them ([AskRec.said]).
  final Said? said;

  /// The held message it types, by its row's id ([AskRec.held]).
  final int? held;

  /// The id the app sent it with; null for none.
  final String? send;

  /// Whether it's the note of its move by itself, Ruddr's own, with your
  /// command to come after it (S791; [MoveRec.noteAsk]).
  final bool moveNote;

  @override
  Cause get cause => const Cause(Asker.server, 'sending');

  @override
  String get name => 'sending';
}

/// Its transcript holds a message whose line reads as [form], written [at]
/// (S207): one the agent took, at a prompt's start or into the turn under
/// way, or, [queued], one still waiting in Claude's own queue. One whose
/// line is [whole] is all it asked for (S531).
final class Took extends TerminalMove {
  const Took(
    super.terminal, {
    required this.form,
    required this.at,
    this.formBefore,
    this.queued = false,
    this.line,
    this.whole = false,
    this.draws = true,
    this.place,
  });

  @override
  final TranscriptPlace? place;

  final String form;

  /// What its line read as before S340, its white space as it was
  /// (spacedLineForm): an ask a record kept from before then whose words
  /// the server didn't keep is known by it, as by [form].
  final String? formBefore;
  final DateTime at;
  final bool queued;

  /// The id of its line's item, the same however often it's read: a line
  /// proves once ([TerminalRec.proven]).
  final String? line;

  /// Whether its line is all its ask asked for, a command that begins no
  /// turn of its own (S531): a goal paused, resumed or cleared, its ask
  /// over once taken, with no turn's end to wait for.
  final bool whole;

  /// Whether its line draws it: not one of a command its agent ran itself,
  /// as Claude's `/context`, which draws nothing (S752; [WentInUnseen]).
  final bool draws;

  @override
  Cause get cause => Cause(Asker.agent, queued ? 'queued a message' : 'took');

  @override
  String get name => 'took';
}

/// Its transcript shows a message whose line reads as [form] pulled back
/// out of Claude's own queue before the agent took it (S207, S57's Up),
/// one queued by [at] when its enqueue dated it, by the line [line].
///
/// One of the messages [stillHeld] is typed still, and in no queue any more
/// (S857): it's in its agent's box, or typed back there, and its own line shows
/// it went in as any typed one's does.
final class Pulled extends TerminalMove {
  const Pulled(
    super.terminal, {
    required this.form,
    this.formBefore,
    this.at,
    this.line,
    this.place,
    this.stillHeld = const {},
  });

  /// Its enqueue's, never the line's that pulled it: no ask asked after it
  /// is its own.
  @override
  final TranscriptPlace? place;

  final String form;

  /// What its line read as before S340, as [Took.formBefore].
  final String? formBefore;
  final DateTime? at;
  final String? line;

  /// The held messages typed into it that the server holds as the pull is told,
  /// by their rows' ids ([AskRec.held]).
  final Set<int> stillHeld;

  @override
  Cause get cause => const Cause(Asker.agent, 'pulled back');

  @override
  String get name => 'pulled';
}

/// Its transcript read a line that starts its turn at [at] (S211;
/// AgentRecord.atWork, rule 1): a message that went in, or a background
/// job's notice. Its newest is kept, which at work reads against its
/// newest end ([TerminalRec.endedAt]).
final class TurnBegan extends TerminalMove {
  const TurnBegan(
    super.terminal, {
    required this.at,
    this.yours = false,
    this.place,
  });

  final DateTime at;

  /// Whether that line is a message of yours (S685): the turn it starts
  /// keeps a pausing agent up, as no other's does.
  final bool yours;

  @override
  final TranscriptPlace? place;

  @override
  Cause get cause => const Cause(Asker.agent, 'turn began');

  @override
  String get name => 'turnBegan';
}

/// Whether Claude's own queue holds something, as its transcript tells.
final class Queued extends TerminalMove {
  const Queued(super.terminal, {required this.queued});

  final bool queued;

  @override
  Cause get cause => Cause(Asker.agent, queued ? 'queued' : 'queue empty');

  @override
  String get name => 'queued';
}

/// Its transcript was read up to hc's error on it, and its newest turn
/// failed on no cause Ruddr resumes, or told no failure (S219; the
/// coordinator's ruling a): the error is a stop.
final class ErrorRead extends TerminalMove {
  const ErrorRead(super.terminal);

  @override
  bool get tellsRead => true;

  @override
  Cause get cause => const Cause(Asker.server, 'its transcript read');

  @override
  String get name => 'errorRead';
}

/// Its screen, looked at as hc said it's blocked on its own, shows no
/// usage limit's question (S219): the block is a stop.
final class BlockLooked extends TerminalMove {
  const BlockLooked(super.terminal);

  @override
  Cause get cause => const Cause(Asker.server, 'its screen read');

  @override
  String get name => 'blockLooked';
}

/// The transcript marked a turn's end, one that didn't fail.
final class TurnEnded extends TerminalMove {
  const TurnEnded(
    super.terminal, {
    this.at,
    this.read = false,
    this.byItself = false,
    this.place,
  });

  /// When its transcript marked it, when it did: null for one hc's word or
  /// the lane tells, which ends whatever runs.
  final DateTime? at;

  @override
  final TranscriptPlace? place;

  /// Whether it was read with its transcript's history, as a restart's
  /// first read finds it, rather than as it came: it ends only the turns
  /// known to have begun before it; one begun at a time unknown waits for
  /// an end that comes.
  final bool read;

  /// Whether its agent ended it by itself, got through (S852): never for an
  /// interrupt's line, which ends one cut short.
  final bool byItself;

  @override
  Cause get cause => const Cause(Asker.agent, 'turn ended');

  @override
  String get name => 'turnEnded';
}

/// hc says its agent rests, since [at], while its session's transcript is
/// nowhere to be read (S778; SessionFiles): no line will tell what its turns
/// came to, so hc's word ends each, and answers each ask that went in by
/// then. One asked since is still to come.
final class RestedUnread extends TerminalMove {
  const RestedUnread(super.terminal, {required this.at});

  final DateTime at;

  @override
  Cause get cause => const Cause(Asker.agent, 'turn ended');

  @override
  String get name => 'restedUnread';
}

/// Its session's transcript is in the file [to] now, no more in [from]
/// (S778), as one Claude takes along into a worktree: the same lines, each
/// where it was, so what stood in the one stands in the other.
final class TranscriptMoved extends TerminalMove {
  const TranscriptMoved(super.terminal, {required this.from, required this.to});

  final String from;
  final String to;

  @override
  Cause get cause => const Cause(Asker.agent, 'its transcript moved');

  @override
  String get name => 'transcriptMoved';
}

/// The transcript marked a turn ended short on a cause Ruddr resumes, with
/// the interruption auto resume keeps for it.
final class TurnFailed extends TerminalMove {
  const TurnFailed(super.terminal, this.interruption, {this.place});

  final Interruption interruption;

  /// The failure's line's; null for one hc told, as a limit's question on
  /// its screen, which each typing asked by then met.
  @override
  final TranscriptPlace? place;

  @override
  Cause get cause =>
      Cause(Asker.agent, interruption.cause?.name ?? 'interrupted');

  @override
  String get name => 'turnFailed';
}

/// Its compaction's line, from the transcript.
final class Compacted extends TerminalMove {
  const Compacted(super.terminal, {this.at, this.place});

  /// When its transcript wrote the line, when known.
  final DateTime? at;

  /// Its line's: one from before the latest `/compact`'s handoff is an
  /// earlier compaction's, and ends nothing (S165, as before).
  @override
  final TranscriptPlace? place;

  @override
  Cause get cause => const Cause(Asker.agent, 'compacted');

  @override
  String get name => 'compacted';
}

/// Its transcripts were read (S133): what they told of its session, as a
/// turn it had, is the rules' now, as a role's compaction waits for.
final class TurnsRead extends TerminalMove {
  const TurnsRead(super.terminal);

  @override
  bool get tellsRead => true;

  @override
  Cause get cause => const Cause(Asker.server, 'transcripts read');

  @override
  String get name => 'turnsRead';
}

/// Its transcript, read at a start from its oldest open turn ask on, up to
/// where its tail began, ended a turn at [endedAt], its newest end there
/// (S296, R4): what that read proved is told, and each open turn ask asked
/// by then that it didn't prove, and that no queue holds, can be proven no
/// more, its line due by that end. It closes unproven once it rests as
/// `/compact` takes it, hc saying idle or working beside its turn's
/// shells, its queue empty: at once, or at that rest, by hc's word or its
/// queue's, however many turns run before it ([TerminalRec.readTo]). It is never carried forward to keep its agent
/// at work.
final class AsksRead extends TerminalMove {
  const AsksRead(super.terminal, {required this.endedAt, this.place});

  final DateTime endedAt;

  /// That end's.
  @override
  final TranscriptPlace? place;

  @override
  Cause get cause => const Cause(Asker.server, 'asks read at its start');

  @override
  String get name => 'asksRead';
}

/// The `/compact` its record asked as [ask] is handed to hc now, past its
/// second look (S165): its compaction is dated from here, as its line and
/// its row read it.
final class Handed extends TerminalMove {
  const Handed(
    super.terminal, {
    required this.ask,
    required this.at,
    this.place,
  });

  final int ask;

  /// When it was handed.
  final DateTime at;

  /// Where its transcript was read to as it was handed: its line can't
  /// come before, however late its record takes this.
  @override
  final TranscriptPlace? place;

  @override
  Cause get cause => const Cause(Asker.server, 'handed to hc');

  @override
  String get name => 'handed';
}

/// Its context read below the reading before it, both read after its
/// `/compact` went in, with nothing typed between: its compaction's other
/// evidence (S175). Never working and then resting alone.
final class ContextDropped extends TerminalMove {
  const ContextDropped(super.terminal);

  @override
  Cause get cause => const Cause(Asker.agent, 'its context dropped');

  @override
  String get name => 'contextDropped';
}

/// The background tasks its terminal's process runs now, every one, as its
/// transcript shows them at a read (S239): each command it shows running
/// that the process started, by its id. The terminal holds these and no
/// other: one it held that a read doesn't show has ended, whatever end it
/// missed, as across a restart or a session switch.
/// What a read of its transcript shows a terminal's process left running
/// past its turn (S239, S452), as a [BackgroundRead] tells it: its tasks,
/// its ScheduleWakeup's wakes and its session's crons.
typedef WorkLeft = ({
  Set<String> running,
  Set<String> wakes,
  Set<String> crons,
});

final class BackgroundRead extends TerminalMove {
  const BackgroundRead(
    super.terminal, {
    required this.running,
    this.wakes = const {},
    this.crons = const {},
    this.createdAt,
  });

  /// The tasks' ids.
  final Set<String> running;

  /// When hc made the terminal, as the read took it to tell the process's
  /// own from what an earlier one left (S452); null when hc didn't say.
  final DateTime? createdAt;

  /// The ScheduleWakeup wakes the process holds that haven't come, by when
  /// each is due, and the crons its session holds, by id, as the same read
  /// shows them (S452): the terminal holds these and no other, as it holds
  /// its tasks.
  final Set<String> wakes;
  final Set<String> crons;

  @override
  Cause get cause => const Cause(Asker.agent, 'background tasks read');

  @override
  String get name => 'backgroundRead';
}

/// The version of its program terminal [terminal] runs (S147): the one
/// its transcript names in a line it wrote itself; or, [launched], the one
/// installed as it launched, by its label, which holds only until then.
final class VersionRead extends TerminalMove {
  const VersionRead(super.terminal, this.version, {this.launched = false});

  final String version;

  /// Whether it's its launch's label's: a version its transcript named
  /// already stands.
  final bool launched;

  @override
  Cause get cause => Cause(Asker.agent, 'on $version');

  @override
  String get name => 'versionRead';
}

/// The auto-compact window, in [tokens], terminal [terminal]'s session
/// runs with now, as its own command's output in its transcript tells it,
/// written at [at] (S596; docs/probes/s596-probe.md): Claude's
/// `/autocompact`, the server's or yours, which sets it for the model it
/// runs on, or, with no size, names it.
final class WindowRead extends TerminalMove {
  const WindowRead(super.terminal, this.tokens);

  final int tokens;

  @override
  Cause get cause => Cause(Asker.agent, 'compacts at $tokens');

  @override
  String get name => 'windowRead';
}

/// Its agent will never tell its status on [terminal] (S763;
/// [TerminalRec.mute]): its session is in and its box stands, as hc showed
/// twice, and hc has no status of it.
final class FoundMute extends TerminalMove {
  const FoundMute(super.terminal);

  @override
  Cause get cause => const Cause(Asker.server, 'it tells no status');

  @override
  String get name => 'foundMute';
}

/// Its transcript named its session, on [transcripts], those its agent was on,
/// by path, in the order it was: known from here, as its terminal may end
/// before a line of them is told (S857; [TerminalRec.transcripts]).
final class SessionKnown extends TerminalMove {
  const SessionKnown(super.terminal, {this.transcripts = const []});

  final List<String> transcripts;

  @override
  Cause get cause => const Cause(Asker.agent, 'session known');

  @override
  String get name => 'sessionKnown';
}

/// Its process ended: an exit, or the end the server asked; with its exit
/// code, as hc tells it, when hc does (S147), and whether someone ended
/// it (S213): hc's kill, which the server's ends are, or its removal.
final class ProcessEnded extends TerminalMove {
  const ProcessEnded(super.terminal, {this.exitCode, this.killed = false});

  final int? exitCode;
  final bool killed;

  @override
  Cause get cause => const Cause(Asker.agent, 'its process ended');

  @override
  String get name => 'processEnded';
}

/// hc lost its terminal, as when hc or WSL restart.
final class TerminalLost extends TerminalMove {
  const TerminalLost(super.terminal);

  @override
  bool get turn => false;

  @override
  Cause get cause => const Cause(Asker.hc, 'its terminal went with hc');

  @override
  String get name => 'terminalLost';
}

// hc's answers.

/// hc's address for the launch of [attempt]: its answer, or its terminal
/// of that attempt found once its answer was lost.
final class Launched extends AttemptMove {
  const Launched(
    super.attempt,
    this.terminal, {
    this.resumedAt,
    this.cameInAt,
  });

  final String terminal;

  /// Where the session's transcript ended as the launch resumed it (L274;
  /// TerminalRec.resumedAt); null for one that began a session of its own.
  final ({String path, int offset})? resumedAt;

  /// Where the transcript of the session the launch brings in ended before
  /// it (S737; TerminalRec.cameInAt); null for one that brings none in.
  final ({String path, int offset})? cameInAt;

  @override
  Cause get cause => const Cause(Asker.hc, 'launched');

  @override
  String get name => 'launched';
}

/// hc refused the launch of [attempt].
final class LaunchRefused extends AttemptMove {
  const LaunchRefused(super.attempt, this.why);

  final String why;

  @override
  Cause get cause => Cause(Asker.hc, why);

  @override
  String get name => 'launchRefused';
}

/// Ruddr couldn't run the launch of [attempt] itself, for [why]: its rules
/// or its token's file couldn't be written, so hc was asked nothing
/// (S385). It fails as one hc refused does, but no relaunch waits for hc's
/// return for it: the next launch, as a Resume's, writes them again.
final class LaunchNotRun extends AttemptMove {
  const LaunchNotRun(super.attempt, this.why);

  final String why;

  @override
  Cause get cause => Cause(Asker.server, why);

  @override
  String get name => 'launchNotRun';
}

/// hc's answer to the launch of [attempt] was lost: its terminal joins
/// once hc reports it.
final class LaunchLost extends AttemptMove {
  const LaunchLost(super.attempt);

  @override
  Cause get cause => const Cause(Asker.hc, 'its answer was lost');

  @override
  String get name => 'launchLost';
}

/// A terminal labelled [attempt] ended before hc's answer to its launch
/// came, or before it joined: hc tells it by its `ruddr.attempt` label,
/// with its address, [terminal], when hc names it. Its `ruddr.try` label,
/// [launch], names the launch of [attempt] that ran it (S147): it ends that
/// launch alone, never a later one of the same attempt; one with none, from
/// before, ends the attempt's. With its exit code, when hc tells it, and
/// whether someone ended it ([ProcessEnded.killed]).
final class AttemptEnded extends AttemptMove {
  const AttemptEnded(
    super.attempt, {
    this.terminal,
    this.launch,
    this.exitCode,
    this.killed = false,
  });

  final String? terminal;
  final int? launch;
  final int? exitCode;
  final bool killed;

  @override
  Cause get cause => const Cause(Asker.hc, 'its new process ended');

  @override
  String get name => 'attemptEnded';
}

/// A bring-in's wait moved to [step]: its turn to load, with [inLine] (S944).
final class ComingInStep extends AttemptMove {
  const ComingInStep(super.attempt, this.step, {this.inLine = false});

  final ComingIn step;
  final bool inLine;

  @override
  Cause get cause => Cause(Asker.hc, step.name);

  @override
  String get name => 'comingIn';
}

/// A bring-in that didn't come in.
final class DidNotComeIn extends AttemptMove {
  const DidNotComeIn(super.attempt, this.why);

  final String why;

  @override
  Cause get cause => Cause(Asker.hc, why);

  @override
  String get name => 'didNotComeIn';
}

/// The pick typed for [attempt] was taken.
final class PickTaken extends AttemptMove {
  const PickTaken(super.attempt);

  @override
  Cause get cause => const Cause(Asker.agent, 'pick taken');

  @override
  String get name => 'pickTaken';
}

/// The pick typed for [attempt] was refused: it's dropped.
final class PickRefused extends AttemptMove {
  const PickRefused(super.attempt, this.why);

  final String why;

  @override
  Cause get cause => Cause(Asker.agent, why);

  @override
  String get name => 'pickRefused';
}

/// What [attempt]'s Typing step typed didn't go in.
final class TypeFailed extends AttemptMove {
  const TypeFailed(super.attempt, this.why);

  final String why;

  @override
  Cause get cause => Cause(Asker.hc, why);

  @override
  String get name => 'typeFailed';
}

// The server's.

/// hc told nothing of its start for as long as one is given
/// ([AgentWaits.noStatus]; S677).
final class NoStatus extends AttemptMove {
  const NoStatus(super.attempt);

  @override
  Cause get cause => const Cause(Asker.server, 'no status since its launch');

  @override
  String get name => 'noStatus';
}

/// No terminal of a launch came for as long as a start is given, its answer
/// lost ([AgentWaits.noTerminal]; S763).
final class NoTerminal extends AttemptMove {
  const NoTerminal(super.attempt);

  @override
  Cause get cause => const Cause(Asker.server, 'no terminal since its launch');

  @override
  String get name => 'noTerminal';
}

/// A minute after its pause began, its agent still named no session.
final class NoSession extends AttemptMove {
  const NoSession(super.attempt);

  @override
  Cause get cause => const Cause(Asker.server, 'no session in a minute');

  @override
  String get name => 'noSession';
}

/// A compaction's limit (compaction-path/p2 A): no proof within it since
/// its `/compact` was handed to hc, so it isn't seen. Its holds let go, and
/// every caller waiting for it goes on, a pause or a pick at its turn's
/// end.
final class CompactionLate extends AttemptMove {
  const CompactionLate(super.attempt);

  @override
  Cause get cause => const Cause(Asker.server, 'its compaction wasn\'t seen');

  @override
  String get name => 'compactionLate';
}

/// Whether a pause compacts first, its context over the threshold.
final class PauseCompacts extends AttemptMove {
  const PauseCompacts(super.attempt, {required this.compacts});

  final bool compacts;

  @override
  Cause get cause =>
      Cause(Asker.server, compacts ? 'over the threshold' : 'under it');

  @override
  String get name => 'pauseCompacts';
}

/// The step its agent was on as a pause was pulled is over (S699), as its
/// transcript, its words to hc or its screen tell ([CheckPauseStep]): a
/// call's result is in, its message is whole, or it was on none.
final class PauseStepOver extends AttemptMove {
  const PauseStepOver(super.attempt);

  @override
  Cause get cause => const Cause(Asker.agent, 'its step is over');

  @override
  String get name => 'pauseStepOver';
}

/// The turn a pause cuts to compact its agent ([CutTurn]; S708), once its
/// agent's stop key was pressed: whether it [stopped], and the commands and
/// the runs of its subagents it was at, as [WorkLeft.running] names each. One
/// that had ended by itself, no key [pressed], cut nothing.
final class TurnCut extends AttemptMove {
  const TurnCut(
    super.attempt, {
    required this.stopped,
    this.pressed = true,
    this.calls = const {},
  });

  final bool stopped;
  final bool pressed;
  final Set<String> calls;

  @override
  Cause get cause => Cause(
    Asker.server,
    stopped ? 'its turn stopped, to compact it' : 'its turn didn\'t stop',
  );

  @override
  String get name => 'turnCut';
}

/// Two minutes after a role's compaction was owed, or hc refused a resume's
/// (S708), its `/compact` hadn't gone in: its agent goes on without it.
final class RoleCompactSkipped extends AttemptMove {
  const RoleCompactSkipped(super.attempt);

  @override
  Cause get cause =>
      const Cause(Asker.server, 'its `/compact` not in within 2 minutes');

  @override
  String get name => 'roleCompactSkipped';
}

/// The server relaunches the agent at its next rest, for [why].
final class Relaunch extends AgentMove {
  const Relaunch(this.why, {this.detail});

  final RelaunchCause why;

  /// As the new CLI's version.
  final String? detail;

  @override
  Cause get cause => Cause(
    Asker.server,
    [
      switch (why) {
        RelaunchCause.newCli => 'new CLI',
        RelaunchCause.subscription => 'its subscription picked',
      },
      ?detail,
    ].join(' '),
  );

  @override
  String get name => 'relaunch';
}

/// The launch Ruddr has for its agent, [launch], as it is now, or none any
/// more (S782): it goes with the agent's next work ([WorkCame], a message),
/// and nothing goes at its rest for it.
final class Owes extends AgentMove {
  const Owes(this.launch);

  final OwedLaunch? launch;

  @override
  Cause get cause => Cause(
    Asker.server,
    launch == null
        ? 'its launch is the latest'
        : '${launch!.why}: with its next work',
  );

  @override
  String get name => 'owes';
}

/// Work came for the agent that waits elsewhere than with its held messages
/// (S782): your note, a line, a unit's or a wake's, a routine's run. At rest,
/// it launches first what Ruddr has for it, and takes that work once it's
/// back; refused when nothing goes first.
final class WorkCame extends AgentMove {
  const WorkCame();

  @override
  bool get bringsWork => true;

  @override
  Cause get cause => const Cause(Asker.server, 'work came for it');

  @override
  String get name => 'workCame';
}

/// The relaunch a subscription's pick asked taken away (S221), its pick
/// back on the one its process runs on: nothing relaunches for it.
final class DropRelaunch extends AgentMove {
  const DropRelaunch();

  @override
  Cause get cause => const Cause(Asker.you, 'subscription pick dropped');

  @override
  String get name => 'dropRelaunch';
}

/// A move onto [target], the newer Claude Code or Codex found installed at
/// [foundAt] (S147): asked of an agent on an older one, it waits for its
/// admission ([StartMove]) at a rest after a turn's end its transcript
/// marked after [foundAt]; with [now], Update all now's, at its current
/// rest too.
final class MoveTo extends AgentMove {
  const MoveTo(this.target, {required this.foundAt, this.now = false});

  final String target;
  final DateTime foundAt;
  final bool now;

  @override
  Cause get cause => Cause(
    now ? Asker.you : Asker.server,
    now ? 'update all now to $target' : 'new CLI $target',
  );

  @override
  String get name => 'moveTo';
}

/// The fleet admits version move [id] (S147), a minute after the move
/// before it: at the agent's rest, due, still on an older version than
/// its target, it starts now, as its relaunch move, its start kept as
/// [at], by the fleet's clock, the one its next move counts from.
final class StartMove extends AgentMove {
  const StartMove(this.id, {required this.at});

  final int id;
  final DateTime at;

  @override
  Cause get cause => const Cause(Asker.server, 'new CLI');

  @override
  String get name => 'startMove';
}

/// The idle rule's compaction: it waits for rest within its stretch, and
/// goes in at it, or not once the next turn starts (compaction.md).
final class IdleCompact extends AgentMove {
  const IdleCompact();

  @override
  Cause get cause => const Cause(Asker.server, 'the idle rule');

  @override
  String get name => 'idleCompact';
}

/// A unit's compaction of its member before it's handed [unit], as `S163`,
/// over its threshold (S79): the unit's line waits for its end.
final class UnitCompact extends AgentMove {
  const UnitCompact(this.unit);

  final String unit;

  @override
  Cause get cause => Cause(Asker.server, 'compacts for $unit');

  @override
  String get name => 'unitCompact';
}

/// Auto resume's next try of an interrupted agent; with [restart], on a
/// new process (S204, the switch at a limit): its terminal ends, and its
/// session comes back on the launch as it is now, its subscription's
/// credential among it, then "Continue where you stopped." goes in.
final class NextTry extends AgentMove {
  const NextTry({this.restart = false});

  final bool restart;

  @override
  Cause get cause => Cause(
    Asker.server,
    restart ? 'its next try, on a new process' : 'its next try',
  );

  @override
  String get name => 'nextTry';
}

/// Auto resume kept the interruption, as its next try moved; with
/// [lifts], as you resumed it, its wait for you lifted.
final class InterruptionKept extends AgentMove {
  const InterruptionKept(this.failure, this.interruption, {this.lifts = false});

  /// The failure it keeps, by its interruption record's id.
  final int failure;
  final Interruption interruption;

  /// Whether your resume lifts the wait its give-up began (S146): it is
  /// tried again, counted anew, as [interruption] says.
  final bool lifts;

  @override
  Cause get cause => const Cause(Asker.server, 'auto resume');

  @override
  String get name => 'interruptionKept';
}

/// Nobody asked for the turn its interruption stopped (S782; startup.md, *The
/// agents after a restart*): what Ruddr had for its agent is all that began
/// it, as a server before S782 typed it, or it was an idle `/compact`. So it
/// goes, with nothing to resume, and its agent rests, or stays paused.
final class NobodyAsked extends AgentMove {
  const NobodyAsked();

  @override
  Cause get cause =>
      const Cause(Asker.server, 'nobody asked for the turn it stopped');

  @override
  String get name => 'nobodyAsked';
}

/// Six hours without getting through: it waits for you, since [at], auto
/// resume's time, else the step's.
final class GiveUp extends AgentMove {
  const GiveUp({this.at});

  /// When auto resume gave up, by its own clock.
  final DateTime? at;

  @override
  Cause get cause => const Cause(Asker.server, '6 hours');

  @override
  String get name => 'giveUp';
}

/// The messages of held batch [batch] went: it closes, whatever became of
/// the ask that typed it. A replay, or an unknown batch's, takes none.
final class HeldGone extends AgentMove {
  const HeldGone(this.batch);

  /// The held batch, as its held typing's [TypeIn] named it.
  final int batch;

  @override
  bool get turn => true;

  @override
  Cause get cause => const Cause(Asker.server, 'held messages went');

  @override
  String get name => 'heldGone';
}

/// What an event for you is (S211; shell.md, One event for you): what
/// calls you, by the calls' kinds, and what dots and moves its row alone.
enum ForYouKind {
  /// Your turn ended, with its answer, none of its chat's members at work.
  answer,

  /// An Allow? or a question.
  allow,

  /// A stop that needs you.
  stop,

  /// A decision or a check came to wait on you, or its agent patched it.
  decision,

  /// A reply to you in a thread or a note.
  reply,

  /// A page opened, published or brought back.
  page,
}

/// An event for you came at [at] (S211; shell.md, One event for you): the
/// record keeps the newest, its time written once, which its row's news
/// and its dot read, and the call that made it, if any, came with. One no
/// newer than the record's is stale. A report: what happened, which a
/// failed write can't take back.
final class ForYouCame extends AgentMove {
  const ForYouCame(this.kind, this.at);

  final ForYouKind kind;
  final DateTime at;

  @override
  Cause get cause => Cause(Asker.server, 'for you: ${kind.name}');

  @override
  String get name => 'forYou';
}

/// Its team moved (S168): a member's pause went on, which its
/// coordinator's own pause waits for ([AgentWorld.membersPausing]). It
/// changes no record: the rules look again.
final class TeamMoved extends AgentMove {
  const TeamMoved();

  @override
  bool get turn => true;

  @override
  Cause get cause => const Cause(Asker.server, 'its team moved');

  @override
  String get name => 'teamMoved';
}

/// The minute of a pull is over (S699; [PauseRec.by]): whoever still has one
/// that ends [by] then, or before, is cut where it is. It changes no record
/// of its own: the rules look again.
final class PauseDue extends AgentMove {
  const PauseDue(this.by);

  final DateTime by;

  @override
  Cause get cause => const Cause(Asker.server, 'a minute after its pause');

  @override
  String get name => 'pauseDue';
}

/// Its subscription's room changed (S219): what waits for room, a
/// compaction or a pick Ruddr types, looks again.
final class RoomChanged extends AgentMove {
  const RoomChanged();

  @override
  bool get turn => true;

  @override
  Cause get cause => const Cause(Asker.server, 'its subscription\'s room');

  @override
  String get name => 'roomChanged';
}

/// Its session's goal moved, set, met, paused or going on, as it's read now
/// (S787; [AgentWorld.goalGoing]): its record keeps whether it's under way.
final class GoalMoved extends AgentMove {
  const GoalMoved();

  @override
  bool get turn => true;

  @override
  Cause get cause => const Cause(Asker.server, 'its goal moved');

  @override
  String get name => 'goalMoved';
}

/// The auto-compact window its agent's settings save for the model it runs
/// on may be another now (S596; AgentWorld.windows): its settings were
/// written, or it runs on another model. It changes no record: the rules
/// look again.
final class WindowChanged extends AgentMove {
  const WindowChanged();

  @override
  bool get turn => true;

  @override
  Cause get cause => const Cause(Asker.server, 'its window\'s settings');

  @override
  String get name => 'windowChanged';
}

/// Its transcripts were read (S233), told to a record with no live
/// terminal to hear them, the rules looking again: with [lost] and
/// [atRest], its session's transcript, read back from its end once that
/// terminal was lost, tells whether a turn was open then, and with [left]
/// what its agent left running past its turn there (S452), which decide
/// that loss's restart while it waits on them
/// ([TerminalRec.lossUnread]), when it was read [forLoss].
final class TranscriptsRead extends AgentMove {
  const TranscriptsRead({
    this.lost,
    this.atRest,
    this.endedIn,
    this.turnIn,
    this.left,
    this.calls = const {},
    this.goalGoing,
    this.forLoss = false,
  });

  /// Its record's latest terminal, which hc ran no more as the read began;
  /// null for a read that began while hc ran it.
  final String? lost;

  /// Whether its session's transcript ends at rest: the newest line that
  /// starts or ends a turn, by its place in the file, ends one; false for
  /// one that starts one, or a failure's line (summarize's
  /// `sessionAtRest`); null when it tells neither.
  final bool? atRest;

  /// Where that line stands, for its agent's own end of its turn
  /// ([TurnEnded.byItself]; S852): one past the newest its record heard is of
  /// a turn that ended as [lost] did. Null for any other.
  final TranscriptPlace? endedIn;

  /// Where the line that starts the turn open there stands, not [atRest]
  /// (S732): one past the turn hc's rest ended began while the server was
  /// down. Null when none was read since the server last heard it.
  final TranscriptPlace? turnIn;

  /// What the same transcript shows [lost]'s process left running past its
  /// turn as that terminal was lost, as a [BackgroundRead] tells it (S452):
  /// what ended, or was set, while the server was down included, which its
  /// record, as it last heard that terminal, doesn't know. Null when none
  /// was read: its record's stands.
  final WorkLeft? left;

  /// The commands and the runs of its subagents that the turn open there
  /// still ran as [lost] ended (S699), as [WorkLeft.running] names each:
  /// what a pause that cut that turn ended with it.
  final Set<String> calls;

  /// Whether its goal was under way as [lost] ended (S787), between two of its
  /// turns too, met or given up while the server was down included. Null when
  /// none was read: its record's stands.
  final bool? goalGoing;

  /// Whether it began once its record waited on it for [lost]'s loss
  /// ([TerminalRec.lossUnread]), as stored, so that it read [left] for it
  /// (S452). One begun before, while that loss was still being stored,
  /// tells it nothing, whenever its record takes it: what was left running
  /// wasn't read, and its record's word, older than the transcript, would
  /// stand for it. The read made for that loss decides it.
  final bool forLoss;

  @override
  bool get turn => true;

  @override
  bool get tellsRead => true;

  @override
  Cause get cause => const Cause(Asker.server, 'transcripts read');

  @override
  String get name => 'transcriptsRead';
}

/// The read of its transcript once hc lost its terminal [lost] gave no
/// answer (S452; startup.md, The agents after a restart): it failed, it
/// couldn't tell whether a turn was open, or it took longer than its
/// bound. That loss's restart goes by what its record last heard of that
/// terminal instead: its turn and the work it left running.
final class LossUnread extends AgentMove {
  const LossUnread(this.lost);

  final String lost;

  @override
  bool get turn => true;

  @override
  bool get tellsRead => true;

  @override
  Cause get cause => const Cause(Asker.server, 'its loss unread');

  @override
  String get name => 'lossUnread';
}

/// Its usage limit's question showed on its screen as a `/compact` of
/// Ruddr's went in (S219): its compaction goes back to owed, typed again
/// once its subscription has room, as Claude's wait goes on with the
/// conversation, never the command.
final class LimitMet extends AgentMove {
  const LimitMet();

  @override
  Cause get cause => const Cause(Asker.server, 'its usage limit');

  @override
  String get name => 'limitMet';
}

/// The server's restart, or hc's coming back: the record as stored, read
/// with hc's snapshot of the agent's terminals.
final class Recovered extends AgentMove {
  const Recovered(
    this.terminals, {
    this.finished = const [],
    this.sessionHeld = false,
    this.restart = true,
    this.held = 0,
  });

  /// How many messages the server holds for its agent that its record
  /// counts in no open batch, as a server before S168 held them, on disk
  /// alone: each is held anew at the restart, for its next held typing.
  final int held;

  /// Whether the server restarted: else hc came back while it ran, and
  /// what it held meanwhile stands, as a pause under way (S168).
  final bool restart;

  /// The terminals hc runs for the agent's chat, by their `ruddr.chat`
  /// label.
  final List<HcTerminal> terminals;

  /// The terminals hc keeps for the agent's chat that have finished, by the
  /// same label (S147): one of a launch still waiting ends that launch.
  final List<HcTerminal> finished;

  /// Whether a process holds Claude's session.
  final bool sessionHeld;

  @override
  Cause get cause => const Cause(Asker.server, 'restart');

  @override
  String get name => 'recovered';
}

/// A terminal as hc's snapshot has it (S156).
final class HcTerminal {
  const HcTerminal(
    this.address, {
    required this.createdAt,
    this.attempt,
    this.status = AgentState.unknown,
    this.asks = false,
    this.shells = false,
    this.named = false,
    this.launch,
    this.version,
    this.exitCode,
    this.killed = false,
    this.ownBlock = false,
    this.since,
    this.waitsFor,
  });

  final String address;

  /// Its `ruddr.attempt` label; null for one launched before S156.
  final int? attempt;

  /// Its `ruddr.try` label (S147): the id of the launch record that ran it;
  /// null for one launched before.
  final int? launch;

  /// Its `ruddr.cli` label (S147): the version of its program installed as
  /// it launched; null for one with none.
  final String? version;

  /// Its exit code, for one finished, as hc tells it.
  final int? exitCode;

  /// Whether someone ended it, for one finished ([ProcessEnded.killed]).
  final bool killed;

  /// Whether hc says it's blocked on what no Allow? answers
  /// ([Reported.ownBlock]).
  final bool ownBlock;

  /// When its status began, as hc tells it ([Reported.since]).
  final DateTime? since;
  final DateTime createdAt;
  final AgentState status;
  final bool asks;

  /// What it waits on you to allow ([Reported.waitsFor]).
  final WaitedFor? waitsFor;

  /// Whether hc says its turn's background shells still run ([Reported]).
  final bool shells;

  /// Whether its agent named its session, its `ruddr.session` label set
  /// ([SessionKnown]), maybe while hc was away.
  final bool named;
}

// Yours.

/// Pause, Pause now, Pause all, the archive's, the weekly pause, a
/// rename's or a coordinator's: [cause] says which, [now] hurries it.
final class Pause extends AgentMove {
  const Pause({
    this.why = PauseCause.you,
    this.now = false,
    this.sessionLeft,
    this.by,
    this.compactsFirst = false,
  });

  final PauseCause why;
  final bool now;

  /// Whether one over the threshold compacts before it stops, past its
  /// minute too (S708; [PauseRec.compactsFirst]): Pause all's, asked to.
  final bool compactsFirst;

  /// When its agent stops at the latest (S699; [PauseRec.by]), the same for
  /// every agent of the pull: a minute after yours, Pause all's or a
  /// coordinator's with its team. Null for one that waits for its turn's
  /// end.
  final DateTime? by;

  /// How long its agent has left to report its session, as its asker
  /// counts it from its terminal's start (§21); none, the machine's whole
  /// wait. None left ends it at once, as Stop does.
  final Duration? sessionLeft;

  @override
  Cause get cause => Cause(
    switch (why) {
      PauseCause.weekly || PauseCause.server => Asker.server,
      _ => Asker.you,
    },
    now ? 'Pause now' : _pauseWhy(why),
  );

  @override
  String get name => 'pause';
}

String _pauseWhy(PauseCause why) => switch (why) {
  PauseCause.you => 'Pause',
  PauseCause.pauseAll => 'Pause all',
  PauseCause.archive => 'Archive',
  PauseCause.weekly => 'the weekly pause',
  PauseCause.rename => 'the rename',
  PauseCause.team => 'its coordinator\'s pause',
  PauseCause.server => 'its move failed',
};

/// Cancel of a pause.
final class CancelPause extends AgentMove {
  const CancelPause();

  @override
  Cause get cause => const Cause(Asker.you, 'Cancel');

  @override
  String get name => 'cancel';
}

/// Resume, Resume all, the restart's, the rename's or a unit's.
final class Resume extends AgentMove {
  const Resume({this.why = ResumeCause.you, this.pull});

  final ResumeCause why;

  /// The pull it answers ([answers]): Resume all's always has one, the first
  /// with none given, so that one asked without it brings back nobody once
  /// Pause all was pulled. Yours, asked as you ask it, has none.
  final int? pull;

  @override
  int? get answers => pull ?? (why == ResumeCause.all ? 0 : null);

  @override
  Cause get cause => switch (why) {
    ResumeCause.you => const Cause(Asker.you, 'Resume'),
    ResumeCause.all => const Cause(Asker.you, 'Resume all'),
    ResumeCause.restart => const Cause(Asker.server, 'a message waits'),
    ResumeCause.rename => const Cause(Asker.server, 'the rename'),
    ResumeCause.message => const Cause(Asker.you, 'your message'),
    ResumeCause.note => const Cause(Asker.you, 'your note'),
    ResumeCause.unit => const Cause(Asker.server, 'a unit waits'),
    ResumeCause.handback => const Cause(
      Asker.server,
      'its next agent didn\'t come in',
    ),
    ResumeCause.routine => const Cause(Asker.server, 'its routine runs'),
    ResumeCause.work => const Cause(Asker.server, 'work came for it'),
  };

  @override
  bool get bringsWork => switch (why) {
    ResumeCause.work ||
    ResumeCause.note ||
    ResumeCause.unit ||
    ResumeCause.routine => true,
    ResumeCause.restart ||
    ResumeCause.message ||
    ResumeCause.you ||
    ResumeCause.all ||
    ResumeCause.rename ||
    ResumeCause.handback => false,
  };

  @override
  String get name => 'resume';
}

/// Archive: [at] its project's, for a chat that goes with it (S837); now for
/// one by itself.
final class Archive extends AgentMove {
  const Archive({this.at});

  final DateTime? at;

  @override
  Cause get cause => const Cause(Asker.you, 'Archive');

  @override
  String get name => 'archive';
}

/// Brought in again (§8.5), its first launch's answer lost and its wait
/// for a terminal over: that launch, of the same attempt, runs again,
/// waiting for hc's answer as it did (S168, today's replay of a stuck
/// chat). So does a new chat's, its launch [sent] again by its id (S629),
/// where hc's answer was lost so, or a restart found hc never took it.
final class Rerun extends AgentMove {
  const Rerun({this.sent = false});

  /// Whether its launch was sent again, else its session brought in again.
  final bool sent;

  @override
  Cause get cause =>
      Cause(Asker.you, sent ? 'its launch sent again' : 'brought in again');

  @override
  String get name => 'rerun';
}

/// Reopen.
final class Reopen extends AgentMove {
  const Reopen({this.pull = 0});

  /// The pull it answers ([answers]): a coordinator's members reopen once
  /// it's back (S776).
  final int pull;

  @override
  int? get answers => pull;

  @override
  Cause get cause => const Cause(Asker.you, 'Reopen');

  @override
  String get name => 'reopen';
}

/// Your message to it, or an @ naming it.
final class YourMessage extends AgentMove {
  const YourMessage({
    this.sessionKept = false,
    this.handsOver = false,
    this.asItStands = false,
    this.behindYours = false,
  });

  /// An ended chat's session to resume found on disk, as its newest
  /// transcript's (S111), though its terminal never named one to it.
  final bool sessionKept;

  /// Whether it moves the chat to the agent picked for it (S650): the
  /// answer asked once, as it came, of whether that agent takes it. Without
  /// it, the message goes as with none picked; the machine never reads the
  /// pick to tell.
  final bool handsOver;

  /// Whether it's a command that begins no work, `/compact`, which its agent
  /// runs as it stands: no launch of Ruddr's goes ahead of it (S782).
  final bool asItStands;

  /// Whether its agent is owed something you wrote before it, as a note hc
  /// refused: it's held, and goes in behind that (YoursOwed; S967).
  final bool behindYours;

  @override
  Cause get cause => const Cause(Asker.you, 'your message');

  @override
  String get name => 'yourMessage';
}

/// Your note or answer on its decision, page or review, owed to it as it
/// goes (S462; §21): it wakes what your message wakes, and holds nothing,
/// as the note waits there, typed once its agent is ready.
final class YourNote extends AgentMove {
  const YourNote({
    this.sessionKept = false,
    this.handsOver = false,
    this.goesIn = false,
    this.back = false,
    this.ahead = false,
    this.yours = true,
    this.form,
    this.said,
    this.gives,
    this.held,
  });

  /// As [YourMessage.sessionKept].
  final bool sessionKept;

  /// As [YourMessage.handsOver].
  final bool handsOver;

  /// Whether the server types it now (AgentService.typeFor): as your message
  /// does, it goes in as an ask, which its line proves (S853), and into an agent
  /// that pauses, short of its mark, whose pause waits for its turn (S685).
  final bool goesIn;

  /// Whether what [goesIn] was in its agent's queue, and is typed back there
  /// after the pull that took it out with yours (AgentService.typeBack; S857):
  /// it goes in whatever waits for that agent by now, a pause or a held message.
  final bool back;

  /// Whether what [goesIn] goes ahead of what's held for that agent, as you
  /// wrote it before that (S967).
  final bool ahead;

  /// Whether what [goesIn] is yours: a line of the server's, as a member's ask
  /// or a routine's run, goes into no agent that pauses.
  final bool yours;

  /// All that the lane tells of a message as it types it ([Sending]), known by
  /// now of one that [goesIn]: its line's form and its words. So one write goes
  /// before hc types it, not two.
  final String? form;
  final Said? said;

  /// As [AskRec.gives].
  final String? gives;

  /// The row that keeps what goes [back], as [AskRec.held] (S934).
  final int? held;

  @override
  bool get bringsWork => true;

  @override
  Cause get cause => yours
      ? const Cause(Asker.you, 'your note')
      : const Cause(Asker.server, 'a note');

  @override
  String get name => 'yourNote';
}

/// Another agent's message to it, or the server's line: a mail, a watch
/// line, a unit's line. While it moves, as through a fresh start, it's
/// held, and goes in once its new terminal is ready.
final class TheirMessage extends AgentMove {
  const TheirMessage({this.handsOver = false});

  /// As [YourMessage.handsOver].
  final bool handsOver;

  @override
  Cause get cause => const Cause(Asker.agent, 'another agent\'s message');

  @override
  String get name => 'theirMessage';
}

/// A message the service held for it another way (S168; the writer map's
/// `held`): one typed back after a pull that hc refused, the server's own
/// notes kept first, a message waiting for a member an @ named. It waits
/// with the held ones, kept already: no [Hold] is asked.
final class Held extends AgentMove {
  const Held({
    this.yours = true,
    this.handsOver = false,
    this.asItStands = false,
  });

  /// Whether it's a message of yours that a pausing agent still takes
  /// (S685), where any other waits until it's back.
  final bool yours;

  /// As [YourMessage.handsOver]: yours waiting for a member an @ named,
  /// asked as it came, as any of yours (S650).
  final bool handsOver;

  /// As [YourMessage.asItStands].
  final bool asItStands;

  @override
  Cause get cause => const Cause(Asker.server, 'held');

  @override
  String get name => 'held';
}

/// What's held for it, counted anew (S168): its batches [gone] close, and
/// each message that waits still is held again, [yours] or not as [Held]
/// says, in one move, so none of them reads as gone in between (S708).
final class HeldAnew extends AgentMove {
  const HeldAnew({
    required this.gone,
    required this.yours,
    this.asItStands = const {},
  });

  final List<int> gone;

  /// Whether each message that waits still is yours, oldest first.
  final List<bool> yours;

  /// Which of them, by their places there, its agent runs as it stands
  /// ([YourMessage.asItStands]).
  final Set<int> asItStands;

  @override
  Cause get cause => const Cause(Asker.server, 'held, counted anew');

  @override
  String get name => 'heldAnew';
}

/// Compact now.
final class CompactNow extends AgentMove {
  const CompactNow({this.focus = '', this.by = Asker.you});

  /// What its coordinator asks it to carry on from (S165): what comes for
  /// it once its `/compact` is typed waits behind it (S296, R2). None for
  /// yours.
  final String focus;

  /// You, or its coordinator's agent, by its name (rollback/p1 A).
  final Asker by;

  @override
  Cause get cause => by == Asker.you
      ? const Cause(Asker.you, 'Compact now')
      : Cause(by, 'its coordinator compacts it');

  @override
  String get name => 'compactNow';
}

/// Start fresh, yours, its coordinator's (S101) or, at its next rest, its
/// role's (S125); or its routine's, before a run (S705), at its rest now or
/// not at all.
final class StartFresh extends AgentMove {
  const StartFresh({this.byRole = false, this.by = Asker.you})
    : forRoutine = false;

  const StartFresh.forRoutine()
    : byRole = false,
      forRoutine = true,
      by = Asker.server;

  final bool byRole;

  /// Whether a run of its routine asks it: refused, owing nothing, unless
  /// its agent rests with nothing it left running
  /// ([AgentRecord.restsForLaunch]), as its run goes on in the conversation
  /// where a fresh start would end that.
  final bool forRoutine;

  /// Who asked it: you, or its coordinator's agent, whose start of one
  /// with nothing running waits while Pause all stands (S696).
  final Asker by;

  @override
  Cause get cause => forRoutine
      ? const Cause(Asker.server, 'its routine starts fresh')
      : byRole
      ? const Cause(Asker.server, 'its role starts fresh')
      : by == Asker.you
      ? const Cause(Asker.you, 'Start fresh')
      : Cause(by, 'its coordinator starts it fresh');

  @override
  String get name => 'startFresh';
}

/// Undo of a Start fresh: back on the earlier session.
final class UndoFresh extends AgentMove {
  const UndoFresh({this.anew = false});

  /// Whether it begins a new session (S770): that Start fresh left none with
  /// anything in it to go back to.
  final bool anew;

  @override
  Cause get cause => const Cause(Asker.you, 'Undo');

  @override
  String get name => 'undoFresh';
}

/// Your pick of what it runs on; [runsOnIt] when it runs on that already.
final class Pick extends AgentMove {
  const Pick(
    this.choice, {
    this.runsOnIt = false,
    this.by = Asker.you,
    this.named,
  });

  final RunsOn choice;
  final bool runsOnIt;

  /// Who picked it: you, or a coordinator's agent for its member (L213).
  final Asker by;

  /// Its model as it was picked, by its name in its agent's list, which
  /// its log row names (S167).
  final String? named;

  @override
  Cause get cause => Cause(
    by,
    runsOnWords(named ?? choice.model, choice.effort, between: ' '),
  );

  @override
  String get name => 'pick';
}

/// Your pick's cancel.
final class DropPick extends AgentMove {
  const DropPick();

  @override
  Cause get cause => const Cause(Asker.you, 'pick dropped');

  @override
  String get name => 'dropPick';
}

/// Another agent picked to take it over with its next message (S650;
/// other-agents.md, *A chat moves to another agent*); [next] null takes
/// back the one waiting, as its own agent picked again does. Picked while
/// the chat is on its way to another, it calls that move off (S746): the
/// chat goes to [next] instead, or stays with the agent it was leaving.
final class PickAgent extends AgentMove {
  const PickAgent(this.next, {this.by = Asker.you});

  final NextChoice? next;

  /// Who picked it: you, or a coordinator's agent for its member.
  final Asker by;

  @override
  Cause get cause => Cause(by, switch (next) {
    final next? => '${next.kind.name} with its next message',
    null => 'its own agent again',
  });

  @override
  String get name => 'pickAgent';
}

/// The last message held for it cancelled, while another agent waits to
/// take the chat over with it (S650; [Choices.handover]): nothing is left
/// for that agent, so its move waits again for a message, as a pick
/// starts nothing.
final class HeldCancelled extends AgentMove {
  const HeldCancelled();

  @override
  Cause get cause => const Cause(Asker.you, 'its message cancelled');

  @override
  String get name => 'heldCancelled';
}

/// A role given to it, [role] null for none; [hasIt] when it has it
/// already.
final class TakeRole extends AgentMove {
  const TakeRole(this.role, {this.hasIt = false, this.by = Asker.you});

  final String? role;
  final bool hasIt;

  /// Who gave it: you, or a coordinator's agent for its member.
  final Asker by;

  @override
  Cause get cause => Cause(by, 'role ${role ?? 'none'}');

  @override
  String get name => 'takeRole';
}

/// Stop: its process ends.
final class Stop extends AgentMove {
  const Stop();

  @override
  Cause get cause => const Cause(Asker.you, 'Stop');

  @override
  String get name => 'stop';
}

/// Resume all, as it's pulled, lets go of Pause all's hold on a chat it
/// paused (S161, as before): it's held no longer, and resumes in its turn
/// of Resume all's order.
final class LetGo extends AgentMove {
  const LetGo({this.pull = 0});

  /// The pull it lets go of ([answers]).
  final int pull;

  @override
  int? get answers => pull;

  @override
  Cause get cause => const Cause(Asker.you, 'Resume all');

  @override
  String get name => 'letGo';
}

/// Resume all couldn't bring back a chat it let go of (S699): it stays
/// paused as yours, held by no Pause all, and is on its way no longer.
final class NotBack extends AgentMove {
  const NotBack();

  @override
  Cause get cause => const Cause(Asker.server, 'it didn\'t come back');

  @override
  String get name => 'notBack';
}

/// Delete.
final class Delete extends AgentMove {
  const Delete();

  @override
  Cause get cause => const Cause(Asker.you, 'Delete');

  @override
  String get name => 'delete';
}

/// A bring-in of its session found its [terminal] live, hc reporting it
/// late, [status] hc's word on it: an ended chat takes it as its own and
/// runs on it, as before (§8.5).
final class TakeIn extends AgentMove {
  const TakeIn(this.terminal, {this.status = AgentState.unknown});

  final String terminal;
  final AgentState status;

  @override
  Cause get cause => const Cause(Asker.you, 'a bring-in of its session');

  @override
  String get name => 'takeIn';
}

/// A member detached from its team: an ended one is paused on its last
/// session.
final class Detach extends AgentMove {
  const Detach();

  @override
  Cause get cause => const Cause(Asker.you, 'Detach');

  @override
  String get name => 'detach';
}

/// How a record begins (S156).
sealed class FirstMove {
  const FirstMove(this.kind);

  final AgentKind kind;

  Cause get cause;
}

/// A launch: a new chat, a member, a coordinator.
final class FirstLaunch extends FirstMove {
  const FirstLaunch(
    super.kind, {
    this.why = 'a new chat',
    this.by = Asker.you,
  });

  final String why;

  /// Who launched it: you, or a coordinator's agent for its member.
  final Asker by;

  @override
  Cause get cause => Cause(by, why);
}

/// A bring-in of a session that runs elsewhere, its wait at [step].
final class BringIn extends FirstMove {
  const BringIn(
    super.kind, {
    this.step = ComingIn.loading,
    this.why = 'Bring in',
    this.by = Asker.you,
  });

  final ComingIn step;
  final String why;

  /// Who brought it in: you, or a coordinator's agent for its member.
  final Asker by;

  @override
  Cause get cause => Cause(by, why);
}

/// A bring-in of a session that runs nowhere (S944; agents.md, *Bring in*):
/// it comes in at rest, with no agent started for it, till work comes to it
/// ([AgentRecord.asleep]).
final class BringInAtRest extends FirstMove {
  const BringInAtRest(
    super.kind, {
    this.why = 'Bring in',
    this.by = Asker.you,
  });

  final String why;

  /// Who brought it in: you, or a coordinator's agent for its member.
  final Asker by;

  @override
  Cause get cause => Cause(by, why);
}

/// What a move asks the service to do once its record is stored (S156).
/// Each effect's outcome comes back as a move; none writes the record.
sealed class AgentEffect {
  const AgentEffect();
}

/// What a launch is: a handover's is the next agent's (S650), on its own
/// new session, or on the one it had when the chat goes back to it.
enum LaunchKind { first, resume, fresh, undo, handover }

/// Runs the agent in hc for [attempt], its terminal labelled
/// `ruddr.attempt=<attempt>`: on its session for a resume, the pick and
/// the role it takes with it; a handover's, the agent it moves to,
/// [next], which names what it runs on itself, with no [pick]. One that
/// [begins] a session of its own names none the chat has (S763;
/// [MoveRec.anew]).
/// One [asItRan] keeps the model its session has (S785; [MoveRec.asItRan]).
final class Launch extends AgentEffect {
  const Launch(
    this.attempt,
    this.kind, {
    this.pick,
    this.role,
    this.next,
    this.begins = false,
    this.asItRan = false,
  });

  final int attempt;
  final LaunchKind kind;
  final RunsOn? pick;
  final RoleChoice? role;
  final NextChoice? next;
  final bool begins;
  final bool asItRan;

  @override
  bool operator ==(Object other) =>
      other is Launch &&
      other.attempt == attempt &&
      other.kind == kind &&
      _sameJson(other.pick?.toJson(), pick?.toJson()) &&
      other.role == role &&
      other.next == next &&
      other.begins == begins &&
      other.asItRan == asItRan;

  @override
  int get hashCode => Object.hash(attempt, kind, role);

  @override
  String toString() =>
      'Launch($attempt, ${kind.name}${pick == null ? '' : ', pick'}'
      '${role == null ? '' : ', role ${role!.role}'}'
      '${begins ? ', begins' : ''}'
      '${asItRan ? ', as it ran' : ''})';
}

/// Finds hc's terminal of [attempt], asking [Launched] for it, else runs
/// [attempt]'s launch again.
final class Replay extends AgentEffect {
  const Replay(this.attempt);

  final int attempt;

  @override
  bool operator ==(Object other) => other is Replay && other.attempt == attempt;

  @override
  int get hashCode => attempt.hashCode;

  @override
  String toString() => 'Replay($attempt)';
}

/// Ends terminal [terminal].
final class EndTerminal extends AgentEffect {
  const EndTerminal(this.terminal);

  final String terminal;

  @override
  bool operator ==(Object other) =>
      other is EndTerminal && other.terminal == terminal;

  @override
  int get hashCode => terminal.hashCode;

  @override
  String toString() => 'EndTerminal($terminal)';
}

/// Interrupts terminal [terminal]'s turn, as Pause now does.
final class Interrupt extends AgentEffect {
  const Interrupt(this.terminal);

  final String terminal;

  @override
  bool operator ==(Object other) =>
      other is Interrupt && other.terminal == terminal;

  @override
  int get hashCode => terminal.hashCode;

  @override
  String toString() => 'Interrupt($terminal)';
}

/// Stops the turn of the agent on terminal [terminal], the pause of [attempt]
/// compacting it before it stops (S708), answered by [TurnCut].
final class CutTurn extends AgentEffect {
  const CutTurn(this.attempt, this.terminal);

  final int attempt;
  final String terminal;

  @override
  bool operator ==(Object other) =>
      other is CutTurn &&
      other.attempt == attempt &&
      other.terminal == terminal;

  @override
  int get hashCode => Object.hash(attempt, terminal);

  @override
  String toString() => 'CutTurn($attempt, $terminal)';
}

/// What [TypeIn] types.
enum Typing {
  /// The message just asked.
  message,

  /// Every held message, in order.
  held,

  /// "Continue where you stopped."
  resumeNote,

  /// `/compact`.
  compact,

  /// The pending pick.
  pick,

  /// `/loop <its words>`: its session's loop at its own pace, set again
  /// once its resumed agent first rests, as Claude drops it on a resume
  /// (S532; goals.md, A resume brings each back as it ran;
  /// TerminalRec.owesLoop), and Grok's at an interval too, with it (S541).
  loop,

  /// `/goal resume`: its session's goal, active as its process ended, put
  /// back going once its resumed agent first rests, as Grok pauses it as
  /// its process ends (S541; goals.md, A resume brings each back as it
  /// ran; TerminalRec.owesGoal).
  goal,

  /// Its agent's own command for the auto-compact window its settings save
  /// for the model it runs on, Claude's `/autocompact <tokens>` or
  /// `/autocompact auto`, at its rest once that window is another than the
  /// one its session runs with (S596; TerminalRec.windows,
  /// AskRec.window), as a running session takes a window its settings save
  /// only so.
  window,
}

/// Types [what] into terminal [terminal], for [attempt] when its outcome
/// answers a Typing step. A message, the held ones and the try's note are
/// asks: [ask] names it, and the lane's reports on it name it too.
final class TypeIn extends AgentEffect {
  const TypeIn(this.terminal, this.what, {this.attempt, this.ask, this.batch});

  final String terminal;
  final Typing what;
  final int? attempt;
  final int? ask;

  /// The held batch a held typing types, as its [HeldGone] names it.
  final int? batch;

  @override
  bool operator ==(Object other) =>
      other is TypeIn &&
      other.terminal == terminal &&
      other.what == what &&
      other.attempt == attempt &&
      other.ask == ask &&
      other.batch == batch;

  @override
  int get hashCode => Object.hash(terminal, what, attempt, ask, batch);

  @override
  String toString() =>
      'TypeIn($terminal, ${what.name}'
      '${attempt == null ? '' : ', attempt $attempt'}'
      '${ask == null ? '' : ', ask $ask'}'
      '${batch == null ? '' : ', batch $batch'})';
}

/// Keeps the message just asked for later, in order: it goes in with
/// [Typing.held].
final class Hold extends AgentEffect {
  const Hold();

  @override
  bool operator ==(Object other) => other is Hold;

  @override
  int get hashCode => 0;

  @override
  String toString() => 'Hold';
}

/// Asks whether a pause compacts first, answered by [PauseCompacts].
final class CheckPauseCompaction extends AgentEffect {
  const CheckPauseCompaction(this.attempt);

  final int attempt;

  @override
  bool operator ==(Object other) =>
      other is CheckPauseCompaction && other.attempt == attempt;

  @override
  int get hashCode => attempt.hashCode;

  @override
  String toString() => 'CheckPauseCompaction($attempt)';
}

/// Asks to be told once the step its agent is on is over, for the pause of
/// [attempt] (S699), answered by [PauseStepOver]: at once for one on none.
final class CheckPauseStep extends AgentEffect {
  const CheckPauseStep(this.attempt);

  final int attempt;

  @override
  bool operator ==(Object other) =>
      other is CheckPauseStep && other.attempt == attempt;

  @override
  int get hashCode => attempt.hashCode;

  @override
  String toString() => 'CheckPauseStep($attempt)';
}

/// Asks [move] once [after] has passed.
final class After extends AgentEffect {
  const After(this.after, this.move);

  final Duration after;
  final AttemptMove move;

  @override
  bool operator ==(Object other) =>
      other is After &&
      other.after == after &&
      other.move.runtimeType == move.runtimeType &&
      other.move.attempt == move.attempt;

  @override
  int get hashCode => Object.hash(after, move.runtimeType, move.attempt);

  @override
  String toString() => 'After($after, ${move.name} ${move.attempt})';
}

/// Asks its resume for the message that woke it from its end (S111), or
/// your note (S462), once its pause at its end is stored: it reads paused,
/// then resuming, as before.
final class Wake extends AgentEffect {
  const Wake([this.why = ResumeCause.message]);

  /// What woke it: your message or your note.
  final ResumeCause why;

  @override
  bool operator ==(Object other) => other is Wake && other.why == why;

  @override
  int get hashCode => Object.hash(2, why);

  @override
  String toString() =>
      why == ResumeCause.message ? 'Wake' : 'Wake(${why.name})';
}

/// The message the app sent as [send] is typed (S307): its turn ask's own
/// line, chat item [line], proved it (S207, S296). Its store writes it
/// with the record, in the same transaction.
final class SendTyped extends AgentEffect {
  const SendTyped(this.send, this.line);

  final String send;
  final String line;

  @override
  bool operator ==(Object other) =>
      other is SendTyped && other.send == send && other.line == line;

  @override
  int get hashCode => Object.hash(send, line);

  @override
  String toString() => 'SendTyped($send, $line)';
}

/// Turn ask [ask]'s message went in, as chat item [line] of its transcript
/// shows, written [at], at [place] (S857): its agent took it, or, [queued], has
/// it in its own queue, so it goes from wherever it waited: its watch, and its
/// held row, [held], by its ask. Told once for its enqueue and once as it's
/// taken, whatever words others share with it. One no line draws is told by
/// [WentInUnseen].
final class WentIn extends AgentEffect {
  const WentIn(
    this.ask, {
    required this.terminal,
    required this.line,
    required this.at,
    this.held,
    this.send,
    this.queued = false,
    this.place,
  });

  final int ask;

  /// The one it was typed into.
  final String terminal;
  final String line;
  final DateTime at;
  final int? held;
  final String? send;
  final bool queued;
  final TranscriptPlace? place;

  @override
  bool operator ==(Object other) =>
      other is WentIn &&
      other.ask == ask &&
      other.line == line &&
      other.queued == queued;

  @override
  int get hashCode => Object.hash(ask, line, queued);

  @override
  String toString() =>
      'WentIn(ask $ask, $line${held == null ? '' : ', held $held'}'
      '${send == null ? '' : ', $send'}${queued ? ', queued' : ''})';
}

/// No line of your send [send] comes any more, which stands in its chat with
/// none (S752): one of a later message came, or its terminal ended and its
/// transcripts were read. Its store writes that with the record, in the same
/// transaction.
final class Lineless extends AgentEffect {
  const Lineless(this.send);

  final String send;

  @override
  bool operator ==(Object other) => other is Lineless && other.send == send;

  @override
  int get hashCode => send.hashCode;

  @override
  String toString() => 'Lineless($send)';
}

/// Turn ask [ask]'s message, known by its [form], went in [at], and no line
/// of its transcript draws it (S752): its agent wrote none, wrote one that
/// draws nothing, or took a later message past it. What you sent stands in
/// its chat all the same, and the send the app gave it as [send] is typed.
/// Its store writes that with the record, in the same transaction. A line that
/// says it in other words stands past [after]; none does where its own line
/// is known to draw nothing.
final class WentInUnseen extends AgentEffect {
  const WentInUnseen(
    this.ask, {
    required this.at,
    this.form,
    this.send,
    this.held,
    this.after,
  });

  final int ask;
  final DateTime at;
  final String? form;
  final String? send;

  /// Its held row, by its id ([AskRec.held]).
  final int? held;
  final Place? after;

  @override
  bool operator ==(Object other) =>
      other is WentInUnseen &&
      other.ask == ask &&
      other.at == at &&
      other.form == form &&
      other.send == send &&
      other.after == after;

  @override
  int get hashCode => Object.hash(ask, at, form, send, after);

  @override
  String toString() =>
      'WentInUnseen($ask, $at${send == null ? '' : ', $send'})';
}

/// A handover to [to] failed (S650): the chat is back on the agent it
/// left, [left], which the move of [attempt] had stopped, and what moved
/// it goes back, said [why]: your message to its box, refused; another
/// agent's mail, a note or an answer to the agent it left, once that one
/// is back, waking it where it would with none picked (the coordinator's
/// ruling, point 5).
final class HandoverFailed extends AgentEffect {
  const HandoverFailed(
    this.attempt,
    this.left,
    this.to,
    this.why, {
    this.terminal,
    this.asleep = false,
  });

  final int attempt;
  final AgentKind left;

  /// The agent it didn't move to.
  final AgentKind to;
  final String why;

  /// The terminal that one had come up in and ended (S738), its chat's no
  /// longer; null for one that never came up.
  final String? terminal;

  /// Whether the agent it left was paused, ended or interrupted as it
  /// moved, and stays so: what waited for the move wakes it where it would
  /// with none picked. One the move stopped resumes by itself ([Wake]), and
  /// one whose next agent a pause has ended since stays paused for it.
  final bool asleep;

  @override
  bool operator ==(Object other) =>
      other is HandoverFailed &&
      other.attempt == attempt &&
      other.left == left &&
      other.to == to &&
      other.why == why &&
      other.terminal == terminal &&
      other.asleep == asleep;

  @override
  int get hashCode => Object.hash(attempt, left, to, why, terminal, asleep);

  @override
  String toString() =>
      'HandoverFailed($attempt, ${left.name}, ${to.name}, $why'
      '${terminal == null ? '' : ', on $terminal'}'
      '${asleep ? ', asleep' : ''})';
}

/// A move to another agent, not in yet, was called off by another pick
/// (S746): nothing of the agent it went to runs, and the chat goes to the
/// one picked since, or is again the one's it was leaving. What waited for
/// that agent waits on.
final class HandoverCalledOff extends AgentEffect {
  const HandoverCalledOff(
    this.to, {
    this.terminal,
    this.back = false,
    this.asleep = false,
  });

  /// The agent it doesn't move to, whose launch its row was moved for; null
  /// where that one's launch hadn't begun, and the row is the first agent's
  /// still.
  final AgentKind? to;

  /// The terminal that one had come up in, ended; null for one that never
  /// came up.
  final String? terminal;

  /// Whether the chat is again the agent's it was leaving, picked again,
  /// and whether that one stays [asleep], as it was before the move, for
  /// what waits to wake where it would.
  final bool back;
  final bool asleep;

  @override
  bool operator ==(Object other) =>
      other is HandoverCalledOff &&
      other.to == to &&
      other.terminal == terminal &&
      other.back == back &&
      other.asleep == asleep;

  @override
  int get hashCode => Object.hash(to, terminal, back, asleep);

  @override
  String toString() =>
      'HandoverCalledOff(${to?.name}'
      '${terminal == null ? '' : ', on $terminal'}'
      '${back ? ', back' : ''}${asleep ? ', asleep' : ''})';
}

/// Forgets the chat: Delete.
final class Forget extends AgentEffect {
  const Forget();

  @override
  bool operator ==(Object other) => other is Forget;

  @override
  int get hashCode => 1;

  @override
  String toString() => 'Forget';
}

bool _sameJson(Object? a, Object? b) => jsonEncode(a) == jsonEncode(b);
