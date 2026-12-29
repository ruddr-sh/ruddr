import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';

import '../../hc/support/waits.dart' show until;
import '../../team/support/team_support.dart' show Teammate;
import '../../transcripts/support/fixtures.dart' show appendLines;
import 'compaction_world.dart' show claudePrompt, claudeReply;
import 'model_world.dart';

/// Your message "Question n." and its reply "Answer n.", for n from
/// [from] to [to], a minute apart from 09:00.
List<String> turnsOfYours(int from, int to) => [
  for (var turn = from; turn <= to; turn++) ...[
    claudePrompt(
      'p$turn',
      'Question $turn.',
      DateTime.utc(2026, 12, 23, 9, turn),
    ),
    claudeReply(
      'r$turn',
      'Answer $turn.',
      DateTime.utc(2026, 12, 23, 9, turn, 30),
      tokens: 1000,
    ),
  ],
];

/// A device of [form]'s largest view of a chat, [height] high, whose
/// bubble of one line is 20 high.
ChatView viewOf(String form, {required double height}) => ChatView(
  form: form,
  height: height,
  textWidth: 400,
  lineHeight: 10,
  glyphWidth: 10,
  bubbleExtra: 10,
  rowHeight: 10,
  cardHeight: 50,
);

/// Pages of two items, each read in windows of a line or so.
TranscriptPager twoItemPages(TranscriptAdapter adapter) => pagesOf(2)(adapter);

/// Pages of [items] items, as [twoItemPages] are of two.
TranscriptPager Function(TranscriptAdapter adapter) pagesOf(int items) =>
    (adapter) => TranscriptPager(
      adapter: adapter,
      minItems: items,
      window: 400,
      firstWindow: 400,
    );

/// Appends turns [from] to [to] ([turnsOfYours]) to [chat]'s record, and
/// waits for its row to read the last.
Future<void> goesOn(
  ModelWorld world,
  Teammate chat, {
  required int from,
  required int to,
}) async {
  final path = (await world.chats.transcripts.transcriptsOf(
    chat.chatId,
  )).last.path;
  await appendLines(path, turnsOfYours(from, to));
  await until(
    () => world.chats.list.rowOf(chat.chatId)?.latestMessage == 'Answer $to.',
    what: 'the row to read "Answer $to."',
  );
}
