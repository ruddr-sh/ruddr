import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/state.dart';

import 'app.dart';
import 'quiet_fixtures.dart';
import 'state_strip.dart';

// A state's item whose history you have open on one device, which its agent
// finishes and you read on the other (A626; state.md, *One list*).

/// Round 2 with no team, S25 under way in its state.
FakeBackend s25UnderWay() =>
    QuietPage.backend(chats: QuietPage.alone(QuietPage.chatsAtRest));

/// S25 done at 17:05, "Landed with its notes." its newest line.
final s25Done = StateBlock(
  id: 's25',
  title: QuietPage.s25.title,
  lines: [
    QuietPage.line(4, 17, 5, 'Landed with its notes.'),
    ...QuietPage.s25.lines,
  ],
  changedAt: QuietPage.at(17, 5),
  droppedAt: QuietPage.at(17, 5),
  thread: QuietPage.s25.thread,
);

/// S25's row's title in the state.
Finder get s25Row => inState(find.text(QuietPage.s25.title!));

/// Opens or closes S25's history by its row, and lets it end.
Future<void> clickS25(WidgetTester tester) => tapAndLetEnd(tester, s25Row);

/// S25's agent finishes it.
Future<void> agentFinishesS25(WidgetTester tester, FakeBackend backend) =>
    tellRound2(tester, backend, QuietPage.atRestWith(s25Done));

/// You read S25, done, on your other device, which takes it out of the list
/// on both.
Future<void> otherDeviceReadsS25(
  WidgetTester tester,
  FakeBackend backend,
) async {
  await backend.readState(QuietPage.round2.id, 's25', 4);
  await deliver(tester);
  await letMotionEnd(tester);
}

/// Round 2's state as a device that was away finds it, S25 done and read
/// meanwhile: gone from it.
Future<void> comesBackWithoutS25(WidgetTester tester, FakeBackend backend) =>
    tellRound2(
      tester,
      backend,
      QuietPage.atRest.copyWith(
        blocks: [
          for (final block in QuietPage.atRest.blocks)
            if (block.id != 's25') block,
        ],
      ),
    );

/// How many of S25's rows show, and how many of its question's in its
/// history.
({int row, int history}) s25Shows() => (
  row: s25Row.evaluate().length,
  history: inState(
    find.text('Why does S25 wait for S24?', findRichText: true),
  ).evaluate().length,
);
