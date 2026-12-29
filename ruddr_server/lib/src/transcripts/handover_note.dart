/// The first message an agent gets as a chat moves to it (S650;
/// other-agents.md, *A chat moves to another agent*; design page 112,
/// `#gets-a`): who had the chat and since when, where to read what was
/// said, and where each other agent's own transcript is, ahead of the
/// message that moved it. Going back, the agent's own session goes on, told
/// where in that file what it missed begins (handover/p2 A). Its words are
/// the page's, and the coordinator's for going back; every path whole.
library;

import '../agents/restart_words.dart' show movedEndingLine;

/// An agent's own transcript, as the note names it: the agent by its name,
/// its file's path, and its size in bytes.
typedef NotedTranscript = ({String agent, String path, int size});

/// What was said, Ruddr's file (S649): its path, its size in bytes, and,
/// going back, the line what the agent missed starts at.
typedef NotedSaid = ({String path, int size, int? line});

/// The last line of [handoverNote], ahead of the message that moved the
/// chat, which [handoverNoteIn] reads it to its end by.
const _last =
    'The files as they stand are right where the two differ. Only the '
    'message below asks something of you.';

/// The last line of a note that goes in by itself (S791): what asks something
/// comes behind it, a message of its own. An agent's lone `·` ends its turn
/// with no line in the chat (quiet.md; isQuietEnd).
const _alone =
    'The files as they stand are right where the two differ. Read what was '
    'said now, and answer with nothing but `·`: the next message is the one '
    'that asks something of you.';

/// How each note starts: one taking a chat over, one getting it back.
const _over = 'You take this chat over from ';
const _back = 'You have this chat back from ';

/// The note [message] goes to the agent with, written as the page draws it:
/// taking the chat over from [from], or, [back], getting it back from
/// [from], the last agent that had it, which ran on [runsOn], its model
/// and effort as its card names them, null where unknown, since [since],
/// in the server's local time, and which commands [ended] with a terminal
/// ([movedEndingLine]), its own as it left, going back (S717), then
/// [from]'s (S707), null for none; then [said], what was
/// said, when Ruddr wrote it, read from its end, or going back from its
/// [NotedSaid.line]; then each agent's own transcript in [transcripts], one
/// line each, oldest first; and its last line. With no [said], it names the
/// transcripts as the place to search for what was said (the page's
/// `#gets-b`). With no [message], it goes in by itself, and asks for what was
/// said to be read (S791).
String handoverNote({
  required bool back,
  required String from,
  required String? runsOn,
  required DateTime since,
  required String? ended,
  required NotedSaid? said,
  required List<NotedTranscript> transcripts,
  required String? message,
}) {
  final lines = <String>[
    '${back ? _back : _over}$from${runsOn == null ? '' : ' ($runsOn)'}, '
        'which had it since ${_dateOf(since)}. The folder, the branch and '
        'the person you work for are the same.'
        '${ended == null ? '' : ' $ended'}',
  ];
  if (said != null) {
    lines.add('');
    if (back && said.line != null) {
      lines
        ..add('What was said since you left starts at line ${said.line} of:')
        ..add('  ${said.path}  ${sizeWords(said.size)}')
        ..add('Read from there to its end.');
    } else {
      lines
        ..add('What was said, with each command and each file it changed:')
        ..add('  ${said.path}  ${sizeWords(said.size)}')
        ..add('Read its end first, then what you need of the rest.');
    }
  }
  final search = said == null
      ? 'for what was said and done'
      : 'for one thing at a time';
  if (transcripts.length == 1) {
    final only = transcripts.single;
    lines
      ..add('')
      ..add('${only.agent}\'s own transcript, with every command\'s output:')
      ..add('  ${only.path}  ${sizeWords(only.size)}')
      ..add('Search it $search. Never write in it.');
  } else if (transcripts.isNotEmpty) {
    lines
      ..add('')
      ..add('Their own transcripts, with every command\'s output:');
    for (final each in transcripts) {
      lines.add('  ${each.agent}: ${each.path}  ${sizeWords(each.size)}');
    }
    lines.add('Search them $search. Never write in them.');
  }
  lines
    ..add('')
    ..add(message == null ? _alone : _last);
  if (message != null) {
    lines
      ..add('')
      ..add(message);
  }
  return lines.join('\n');
}

/// [text], a message as it went into an agent, without the note
/// [handoverNote] put ahead of it, and whether it had one; as it is for
/// any other text. The note is known by its first words and its last line,
/// both the server's own, with the blank line after it or without: Claude's
/// line of a message it attached an image to keeps none (S340, S740).
({String words, bool noted}) handoverNoteIn(String text) {
  if (!text.startsWith(_over) && !text.startsWith(_back)) {
    return (words: text, noted: false);
  }
  const end = '\n$_last\n';
  final at = text.indexOf(end);
  if (at < 0) return (words: text, noted: false);
  final after = text.substring(at + end.length);
  return (
    words: after.startsWith('\n') ? after.substring(1) : after,
    noted: true,
  );
}

/// [bytes] as the page names a file's size: `26 KB`, `5 MB`, `3 GB`, at
/// least 1 KB.
String sizeWords(int bytes) {
  const kb = 1024, mb = 1024 * kb, gb = 1024 * mb;
  if (bytes >= gb) return '${(bytes / gb).round()} GB';
  if (bytes >= mb) return '${(bytes / mb).round()} MB';
  final kbs = (bytes / kb).round();
  return '${kbs < 1 ? 1 : kbs} KB';
}

const _months = [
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

/// [at] as the note names it: `22 December, 21:40`.
String _dateOf(DateTime at) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${at.day} ${_months[at.month - 1]}, ${two(at.hour)}:${two(at.minute)}';
}
