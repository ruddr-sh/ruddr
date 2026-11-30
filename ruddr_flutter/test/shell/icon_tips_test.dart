import 'package:flutter/material.dart' show Semantics, Size, Text, Tooltip;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/phone/chat_screen.dart' show ChatScreen;
import 'package:ruddr_flutter/src/shell/chat_area.dart';
import 'package:ruddr_flutter/src/shell/chat_threads.dart' show ThreadWhole;
import 'package:ruddr_flutter/src/shell/copy_button.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/find_field.dart';
import 'package:ruddr_flutter/src/shell/message_frame.dart' show MessageFrame;
import 'package:ruddr_flutter/src/shell/rail.dart' show PlusMenu;
import 'package:ruddr_flutter/src/shell/side_panel.dart' show SidePanelView;
import 'package:ruddr_flutter/src/widgets/buttons.dart' show IconButtonGhost;
import 'package:ruddr_flutter/src/widgets/glyph.dart' show Glyphs;
import 'package:ruddr_flutter/src/widgets/popover.dart' show MenuItem;

import '../support/app.dart';
import '../support/keys.dart';
import '../support/motion.dart';
import '../support/pages.dart';
import '../support/state_strip.dart' show letMotionEnd;
import '../support/thread_fixtures.dart';
import '../support/threads.dart';
import 'new_page_test.dart' show testing;
import 'window_keys_test.dart' show openDesignPages, openDrift, withAllDoors;

// Every icon tells what it does, and names its key (navigation.md, *Doors,
// menus and keys*, rules 1 and 5; doors/p1 A): each icon's tip as the
// pointer rests on it, and the keys beside a menu's items, on the desktop.

/// The tip [control] holds, its own.
Finder tipIn(Finder control) =>
    find.descendant(of: control, matching: find.byType(Tooltip)).first;

/// The menu's item [label], once its menu is open.
Finder menuItem(String label) => find.byWidgetPredicate(
  (widget) => widget is MenuItem && widget.label == label,
);

/// The key named beside the menu's item [label]; none when it names none.
String? keyBeside(WidgetTester tester, String label) {
  final named = find.descendant(
    of: menuItem(label),
    matching: find.textContaining(RegExp(r'^(Ctrl|Alt|Shift|F\d)')),
  );
  return named.evaluate().isEmpty ? null : tester.widget<Text>(named).data;
}

/// What [finder] finds in the open chat's area, its header and its
/// composer.
Finder inChat(Finder finder) =>
    find.descendant(of: find.byType(ChatArea), matching: finder);

/// What [finder] finds in the side panel.
Finder inPanel(Finder finder) =>
    find.descendant(of: find.byType(SidePanelView), matching: finder);

/// The icon [label] in the bar of the thread the panel shows whole.
Finder inThreadBar(String label) =>
    find.descendant(of: find.byType(ThreadWhole), matching: iconNamed(label));

/// [label], Copy or Reply in thread, beside the time of your question in
/// Design pages' chat.
Finder besideQuestion(String label) => find.descendant(
  of: find.ancestor(
    of: messageOf(Threaded.askContext.text),
    matching: find.byType(MessageFrame),
  ),
  matching: find.byWidgetPredicate(
    (widget) => widget is CopyButton && widget.label == label,
  ),
);

/// Opens Design pages' A context with no window whole in the panel.
Future<void> openContextWhole(WidgetTester tester) async {
  await tapThenSettle(tester, lineOf(Threaded.context));
  await tapThenSettle(tester, iconNamed('Open in the panel'));
}

void main() {
  group(
    'Given Design pages open on the desktop, with its page, decisions and threads,',
    () {
      testWidgets("when the pointer rests on the rail's +, "
          'then its tip says New, naming Ctrl+N.', (tester) async {
        await openDesignPages(tester, withAllDoors());
        final plus = find.descendant(
          of: find.byType(PlusMenu),
          matching: iconNamed('New'),
        );

        await restOn(tester, plus);

        expect(tipSays(plus, 'New', keys: 'Ctrl+N'), findsOneWidget);
      });

      testWidgets("when the rail's + is clicked, "
          'then its New chat names Ctrl+N beside it.', (tester) async {
        await openDesignPages(tester, withAllDoors());

        await tapThenSettle(
          tester,
          find.descendant(
            of: find.byType(PlusMenu),
            matching: iconNamed('New'),
          ),
        );

        expect(keyBeside(tester, 'New chat'), 'Ctrl+N');
      });

      testWidgets("when the pointer rests on the chat's ⋯, "
          'then its tip says More.', (tester) async {
        await openDesignPages(tester, withAllDoors());
        final more = inChat(iconNamed('More'));

        await restOn(tester, more);

        expect(tipSays(more, 'More'), findsOneWidget);
      });

      testWidgets("when the chat's ⋯ is clicked, "
          'then its Rename names F2 beside it.', (tester) async {
        await openDesignPages(tester, withAllDoors());

        await tapThenSettle(tester, inChat(iconNamed('More')));

        expect(keyBeside(tester, 'Rename'), 'F2');
      });

      testWidgets('when the pointer rests on its Pages door, '
          'then its tip says Pages, naming Ctrl+1.', (tester) async {
        await openDesignPages(tester, withAllDoors());
        final door = tipIn(doorTo(PanelKind.pages));

        await restOn(tester, door);

        expect(tipSays(door, 'Pages', keys: 'Ctrl+1'), findsOneWidget);
      });

      testWidgets('when the pointer rests on its Decisions door, '
          'then its tip says Decisions, naming Ctrl+2.', (tester) async {
        await openDesignPages(tester, withAllDoors());
        final door = tipIn(doorTo(PanelKind.decisions));

        await restOn(tester, door);

        expect(tipSays(door, 'Decisions', keys: 'Ctrl+2'), findsOneWidget);
      });

      testWidgets('when the pointer rests on its Threads door, '
          'then its tip says Threads, naming Ctrl+3.', (tester) async {
        await openDesignPages(tester, withAllDoors());
        final door = tipIn(doorTo(PanelKind.threads));

        await restOn(tester, door);

        expect(tipSays(door, 'Threads', keys: 'Ctrl+3'), findsOneWidget);
      });

      testWidgets("when the pointer rests on the composer's clip, "
          'then its tip says Attach an image.', (tester) async {
        await openDesignPages(tester, withAllDoors());
        final clip = inChat(iconNamed('Attach an image'));

        await restOn(tester, clip);

        expect(tipSays(clip, 'Attach an image'), findsOneWidget);
      });

      testWidgets(
        'when the pointer rests on your question in the chat and moves onto its Copy, '
        'then its tip says Copy.',
        (tester) async {
          await openDesignPages(tester, withAllDoors());
          final copy = besideQuestion('Copy');
          final mouse = await restOn(
            tester,
            messageOf(Threaded.askContext.text),
          );

          await mouse.moveTo(tester.getCenter(copy));
          await tester.pump();
          await tester.pump(motionLimit);

          expect(tipSays(copy, 'Copy'), findsOneWidget);
        },
      );

      testWidgets(
        'when the pointer rests on your question in the chat and moves onto its Reply in thread, '
        'then its tip says Reply in thread.',
        (tester) async {
          await openDesignPages(tester, withAllDoors());
          final reply = besideQuestion('Reply in thread');
          final mouse = await restOn(
            tester,
            messageOf(Threaded.askContext.text),
          );

          await mouse.moveTo(tester.getCenter(reply));
          await tester.pump();
          await tester.pump(motionLimit);

          expect(tipSays(reply, 'Reply in thread'), findsOneWidget);
        },
      );

      testWidgets(
        "when its Pages door is clicked and the pointer rests on the panel's Expand, "
        'then its tip says Expand.',
        (tester) async {
          await openDesignPages(tester, withAllDoors());
          await goThrough(tester, PanelKind.pages);
          final expand = inPanel(iconNamed('Expand'));

          await restOn(tester, expand);

          expect(tipSays(expand, 'Expand'), findsOneWidget);
        },
      );

      testWidgets(
        "when its Pages door is clicked and the pointer rests on the panel's ✕, "
        'then its tip says Close the panel.',
        (tester) async {
          await openDesignPages(tester, withAllDoors());
          await goThrough(tester, PanelKind.pages);
          final close = inPanel(iconNamed('Close the panel'));

          await restOn(tester, close);

          expect(tipSays(close, 'Close the panel'), findsOneWidget);
        },
      );

      testWidgets(
        'when its Pages door is clicked and the pointer rests on their Find, '
        'then its tip says Find, naming Ctrl+F.',
        (tester) async {
          await openDesignPages(tester, withAllDoors());
          await goThrough(tester, PanelKind.pages);
          final findRow = tipIn(inPanel(find.byType(FindField)));

          await restOn(tester, findRow);

          expect(tipSays(findRow, 'Find', keys: 'Ctrl+F'), findsOneWidget);
        },
      );

      testWidgets(
        "when A context with no window opens whole in the panel and the pointer rests on ✓ in its bar, "
        'then its tip says Resolve.',
        (tester) async {
          await openDesignPages(tester, withAllDoors());
          await openContextWhole(tester);

          await restOn(tester, inThreadBar('Resolve'));

          expect(tipSays(inThreadBar('Resolve'), 'Resolve'), findsOneWidget);
        },
      );

      testWidgets(
        "when A context with no window opens whole in the panel and the pointer rests on ‹ in its bar, "
        'then its tip says Back to Threads.',
        (tester) async {
          await openDesignPages(tester, withAllDoors());
          await openContextWhole(tester);

          await restOn(tester, inThreadBar('Back to Threads'));

          expect(
            tipSays(inThreadBar('Back to Threads'), 'Back to Threads'),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        "when A context with no window's line is clicked, "
        "then its card's Open in the panel draws the panel's glyph, the panel's Expand its own.",
        (tester) async {
          await openDesignPages(tester, withAllDoors());

          await tapThenSettle(tester, lineOf(Threaded.context));

          expect(
            (
              openInPanel: tester
                  .widget<IconButtonGhost>(iconNamed('Open in the panel'))
                  .glyph,
              expand: tester
                  .widget<IconButtonGhost>(inPanel(iconNamed('Expand')))
                  .glyph,
            ),
            (openInPanel: Glyphs.panel, expand: Glyphs.expand),
          );
        },
      );
    },
  );

  group("Given drift's page live in Design pages' panel on the desktop,", () {
    testWidgets(
      "when Flutter's testing docs open beside it and the pointer rests on + in its head, "
      'then its tip says New page, naming Ctrl+T.',
      (tester) async {
        await openDrift(tester);
        await openLink(tester, testing);
        final plus = inLiveHead(iconNamed('New page'));

        await restOn(tester, plus);

        expect(tipSays(plus, 'New page', keys: 'Ctrl+T'), findsOneWidget);
      },
    );

    testWidgets(
      "when Flutter's testing docs open beside it and the pointer rests on their tab and moves onto its ✕, "
      'then its tip says Close the page, naming Ctrl+W.',
      (tester) async {
        await openDrift(tester);
        await openLink(tester, testing);
        // The tab says its page alone to screen readers, its ✕ in it.
        final close = inLiveHead(
          find.byWidgetPredicate(
            (widget) =>
                widget is Semantics &&
                widget.properties.label == 'Close the page',
          ),
        );
        final mouse = await restOn(
          tester,
          inLiveHead(find.text('docs.flutter.dev')),
        );

        await mouse.moveTo(tester.getCenter(close));
        await tester.pump();
        await tester.pump(motionLimit);

        expect(
          tipSays(close, 'Close the page', keys: 'Ctrl+W'),
          findsOneWidget,
        );
      },
    );

    testWidgets('when the pointer rests on Back in its head, '
        'then its tip says Back, naming Alt+←.', (tester) async {
      await openDrift(tester);
      final back = inLiveHead(iconNamed('Back'));

      await restOn(tester, back);

      expect(tipSays(back, 'Back', keys: 'Alt+←'), findsOneWidget);
    });

    testWidgets('when the pointer rests on Reload in its head, '
        'then its tip says Reload, naming Ctrl+R.', (tester) async {
      await openDrift(tester);
      final reload = inLiveHead(iconNamed('Reload'));

      await restOn(tester, reload);

      expect(tipSays(reload, 'Reload', keys: 'Ctrl+R'), findsOneWidget);
    });

    testWidgets(
      'when ⋯ in its head is clicked, '
      'then its menu names Alt+→ beside Forward, Ctrl+L beside Address… and Ctrl+W beside Close the page.',
      (tester) async {
        await openDrift(tester);

        await tapThenSettle(tester, inLiveHead(iconNamed('More')));

        expect(
          {
            'Forward': keyBeside(tester, 'Forward'),
            'Address…': keyBeside(tester, 'Address…'),
            'Close the page': keyBeside(tester, 'Close the page'),
          },
          {
            'Forward': 'Alt+→',
            'Address…': 'Ctrl+L',
            'Close the page': 'Ctrl+W',
          },
        );
      },
    );
  });

  testWidgets(
    'Given Design pages open on the desktop, its window then made 900 wide and 440 tall, its chat shown as on the phone, '
    "when the pointer rests on the chat's ⋯ in its head, "
    'then its tip says More.',
    (tester) async {
      await openDesignPages(tester, withAllDoors());
      tester.view.physicalSize = const Size(900, 440);
      await tester.pump();
      await letMotionEnd(tester);
      final more = find.descendant(
        of: find.byType(ChatScreen),
        matching: iconNamed('More'),
      );

      await restOn(tester, more);

      expect(tipSays(more, 'More'), findsOneWidget);
    },
  );
}
