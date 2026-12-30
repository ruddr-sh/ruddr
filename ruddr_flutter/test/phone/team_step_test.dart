import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/team.dart';

import '../shell/team_test.dart' show withMember;
import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import 'team_test.dart'
    show
        isCutShort,
        openTeamSheet,
        openTeamSheetOn,
        secondLineOf,
        sheetNameOf,
        sheetTextsOf;

// What each member is on in the phone's team sheet, on a line of its own
// under its name (shell.md, One list by activity; L578).

/// The sheet's row of the member named [name].
Rect rowOf(WidgetTester tester, String name) =>
    tester.getRect(find.widgetWithText(StripRow, name));

/// What the second line of the row of the member named [name] says, null
/// with none, and whether it starts where the name does and ends in its row.
({String? says, bool fromName, bool inside}) secondLine(
  WidgetTester tester,
  String name,
) {
  final line = secondLineOf(tester, name);
  final row = rowOf(tester, name);
  return (
    says: line == null ? null : sheetTextsOf(tester, name).last,
    fromName: line?.left == tester.getRect(sheetNameOf(name)).left,
    inside: line != null && line.right <= row.right && line.bottom < row.bottom,
  );
}

/// How much room the row of the member named [name] has under its name: more
/// as the second line opens in there, less as it folds away.
double roomUnderName(WidgetTester tester, String name) =>
    rowOf(tester, name).bottom - tester.getRect(sheetNameOf(name)).bottom;

void main() {
  group(
    "Given Search's reviewer done, with dart test test/integration left running since 14:19, 12 minutes before the drawing,",
    () {
      final chats = withMember(
        TeamState.atRest,
        TeamState.reviewer.copyWith(
          running: true,
          command: 'dart test test/integration',
          commandSince: DateTime(2026, 11, 6, 14, 19),
        ),
      );

      testWidgets(
        "when Search's team sheet opens on a phone 412 wide, "
        "then the reviewer's second line reads the command whole and since when it runs (held/p1 A).",
        (tester) async {
          setPhoneDrawingSize(tester);

          await openTeamSheet(tester, row: 'Search · Larch', chats: chats);

          expect(secondLine(tester, 'reviewer'), (
            says: 'dart test test/integration · since 14:19',
            fromName: true,
            inside: true,
          ));
        },
      );

      testWidgets(
        "when Search's team sheet opens on a phone 360 wide, "
        "then the reviewer's second line reads the command whole and since when it runs (held/p1 A).",
        (tester) async {
          setWindowSize(tester, narrowPhone);

          await openTeamSheet(tester, row: 'Search · Larch', chats: chats);

          expect(secondLine(tester, 'reviewer'), (
            says: 'dart test test/integration · since 14:19',
            fromName: true,
            inside: true,
          ));
        },
      );

      testWidgets("when Search's team sheet stands open past midnight, "
          'then the second line goes from since 14:19 to since yesterday.', (
        tester,
      ) async {
        setPhoneDrawingSize(tester);
        await openTeamSheet(tester, row: 'Search · Larch', chats: chats);

        final opened = secondLine(tester, 'reviewer').says;
        await tester.pump(const Duration(hours: 10));
        await tester.pump();

        expect(
          [opened, secondLine(tester, 'reviewer').says],
          [
            'dart test test/integration · since 14:19',
            'dart test test/integration · since yesterday',
          ],
        );
      });
    },
  );

  group(
    "Given Search's reviewer done, with a command wider than the phone left running since 14:19, 12 minutes before the drawing,",
    () {
      const command =
          'dart test test/integration test/server/pairing test/server/chats '
          '--concurrency 4 --reporter expanded';
      final chats = withMember(
        TeamState.atRest,
        TeamState.reviewer.copyWith(
          running: true,
          command: command,
          commandSince: DateTime(2026, 11, 6, 14, 19),
        ),
      );

      testWidgets("when Search's team sheet opens on a phone 412 wide, "
          "then the reviewer's second line reads the command's start cut short with …, "
          'and since when it runs whole after it (held/p1 A).', (tester) async {
        setPhoneDrawingSize(tester);

        await openTeamSheet(tester, row: 'Search · Larch', chats: chats);

        final line = secondLine(tester, 'reviewer');
        final says = line.says!;
        expect(says, endsWith('… · since 14:19'));
        expect(command, startsWith(says.substring(0, says.indexOf('…'))));
        expect(line.inside, isTrue);
      });

      testWidgets("when Search's team sheet opens on a phone 360 wide, "
          "then the reviewer's second line reads the command's start cut short with …, "
          'and since when it runs whole after it (held/p1 A).', (tester) async {
        setWindowSize(tester, narrowPhone);

        await openTeamSheet(tester, row: 'Search · Larch', chats: chats);

        final line = secondLine(tester, 'reviewer');
        final says = line.says!;
        expect(says, endsWith('… · since 14:19'));
        expect(command, startsWith(says.substring(0, says.indexOf('…'))));
        expect(line.inside, isTrue);
      });
    },
  );

  group(
    "Given Search's prototyper on its turn, Capturing B with no search history its status,",
    () {
      final chats = withMember(TeamState.atRest, TeamState.prototyper);

      testWidgets("when Search's team sheet opens on a phone 412 wide, "
          "then the prototyper's second line reads its status.", (
        tester,
      ) async {
        setPhoneDrawingSize(tester);

        await openTeamSheet(tester, row: 'Search · Larch', chats: chats);

        expect(secondLine(tester, 'prototyper'), (
          says: 'Capturing B with no search history',
          fromName: true,
          inside: true,
        ));
      });

      testWidgets("when Search's team sheet opens on a phone 360 wide, "
          "then the prototyper's second line reads its status.", (
        tester,
      ) async {
        setWindowSize(tester, narrowPhone);

        await openTeamSheet(tester, row: 'Search · Larch', chats: chats);

        expect(secondLine(tester, 'prototyper'), (
          says: 'Capturing B with no search history',
          fromName: true,
          inside: true,
        ));
      });
    },
  );

  group("Given Search's implementer idle, its status wider than the phone,", () {
    const status =
        'Waiting for the decision on where the empty state stands, over the '
        'list or in its place, before the push';
    final chats = withMember(
      TeamState.atRest,
      TeamState.implementer.copyWith(status: status),
    );

    testWidgets(
      "when Search's team sheet opens on a phone 412 wide, "
      "then the implementer's second line cuts its status short, inside its row.",
      (tester) async {
        setPhoneDrawingSize(tester);

        await openTeamSheet(tester, row: 'Search · Larch', chats: chats);

        expect(secondLine(tester, 'implementer'), (
          says: status,
          fromName: true,
          inside: true,
        ));
        expect(isCutShort(tester, 'implementer', status), isTrue);
      },
    );

    testWidgets(
      "when Search's team sheet opens on a phone 360 wide, "
      "then the implementer's second line cuts its status short, inside its row.",
      (tester) async {
        setWindowSize(tester, narrowPhone);

        await openTeamSheet(tester, row: 'Search · Larch', chats: chats);

        expect(secondLine(tester, 'implementer'), (
          says: status,
          fromName: true,
          inside: true,
        ));
        expect(isCutShort(tester, 'implementer', status), isTrue);
      },
    );
  });

  group(
    "Given Retry fix's implementer idle with no status, and its tester with one,",
    () {
      testWidgets(
        "when Retry fix's team sheet opens on a phone 412 wide, "
        'then the implementer has no second line, its name in the middle of its row.',
        (tester) async {
          setPhoneDrawingSize(tester);

          await openTeamSheet(
            tester,
            row: 'Retry fix · pebble_sync',
            chats: TeamState.atRest,
          );

          expect(secondLine(tester, 'implementer').says, isNull);
          expect(
            tester.getCenter(sheetNameOf('implementer')).dy,
            moreOrLessEquals(
              rowOf(tester, 'implementer').center.dy,
              epsilon: 1,
            ),
          );
        },
      );

      testWidgets(
        "when Retry fix's team sheet opens on a phone 412 wide, "
        'then both names, both agents and both words stand in line, one row under the other.',
        (tester) async {
          setPhoneDrawingSize(tester);

          await openTeamSheet(
            tester,
            row: 'Retry fix · pebble_sync',
            chats: TeamState.atRest,
          );

          double leftOf(String member, Finder finder) => tester
              .getRect(
                find.descendant(
                  of: find.widgetWithText(StripRow, member),
                  matching: finder,
                ),
              )
              .left;
          expect(
            (
              name: leftOf('tester', find.text('tester')),
              agent: leftOf('tester', find.text('Codex')),
              word: leftOf('tester', find.byType(StatusWord)),
            ),
            (
              name: leftOf('implementer', find.text('implementer')),
              agent: leftOf('implementer', find.text('Claude')),
              word: leftOf('implementer', find.byType(StatusWord)),
            ),
          );
        },
      );
    },
  );

  group(
    "Given Search's team sheet open on the phone, its reviewer done with no status, and full motion,",
    () {
      final resting = TeamState.reviewer.copyWith(status: '');
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(chats: withMember(TeamState.atRest, resting));
      });

      testWidgets('when the reviewer leaves dart test running, '
          'then its second line opens in, within the motion limit.', (
        tester,
      ) async {
        setPhoneDrawingSize(tester);
        await openTeamSheetOn(tester, backend, row: 'Search · Larch');
        final before = roomUnderName(tester, 'reviewer');

        backend.chats = withMember(
          TeamState.atRest,
          resting.copyWith(
            running: true,
            command: 'dart test',
            commandSince: ChatState.drawnAt,
          ),
        );
        await deliver(tester);
        await tester.pump(midMotion);
        final opening = roomUnderName(tester, 'reviewer');
        await tester.pump(motionLimit - midMotion);
        final opened = roomUnderName(tester, 'reviewer');
        await tester.pump(motionLimit);

        expect(opening, inExclusiveRange(before, opened));
        expect(secondLine(tester, 'reviewer').says, 'dart test · since 14:31');
        expect(roomUnderName(tester, 'reviewer'), opened);
      });
    },
  );

  group(
    "Given Search's team sheet open on the phone, its reviewer with dart test left running and no status, and full motion,",
    () {
      final resting = TeamState.reviewer.copyWith(status: '');
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          chats: withMember(
            TeamState.atRest,
            resting.copyWith(
              running: true,
              command: 'dart test',
              commandSince: ChatState.drawnAt,
            ),
          ),
        );
      });

      testWidgets('when the command reports back, '
          'then its second line folds away, within the motion limit.', (
        tester,
      ) async {
        setPhoneDrawingSize(tester);
        await openTeamSheetOn(tester, backend, row: 'Search · Larch');
        final before = roomUnderName(tester, 'reviewer');

        backend.chats = withMember(TeamState.atRest, resting);
        await deliver(tester);
        await tester.pump(midMotion);
        final folding = roomUnderName(tester, 'reviewer');
        await tester.pump(motionLimit - midMotion);
        final folded = roomUnderName(tester, 'reviewer');
        await tester.pump(motionLimit);

        expect(folding, inExclusiveRange(folded, before));
        expect(secondLine(tester, 'reviewer').says, isNull);
        expect(roomUnderName(tester, 'reviewer'), folded);
      });
    },
  );
}
