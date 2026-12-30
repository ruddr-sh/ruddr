import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/composer.dart';
import 'package:ruddr_flutter/src/shell/draft_sync.dart';
import 'package:ruddr_flutter/src/shell/mentions.dart' show MentionRow;
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/theme/tokens.dart';

import '../support/app.dart';
import '../support/corners.dart' show cornerIn;
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart';
import '../support/fixtures.dart';
import '../support/images.dart';
import '../support/mention_fixtures.dart';
import '../support/mentions.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart';
import '../support/phone_decision.dart'
    show decisionField, showHome, swipeToOption, tapAndSettle;
import '../support/system.dart';
import 'page_margin_test.dart' show webWith;
import 'page_notes_test.dart' show noteTheRule;
import 'page_pane_test.dart' show pageWords;
import 'projects_rail_test.dart' show projectView, viewLink;
import 'warm_chat_test.dart' show previewOf, rowOf;

// @ in a box opens the agents you can mention (mentions.md; design page 16,
// v2; A85): this chat's team, then every chat the rail lists; typing
// filters them, the keys move through them and pick, and a pick is a chip,
// written out as the words leave the box.

/// What the open chat's composer holds, as its field has it.
String fieldHolds(WidgetTester tester) =>
    tester.widget<EditableText>(composerField).controller.text;

/// Starts the app on Design pages' [backend], at the page's time, and opens
/// Design pages.
Future<void> showDesignPages(WidgetTester tester, FakeBackend backend) async {
  await pumpApp(
    tester,
    backend: backend,
    clock: drawingClock(MentionsPage.drawnAt),
  );
  await showChat(tester, MentionsPage.designPages.id);
}

/// Writes [text] in the open chat's composer, and lets what it opens come
/// to rest.
Future<void> writeAndSettle(WidgetTester tester, String text) async {
  await writeInComposer(tester, text);
  await settle(tester);
}

/// The @ list's row of the agent named [name].
Finder mentionRowOf(String name) => find.byWidgetPredicate(
  (widget) => widget is MentionRow && widget.found.row.mention.name == name,
);

/// Presses [key], and lets what it moves come to rest.
Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await settle(tester);
}

void main() {
  group(
    'Given Design pages open, its team app-implementer, app-reviewer and light-implementer,',
    () {
      late FakeBackend backend;

      setUp(() => backend = MentionsPage.backend());

      testWidgets(
        'when @ is written in its composer, '
        "then the list shows its team under This chat's team, and after it every other chat the rail lists under Every chat, each as it is and stands.",
        (tester) async {
          await showDesignPages(tester, backend);

          await writeAndSettle(tester, '@');

          expect(linesListed(tester), [
            "THIS CHAT'S TEAM",
            'app-implementer',
            'member · Opus · max',
            'Idle',
            'app-reviewer',
            'member · Astra · xhigh',
            'Idle',
            'light-implementer',
            'member · Opus · high',
            'Idle',
            'EVERY CHAT',
            'Brief',
            'kestrel · coordinator · its app round',
            '14:31',
            'Retry fix',
            'pebble_sync · coordinator · the app retry',
            '14:30',
            'Search',
            'Larch',
            '14:29',
            'Contagens',
            'field_notebook',
            '14:05',
            'Triage',
            'Basalt upkeep',
            '13:52',
          ]);
        },
      );

      testWidgets(
        "when @ is written in its composer and the pointer rests on app-reviewer's row, "
        "then the row stands on the page's hover, as the list stands on the page (L512).",
        (tester) async {
          await showDesignPages(tester, backend);
          await writeAndSettle(tester, '@');
          final mouse = await tester.createGesture(
            kind: PointerDeviceKind.mouse,
          );
          await mouse.addPointer(location: Offset.zero);
          addTearDown(mouse.removePointer);

          await mouse.moveTo(tester.getCenter(mentionRowOf('app-reviewer')));
          await settle(tester);

          expect(
            groundOf(tester, mentionRowOf('app-reviewer')),
            Palette.light.hover,
          );
        },
      );

      testWidgets(
        'when @app-r is written in its composer, '
        'then the list shows app-reviewer, Brief and Retry fix, whose agents say they work on the app.',
        (tester) async {
          await showDesignPages(tester, backend);

          await writeAndSettle(tester, 'Ask @app-r');

          expect(namesListed(tester), ['app-reviewer', 'Brief', 'Retry fix']);
        },
      );

      testWidgets(
        'when @APP_R is written in its composer, '
        'then the list shows the same three as for @app-r, whatever the case, an _ as a -.',
        (tester) async {
          await showDesignPages(tester, backend);

          await writeAndSettle(tester, 'Ask @APP_R');

          expect(namesListed(tester), ['app-reviewer', 'Brief', 'Retry fix']);
        },
      );

      testWidgets(
        'when @app-r is written in its composer, '
        "then app-r is bold in app-reviewer's name, and app r in what Brief is.",
        (tester) async {
          await showDesignPages(tester, backend);

          await writeAndSettle(tester, 'Ask @app-r');

          expect(
            [
              boldListed(tester, 'app-reviewer'),
              boldListed(tester, 'kestrel · coordinator · its app round'),
            ],
            [
              ['app-r'],
              ['app r'],
            ],
          );
        },
      );

      testWidgets('when i is added to @app-rev, '
          "then app-reviewer's row stays in place with app-revi in bold.", (
        tester,
      ) async {
        await showDesignPages(tester, backend);
        await writeAndSettle(tester, '@app-rev');
        final before = tester.getRect(mentionList);

        await tester.enterText(composerField, '@app-revi');
        await tester.pump();

        expect(tester.getRect(mentionList), before);
        expect(namesListed(tester), ['app-reviewer']);
        expect(boldListed(tester, 'app-reviewer'), ['app-revi']);
      });

      testWidgets(
        'when e is added to @app-r, '
        "then Brief drops out and the match in Retry fix's description extends to app re.",
        (tester) async {
          await showDesignPages(tester, backend);
          await writeAndSettle(tester, '@app-r');

          await writeAndSettle(tester, '@app-re');

          expect(namesListed(tester), ['app-reviewer', 'Retry fix']);
          expect(
            boldListed(tester, 'pebble_sync · coordinator · the app retry'),
            ['app re'],
          );
        },
      );

      testWidgets(
        'when the last letter of @app-re is deleted, '
        'then Brief returns between app-reviewer and Retry fix with app r in bold in its description.',
        (tester) async {
          await showDesignPages(tester, backend);
          await writeAndSettle(tester, '@app-re');

          await press(tester, LogicalKeyboardKey.backspace);

          expect(namesListed(tester), ['app-reviewer', 'Brief', 'Retry fix']);
          expect(boldListed(tester, 'kestrel · coordinator · its app round'), [
            'app r',
          ]);
        },
      );

      testWidgets(
        'when Ask @app-r is written in its composer, '
        'then the composer draws @app-r semibold while its list shows, and Ask as it is.',
        (tester) async {
          await showDesignPages(tester, backend);

          await writeAndSettle(tester, 'Ask @app-r');

          expect(
            [
              weightInField(tester, composerField, '@app-r'),
              weightInField(tester, composerField, 'Ask'),
            ],
            [FontWeight.w600, FontWeight.w400],
          );
        },
      );

      testWidgets(
        'when Ask @app-r is written in its composer and Escape pressed, '
        'then the composer draws @app-r as it is again.',
        (tester) async {
          await showDesignPages(tester, backend);
          await writeAndSettle(tester, 'Ask @app-r');

          await press(tester, LogicalKeyboardKey.escape);

          expect(
            weightInField(tester, composerField, '@app-r'),
            FontWeight.w400,
          );
        },
      );

      testWidgets('when me@app-r is written in its composer, '
          'then no list opens, as an @ after a letter names no one.', (
        tester,
      ) async {
        await showDesignPages(tester, backend);

        await writeAndSettle(tester, 'me@app-r');

        expect(mentionList, findsNothing);
      });

      testWidgets('when @app-r is written and Enter pressed, '
          "then the composer draws app-reviewer's chip in place of @app-r.", (
        tester,
      ) async {
        await showDesignPages(tester, backend);
        await writeAndSettle(tester, 'Ask @app-r');

        await press(tester, LogicalKeyboardKey.enter);

        expect(
          (
            chip: chipNamed(
              'app-reviewer',
              where: composerField,
            ).evaluate().length,
            list: mentionList.evaluate().length,
          ),
          (chip: 1, list: 0),
        );
      });

      testWidgets(
        'when @app-r is written and Enter pressed, '
        'then the draft that goes to the server writes the chip out as @app-reviewer (chat 92), a space after it.',
        (tester) async {
          await showDesignPages(tester, backend);
          await writeAndSettle(tester, 'Ask @app-r');

          await press(tester, LogicalKeyboardKey.enter);
          await tester.pump(draftPause);
          await deliver(tester);

          expect(backend.draftsWritten.last, (
            MentionsPage.designPages.id,
            'Ask @app-reviewer (chat 92) ',
          ));
        },
      );

      testWidgets('when @app-r is written, ↓ pressed and Enter, '
          "then the composer draws Brief's chip.", (tester) async {
        await showDesignPages(tester, backend);
        await writeAndSettle(tester, 'Ask @app-r');

        await press(tester, LogicalKeyboardKey.arrowDown);
        await press(tester, LogicalKeyboardKey.enter);

        expect(chipNamed('Brief', where: composerField), findsOneWidget);
      });

      testWidgets('when @app-r is written, ↓ pressed twice, ↑ once and Tab, '
          "then the composer draws Brief's chip.", (tester) async {
        await showDesignPages(tester, backend);
        await writeAndSettle(tester, 'Ask @app-r');

        await press(tester, LogicalKeyboardKey.arrowDown);
        await press(tester, LogicalKeyboardKey.arrowDown);
        await press(tester, LogicalKeyboardKey.arrowUp);
        await press(tester, LogicalKeyboardKey.tab);

        expect(chipNamed('Brief', where: composerField), findsOneWidget);
      });

      testWidgets("when @app-r is written and Retry fix's row clicked, "
          "then the composer draws Retry fix's chip.", (tester) async {
        await showDesignPages(tester, backend);
        await writeAndSettle(tester, 'Ask @app-r');

        await tester.tap(
          find.descendant(of: mentionList, matching: find.text('Retry fix')),
        );
        await settle(tester);

        expect(chipNamed('Retry fix', where: composerField), findsOneWidget);
      });

      testWidgets('when @app-r is written and Escape pressed, '
          'then the list closes and the composer still holds @app-r.', (
        tester,
      ) async {
        await showDesignPages(tester, backend);
        await writeAndSettle(tester, 'Ask @app-r');

        await press(tester, LogicalKeyboardKey.escape);

        expect(
          (list: mentionList.evaluate().length, field: fieldHolds(tester)),
          (list: 0, field: 'Ask @app-r'),
        );
      });

      testWidgets(
        'when @app-r is written, Escape pressed and an e written after it, '
        'then the list stays closed.',
        (tester) async {
          await showDesignPages(tester, backend);
          await writeAndSettle(tester, 'Ask @app-r');
          await press(tester, LogicalKeyboardKey.escape);

          await writeAndSettle(tester, 'Ask @app-re');

          expect(mentionList, findsNothing);
        },
      );

      testWidgets(
        'when app-reviewer is picked after Ask and Backspace pressed twice, '
        'then its chip goes whole, and Ask stays (A698).',
        (tester) async {
          await showDesignPages(tester, backend);
          await writeAndSettle(tester, 'Ask @app-r');
          await press(tester, LogicalKeyboardKey.enter);

          await press(tester, LogicalKeyboardKey.backspace);
          await press(tester, LogicalKeyboardKey.backspace);

          expect(fieldHolds(tester), 'Ask ');
        },
      );

      testWidgets(
        'when app-reviewer is picked and the message sent with Ctrl+Enter, '
        "then Design pages' agent alone gets it, the chip written out as @app-reviewer (chat 92).",
        (tester) async {
          await showDesignPages(tester, backend);
          await writeAndSettle(tester, 'Ask @app-r');
          await press(tester, LogicalKeyboardKey.enter);

          await ctrlEnter(tester);
          await tester.pump();

          expect(backend.sent, [
            (MentionsPage.designPages.id, 'Ask @app-reviewer (chat 92) '),
          ]);
        },
      );

      testWidgets(
        'when another device writes the draft Ask @app-reviewer (chat 92), '
        "then the composer draws app-reviewer's chip in its place.",
        (tester) async {
          await showDesignPages(tester, backend);

          backend.writeDraftElsewhere(
            MentionsPage.designPages.id,
            'Ask @app-reviewer (chat 92) now.',
          );
          await deliver(tester);

          expect(
            chipNamed('app-reviewer', where: composerField),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'when @ is written in its composer, '
        "then the list stands over the composer, its left edge on the composer's.",
        (tester) async {
          await showDesignPages(tester, backend);

          await writeAndSettle(tester, '@');

          final list = tester.getRect(mentionList);
          final box = tester.getRect(find.byType(MessageBox));
          expect(
            (over: list.bottom < box.top, left: list.left),
            (over: true, left: box.left),
          );
        },
      );

      testWidgets(
        'when @ is written in its composer, '
        "then midway the list is on its way in, and by motion.md's limit it is whole.",
        (tester) async {
          await showDesignPages(tester, backend);

          await writeInComposer(tester, '@');
          await tester.pump();
          await tester.pump(midMotion);
          final midway = listGrown(tester);
          await tester.pump(motionLimit - midMotion);

          expect(
            (midway: midway > 0 && midway < 1, whole: listGrown(tester)),
            (midway: true, whole: 1.0),
          );
        },
      );

      testWidgets(
        'when @app-r is written and Escape pressed, '
        "then midway the list is on its way out, and by motion.md's limit it is gone.",
        (tester) async {
          await showDesignPages(tester, backend);
          await writeAndSettle(tester, 'Ask @app-r');

          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pump();
          await tester.pump(midMotion);
          final midway = listGrown(tester);
          await tester.pump(motionLimit - midMotion);

          expect(
            (
              midway: midway > 0 && midway < 1,
              gone: mentionList.evaluate().length,
            ),
            (midway: true, gone: 0),
          );
        },
      );
    },
  );

  group(
    "Given Design pages open in kestrel with its team, Retry fix's team, tester and implementer, in pebble_sync, and a chat not titled yet in Basalt upkeep,",
    () {
      late FakeBackend backend;

      setUp(() => backend = MentionsPage.backend(chats: MentionsPage.twoTeams));

      testWidgets(
        'when @ is written in its composer, '
        "then the list shows its team first, then every other chat with its project beside its name, Retry fix's tester and implementer after Retry fix.",
        (tester) async {
          await showDesignPages(tester, backend);

          await writeAndSettle(tester, '@');

          expect(linesListed(tester), [
            "THIS CHAT'S TEAM",
            'app-implementer',
            'member · Opus · max',
            'Idle',
            'app-reviewer',
            'member · Astra · xhigh',
            'Idle',
            'light-implementer',
            'member · Opus · high',
            'Idle',
            'EVERY CHAT',
            'Brief',
            'kestrel · coordinator · its app round',
            '14:31',
            'Retry fix',
            'pebble_sync · coordinator · the app retry',
            '14:30',
            'tester',
            'pebble_sync · dart test test/integration',
            '14:30',
            'implementer',
            'pebble_sync · Pushed the retry',
            '14:30',
            'Search',
            'Larch',
            '14:29',
            'Contagens',
            'field_notebook',
            '14:05',
            'Triage',
            'Basalt upkeep',
            '13:52',
            'New chat',
            'Basalt upkeep',
            '13:40',
          ]);
        },
      );

      testWidgets(
        'when @New is written in its composer, '
        'then the list shows the chat not titled yet alone, as the rail names it, New chat.',
        (tester) async {
          await showDesignPages(tester, backend);

          await writeAndSettle(tester, '@New');

          expect(namesListed(tester), ['New chat']);
        },
      );

      testWidgets(
        'when tester is picked for Ask @tes and the message sent with Ctrl+Enter, '
        "then Design pages' agent alone gets it, the chip written out as @tester (chat 94).",
        (tester) async {
          await showDesignPages(tester, backend);
          await writeAndSettle(tester, 'Ask @tes');
          await press(tester, LogicalKeyboardKey.enter);

          await ctrlEnter(tester);
          await tester.pump();

          expect(backend.sent, [
            (MentionsPage.designPages.id, 'Ask @tester (chat 94) '),
          ]);
        },
      );
    },
  );

  testWidgets('Given reduced motion and Design pages open, '
      'when @ is written in its composer, '
      'then a frame later the list is whole.', (tester) async {
    setReducedMotion(tester);
    await showDesignPages(tester, MentionsPage.backend());

    await writeInComposer(tester, '@');
    await tester.pump();
    await tester.pump();

    expect(listGrown(tester), 1.0);
  });

  testWidgets(
    "Given Search's reviewer open, a member of Search's team, "
    'when @ is written in its composer, '
    "then its team is its coordinator, named Search by its chat's name, and its siblings, prototyper and implementer, before Every chat (L539).",
    (tester) async {
      await pumpApp(tester, backend: FakeBackend(chats: TeamState.atRest));
      await showChat(tester, TeamState.reviewer.id);

      await writeAndSettle(tester, '@');

      expect(namesListed(tester).take(4), [
        'Search',
        'prototyper',
        'implementer',
        'Retry fix',
      ]);
    },
  );

  testWidgets("Given Search open while its prototyper's chat has ended, "
      'when @ is written in its composer, '
      'then its team is its implementer and reviewer alone.', (tester) async {
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: [
          for (final chat in TeamState.atRest)
            chat.id == TeamState.prototyper.id
                ? Chat(
                    id: chat.id,
                    name: chat.name,
                    project: chat.project,
                    projectId: chat.projectId,
                    palette: chat.palette,
                    folder: chat.folder,
                    seed: chat.seed,
                    latest: chat.latest,
                    latestAt: chat.latestAt,
                    coordinator: chat.coordinator,
                    memberName: chat.memberName,
                    hadTerminal: true,
                  )
                : chat,
        ],
      ),
    );
    await showChat(tester, TeamState.search.id);

    await writeAndSettle(tester, '@');

    expect(namesListed(tester).take(3), [
      'implementer',
      'reviewer',
      'Retry fix',
    ]);
  });

  testWidgets(
    'Given P8 in the side panel, '
    'when @ is written in the field at its foot and Enter pressed, '
    "then the field draws the list's first agent's chip, as every box has the list (A70).",
    (tester) async {
      await showDecision(tester, DecisionsPage.backend(), DecisionsPage.p8.id);

      await writeInDecision(tester, '@');
      await settle(tester);
      final first = namesListed(tester).first;
      await press(tester, LogicalKeyboardKey.enter);

      expect(chipNamed(first, where: decisionWords), findsOneWidget);
    },
  );

  testWidgets(
    "Given Search open, its team prototyper, implementer and reviewer, and Design pages' P8 in its side panel, "
    "when @ is written in the field at P8's foot, "
    "then the list's first are Design pages, by its chat's name, and its team, whose coordinator P8's words go to (L372; L539).",
    (tester) async {
      final backend = FakeBackend(
        chats: [
          ...MentionsPage.chats.where((chat) => chat.id != TeamState.search.id),
          ...TeamState.atRest.where(
            (chat) =>
                chat.id == TeamState.search.id ||
                chat.coordinator == TeamState.search.id,
          ),
        ],
        decisions: [DecisionsPage.p8],
        decisionViews: {DecisionsPage.p8.id: DecisionsPage.p8View},
      );
      await pumpApp(tester, backend: backend);
      await showChat(tester, TeamState.search.id);
      await readDecisions(tester);
      openDecision(tester, DecisionsPage.p8.id);
      await settle(tester);

      await writeInDecision(tester, '@');
      await settle(tester);

      expect(namesListed(tester).take(4), [
        'Design pages',
        'app-implementer',
        'app-reviewer',
        'light-implementer',
      ]);
    },
  );

  testWidgets(
    'Given P8 in the side panel and Retry fix written out on the clipboard, @Retry fix (chat 1), '
    "when it is pasted with Ctrl+V in the field at P8's foot, "
    "then the field draws Retry fix's chip, as the chat's composer does.",
    (tester) async {
      await showDecision(tester, DecisionsPage.backend(), DecisionsPage.p8.id);
      await tester.showKeyboard(decisionWords);
      fakeClipboard(tester).text = '@Retry fix (chat 1)';

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyV);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await settle(tester);

      expect(chipNamed('Retry fix', where: decisionWords), findsOneWidget);
    },
  );

  testWidgets(
    'Given Design pages open and an input method composing app-r after an @ in its composer, '
    'when Enter ends the word it composes, '
    'then the composer holds what it composed, as it was.',
    (tester) async {
      await showDesignPages(tester, MentionsPage.backend());
      await tester.showKeyboard(composerField);
      const composed = TextEditingValue(
        text: '@app-r',
        selection: TextSelection.collapsed(offset: 6),
        composing: TextRange(start: 1, end: 6),
      );
      tester.testTextInput.updateEditingValue(composed);
      await settle(tester);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();

      expect(
        tester.widget<EditableText>(composerField).controller.value,
        composed,
      );
    },
  );

  testWidgets(
    "Given Search open and Design pages' saved words ending in @app-r, "
    "when Ctrl is held and the pointer rests on Design pages' row, "
    "then its preview's composer shows no list to click.",
    (tester) async {
      final backend = MentionsPage.backend();
      backend.writeDraftElsewhere(MentionsPage.designPages.id, '@app-r');
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(
        location: tester.getCenter(rowOf(ChatState.search.id)),
      );
      addTearDown(mouse.removePointer);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await previewOf(tester, mouse, MentionsPage.designPages.id);

      expect(mentionList.hitTestable(), findsNothing);
    },
  );

  testWidgets('Given Design pages open with the list showing for Ask @app-r, '
      "when Search opens and app-reviewer's row is clicked before the next frame, "
      "then Design pages' saved words stay Ask @app-r.", (tester) async {
    final backend = MentionsPage.backend();
    await showDesignPages(tester, backend);
    await writeAndSettle(tester, 'Ask @app-r');
    final row = find.descendant(
      of: mentionList,
      matching: find.text('app-reviewer'),
    );

    openChat(tester, ChatState.search.id);
    await tester.tap(row, warnIfMissed: false);
    await settle(tester);
    await tester.pump(draftPause);
    await deliver(tester);

    expect(backend.draftOf(MentionsPage.designPages.id)?.text, 'Ask @app-r');
  });

  testWidgets(
    'Given reduced motion and Design pages open with the list showing for Ask @app-r, '
    'when Escape is pressed, '
    'then a frame later the list is gone, the words are as written and nothing moves.',
    (tester) async {
      setReducedMotion(tester);
      await showDesignPages(tester, MentionsPage.backend());
      await writeAndSettle(tester, 'Ask @app-r');

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();

      expect(
        (
          lists: mentionList.evaluate().length,
          words: fieldHolds(tester),
          moving: moving(tester),
          error: tester.takeException(),
        ),
        (lists: 0, words: 'Ask @app-r', moving: false, error: null),
      );
    },
  );

  testWidgets(
    'Given Design pages open on the phone, and Brief titled Implement responsive settings navigation and keyboard accessibility, '
    'when @Implement is written in its composer and Enter pressed, '
    "then Brief's chip stands in the field, cut to fit it.",
    (tester) async {
      setPhoneDrawingSize(tester);
      const title =
          'Implement responsive settings navigation and keyboard accessibility';
      await showDesignPages(
        tester,
        FakeBackend(
          chats: [
            MentionsPage.designPages,
            MentionsPage.brief.copyWith(name: title),
          ],
        ),
      );
      await writeAndSettle(tester, '@Implement');

      await press(tester, LogicalKeyboardKey.enter);

      expect(
        (
          chips: chipNamed(title, where: composerField).evaluate().length,
          error: tester.takeException(),
        ),
        (chips: 1, error: null),
      );
    },
  );

  testWidgets(
    "Given Design pages' P8 open from its project's Decisions on the phone, with no chat open, "
    "when you swipe to A and write @ in its field, "
    "then the list's first are Design pages, by its chat's name, and its team, whose coordinator the answer goes to (L372; L539).",
    (tester) async {
      await showHome(
        tester,
        FakeBackend(
          chats: [MentionsPage.designPages, ...MentionsPage.members],
          decisions: [DecisionsPage.p8],
          decisionViews: {
            DecisionsPage.p8.id: DecisionsPage.p8View.copyWith(captures: []),
          },
        ),
      );
      await tapAndSettle(tester, viewLink('Projects'));
      await tapAndSettle(tester, projectView('Decisions'));
      await tapAndSettle(tester, find.text('P8'));

      await swipeToOption(tester, pages: 1);
      await tester.enterText(decisionField, '@');
      await settle(tester);

      expect(namesListed(tester).take(4), [
        'Design pages',
        'app-implementer',
        'app-reviewer',
        'light-implementer',
      ]);
    },
  );

  group(
    'Given the decisions page beside Design pages, its team app-implementer, app-reviewer and light-implementer,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PagesPage.backend(
          chats: [MentionsPage.designPages, ...MentionsPage.members],
        ),
      );

      testWidgets(
        'when a note is written on its rule given the window and @ written in its box, '
        "then the list shows Design pages first, by its chat's name, then its team, under This chat's team (L372; L539).",
        (tester) async {
          final web = webWith();
          await startWithPage(tester, backend, web);
          await openPageExpanded(tester);
          await noteTheRule(tester, web);

          await tester.enterText(pageWords, '@');
          await settle(tester);

          expect(linesListed(tester).take(13), [
            "THIS CHAT'S TEAM",
            'Design pages',
            'kestrel · coordinator',
            'Idle',
            'app-implementer',
            'member · Opus · max',
            'Idle',
            'app-reviewer',
            'member · Astra · xhigh',
            'Idle',
            'light-implementer',
            'member · Opus · high',
            'Idle',
          ]);
        },
      );

      testWidgets(
        "when @ is written in Design pages' own composer beside it, "
        'then the list shows its team alone, leaving out Design pages, which the composer writes to.',
        (tester) async {
          await startWithPage(tester, backend, webWith());
          await openPageIn(tester);

          await writeAndSettle(tester, '@');

          expect(namesListed(tester), [
            'app-implementer',
            'app-reviewer',
            'light-implementer',
          ]);
        },
      );
    },
  );

  testWidgets(
    'Given the decisions page beside Design pages, a chat in no team, '
    'when a note is written on its rule given the window and @ written in its box, '
    'then the list shows Design pages alone under This chat, before Every chat (L372).',
    (tester) async {
      final web = webWith();
      await startWithPage(tester, PagesPage.backend(), web);
      await openPageExpanded(tester);
      await noteTheRule(tester, web);

      await tester.enterText(pageWords, '@');
      await settle(tester);

      expect(linesListed(tester).take(5), [
        'THIS CHAT',
        'Design pages',
        'kestrel',
        'Idle',
        'EVERY CHAT',
      ]);
    },
  );

  group('Given Design pages open on the phone,', () {
    testWidgets('when @app-r is written in its composer, '
        'then the list stands over the composer, as wide as it.', (
      tester,
    ) async {
      setPhoneDrawingSize(tester);
      await showDesignPages(tester, MentionsPage.backend());

      await writeAndSettle(tester, 'Ask @app-r');

      final list = tester.getRect(mentionList);
      final box = tester.getRect(find.byType(MessageBox));
      expect(
        (over: list.bottom < box.top, left: list.left, width: list.width),
        (over: true, left: box.left, width: box.width),
      );
    });

    testWidgets(
      "when @app-r is written in its composer and app-reviewer's row tapped, "
      "then the composer draws app-reviewer's chip.",
      (tester) async {
        setPhoneDrawingSize(tester);
        await showDesignPages(tester, MentionsPage.backend());
        await writeAndSettle(tester, 'Ask @app-r');

        await tester.tap(
          find.descendant(of: mentionList, matching: find.text('app-reviewer')),
        );
        await settle(tester);

        expect(chipNamed('app-reviewer', where: composerField), findsOneWidget);
      },
    );
  });

  testWidgets(
    'Given Design pages open on the desktop, its team app-implementer, app-reviewer and light-implementer, '
    'when you type @ in its composer, '
    "then the selected app-implementer takes the list's corners less how far in from the list's edge it stands.",
    (tester) async {
      await showDesignPages(tester, MentionsPage.backend());

      await writeAndSettle(tester, '@');

      final selected = find.descendant(
        of: mentionList,
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Semantics &&
              widget.properties.label == 'app-implementer' &&
              widget.properties.selected == true,
        ),
      );
      final (:corner, :inset) = cornerIn(
        tester,
        find
            .descendant(of: selected, matching: find.byType(DecoratedBox))
            .first,
        find
            .descendant(
              of: mentionList,
              matching: find.byWidgetPredicate(
                (widget) =>
                    widget is DecoratedBox &&
                    widget.decoration is BoxDecoration &&
                    (widget.decoration as BoxDecoration).borderRadius ==
                        BorderRadius.circular(Radii.float),
              ),
            )
            .first,
      );
      expect(corner, Radii.inside(Radii.float, inset));
    },
  );
}
