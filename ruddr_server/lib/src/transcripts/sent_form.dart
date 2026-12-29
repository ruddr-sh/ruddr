import '../generated/protocol.dart';
import '../threads/words_quoted.dart' show wordsUpToQuote;
import 'adapter.dart';
import 'thread_routing.dart' show threadTagIn;

// A message typed into an agent and its line in the transcript are one when
// their words are (S207), whatever the server put around them as it typed
// them, and whatever its line's reading took off again to draw them: a
// thread's tag before your words, the words it's on after them, the note of
// a move or what its agent was owed ahead of them, what went with an ask after
// them (S900), its images' paths. So both are read into the same words here,
// and nowhere else (S740): [typedWords] of what was typed, and [takenWords] of
// its line's item, compared as a line is ([lineForm]).

/// The words [text], a message as it's typed into an agent, is known by,
/// its [images]' paths out of it (ChatImages.readBack): yours or another
/// agent's without what the server put around them ([_wordsAlone]), then
/// `[image]` for each image; one of the server's own as its line reads
/// ([takenWords]). As its agent's own queue recorded it, the same.
String typedWords(String text, {int images = 0}) {
  final words = sentWords(text, withImages: images > 0);
  if (isRoleNote(words)) return roleLine;
  if (isSkillsNote(words)) return skillsLine;
  if (isMoveNote(words)) return moveLine;
  if (routineRunIn(words) case final run?) {
    return _runWords(run.name, run.instructions);
  }
  // What its lines name of its images went with their paths (S84).
  if (isTypedNote(words)) return words;
  // Nor are those of an ask's note yours (S900).
  if (askIn(words) case final asked?) return _wordsAlone(asked.words);
  return withImageMarks(_wordsAlone(words), images);
}

/// The words [item]'s line is known by, as [typedWords] reads what was typed:
/// yours or another agent's; the server's resume as it was typed
/// ([resumeNoteOf]), by its line's label ([ChatItem.ruddrResume]); the role
/// or the skills it typed, whatever their body; a routine's run (S682), by
/// its name and its instructions; or the goal's or loop's command its line
/// stands for, as the box typed it (S531; GoalLine.typedAs), its images after
/// it (S790), as a `/goal` or
/// a `/loop` writes no line of its words, but its agent's own trace (S529,
/// D2). Null for any other line.
String? takenWords(ChatItem item) => switch (item) {
  ChatItem(goalLine: GoalLine(:final typedAs?), :final images) =>
    withImageMarks(typedAs, images?.length ?? 0),
  ChatItem(kind: ChatItemKind.notice, ruddrResume: true, :final text?) =>
    resumeNoteOf(text),
  ChatItem(
    kind: ChatItemKind.notice,
    text: final text? && (roleLine || skillsLine || moveLine),
  ) =>
    text,
  ChatItem(
    kind: ChatItemKind.routineRun,
    routine: RoutineLine(:final name),
    :final text?,
  ) =>
    _runWords(name, text),
  ChatItem(
    kind: ChatItemKind.userText || ChatItemKind.fromAgent,
    :final text?,
  ) =>
    withImageMarks(
      _wordsAlone(text, inThread: item.threadId != null),
      item.images?.length ?? 0,
    ),
  _ => null,
};

/// [text], a message of yours or another agent's, without the tag of the
/// thread it's in nor the words that thread is on: as it was typed, or as
/// its line draws it, [inThread], which took them off already where the
/// thread is known. Your own words that read as either go from both alike.
String _wordsAlone(String text, {bool inThread = false}) {
  var words = text;
  var tag = threadTagIn(text);
  final tagged = inThread || tag != null;
  while (tag != null) {
    words = tag.words;
    tag = threadTagIn(words);
  }
  return tagged ? wordsUpToQuote(words) : words;
}

/// What a run of routine [name] with [instructions] is known by, typed and
/// as its line reads alike (S682).
String _runWords(String name, String instructions) => '$name\n$instructions';
