import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/message_text.dart';
import 'package:ruddr_flutter/src/shell/state_today.dart';

import '../support/state_page_fixtures.dart';
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/fixtures.dart';
import 'team_test.dart' show openStrip, stripRowOf;
import 'team_units_test.dart' show openTeam;

// Each member's context in its team's strip, at the row's end, as the
// Overview's rows say it (design page 1's `.ctxv`; page 8's in a strip
// that carries its units).

/// [text] in the strip's row of the member named [member].
Finder inStripRow(String member, String text) =>
    find.descendant(of: stripRowOf(member), matching: find.text(text));

void main() {
  group(
    "Given field_notebook's chats and their teams in a desktop window the size of the shell page's, Contagens's implementer holding 96,000 tokens of its context,",
    () {
      late FakeBackend backend;

      setUp(() => backend = FakeBackend(chats: ProjectState.chats));

      testWidgets(
        "when Contagens's strip opens, "
        "then the implementer's row reads 96k, as its row on the Overview does.",
        (tester) async {
          setDesktopDrawingSize(tester);
          await openStrip(
            tester,
            ProjectState.contagens.id,
            backend: backend,
          );

          expect(
            tester.getSize(inStripRow('implementer', '96k')).width,
            greaterThan(0),
          );
        },
      );

      testWidgets(
        "when Contagens's strip opens, "
        "then the implementer's 96k stands after its step, at the row's end.",
        (tester) async {
          setDesktopDrawingSize(tester);
          await openStrip(
            tester,
            ProjectState.contagens.id,
            backend: backend,
          );

          final row = tester.getRect(stripRowOf('implementer'));
          final step = tester.getRect(
            find.descendant(
              of: stripRowOf('implementer'),
              matching: find.byType(MessageLine),
            ),
          );
          final figure = tester.getRect(inStripRow('implementer', '96k'));
          expect(
            (
              afterStep: figure.left >= step.right,
              inRow: figure.right <= row.right,
            ),
            (afterStep: true, inRow: true),
          );
        },
      );
    },
  );

  testWidgets(
    "Given Search's team, its implementer's context not known to the server yet, "
    "when Search's strip opens, "
    "then the implementer's row reads no figure for it.",
    (tester) async {
      final backend = FakeBackend(chats: TeamState.atRest);

      await openStrip(tester, TeamState.search.id, backend: backend);

      expect(
        find.descendant(
          of: stripRowOf('implementer'),
          matching: find.textContaining(RegExp(r'^\d+k?$')),
        ),
        findsNothing,
      );
    },
  );

  testWidgets(
    "Given Sync v2's team with its units, its reviewer holding 96,000 tokens of its context, "
    "when its strip opens, "
    "then the reviewer's 96k stands after its units' dots.",
    (tester) async {
      final backend = StatePage.backend(
        state: StatePage.team,
        chats: [
          StatePage.syncV2,
          StatePage.reviewer.copyWith(
            context: const AgentContext(tokens: 96000, window: 272000),
          ),
          StatePage.implementer,
          StatePage.flaky,
        ],
      );

      await openTeam(tester, backend);

      final dots = tester.getRect(
        find.descendant(
          of: stripRowOf('reviewer'),
          matching: find.byType(UnitDots),
        ),
      );
      final figure = tester.getRect(inStripRow('reviewer', '96k'));
      expect(
        (afterDots: figure.left >= dots.right, drawn: figure.width > 0),
        (afterDots: true, drawn: true),
      );
    },
  );
}
