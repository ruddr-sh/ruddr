import 'lines_read.dart';

/// A transcript the server writes itself (S317; grok/p2 B), for an agent
/// that writes none of its own conversation as lines it can read, as
/// Grok's (AgentProgram.mirror): what the agent keeps of its session is
/// followed live ([follow]), each line of it written to the server's file
/// as it comes, which the agent's adapter reads as any agent's transcript;
/// and at each rest hc reports, what it keeps beside its conversation is
/// read ([read]), and the lines it adds ([MirrorRests.linesFor]) go to a file
/// of the server's own that [follow] takes in where their times fall among the
/// conversation's. Only [follow] and [read] know where the agent keeps its
/// session: another source replaces them alone.
abstract interface class TranscriptMirror {
  /// [session]'s conversation, under [home], the agent's own folder: each
  /// line of it, then each that's new or changed since, by its `id`, as
  /// the agent writes it, until the subscription is cancelled; with the
  /// lines of [restLines], the server's own file of them ([rests]),
  /// each where its time falls among the conversation's, once a read that
  /// started after it was written has gone through.
  ///
  /// Its lines' error is a [MirrorException] when the agent's session
  /// can't be followed here, as with none of its agent's own programs its
  /// reader runs on; a [MirrorWaits], which ends nothing, while it waits
  /// for what Ruddr fetches for that reader.
  MirrorFollow follow(
    String home,
    String session, {
    required String restLines,
  });

  /// [session]'s conversation under [home] as the agent keeps it now, its
  /// lines as [follow] gives them first, those of [restLines] among them,
  /// once (S348); null for a session [home] holds none of.
  ///
  /// Throws [MirrorException] when the agent's session can't be read here.
  Future<List<Map<String, Object?>>?> readOnce(
    String home,
    String session, {
    required String restLines,
  });

  /// The version of the lines [follow] gives: one more with each change of
  /// what it gives of a session it gave before, as S348's window on what a
  /// session runs on, so a session no terminal follows is read once again
  /// (TranscriptMirrors.catchUp).
  int get linesVersion;

  /// What the agent keeps of [session] beside its conversation, under
  /// [home], now: each file's text by its name. A file it keeps none of is
  /// left out.
  Future<Map<String, String>> read(String home, String session);

  /// When the message that [line], one of a session's transcript, tells went
  /// in; null for any other line.
  DateTime? sentAt(String line);

  /// When the turn before [message], a line of a session's that tells one that
  /// went in ([sentAt]), ended, as [files], what its agent keeps beside its
  /// conversation ([read]), tell it (S880): the turn of the messages before it,
  /// [sent]. Null for one that went in as that turn went on, where they tell no
  /// end, or for a message its agent wrote itself, as it goes on with its work.
  DateTime? endBefore(
    String message,
    Map<String, String> files, {
    required List<DateTime> sent,
  });

  /// What a session's turns ran on, as [line], one of its transcript, tells
  /// it: the model, and the context it gave them, its reader read in its
  /// store (S499); null for any other line.
  MirrorRunsOn? ranOn(String line);

  /// [line] as it's written after the transcript's lines so far, [sent] of
  /// which are messages that went in ([sentAt]), or over [held], the line of
  /// its id among them (S674): a transcript only grows, so a line read late
  /// stands after ones it comes before, and says so, as the end of a turn of
  /// Grok's does once the next message is written. [line] itself for one that
  /// stands where it comes.
  Map<String, Object?> placed(
    Map<String, Object?> line, {
    required String? held,
    required int sent,
  });

  /// The lines [line] adds before it as it's written over [held], the
  /// line of its id its transcript holds, at [at] (S531): the steps its
  /// change tells that no line of the agent's own does, each with an `id`
  /// of its own and its time, `at`, as Grok's goal paused or resumed. None
  /// for a change that tells none.
  List<Map<String, Object?>> stepsOver(
    String held,
    Map<String, Object?> line,
    DateTime at,
  );

  /// What [step], one [stepsOver] gave, stands for once the process that
  /// made it ended before its terminal rested (S541): a step its agent's
  /// end makes as well as you, as Grok's pause of its active goal, waits
  /// for its terminal's next rest, which only yours reaches, and is this
  /// once that process ended first, or once the change came while none
  /// ran, as a resume's first read finds it. Null for a step that goes at
  /// once, as it came.
  Map<String, Object?>? endedBefore(Map<String, Object?> step);

  /// What a session's rest lines told before any was written: each goes into
  /// it as it's read ([MirrorRests.take]).
  MirrorRests rests();
}

/// What the rest lines of a mirrored session told so far, each taken in order
/// (S868): what was written is told by those lines alone, so a read again, or
/// after a restart, adds nothing twice.
abstract interface class MirrorRests implements LinesTold {
  /// The lines [session]'s rest lines gain from [rest], one read of
  /// [TranscriptMirror.read]'s at a rest hc reported: none when it adds
  /// nothing. Each has an `id` and the time it falls at, `at`; it's taken once
  /// it's read back, as any other.
  List<String> linesFor(String session, MirrorRest rest);
}

/// What the transcript of a mirrored session told so far, each line taken in
/// order (S868), as its [mirror] reads it: when each message went in, [sent],
/// and what its turns ran on last, [runsOn].
final class MirrorTold implements LinesTold {
  MirrorTold(this.mirror);

  final TranscriptMirror mirror;
  final sent = <DateTime>[];
  MirrorRunsOn? runsOn;

  @override
  void take(String line) {
    if (mirror.sentAt(line) case final at?) sent.add(at);
    runsOn = mirror.ranOn(line) ?? runsOn;
  }
}

/// One rest of a mirrored agent (MirrorRests.linesFor): the state hc
/// reported, `done`, `idle` or `blocked`, and what a block is on, [kind],
/// as hc says it (S318); when, [at]; when its agent
/// started to work before it, [started], where the server saw it; when
/// each message of its session went in by then, [sent], and what its
/// turns ran on, [runsOn], as its transcript tells them
/// ([MirrorTold]); and what the agent kept then beside its conversation
/// ([files], TranscriptMirror.read). As JSON, a line of a kit's rests
/// recording (S317).
final class MirrorRest {
  const MirrorRest({
    required this.state,
    required this.at,
    required this.files,
    this.kind,
    this.started,
    this.sent = const [],
    this.runsOn,
  });

  /// [json] as [toJson] writes it; null for a line that isn't one.
  static MirrorRest? fromJson(Object? json) => switch (json) {
    {
      'state': final String state,
      'at': final String at,
      'files': final Map<String, Object?> files,
    } =>
      switch ((DateTime.tryParse(at), json['started'])) {
        (final at?, final String? started) => MirrorRest(
          state: state,
          kind: switch (json['kind']) {
            final String kind => kind,
            _ => null,
          },
          at: at.toUtc(),
          started: started == null ? null : DateTime.tryParse(started)?.toUtc(),
          sent: [
            if (json['sent'] case final List<Object?> sent)
              for (final at in sent)
                if (at is String && DateTime.tryParse(at) != null)
                  DateTime.parse(at).toUtc(),
          ],
          runsOn: switch (json['runsOn']) {
            {'model': final String model} && final Map<String, Object?> on => (
              model: model,
              context: switch (on['context']) {
                final String context => context,
                _ => null,
              },
            ),
            _ => null,
          },
          files: {
            for (final MapEntry(:key, :value) in files.entries)
              if (value is String) key: value,
          },
        ),
        _ => null,
      },
    _ => null,
  };

  final String state;

  /// What a `blocked` rest is on, hc's word for it: `permission`, or
  /// `auth`, a sign-in (S318's probe); null for another rest, or one hc
  /// names nothing of.
  final String? kind;

  final DateTime at;
  final DateTime? started;
  final List<DateTime> sent;
  final MirrorRunsOn? runsOn;
  final Map<String, String> files;

  /// Whether its turn ended there: hc's `done` or `idle`, never `blocked`,
  /// where it waits on you mid-turn.
  bool get endsTurn => state == 'done' || state == 'idle';

  Map<String, Object?> toJson() => {
    'state': state,
    'kind': ?kind,
    'at': at.toUtc().toIso8601String(),
    'started': started?.toUtc().toIso8601String(),
    'sent': [for (final at in sent) at.toUtc().toIso8601String()],
    if (runsOn case (:final model, :final context))
      'runsOn': {'model': model, 'context': ?context},
    'files': files,
  };
}

/// What a session's turns ran on, as its transcript tells it
/// (TranscriptMirror.ranOn): its model, and the context it gave them,
/// `272k`, null for none.
typedef MirrorRunsOn = ({String model, String? context});

/// A mirror's follow of a session (TranscriptMirror.follow).
final class MirrorFollow {
  const MirrorFollow({required this.lines, required this.caughtUp});

  /// The session's lines, each given to the listener as it was read.
  final Stream<Map<String, Object?>> lines;

  /// Asks for a read of the session's conversation at once: resolves once
  /// a read that started after the ask has given what it read into
  /// [lines], so what [lines] gave by then holds the conversation as it
  /// was when asked, however long the follow waits to begin
  /// ([MirrorWaits]); or once the follow ended, or at once where it never
  /// started.
  final Future<void> Function() caughtUp;
}

/// Why a mirror's follow or read failed: what the agent keeps couldn't be
/// read here.
class MirrorException implements Exception {
  MirrorException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Why a mirror's follow can't begin yet (S575): it waits for what its
/// reader runs on, which Ruddr fetches, as Cursor's SDK for Grok's, and
/// begins by itself once that's here; [failed] when a try for it just did.
final class MirrorWaits extends MirrorException {
  MirrorWaits(super.message, {required this.failed});

  final bool failed;
}
