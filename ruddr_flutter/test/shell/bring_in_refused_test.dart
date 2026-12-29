import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/widgets/fold.dart';

import '../support/bring_in.dart';
import '../support/motion.dart';
import 'bring_in_test.dart' show bringInRow;

// A session the server refuses to bring in says why under its row, and one
// whose answer was lost on the way goes again until the server answers
// (L697; A338).

void main() {
  group("Given Bring in, page 17's four sessions running,", () {
    late FakeBackend backend;

    setUp(() => backend = BringInPage.backend());

    testWidgets(
      'when you bring Design pages in and the server refuses it, as its folder is gone, '
      'then its row says why, its Bring in back.',
      (tester) async {
        backend.bringInRefusal = const Refused('no folder at ~/code/kestrel');
        await showBringInPage(tester, backend);

        await bringInRow(tester, 'Design pages');

        expect(
          (
            why: saidIn('no folder at ~/code/kestrel'),
            bringIns: saidIn('Bring in'),
          ),
          (why: 1, bringIns: 1),
        );
      },
    );

    testWidgets(
      'when you bring Design pages in, the server refuses it, and you bring it in again as the server takes it, '
      'then its row says how it comes in, and no longer why it was refused.',
      (tester) async {
        backend.bringInRefusal = const Refused('no folder at ~/code/kestrel');
        await showBringInPage(tester, backend);

        await bringInRow(tester, 'Design pages');
        backend.bringInRefusal = null;
        await bringInRow(tester, 'Design pages');

        expect(
          (
            why: saidIn('no folder at ~/code/kestrel'),
            coming: saidIn('Stopping in herdr, then coming in'),
          ),
          (why: 0, coming: 1),
        );
      },
    );

    testWidgets(
      'when you bring Design pages in, and the server takes it, its answer lost on the way, '
      'then the server is asked again, and its row says how it comes in, in one chat.',
      (tester) async {
        backend.answersLost.add(Future.value());
        await showBringInPage(tester, backend);

        await bringInRow(tester, 'Design pages');

        expect(
          (
            asked: backend.bringIns.length,
            coming: saidIn('Stopping in herdr, then coming in'),
            chats: backend.chats.length,
          ),
          (asked: 2, coming: 1, chats: 1),
        );
      },
    );

    testWidgets(
      "when you bring Design pages in and it never reaches the server, the connection gone each time, "
      'then its row says it is coming in, and nothing of a refusal.',
      (tester) async {
        backend.bringInRefusal = StateError('The connection is gone.');
        await showBringInPage(tester, backend);

        await bringInRow(tester, 'Design pages');
        final said = (
          coming: saidIn('Bringing in…'),
          bringIns: saidIn('Bring in'),
        );
        await connectionHolds(tester, backend);

        expect(said, (coming: 1, bringIns: 0));
      },
    );

    testWidgets(
      'when you bring Design pages in, it never reaches the server, the connection gone, and the connection holds again within a minute, '
      'then its row says how it comes in, in one chat.',
      (tester) async {
        backend.bringInRefusal = StateError('The connection is gone.');
        await showBringInPage(tester, backend);

        await bringInRow(tester, 'Design pages');
        await connectionHolds(tester, backend);

        expect(
          (
            coming: saidIn('Stopping in herdr, then coming in'),
            chats: backend.chats.length,
          ),
          (coming: 1, chats: 1),
        );
      },
    );

    testWidgets(
      'when you bring Design pages in and the server refuses it, '
      'then why opens under its row over the motion, neither at once nor late.',
      (tester) async {
        backend.bringInRefusal = const Refused('no folder at ~/code/kestrel');
        await showBringInPage(tester, backend);

        await tester.tap(inFoundRow('Design pages', find.text('Bring in')));
        await tester.pump();
        await tester.pump();
        await tester.pump(midMotion);
        final midway = whyHeight(tester);
        await letBringInCome(tester);

        final whole = whyHeight(tester);
        expect(midway, allOf(greaterThan(0), lessThan(whole)));
      },
    );
  });
}

/// The connection to [backend], gone until now, holds again, and what waited
/// for it goes.
Future<void> connectionHolds(WidgetTester tester, FakeBackend backend) async {
  backend.bringInRefusal = null;
  await tester.pump(const Duration(minutes: 1));
  await letBringInCome(tester);
}

/// How many times the row of Design pages says [words].
int saidIn(String words) =>
    inFoundRow('Design pages', find.text(words)).evaluate().length;

/// How tall the line that says why Design pages was refused stands now.
double whyHeight(WidgetTester tester) => tester
    .getSize(
      find
          .ancestor(
            of: inFoundRow(
              'Design pages',
              find.text('no folder at ~/code/kestrel'),
            ),
            matching: find.byType(FoldTransition),
          )
          .first,
    )
    .height;
