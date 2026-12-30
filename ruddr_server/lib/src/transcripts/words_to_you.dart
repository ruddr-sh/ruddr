import '../generated/protocol.dart';
import 'adapter.dart';
import 'answered.dart' show isAgentWords;
import 'entry.dart';
import 'line_machine.dart' show isAgentStep;
import 'thread_routing.dart' show isOfThread;
import 'whose_turns.dart';

// The words that end a turn your own words began are a message to you (S941;
// quiet.md, *Whose turn it is*), wherever you wrote yours: a note on a page, a
// review or an issue, a note or an answer on a decision, or a question on a
// chat's state. They go into its agent as lines of the server's typed note, and
// each such line says that it's yours ([isYourLine]). All else in that turn
// stays the agent's own work: its steps, its replies there and its words on the
// way, which every agent labels as such ([ChatItemKind.progressNote]).
//
// One rule, read on by a chat's tail ([WordsToYou]) and back by its pages
// ([WordsToYouReader]): the agent's last message in the turn, after the latest
// of your words, with no step of its after it. A turn is the lines past the end
// before it, as `yourTurnEndingAt` and TurnAnswers read one. An end can be read
// late ([lateEndIn]), so what the agent ended with before each message that may
// have begun the next one ([turnStartOf]) stands, but for Ruddr's resume, which
// goes on with the turn. A lone `·` is a step here: its agent says that nothing
// before it is to you either ([TranscriptEntry.saysNothing]). A turn that a job's end began
// is yours as the one that job was left in is (whose_turns.dart). Where your message
// left it, the thread knows that turn for yours by the notice its end draws, and
// all its words are bubbles; where its end draws none ([ItemEntry.ends]), only the
// words' own mark can say it, so they're marked as a note's are.

/// The start of a watch's line of your words, as the server writes each: a
/// decision's note or answer (DecisionService), `handover/p1 note n2 on A · “…”`
/// and `handover/p1 answer n3: A`; a page's note or write (PageService),
/// `review-picker page note n3 on …`; a block's question (StateService), `S24
/// question q1 · “…”`. What it quotes, the images it names by their paths, and a
/// GitHub thread's or a review's lines, indented, go on on the lines after it.
final _yourLine = RegExp(
  r'^\S+ (?:page note|note|answer|question) [a-z]\d+(?=[ :]|$)',
);

/// Whether [line], one of the server's typed note's ([typedNote]), starts words
/// of yours.
bool isYourLine(String line) => _yourLine.hasMatch(line);

/// Whether [entry]'s line put words of yours into its agent among the server's
/// typed note's lines ([isYourLine]), at a prompt or into the turn under way,
/// beside others' or alone.
bool holdsYourNote(TranscriptEntry entry) =>
    noteLinesOf(entry).any((note) => isYourNote(note.text));

/// Whether the server's typed note [text] ([typedNote]) holds words of yours
/// ([isYourLine]). The focus a compaction was asked with is its agent's own,
/// whatever it quotes ([compactedFocus]).
bool isYourNote(String text) => text
    .split('\n')
    .takeWhile((line) => line != compactedFocus)
    .any(isYourLine);

/// The words that end the turn under way as they come ([WordsToYou]'s and
/// [WordsToYouReader]'s one rule, above), read forward, a line at a time: each is
/// a message to you as it's read ([ChatItem.toYou]), and no more once a step of
/// its agent's follows it in that turn.
final class WordsToYou {
  /// The turn so far, by what each message that may have begun it holds, to the
  /// next, as TurnAnswers keeps it: an end read late tells which one did.
  var _parts = [_Part(-1)];

  /// The turn a failure ended just before, which Ruddr's resume goes on with.
  var _cut = const <_Part>[];

  /// The words told as a message to you that may be none yet, by their ids.
  var _told = const <String, ChatItem>{};

  /// The jobs left in turns your notes began, whose ends begin more of them.
  final jobs = YourJobs();

  /// The jobs whose ends begin turns of yours that only the words' own mark can
  /// tell to be: those left in any turn that asks for you ([asksForYou]) whose ends
  /// draw no line ([ItemEntry.leaves]), and every one left in a turn so begun. Their
  /// words are marked, and whether they answer you is TurnAnswers' to say: those on
  /// a routine's run call no one (S682).
  final marked = YourJobs();

  /// A message that starts a turn ([turnStartOf]), or the ends of [jobs], come on
  /// the line at [offset], before it's taken: this one's, or, where no end was
  /// read yet, the next one's.
  void begins(int offset, {List<String> jobs = const []}) =>
      _parts.add(_Part(offset, begun: true, jobs: jobs));

  /// Takes [entry], the turn's next line, which draws [items]. Returns those
  /// [items], the words to you among them marked, and the items told before that
  /// are otherwise [again].
  ({List<ChatItem> items, List<ChatItem> again}) take(
    TranscriptEntry entry,
    List<ChatItem> items,
  ) {
    if (entry is TurnAborted) reset();
    if (holdsYourNote(entry)) _parts.last.takeYours();
    final begins = turnStartOf(entry) != null;
    if (entry.saysNothing) {
      _parts.last.takeStep();
    } else {
      for (final item in items) {
        _takeItem(item, begins: begins);
      }
    }
    // A side thread's stays there, and what its turn left running with it.
    if (items.firstOrNull?.threadId == null) _parts.last.takeJobs(entry);
    final again = _tell(_toYouIn([..._cut, ..._parts]), but: items);
    return (
      items: [for (final item in items) _told[item.id] ?? item],
      again: again,
    );
  }

  void _takeItem(ChatItem item, {required bool begins}) {
    if (item.queued || item.kind == ChatItemKind.quietStart) return;
    final cut = _cut;
    _cut = const [];
    if (isInterrupt(item)) return reset();
    if (item.ruddrResume == true) {
      // It begins none: the last part before its own goes on.
      if (begins) _parts.removeLast();
      final parts = [...cut, ..._parts];
      while (parts.length > 1 && parts.last.isBlank) {
        parts.removeLast();
      }
      _parts = parts;
      return;
    }
    // Nothing goes on with the turn a failure ended: what it told stands.
    if (cut.isNotEmpty) _told = const {};
    if (item.threadId != null) return;
    if (asksForYou(item) && !isOfThread(item)) _parts.last.takeAsk();
    _parts.last.takeItem(item);
  }

  /// Whether the turn that ends now, [failed] or not, ends with words to you;
  /// the next starts afresh, but for Ruddr's resume of a failed one.
  bool end({bool failed = false}) {
    final (ended, told) = (_parts, _told);
    reset();
    if (failed) {
      _cut = ended;
      _told = told;
    }
    return !failed && _endsToYou(ended);
  }

  /// Whether the turn that ended at [end], read late ([lateEndIn]), ended with
  /// words to you, and the items told before that are otherwise [again]: what
  /// came after [end] is another turn's.
  ({bool toYou, List<ChatItem> again}) endedAt(int end) {
    final all = [..._cut, ..._parts];
    _keepJobs(all.where((part) => part.at <= end));
    bool isOver(_Part part) => part.at <= end;
    final over = [...all.takeWhile(isOver)];
    _cut = [..._cut.skipWhile(isOver)];
    _parts.removeWhere(isOver);
    if (_parts.isEmpty) _parts.add(_Part(end));
    final goesOn = _toYouIn([..._cut, ..._parts]);
    final again = _tell([..._toYouIn(over), ...goesOn]);
    // What ended stands from here.
    _told = {for (final item in goesOn) item.id: _told[item.id]!};
    return (toYou: _endsToYou(over), again: again);
  }

  /// Starts afresh, as at a transcript's start: what it told stands, and so do the
  /// [jobs] left so far.
  void reset() {
    _keepJobs([..._cut, ..._parts]);
    _parts = [_Part(-1)];
    _cut = const [];
    _told = const {};
  }

  /// Has [words] be the words to you of what isn't over. Returns the items that
  /// are otherwise than they were told, those among [but] left out.
  List<ChatItem> _tell(
    List<ChatItem> words, {
    List<ChatItem> but = const [],
  }) {
    final before = _told;
    if (before.isEmpty && words.isEmpty) return const [];
    _told = {
      for (final item in words)
        item.id: before[item.id] ?? item.copyWith(toYou: true),
    };
    final drawn = {for (final item in but) item.id};
    return [
      for (final MapEntry(key: id, value: item) in before.entries)
        if (!_told.containsKey(id)) item.copyWith(toYou: null),
      for (final MapEntry(key: id, value: item) in _told.entries)
        if (!before.containsKey(id) && !drawn.contains(id)) item,
    ];
  }

  /// Those of [parts], one after another, that are yours: from the first that
  /// holds a note of yours, or all where [begunByJob], as one of yours ended.
  Iterable<_Part> _yoursIn(
    Iterable<_Part> parts, {
    required bool begunByJob,
  }) => begunByJob ? parts : parts.skipWhile((part) => part.notedAt == null);

  /// Whether the end of one of [jobs] began [parts], a turn's.
  static bool _begunBy(YourJobs jobs, Iterable<_Part> parts) => jobs.holdsAny(
    parts.where((part) => !part.isBlank).firstOrNull?.jobs ?? const [],
  );

  /// The words that end each of [parts], a turn's, that is yours.
  List<ChatItem> _toYouIn(Iterable<_Part> parts) => [
    for (final part in _yoursIn(
      parts,
      begunByJob: _begunBy(jobs, parts) || _begunBy(marked, parts),
    ))
      ...part.words,
  ];

  /// Whether [parts], a turn's that your note, or a job left in such a turn, began,
  /// end with words to you.
  bool _endsToYou(List<_Part> parts) =>
      _yoursIn(
        parts,
        begunByJob: _begunBy(jobs, parts),
      ).where((part) => part.moved).lastOrNull?.words.isNotEmpty ??
      false;

  /// Keeps the [jobs] left in [parts], a turn's, since your first note in it, and
  /// those [marked]: each left in a turn such a job began, and in any other those
  /// whose ends draw no line, since what first asked for you there.
  void _keepJobs(Iterable<_Part> parts) {
    final all = [...parts];
    var noted = _begunBy(jobs, all);
    final byMarked = _begunBy(marked, all);
    var asked = noted;
    for (final part in all) {
      jobs.addAll(part.left.skip(noted ? 0 : part.notedAt ?? part.left.length));
      marked.addAll(
        byMarked
            ? part.left
            : part.hidden.skip(asked ? 0 : part.askedAt ?? part.hidden.length),
      );
      noted = noted || part.notedAt != null;
      asked = asked || part.askedAt != null;
    }
  }
}

/// What one message holds of its turn, to the next ([WordsToYou]).
final class _Part {
  _Part(this.at, {this.begun = false, this.jobs = const []});

  /// Where the message's line starts.
  final int at;

  /// Whether a message began it, or the ends of [jobs], by their names.
  final bool begun;
  final List<String> jobs;

  /// The jobs that may have been left in it, in their order, and those of them
  /// whose ends draw no line ([ItemEntry.leaves]).
  final left = <String>[];
  final hidden = <String>[];

  /// How many of [left] came before your first note in it; null while it holds
  /// none.
  int? notedAt;

  /// How many of [hidden] came before what first asked for you in it, your note,
  /// your message or a routine's run; null while it holds none.
  int? askedAt;

  /// Whether its agent wrote or did anything after them.
  var moved = false;

  /// The words its agent ended with so far, one message's; none where a step
  /// came last.
  var words = const <ChatItem>[];

  /// Whether nothing began it, and nothing came in it yet.
  bool get isBlank => !begun && askedAt == null && !moved;

  void takeYours() {
    notedAt ??= left.length;
    takeAsk();
    moved = false;
    words = const [];
  }

  void takeAsk() => askedAt ??= hidden.length;

  void takeJobs(TranscriptEntry entry) {
    left.addAll(jobsIn(entry));
    if (entry case ItemEntry(:final leaves)) hidden.addAll(leaves);
  }

  void takeStep() {
    moved = true;
    words = const [];
  }

  void takeItem(ChatItem item) {
    if (isAgentWords(item)) {
      moved = true;
      words = [if (_isOneMessage(words.lastOrNull, item)) ...words, item];
    } else if (isAgentStep(item)) {
      takeStep();
    }
  }

  static bool _isOneMessage(ChatItem? before, ChatItem item) =>
      before?.messageId != null && before!.messageId == item.messageId;
}

/// The words that end each turn your note began, read back from a transcript's
/// lines, newest first ([WordsToYou]'s rule): a page's, whose words may lie on it
/// and your note before it, on a page after it ([PagesPass]) or on none, which it
/// then reads on for ([TranscriptPager.readOn]). Whose each turn is, it asks
/// [whose].
///
/// It marks the items of the pages given it ([endPage]), those before the one it
/// found your note on too.
final class WordsToYouReader {
  /// With [collects], as a map's pages are read, it keeps the jobs left in your
  /// notes' turns, and tells whether one began the turn at each place it read
  /// back from ([isNotedAt]).
  WordsToYouReader({bool collects = false})
    : whose = WhoseTurns(
        notesAlone: true,
        hiddenJobs: true,
        collects: collects,
      );

  /// Whose the turns are of the words it found: its items' ids are what it
  /// claims.
  final WhoseTurns whose;

  /// What it looks for in the turn it's in, and the message it reads.
  var _seeks = _Seeks.words;
  String? _message;

  /// The pages whose words wait on whose turn they're in, and how much was told as
  /// they were last marked.
  final _pages = <List<ChatItem>>[];
  var _marked = 0;

  /// Where it has read to: the transcript's path, and a line's start.
  ({String path, int offset})? get isReadTo => _readTo;
  ({String path, int offset})? _readTo;

  /// Whether it has words whose turn isn't told.
  bool get pending => whose.pending;

  /// Whether the read that goes on from [offset] in the transcript at [path] is
  /// where it stands. It starts afresh for any other, whose lines after [offset]
  /// it takes first.
  bool goesOnFrom(String path, int offset) {
    if (_readTo == (path: path, offset: offset)) return true;
    transcriptStarts();
    return false;
  }

  /// It reads the transcript at [path] back from [offset] now, every line after
  /// taken.
  void readsFrom(String path, int offset) {
    if (whose.collects) whose.claim(_placeName(path, offset));
  }

  /// Whether a note of yours began the turn at [offset] in the transcript at
  /// [path], which it read back from there ([readsFrom]).
  bool isNotedAt(String path, int offset) =>
      whose.of(_placeName(path, offset)) == Whose.noted;

  static String _placeName(String path, int offset) => '$path@$offset';

  /// It has read the transcript at [path] back to [offset].
  void readTo(String path, int offset) =>
      _readTo = (path: path, offset: offset);

  /// Takes [entry], its line older than every one taken so far, and whether its
  /// chat's pages have it as theirs, [drawn], or a thread's.
  void take(TranscriptEntry entry, {required bool drawn}) {
    // Whose the turn is first, which is over where the one before ends: what this
    // line draws may be that one's last words.
    if (whose.take(entry, drawn: drawn)) _seeksWords();
    switch (entry) {
      case TranscriptEntry(saysNothing: true) when drawn:
        if (_seeks != _Seeks.nothing) _seeks = _Seeks.owner;
      case ItemEntry(:final item, :final after) when drawn:
        for (final each in [item, ...after].reversed) {
          _takeItem(each);
        }
      default:
    }
    // What comes before your note answered no word of it.
    if (drawn && holdsYourNote(entry)) _seeks = _Seeks.nothing;
    // What its agent ended with before a message that may have begun a turn
    // stands.
    final resumes = entry is ItemEntry && entry.item.ruddrResume == true;
    if (turnStartOf(entry) != null && !resumes) _seeksWords();
  }

  void _seeksWords() {
    _seeks = _Seeks.words;
    _message = null;
  }

  void _takeItem(ChatItem item) {
    if (item.queued || item.threadId != null || _seeks == _Seeks.nothing) {
      return;
    }
    if (isAgentWords(item)) {
      if (_seeks == _Seeks.words) {
        _seeks = _Seeks.rest;
        _message = item.messageId;
        whose.claim(item.id);
      } else if (_seeks == _Seeks.rest) {
        if (_message != null && _message == item.messageId) {
          whose.claim(item.id);
        } else {
          _seeks = _Seeks.owner;
        }
      }
    } else if (isAgentStep(item)) {
      _seeks = _Seeks.owner;
    }
  }

  /// Its transcript starts here, and the turn it's in with it.
  void transcriptStarts() {
    _seeksWords();
    whose.transcriptStarts();
  }

  /// Takes that [items] are a page's, all the lines they came from taken: marks
  /// those that are words to you, now or once whose turn it is is told ([told]).
  void endPage(List<ChatItem> items) {
    told();
    _mark(items);
    if (_waits(items)) _pages.add(items);
  }

  /// Marks the words told to be to you since, on the pages it holds.
  void told() {
    if (_marked == whose.told) return;
    _marked = whose.told;
    _pages
      ..forEach(_mark)
      ..removeWhere((items) => !_waits(items));
  }

  bool _waits(List<ChatItem> items) =>
      items.any((item) => whose.waits(item.id));

  void _mark(List<ChatItem> items) {
    for (final (index, item) in items.indexed) {
      if (_isUnmarked(item)) items[index] = item.copyWith(toYou: true);
    }
  }

  bool _isUnmarked(ChatItem item) =>
      item.toYou != true && whose.of(item.id) == Whose.noted;

  /// [items], some of a page's given it ([endPage]), as it found them to be.
  List<ChatItem> marked(List<ChatItem> items) => items.any(_isUnmarked)
      ? [
          for (final item in items)
            _isUnmarked(item) ? item.copyWith(toYou: true) : item,
        ]
      : items;
}

/// What a [WordsToYouReader] looks for, back from a turn's end, or from a message
/// that may have begun the next.
enum _Seeks {
  /// The agent's words, before any step of its.
  words,

  /// More of the same message, and whose turn it is.
  rest,

  /// Whose turn it is.
  owner,

  /// Nothing more: what comes before your note answered no word of it.
  nothing,
}
