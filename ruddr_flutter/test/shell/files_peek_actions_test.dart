import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show RichText;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/review_code.dart'
    show ReviewPeek, ReviewPeekLine, ReviewPeekUse;
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import '../support/files_fixtures.dart';
import '../support/links.dart';
import '../support/pages.dart';
import '../support/reviews.dart' show wordIn;
import '../support/work_fixtures.dart';
import 'files_editor_test.dart' show gatewayCall, hcSocketPathDefined;
import 'files_test.dart' show showHerdrFiles;

// Files' definition takes the review's peek's actions (A136): Open in VS
// Code, and a click on a name inside it following it, at its declaration
// listing its usages.

/// Where hcSocketPath is declared, on socket_path.dart's line 4.
const socketPathDeclared = (
  worktree: CodeFiles.herdr,
  path: CodeFiles.socketPath,
  line: 4,
  start: 7,
);

/// Files' peek, and what [finder] finds in it.
Finder get filesPeek => find.byType(ReviewPeek);
Finder inFilesPeek(Finder finder) =>
    find.descendant(of: filesPeek, matching: finder);

/// Clicks hcSocketPath on gateway.dart's line 3 with Ctrl held, and waits
/// out what it moves.
Future<void> ctrlClickGatewayCall(WidgetTester tester) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.tapAt(
    wordIn(tester, filesLineText(gatewayCall), 'hcSocketPath'),
  );
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await letPageSettle(tester);
}

void main() {
  group(
    "Given herdr's Files on the desktop, gateway.dart open, its hcSocketPath defined in socket_path.dart and used in gateway.dart alone,",
    () {
      late FakeBackend backend;
      late OpenedLinks links;

      setUp(() {
        backend = CodeFiles.backend(
          chats: CodeWork.chats,
          worktrees: CodeFiles.worktrees,
          files: CodeFiles.files,
          definitions: {
            ...hcSocketPathDefined,
            socketPathDeclared: hcSocketPathDefined.values.single,
          },
          uses: {
            (CodeUses.usages, socketPathDeclared): [
              (
                place: (
                  path: CodeFiles.gateway,
                  side: CodeSide.head,
                  line: 3,
                  start: 15,
                  length: 12,
                  text: '  $gatewayCall',
                ),
                changed: false,
                generated: false,
              ),
            ],
          },
        );
        links = OpenedLinks();
      });

      testWidgets(
        'when hcSocketPath is clicked with Ctrl held, then Open in VS Code in its definition, '
        'then VS Code opens socket_path.dart at line 4, where hcSocketPath is declared.',
        (tester) async {
          await showHerdrFiles(tester, backend, links: links);
          await openFileInFiles(tester, CodeFiles.gateway);
          await ctrlClickGatewayCall(tester);

          await tester.tap(inFilesPeek(find.text('Open in VS Code')));
          await letPageSettle(tester);

          expect(links.opened, [
            (
              Uri.parse(
                'vscode://file${CodeFiles.herdr}/${CodeFiles.socketPath}:4',
              ),
              LaunchMode.externalApplication,
            ),
          ]);
        },
      );

      testWidgets(
        "when hcSocketPath is clicked with Ctrl held, then hcSocketPath where it's declared in its definition, "
        "then the peek lists hcSocketPath's one usage, in gateway.dart.",
        (tester) async {
          await showHerdrFiles(tester, backend, links: links);
          await openFileInFiles(tester, CodeFiles.gateway);
          await ctrlClickGatewayCall(tester);

          final declared = find.descendant(
            of: inFilesPeek(
              find.byWidgetPredicate(
                (widget) => widget is ReviewPeekLine && widget.number == 4,
              ),
            ),
            matching: find.byType(RichText),
          );
          await tester.tapAt(wordIn(tester, declared.last, 'hcSocketPath'));
          await letPageSettle(tester);

          expect(
            [
              for (final use in tester.widgetList<ReviewPeekUse>(
                inFilesPeek(find.byType(ReviewPeekUse)),
              ))
                '${use.label} ${use.text}',
            ],
            ['gateway.dart:3 $gatewayCall'],
          );
        },
      );
    },
  );
}
