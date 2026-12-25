import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/app.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/phone/app_bar.dart';
import 'package:ruddr_flutter/src/shell/chat_doors.dart';
import 'package:ruddr_flutter/src/shell/team.dart';

import '../support/app.dart';
import '../support/builds.dart';
import '../support/decision_panel.dart' show wordsIn;
import '../support/large_team.dart';
import '../support/motion.dart';
import '../support/phone.dart';

// A507: on the phone too, an agent's news builds its own row, and nothing
// beside it.

/// Opens the team's chat among [chats] on the phone.
Future<FakeBackend> openOnPhone(WidgetTester tester, List<Chat> chats) async {
  setPhoneDrawingSize(tester);
  final backend = FakeBackend(chats: chats);
  await pumpApp(tester, backend: backend, clock: drawingClock(largeTeamAt));
  await showChat(tester, lead);
  await tester.pump(motionLimit);
  return backend;
}

/// Nothing built, made, laid out or painted.
const nothing = (built: 0, made: 0, laidOut: 0, painted: 0);

void main() {
  group("Given the chat of a team of 26 at work on the phone,", () {
    testWidgets(
      "when a member's latest line comes, "
      'then nothing in the app builds, lays out or paints but the faces that move.',
      (tester) async {
        final backend = await openOnPhone(
          tester,
          largeTeam(atWork: 26, leadAtWork: true),
        );

        final work = await workUnder(
          find.byType(RuddrApp),
          apart: workingFaces,
          () => tellChat(
            tester,
            backend,
            memberAt(3),
            (member) => member.copyWith(
              latest: 'Runs the tests',
              latestAt: largeTeamAt.add(const Duration(seconds: 1)),
            ),
          ),
        );

        expect(work, nothing);
      },
    );

    testWidgets(
      "when the chat's own latest line comes, "
      "then its app bar and its team's faces build, lay out and paint nothing but the faces that move.",
      (tester) async {
        final backend = await openOnPhone(
          tester,
          largeTeam(atWork: 26, leadAtWork: true),
        );
        late final Work doors;

        final bar = await workUnder(
          find.byType(PhoneAppBar).last,
          apart: workingFaces,
          () async {
            doors = await workUnder(
              find.byType(DoorsRow),
              apart: workingFaces,
              () => tellChat(
                tester,
                backend,
                lead,
                (chat) => chat.copyWith(
                  latest: 'Lands the last unit',
                  latestAt: largeTeamAt.add(const Duration(seconds: 1)),
                ),
              ),
            );
          },
        );

        expect((bar, doors), (nothing, nothing));
      },
    );

    testWidgets('when it takes another name, '
        'then its app bar says it.', (tester) async {
      final backend = await openOnPhone(
        tester,
        largeTeam(atWork: 0, leadAtWork: false),
      );

      await changeChat(
        tester,
        backend,
        lead,
        (chat) => chat.copyWith(name: 'Release team', titled: true),
      );

      expect(
        wordsIn(tester, find.byType(PhoneAppBar).last),
        contains('Release team'),
      );
    });

    testWidgets("when a member says another step under its team's sheet, "
        'then its row says it, and no other row builds.', (tester) async {
      final backend = await openOnPhone(
        tester,
        largeTeam(atWork: 26, leadAtWork: true),
      );
      await tester.tap(find.byType(TeamButton));
      await tester.pump();
      await tester.pump(motionLimit);

      final rows = await builtOf<StripRow>(
        () => tellChat(
          tester,
          backend,
          memberAt(3),
          (member) => member.copyWith(status: 'Reads the plan'),
        ),
      );

      expect(
        (
          rows.length,
          rows.first.member,
          wordsIn(
            tester,
            find.byWidgetPredicate(
              (widget) => widget is StripRow && widget.member == memberAt(3),
            ),
          ).contains('Reads the plan'),
        ),
        (1, memberAt(3), true),
      );
    });
  });
}
