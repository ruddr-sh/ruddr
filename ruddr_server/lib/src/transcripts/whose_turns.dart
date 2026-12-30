import '../generated/protocol.dart';
import 'adapter.dart';
import 'entry.dart';
import 'packed_transcript.dart' show transcriptAt;
import 'pager.dart' show ReadBudget, linesBefore;
import 'thread_routing.dart' show isOfThread;
import 'words_to_you.dart' show holdsYourNote;

// Whose a turn is that the end of a job began (S69, S941; quiet.md, *Whose turn
// it is*): a job its agent left running in a turn of yours answers you, so the
// turn its end begins is yours too, and so is one that a job left in that turn
// begins. A turn is yours by your message, by an ask you sent as its box came, or
// by a note, an answer or a question of yours that the server typed.
//
// A job goes by one name: the id of the call that left it running, which its
// notice names, or the one its agent gave it, where its end names no call
// ([ItemEntry.leaves], [Skipped.job]). One left in a side thread's turn is no one's:
// its end begins a turn of the chat's, where you asked nothing.

/// The names of the jobs [entry]'s line may leave running past its turn: its
/// calls', whichever of them does, and the one it says runs on.
Iterable<String> jobsIn(TranscriptEntry entry) => switch (entry) {
  ItemEntry(:final item, :final after, :final leaves) => [
    for (final each in [item, ...after])
      if (each.kind == ChatItemKind.toolCall) ?each.toolCallId,
    ?leaves,
  ],
  _ => const [],
};

/// The name of the job whose end began the turn that [entry]'s line starts; null
/// for any other line.
String? jobEndedIn(TranscriptEntry entry) => switch (entry) {
  Skipped(:final job) => job,
  ItemEntry(:final item, startsTurn: true)
      when item.kind == ChatItemKind.notice =>
    item.toolCallId,
  _ => null,
};

/// The jobs left in turns of yours, by their names: the newest [_kept], which
/// outlast any job.
final class YourJobs {
  final _names = <String>{};

  static const _kept = 1000;

  /// Their names, oldest first.
  Iterable<String> get names => _names;

  /// Whether [job] is one; false for none.
  bool holds(String? job) => job != null && _names.contains(job);

  /// Takes [jobs], newer than those it holds.
  void addAll(Iterable<String> jobs) {
    for (final job in jobs) {
      _names
        ..remove(job)
        ..add(job);
    }
    if (_names.length > _kept) {
      _names.removeAll(_names.take(_names.length - _kept).toList());
    }
  }
}

/// Whose a turn is ([WhoseTurns]).
enum Whose {
  /// Yours, by your message or your ask, or by a job left in such a turn.
  yours,

  /// Yours by a note, an answer or a question the server typed ([holdsYourNote]),
  /// or by a job left in such a turn.
  noted,

  /// None of yours began it.
  another,
}

/// Whose turns are, read back from a transcript's lines, newest first. What a
/// reader [claim]s in the turn it's in is told ([of]) by the first words of yours
/// before it there; where none are, by the turn that the job was left in whose
/// end began it, read on back to; else it's another's.
///
/// An interrupt ends the turn before it, and so does a turn's end, one read late
/// where it stands ([lateEndIn]). Ruddr's resume goes on with the turn a failure
/// ended.
final class WhoseTurns {
  /// Only your notes tell it with [notesAlone], as if your messages weren't
  /// there; but with [hiddenJobs], the turn that a job's end began which draws no
  /// line ([Skipped.job]) is told to be a note's by a message too, as nothing else
  /// says there that it's yours. With [collects], it keeps the [jobs] left in the
  /// turns so told.
  WhoseTurns({
    this.notesAlone = false,
    this.hiddenJobs = false,
    this.collects = false,
  });

  final bool notesAlone;
  final bool hiddenJobs;
  final bool collects;

  /// The jobs left in turns a note of yours began, or one of them did, with
  /// [collects].
  final jobs = YourJobs();

  final _told = <String, Whose>{};

  /// How much it has told so far.
  int get told => _told.length;

  /// What was claimed and not told yet.
  final _waiting = <String>{};

  /// What waits on the turn it's in.
  var _here = _Waits();

  /// What waits on the turn each job was left in, by the job.
  final _after = <String, _Waits>{};

  /// Whether the lines taken hold what began the turn it's in, the job whose end
  /// that is, and whether that end draws no line.
  var _began = false;
  String? _job;
  var _isHidden = false;

  /// What was told by the turn a job was left in.
  final _byJobs = <String>{};

  /// Which jobs are your notes', once every line before is one [startsFrom]
  /// tells of.
  bool Function(String job)? _known;

  /// Whether Ruddr's resume came in that turn after the lines taken, and since its
  /// last end.
  var _resumed = false;

  /// The ends read late, until where each stands is reached.
  final _late = LateEnds();

  /// Whose the turn is that [name] was claimed in; null while untold.
  Whose? of(String name) => _told[name];

  /// Whether [name] was told by the turn a job was left in, whose end began its
  /// own.
  bool isByJob(String name) => _byJobs.contains(name);

  /// Whether [name], claimed, waits on the turn it's in, and on no job's.
  bool isHere(String name) => _here.names.contains(name);

  /// Whether [name], claimed, waits still; and whether anything does.
  bool waits(String name) => _waiting.contains(name);
  bool get pending => _waiting.isNotEmpty;

  /// Whether anything claimed waits on the turn a job was left in, one it's in
  /// now or one further back.
  bool get waitsOnJobs =>
      _here.ofJobs.isNotEmpty ||
      _after.values.any((waits) => waits.names.isNotEmpty);

  /// Claims [name] in the turn it's in: whose it is as the lines from here back
  /// tell, or whose a job left here is, with [job]. A name told already is asked
  /// anew.
  void claim(String name, {bool job = false}) {
    _told.remove(name);
    _waiting.add(name);
    _here.names.add(name);
    if (job) _here.ofJobs.add(name);
  }

  /// Takes [entry], its line older than every one taken so far, a thread's unless
  /// [drawn], whose words of yours aren't the chat's. Returns whether the turn it
  /// was in began after that line, or with it.
  bool take(TranscriptEntry entry, {bool drawn = true}) {
    final before = _turns;
    // Its end first, as it reads from the newest: a line that ends its turn as it
    // draws its item ends it after that item.
    switch (turnEndIn(entry)) {
      // The end a failure gave the turn Ruddr's resume goes on with.
      case TurnFinished(failure: _?) when _resumed:
        _resumed = false;
      case TurnFinished():
        _over();
      case null:
    }
    var resumes = false;
    switch (entry) {
      case TurnAborted():
        _over();
      case ItemEntry(:final item) when !item.queued:
        if (isInterrupt(item)) _over();
        resumes = item.ruddrResume == true;
        if (resumes) _resumed = true;
        if (drawn && isYours(item)) _takeMessage(ofThread: isOfThread(item));
      default:
    }
    for (final job in jobsIn(entry)) {
      if (!drawn) {
        _tell(_after.remove(job) ?? _Waits(), Whose.another);
        continue;
      }
      if (_after.remove(job) case final waits?) {
        _here
          ..addAll(waits)
          ..ofJobs.addAll(waits.names);
      }
      if (collects) _here.jobs.add(job);
    }
    if (entry case ItemEntry(leaves: final job?) when collects && drawn) {
      _here.hidden.add(job);
    }
    if (drawn && holdsYourNote(entry)) _tell(_here, Whose.noted);
    // The oldest message of a turn began it.
    if (turnStartOf(entry) != null && !resumes) {
      _began = true;
      _job = jobEndedIn(entry);
      _isHidden = entry is Skipped;
    }
    // An earlier turn's, read late, stands right above the message it comes
    // before.
    if (_late.take(entry).isNotEmpty) _over();
    return _turns != before;
  }

  /// How many turns it has read back past the start of.
  var _turns = 0;

  /// Takes a message of yours, a side thread's or the chat's own.
  void _takeMessage({required bool ofThread}) {
    if (!notesAlone) {
      if (ofThread) _tell(_here.takeOfJobs(), Whose.another);
      _tell(_here, Whose.yours);
    } else if (hiddenJobs && !ofThread) {
      _tell(_here.takeHidden(), Whose.noted);
    }
  }

  /// Its transcript starts here. The turn it's in ends with it, unless it
  /// [goesOn] in the one before.
  void transcriptStarts({bool goesOn = false}) {
    _late.clear();
    if (!goesOn) _over();
  }

  /// The lines before are told already: whether a note of yours began the turn
  /// under way there, [noted], or that turn is [yours] at all, and which jobs left
  /// before are your notes' ([isNoted]).
  void startsFrom({
    required bool noted,
    required bool yours,
    required bool Function(String job) isNoted,
  }) {
    if (noted) _tell(_here, Whose.noted);
    if (yours && !_began) _takeMessage(ofThread: false);
    knows(isNoted);
    _over();
  }

  /// Every job left before the lines taken is a note's of yours as [isNoted]
  /// says.
  void knows(bool Function(String job) isNoted) {
    _known = isNoted;
    for (final job in [..._after.keys]) {
      _tell(
        _after.remove(job) ?? _Waits(),
        isNoted(job) ? Whose.noted : Whose.another,
      );
    }
  }

  /// The turn it's in began here.
  void _over() {
    final (waits, job) = (_here, _job);
    if (_isHidden) waits.hide();
    _here = _Waits();
    _began = false;
    _job = null;
    _isHidden = false;
    _resumed = false;
    _turns++;
    if (waits.isEmpty) return;
    if (job == null) return _tell(waits, Whose.another);
    _byJobs.addAll(waits.names);
    if (_known case final isNoted?) {
      return _tell(waits, isNoted(job) ? Whose.noted : Whose.another);
    }
    (_after[job] ??= _Waits()).addAll(waits);
  }

  /// Tells [waits] that their turn is [whose], and what waits on the jobs left in
  /// it.
  void _tell(_Waits waits, Whose whose) {
    for (final name in waits.names) {
      _told[name] = whose;
      _waiting.remove(name);
    }
    if (whose == Whose.noted) jobs.addAll(waits.jobs);
    waits.clear();
  }
}

/// What waits on whose a turn is ([WhoseTurns]).
final class _Waits {
  /// What its reader claimed, and which of it is a job left here, or was claimed in
  /// the turn that the end of one began.
  final names = <String>{};
  final ofJobs = <String>{};

  /// The jobs that may have been left in it.
  final jobs = <String>{};

  /// What of all of it a job's end that draws no line left waiting, or is such a
  /// job: what only a mark can tell to be yours.
  final hidden = <String>{};

  bool get isEmpty => names.isEmpty && jobs.isEmpty;

  /// Takes out what waited on the jobs left in it.
  _Waits takeOfJobs() => _take(ofJobs);

  /// Takes out what is [hidden].
  _Waits takeHidden() => _take(hidden);

  _Waits _take(Set<String> some) {
    final taken = _Waits()
      ..names.addAll(names.intersection(some))
      ..jobs.addAll(jobs.intersection(some));
    for (final each in [names, ofJobs, jobs, hidden]) {
      each
        ..removeAll(taken.names)
        ..removeAll(taken.jobs);
    }
    return taken;
  }

  /// The end of a job that draws no line began its turn.
  void hide() => hidden
    ..addAll(names)
    ..addAll(jobs);

  void addAll(_Waits waits) {
    names.addAll(waits.names);
    jobs.addAll(waits.jobs);
    hidden.addAll(waits.hidden);
  }

  void clear() {
    for (final each in [names, ofJobs, jobs, hidden]) {
      each.clear();
    }
  }
}

/// The jobs an agent left running in turns of yours, by their names (S941): those
/// left after a message of yours, [yours], and those left after a note, [noted],
/// with those of [yours] whose ends draw no line ([ItemEntry.leaves]).
typedef JobsLeft = ({Iterable<String> yours, Iterable<String> noted});

const noJobsLeft = (yours: <String>[], noted: <String>[]);

/// The jobs left in turns of yours before the line at [start] in the transcript
/// at [path], which [adapter] reads: every one left [since] then, read back to the
/// start of the turn under way there, and to where whose each is is told, at most
/// [maxScan] bytes.
Future<JobsLeft> jobsLeftAt(
  String path,
  int start,
  TranscriptAdapter adapter, {
  required DateTime since,
  int maxScan = 4 * 1024 * 1024,
}) async {
  final whose = WhoseTurns();
  final names = <String>{};
  final hidden = <String>{};
  final raf = await transcriptAt(path).open();
  // Whether it's back past [since], and past that turn's start.
  var (passed, all) = (false, false);
  try {
    await for (final line in linesBefore(
      raf,
      start,
      budget: ReadBudget(maxScan),
    )) {
      final text = line.text;
      if (text == null) continue;
      final entry = adapter.parse(text);
      final over = whose.take(entry);
      all = all || passed && over;
      if (all && !whose.pending) break;
      if (!all) {
        for (final job in jobsIn(entry)) {
          names.add(job);
          whose.claim(job, job: true);
        }
        if (entry case ItemEntry(leaves: final job?)) hidden.add(job);
      }
      passed = passed || entry is ItemEntry && entry.item.at.isBefore(since);
    }
    whose.transcriptStarts();
  } finally {
    await raf.close();
  }
  Iterable<String> of(Whose told) => [
    for (final name in names)
      if (whose.of(name) == told) name,
  ];
  final yours = of(Whose.yours);
  return (
    yours: yours,
    noted: [...of(Whose.noted), ...yours.where(hidden.contains)],
  );
}
