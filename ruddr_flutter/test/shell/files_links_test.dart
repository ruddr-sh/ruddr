import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/named_file.dart' show NamedFile;
import 'package:ruddr_flutter/src/model/thread.dart' show AgentMessage;
import 'package:ruddr_flutter/src/shell/decisions_state.dart'
    show sidePanelProvider;
import 'package:ruddr_flutter/src/shell/files_view.dart' show FilesRow;

import '../support/app.dart';
import '../support/calls.dart' show containerOf;
import '../support/chat_menu.dart' show inMenuToast;
import '../support/file_links.dart';
import '../support/files_fixtures.dart';
import '../support/named_files.dart' show NamedFilesPage;
import '../support/pages.dart';
import '../support/semantics.dart';
import '../support/work_fixtures.dart';
import 'code_door_test.dart' show openCodeDoor, showDoorsFiles;
import 'named_files_test.dart' show openNamed;
import 'project_code_test.dart' show openCode;
import 'reopen_view_test.dart' show clickReopen;
import 'up_one_level_test.dart' show pressEscape;

// A link between two Markdown files in Files (docs.md, *A Markdown file in
// Files*; A731): it opens the file it names in the place of the one it's in, at
// the heading it names, and Back returns to that one as you left it. The phone's
// are in test/phone/files_links_test.dart.

void main() {
  readsSemantics();

  group(
    "Given docs/guide.md read as its page in kestrel's Files, 640 px down, linking docs/concepts/models.md's heading Sizes, on its line 5,",
    () {
      late FakeBackend backend;
      late FakePageWeb web;

      setUp(() {
        backend = linkedDocs();
        web = FakePageWeb();
      });

      Future<void> readGuide(WidgetTester tester) async {
        await showFilesOn(tester, backend, web);
        await openFileInFiles(tester, guide);
        await readPageTo(tester, web, 640);
      }

      testWidgets(
        'when the link is clicked, '
        'then models.md is in its place, read as its page, gone to that heading, its folder open in the tree.',
        (tester) async {
          await readGuide(tester);

          await clickFileLink(tester, web, toSizes);

          expect(
            (
              doc: docOnScreen(tester),
              wentTo: web.shown.wentToLines.lastOrNull,
              ringed: web.shown.layers.lastOrNull?.ringLines,
              inTree: find
                  .widgetWithText(FilesRow, 'models.md')
                  .evaluate()
                  .length,
            ),
            (
              doc: 'models.md',
              wentTo: (first: 5, last: 5),
              ringed: null,
              inTree: 1,
            ),
          );
        },
      );

      testWidgets(
        'when the link is clicked and then Back to guide.md, '
        'then guide.md is back, 640 px down, with nothing more to go back to.',
        (tester) async {
          await readGuide(tester);

          await clickFileLink(tester, web, toSizes);
          await tester.tap(backTo('guide.md'));
          await letPageSettle(tester);

          expect(
            (
              doc: docOnScreen(tester),
              down: web.shown.scrolledTo.lastOrNull,
              backs: backsOnScreen(tester).join(', '),
            ),
            (doc: 'guide.md', down: 640, backs: ''),
          );
        },
      );

      testWidgets('when the link is clicked and Escape is pressed, '
          'then guide.md is back, 640 px down.', (tester) async {
        await readGuide(tester);

        await clickFileLink(tester, web, toSizes);
        await pressEscape(tester);

        expect(
          (doc: docOnScreen(tester), down: web.shown.scrolledTo.lastOrNull),
          (doc: 'guide.md', down: 640),
        );
      });

      testWidgets(
        "when the link is clicked, then the guide's in models.md, then the link again, and Escape is pressed until nothing is left to go back to, "
        'then guide.md came back, once.',
        (tester) async {
          await readGuide(tester);
          final shown = <String?>[];

          await clickFileLink(tester, web, toSizes);
          await clickFileLink(tester, web, toGuide);
          await clickFileLink(tester, web, toSizes);
          while (backsOnScreen(tester).isNotEmpty && shown.length < 5) {
            await pressEscape(tester);
            shown.add(docOnScreen(tester));
          }

          expect(shown, ['guide.md']);
        },
      );

      testWidgets(
        "when the link is clicked, then the guide's in models.md, and Escape is pressed twice, "
        'then models.md is back, and stays, with nothing more to go back to.',
        (tester) async {
          await readGuide(tester);

          await clickFileLink(tester, web, toSizes);
          await clickFileLink(tester, web, toGuide);
          final there = (docOnScreen(tester), backsOnScreen(tester).join(', '));
          await pressEscape(tester);
          final back = (docOnScreen(tester), backsOnScreen(tester).join(', '));
          await pressEscape(tester);

          expect(
            (there: there, back: back, then: docOnScreen(tester)),
            (
              there: ('guide.md', 'Back to models.md'),
              back: ('models.md', ''),
              then: 'models.md',
            ),
          );
        },
      );

      testWidgets(
        "when the link is clicked and Files goes to a line of socket_path.dart, as a thread's lines do, "
        'then socket_path.dart is in its place, with nothing to go back to.',
        (tester) async {
          await readGuide(tester);

          await clickFileLink(tester, web, toSizes);
          await openFileInFilesAt(tester, CodeFiles.socketPath, 4);

          expect(
            (
              line: filesLineText(
                'String hcSocketPath(Map<String, String> environment) {',
              ).hitTestable().evaluate().length,
              doc: docOnScreen(tester),
              backs: backsOnScreen(tester).join(', '),
            ),
            (line: 1, doc: null, backs: ''),
          );
        },
      );

      testWidgets(
        "when the server's answer comes after docs/ropes.md was picked in the tree, "
        'then ropes.md stays.',
        (tester) async {
          final answer = Completer<void>();
          backend.filesLinksHeld[toSizes] = answer.future;
          await readGuide(tester);

          await clickFileLink(tester, web, toSizes);
          await openFileInFiles(tester, ropes);
          answer.complete();
          await letPageSettle(tester);

          expect(docOnScreen(tester), 'ropes.md');
        },
      );

      testWidgets(
        'when its link to ropes.md is clicked after it, and the server answers for ropes.md first, '
        'then ropes.md stays in its place, which was clicked last, Back leading to guide.md.',
        (tester) async {
          final ofModels = Completer<void>();
          final ofRopes = Completer<void>();
          backend.filesLinksHeld[toSizes] = ofModels.future;
          backend.filesLinksHeld[toRopes] = ofRopes.future;
          await readGuide(tester);

          await clickFileLink(tester, web, toSizes);
          await clickFileLink(tester, web, toRopes);
          ofRopes.complete();
          await letPageSettle(tester);
          ofModels.complete();
          await letPageSettle(tester);

          expect(
            (doc: docOnScreen(tester), backs: backsOnScreen(tester).join(', ')),
            (doc: 'ropes.md', backs: 'Back to guide.md'),
          );
        },
      );
    },
  );

  group(
    "Given docs/guide.md read as its page in kestrel's Files, linking ./plan.md, which kestrel doesn't have,",
    () {
      late FakeBackend backend;
      late FakePageWeb web;

      setUp(() {
        backend = linkedDocs();
        web = FakePageWeb();
      });

      Future<void> readGuide(WidgetTester tester) async {
        await showFilesOn(tester, backend, web);
        await openFileInFiles(tester, guide);
      }

      testWidgets(
        'when the link is clicked, '
        "then the toast says plan.md isn't in this repository, and guide.md stays.",
        (tester) async {
          await readGuide(tester);

          await clickFileLink(tester, web, toPlan);

          expect(
            (
              says: inMenuToast(
                find.text("plan.md isn't in this repository"),
              ).evaluate().length,
              doc: docOnScreen(tester),
            ),
            (says: 1, doc: 'guide.md'),
          );
        },
      );

      testWidgets("when the link is clicked and the server can't look, "
          "then the toast says plan.md couldn't be opened, and why.", (
        tester,
      ) async {
        backend.filesLinksFail = const Refused('Git is busy. Try again.');
        await readGuide(tester);

        await clickFileLink(tester, web, toPlan);

        expect(
          (
            what: inMenuToast(
              find.text("Couldn't open plan.md"),
            ).evaluate().length,
            why: inMenuToast(
              find.text('Git is busy. Try again.'),
            ).evaluate().length,
          ),
          (what: 1, why: 1),
        );
      });
    },
  );

  testWidgets(
    "Given docs/guide.md read as its page in kestrel's Files, linking its own heading Steps, on its line 7, "
    'when the link is clicked, '
    'then its page goes to that heading, the server asked of no link.',
    (tester) async {
      final backend = linkedDocs();
      final web = FakePageWeb();
      await showFilesOn(tester, backend, web);
      await openFileInFiles(tester, guide);

      await clickFileLink(tester, web, toSteps);

      expect(
        (
          doc: docOnScreen(tester),
          wentTo: web.shown.wentToLines.lastOrNull,
          asked: backend.filesLinksAsked.join(', '),
          backs: backsOnScreen(tester).join(', '),
        ),
        (doc: 'guide.md', wentTo: (first: 7, last: 7), asked: '', backs: ''),
      );
    },
  );

  testWidgets(
    "Given docs/guide.md read as its page in Brief's Code door, its link to docs/concepts/models.md clicked, "
    'when Escape is pressed, '
    'then guide.md is back in the door.',
    (tester) async {
      final web = FakePageWeb();
      await startOnKestrel(tester, linkedDocs(), web: web);
      await openCodeDoor(tester, CodeWork.brief.id);
      await showDoorsFiles(tester);
      await openInTree(tester, ['docs', 'guide.md']);
      await clickFileLink(tester, web, toSizes);
      if (docOnScreen(tester) != 'models.md') {
        throw StateError('models.md is not in the door');
      }

      await pressEscape(tester);

      expect(docOnScreen(tester), 'guide.md');
    },
  );

  testWidgets(
    "Given docs/guide.md opened by its name in Design pages' words, its link to docs/concepts/models.md clicked, then the guide's in that one, "
    'when Escape is pressed twice, '
    'then models.md is back, Back leading to Design pages, and then the panel closes.',
    (tester) async {
      final web = FakePageWeb();
      final chat = NamedFilesPage.chat;
      final backend =
          linkedDocs(
              threads: {
                chat: [
                  AgentMessage(
                    id: 'names',
                    at: DateTime(2026, 11, 6, 15, 32),
                    messageId: 'names',
                    text: 'Read `guide.md`.',
                  ),
                ],
              },
            )
            ..filesNamedIn[chat] = {
              'guide.md': NamedFile([NamedFilesPage.file(guide)]),
            };
      await startOnKestrel(tester, backend, web: web, frame: FakeFrame());
      await showChat(tester, chat);
      await letPageSettle(tester);
      await openNamed(tester, 'guide.md');
      await clickFileLink(tester, web, toSizes);
      await clickFileLink(tester, web, toGuide);

      await pressEscape(tester);
      final back = (docOnScreen(tester), backsOnScreen(tester).join(', '));
      await pressEscape(tester);

      expect(
        (back: back, then: containerOf(tester).read(sidePanelProvider).open),
        (back: ('models.md', 'Back to Design pages'), then: false),
      );
    },
  );

  testWidgets(
    "Given docs/concepts/models.md opened by docs/guide.md's link in kestrel's Files, in a desktop window with another build installed, "
    'when Reopen is clicked and the app it starts comes up, '
    "then kestrel's Files show models.md.",
    (tester) async {
      final backend = linkedDocs();
      final install = FakeInstall(build: 'b2');
      final web = FakePageWeb();
      await startOnKestrel(
        tester,
        backend,
        web: web,
        frame: FakeFrame(),
        overrides: runningBuild('b1', install: install),
      );
      await openCode(tester);
      await showFiles(tester);
      await openFileInFiles(tester, guide);
      await clickFileLink(tester, web, toSizes);

      final args = await clickReopen(tester, install);
      await startReopened(
        tester,
        args,
        backend: backend,
        frame: FakeFrame(),
        web: FakePageWeb(),
      );

      expect(docOnScreen(tester), 'models.md');
    },
  );
}
