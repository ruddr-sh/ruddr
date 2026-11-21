import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/app.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/chat_area.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/shell/pages_state.dart';
import 'package:ruddr_flutter/src/shell/side_panel.dart';
import 'package:ruddr_flutter/src/shell/state_strip.dart';
import 'package:ruddr_flutter/src/shell/thread_state.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/shell/warm_chat.dart';
import 'package:ruddr_flutter/src/widgets/pending_dim.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/quiet_fixtures.dart';
import '../support/system.dart';

final _search = ChatState.search.id;
final _designPages = PagesPage.chat.id;
final _observacoes = ChatState.observacoes.id;

/// [chat]'s row in the rail.
Finder rowOf(ChatId chat) => find.byWidgetPredicate(
  (widget) => widget is ChatRow && widget.chat.id == chat,
);

/// [chat]'s thread, drawn in sight or out of it.
Finder threadOf(ChatId chat) => find.byWidgetPredicate(
  (widget) => widget is ThreadView && widget.chat.id == chat,
  skipOffstage: false,
);

/// [chat]'s thread, in sight.
Finder threadInSight(ChatId chat) => find.byWidgetPredicate(
  (widget) => widget is ThreadView && widget.chat.id == chat,
);

/// [chat]'s composer's field, in sight or out of it.
Finder fieldOf(ChatId chat) => find.descendant(
  of: find.byWidgetPredicate(
    (widget) => widget is ChatBody && widget.chat.id == chat,
    skipOffstage: false,
  ),
  matching: find.byType(EditableText),
  skipOffstage: false,
);

/// The side panel that holds [chat]'s page, in sight or out of it.
Finder panelOf(ChatId chat) => find.byWidgetPredicate(
  (widget) => widget is SidePanelView && widget.owner == (chat as Object?),
  skipOffstage: false,
);

/// The app's providers.
ProviderContainer appIn(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(RuddrApp)));

/// Starts the app on [backend], its pages on [web], in a window, with
/// Design pages open and its decisions page docked in its panel, then
/// opens Search with a click on its row, its composer taking the keys, by
/// the mouse it gives, which stays there.
Future<TestGesture> searchOverDesignPages(
  WidgetTester tester,
  FakeBackend backend,
  FakePageWeb web,
) async {
  await startWithPage(tester, backend, web, frame: FakeFrame());
  await openPageIn(tester);
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.addPointer(location: tester.getCenter(rowOf(_search)));
  addTearDown(mouse.removePointer);
  await mouse.down(tester.getCenter(rowOf(_search)));
  await mouse.up();
  await settle(tester);
  return mouse;
}

/// Pumps frames until [finder] finds something, failing once it hasn't in
/// a second of them.
Future<void> pumpUntil(WidgetTester tester, Finder finder) async {
  for (var frame = 0; frame < 60; frame++) {
    if (finder.evaluate().isNotEmpty) return;
    await tester.pump(const Duration(milliseconds: 16));
  }
  fail('$finder never came');
}

/// Rests [mouse] on [chat]'s row for [warmRest], and lets its thread be
/// drawn and what it loads land.
Future<void> restOn(WidgetTester tester, TestGesture mouse, ChatId chat) async {
  await mouse.moveTo(tester.getCenter(rowOf(chat)));
  await tester.pump(warmRest);
  await pumpUntil(tester, threadOf(chat));
  await letPageSettle(tester);
}

/// Rests [mouse] on [chat]'s row until its preview starts to show.
Future<void> previewStarts(
  WidgetTester tester,
  TestGesture mouse,
  ChatId chat,
) async {
  await mouse.moveTo(tester.getCenter(rowOf(chat)));
  await tester.pump(warmRest);
  await pumpUntil(tester, find.text('Preview'));
}

/// Rests [mouse] on [chat]'s row until its preview shows, and lets it come
/// in whole.
Future<void> previewOf(
  WidgetTester tester,
  TestGesture mouse,
  ChatId chat,
) async {
  await previewStarts(tester, mouse, chat);
  await settle(tester);
}

void main() {
  group(
    'Given Search open from its row, its composer taking the keys, and Design pages with its decisions page docked in its panel,',
    () {
      late FakeBackend backend;
      late FakePageWeb web;

      setUp(() {
        backend = PagesPage.backend();
        web = FakePageWeb();
      });

      testWidgets("when the pointer rests on Design pages' row, "
          "then Design pages' thread is drawn.", (tester) async {
        final mouse = await searchOverDesignPages(tester, backend, web);

        await restOn(tester, mouse, _designPages);

        expect(threadOf(_designPages), findsOneWidget);
      });

      testWidgets(
        "when the pointer rests on Design pages' row, "
        'then its decisions page shows in the web view it was left in, awake, loading nothing anew.',
        (tester) async {
          final mouse = await searchOverDesignPages(tester, backend, web);

          await restOn(tester, mouse, _designPages);

          expect(
            (
              views: web.surfaces.length,
              loads: web.shown.loads.length,
              paused: web.shown.paused,
            ),
            (views: 1, loads: 1, paused: false),
          );
        },
      );

      testWidgets(
        "when the pointer passes over Design pages' row on its way to Observações's, resting there, "
        "then Observações alone is warm, its thread drawn and Design pages' not.",
        (tester) async {
          final mouse = await searchOverDesignPages(tester, backend, web);

          await mouse.moveTo(tester.getCenter(rowOf(_designPages)));
          await tester.pump(warmRest ~/ 2);
          await restOn(tester, mouse, _observacoes);

          expect(
            (
              designPages: threadOf(_designPages).evaluate().length,
              observacoes: threadOf(_observacoes).evaluate().length,
            ),
            (designPages: 0, observacoes: 1),
          );
        },
      );

      testWidgets("when Design pages' row is pressed, "
          'then its thread is drawn in the next frame.', (tester) async {
        final mouse = await searchOverDesignPages(tester, backend, web);
        addTearDown(mouse.cancel);

        await mouse.moveTo(tester.getCenter(rowOf(_designPages)));
        await mouse.down(tester.getCenter(rowOf(_designPages)));
        await tester.pump();

        expect(threadOf(_designPages), findsOneWidget);
      });

      testWidgets(
        "when the pointer rests on Design pages' row and then on Observações's, "
        "then Observações alone is warm, its thread drawn and Design pages' not.",
        (tester) async {
          final mouse = await searchOverDesignPages(tester, backend, web);

          await restOn(tester, mouse, _designPages);
          await restOn(tester, mouse, _observacoes);

          expect(
            (
              designPages: threadOf(_designPages).evaluate().length,
              observacoes: threadOf(_observacoes).evaluate().length,
            ),
            (designPages: 0, observacoes: 1),
          );
        },
      );

      testWidgets(
        "when the pointer rests on Design pages' row and then leaves it, "
        "then its thread's reads are let go.",
        (tester) async {
          final mouse = await searchOverDesignPages(tester, backend, web);

          await restOn(tester, mouse, _designPages);
          await mouse.moveTo(tester.getCenter(find.byType(ChatArea)));
          await settle(tester);

          expect(
            appIn(tester).read(threadProvider(_designPages).exists),
            isFalse,
          );
        },
      );

      testWidgets(
        "when the pointer rests on Design pages' row and then leaves it, "
        "then its page's web view is kept as it was left, suspended.",
        (tester) async {
          final mouse = await searchOverDesignPages(tester, backend, web);

          await restOn(tester, mouse, _designPages);
          await mouse.moveTo(tester.getCenter(find.byType(ChatArea)));
          await settle(tester);

          expect(
            [
              for (final surface in web.surfaces)
                (disposed: surface.disposed, paused: surface.paused),
            ],
            [(disposed: false, paused: true)],
          );
        },
      );

      group(
        "when Ctrl is held and the pointer rests on Design pages' row until its preview shows and clicks it,",
        () {
          testWidgets(
            'then its page shows in the web view the rest loaded it in.',
            (tester) async {
              final mouse = await searchOverDesignPages(tester, backend, web);
              await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
              await previewOf(tester, mouse, _designPages);
              final warm = web.shown;

              await mouse.down(tester.getCenter(rowOf(_designPages)));
              await mouse.up();
              await settle(tester);

              expect(
                (same: identical(web.shown, warm), disposed: warm.disposed),
                (same: true, disposed: false),
              );
            },
          );

          testWidgets(
            'then its thread is the one drawn as the pointer rested.',
            (tester) async {
              final mouse = await searchOverDesignPages(tester, backend, web);
              await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
              await previewOf(tester, mouse, _designPages);
              final warm = tester.element(threadOf(_designPages));

              await mouse.down(tester.getCenter(rowOf(_designPages)));
              await mouse.up();
              await settle(tester);

              expect(tester.element(threadOf(_designPages)), same(warm));
            },
          );

          testWidgets("then its composer's field takes the keys.", (
            tester,
          ) async {
            final mouse = await searchOverDesignPages(tester, backend, web);
            await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
            await previewOf(tester, mouse, _designPages);

            await mouse.down(tester.getCenter(rowOf(_designPages)));
            await mouse.up();
            await settle(tester);

            expect(
              tester
                  .widget<EditableText>(fieldOf(_designPages))
                  .focusNode
                  .hasFocus,
              isTrue,
            );
          });

          testWidgets(
            'then nothing in the window fades in, its preview kept as it showed.',
            (tester) async {
              final mouse = await searchOverDesignPages(tester, backend, web);
              await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
              await previewOf(tester, mouse, _designPages);

              await mouse.down(tester.getCenter(rowOf(_designPages)));
              await mouse.up();
              await tester.pump();

              expect([
                for (final fade in tester.widgetList<FadeTransition>(
                  find.ancestor(
                    of: threadOf(_designPages),
                    matching: find.byType(FadeTransition),
                  ),
                ))
                  fade.opacity.value,
              ], everyElement(1.0));
            },
          );
        },
      );

      testWidgets("when the pointer rests on Design pages' row, "
          'then nothing tells where its page stands.', (tester) async {
        final mouse = await searchOverDesignPages(tester, backend, web);

        await restOn(tester, mouse, _designPages);

        expect(
          appIn(tester).read(pageSpotsProvider).here(PagesPage.id),
          isNull,
        );
      });

      testWidgets(
        "when Ctrl is held and the pointer rests on Design pages' row until its preview shows, "
        "then Search's composer's field keeps the keys.",
        (tester) async {
          final mouse = await searchOverDesignPages(tester, backend, web);

          await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
          await previewOf(tester, mouse, _designPages);

          expect(
            tester.widget<EditableText>(fieldOf(_search)).focusNode.hasFocus,
            isTrue,
          );
        },
      );

      testWidgets(
        "when Ctrl is held and the pointer rests on Design pages' row until its preview shows, "
        'then Preview stands by its name.',
        (tester) async {
          final mouse = await searchOverDesignPages(tester, backend, web);

          await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
          await previewOf(tester, mouse, _designPages);

          expect(
            find.descendant(
              of: find.byType(WindowBody),
              matching: find.text('Preview'),
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        "when Ctrl is held and the pointer rests on Design pages' row until its preview shows, "
        "then the rail's other rows dim, but its and Search's.",
        (tester) async {
          final mouse = await searchOverDesignPages(tester, backend, web);

          await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
          await previewOf(tester, mouse, _designPages);

          bool dims(ChatId chat) => tester
              .widget<PendingDim>(
                find.descendant(
                  of: rowOf(chat),
                  matching: find.byType(PendingDim),
                ),
              )
              .on;
          expect(
            (
              search: dims(_search),
              designPages: dims(_designPages),
              observacoes: dims(_observacoes),
            ),
            (search: false, designPages: false, observacoes: true),
          );
        },
      );

      testWidgets(
        "when Ctrl is held and the pointer rests on Design pages' row until its preview shows and then leaves the row, into the preview, "
        "then by motion.md's limit Search shows whole again, the preview gone.",
        (tester) async {
          final mouse = await searchOverDesignPages(tester, backend, web);
          await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
          await previewOf(tester, mouse, _designPages);

          await mouse.moveTo(tester.getCenter(find.byType(ChatArea)));
          // The frame its leaving starts in, from which it has its time.
          await tester.pump();
          final moved = await settle(tester);

          expect(
            (
              inTime: moved <= motionLimit,
              search: opacityOf(tester, threadOf(_search)),
              preview: find.text('Preview').evaluate().length,
              thread: threadOf(_designPages).evaluate().length,
            ),
            (inTime: true, search: 1.0, preview: 0, thread: 0),
          );
        },
      );

      testWidgets(
        "when Ctrl is held and the pointer rests on Design pages' row until its preview shows and then leaves the row, into the preview, "
        "then halfway out its view and Search's both show, each in part.",
        (tester) async {
          final mouse = await searchOverDesignPages(tester, backend, web);
          await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
          await previewOf(tester, mouse, _designPages);

          await mouse.moveTo(tester.getCenter(find.byType(ChatArea)));
          // The frame its leaving starts in, then halfway through it.
          await tester.pump();
          await tester.pump(midMotion);

          expect([
            opacityOf(tester, threadOf(_designPages)),
            opacityOf(tester, threadOf(_search)),
          ], everyElement(inExclusiveRange(0, 1)));
        },
      );

      testWidgets(
        "when Ctrl is held and the pointer rests on Design pages' row and its preview starts to show, "
        "then halfway in its view and Search's both show, each in part.",
        (tester) async {
          final mouse = await searchOverDesignPages(tester, backend, web);

          await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
          await previewStarts(tester, mouse, _designPages);
          await tester.pump(midMotion);

          double opacityAbove(Finder thread) => [
            for (final fade in tester.widgetList<FadeTransition>(
              find.ancestor(of: thread, matching: find.byType(FadeTransition)),
            ))
              fade.opacity.value,
          ].reduce((a, b) => a * b);
          expect([
            opacityAbove(threadOf(_designPages)),
            opacityAbove(threadOf(_search)),
          ], everyElement(inExclusiveRange(0, 1)));
        },
      );

      testWidgets(
        "when Ctrl is held and the pointer rests on Design pages' row and its preview starts to show, "
        "then by motion.md's limit its view and its docked panel stand whole in Search's place.",
        (tester) async {
          final mouse = await searchOverDesignPages(tester, backend, web);
          final end = tester.getTopRight(find.byType(WindowBody)).dx;

          await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
          await previewStarts(tester, mouse, _designPages);
          final moved = await settle(tester);

          final docked = end - tester.getRect(panelOf(_designPages)).width;
          final panelAt = tester.getTopLeft(panelOf(_designPages)).dx;
          expect(
            (
              inTime: moved <= motionLimit,
              view: opacityOf(tester, threadOf(_designPages)),
              search: opacityOf(tester, threadOf(_search)),
              panelDocked: (panelAt - docked).abs() < .01,
            ),
            (inTime: true, view: 1.0, search: 0.0, panelDocked: true),
          );
        },
      );

      testWidgets(
        "when Ctrl is held and the pointer rests on Design pages' row until its preview shows, "
        'then the server hears nothing of its page seen.',
        (tester) async {
          final mouse = await searchOverDesignPages(tester, backend, web);
          backend
            ..agentPages = [PagesPage.page.copyWith(replyUnseen: true)]
            ..pagesSeen.clear();
          await tester.pump();

          await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
          await previewOf(tester, mouse, _designPages);

          expect(backend.pagesSeen, isEmpty);
        },
      );

      testWidgets(
        "when Ctrl is held and the pointer rests on Design pages' row and its preview starts to show, "
        "then halfway in its panel stands part of the way in from the window's end.",
        (tester) async {
          final mouse = await searchOverDesignPages(tester, backend, web);
          final end = tester.getTopRight(find.byType(WindowBody)).dx;

          await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
          await previewStarts(tester, mouse, _designPages);
          final docked = end - tester.getRect(panelOf(_designPages)).width;
          await tester.pump(midMotion);

          expect(
            tester.getTopLeft(panelOf(_designPages)).dx,
            inExclusiveRange(docked, end),
          );
        },
      );

      testWidgets(
        "when the system turns animations off, Ctrl is held and the pointer rests on Design pages' row until its preview starts to show, a frame passing before it is clicked, "
        'then its panel stood in that frame where it stands once open.',
        (tester) async {
          setReducedMotion(tester);
          final mouse = await searchOverDesignPages(tester, backend, web);

          await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
          await previewStarts(tester, mouse, _designPages);
          await tester.pump();
          final atOnce = tester.getRect(panelOf(_designPages));
          await mouse.down(tester.getCenter(rowOf(_designPages)));
          await mouse.up();
          await settle(tester);

          expect(atOnce, tester.getRect(panelOf(_designPages)));
        },
      );

      testWidgets(
        "when the pointer rests on Design pages' row, Ctrl not held, "
        "then its thread is drawn out of sight, Search's view staying whole.",
        (tester) async {
          final mouse = await searchOverDesignPages(tester, backend, web);

          await restOn(tester, mouse, _designPages);
          await settle(tester);

          expect(
            (
              warm: threadOf(_designPages).evaluate().length,
              preview: find.text('Preview').evaluate().length,
              search: opacityOf(tester, threadOf(_search)),
            ),
            (warm: 1, preview: 0, search: 1.0),
          );
        },
      );

      testWidgets(
        "when the pointer rests on Design pages' row and Ctrl is then pressed, "
        "then its preview stands whole in Search's place.",
        (tester) async {
          final mouse = await searchOverDesignPages(tester, backend, web);
          await restOn(tester, mouse, _designPages);
          await settle(tester);

          await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
          await settle(tester);

          expect(
            (
              preview: find.text('Preview').evaluate().length,
              view: opacityOf(tester, threadOf(_designPages)),
              search: opacityOf(tester, threadOf(_search)),
            ),
            (preview: 1, view: 1.0, search: 0.0),
          );
        },
      );

      testWidgets(
        "when Ctrl is held and the pointer rests on Design pages' row, "
        "then its preview stands whole in Search's place.",
        (tester) async {
          final mouse = await searchOverDesignPages(tester, backend, web);

          await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
          await restOn(tester, mouse, _designPages);
          await settle(tester);

          expect(
            (
              preview: find.text('Preview').evaluate().length,
              view: opacityOf(tester, threadOf(_designPages)),
              search: opacityOf(tester, threadOf(_search)),
            ),
            (preview: 1, view: 1.0, search: 0.0),
          );
        },
      );

      testWidgets(
        "when Ctrl is held and the pointer rests on Design pages' row until its preview shows, and Ctrl is let go, "
        "then Search shows whole again, the preview gone.",
        (tester) async {
          final mouse = await searchOverDesignPages(tester, backend, web);
          await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
          await previewOf(tester, mouse, _designPages);

          await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
          await settle(tester);

          expect(
            (
              search: opacityOf(tester, threadOf(_search)),
              preview: find.text('Preview').evaluate().length,
            ),
            (search: 1.0, preview: 0),
          );
        },
      );

      testWidgets(
        "when Ctrl is held and the pointer rests on Design pages' row until its preview shows, then stands between its row and the next, "
        "then Design pages' preview stays whole in Search's place.",
        (tester) async {
          final mouse = await searchOverDesignPages(tester, backend, web);
          await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
          await previewOf(tester, mouse, _designPages);
          final row = tester.getRect(rowOf(_designPages));

          await mouse.moveTo(Offset(row.center.dx, row.bottom + 1));
          await settle(tester);

          expect(
            (
              preview: find.text('Preview').evaluate().length,
              view: opacityOf(tester, threadOf(_designPages)),
              search: opacityOf(tester, threadOf(_search)),
            ),
            (preview: 1, view: 1.0, search: 0.0),
          );
        },
      );

      group(
        "when Ctrl is held, the pointer rests on Design pages' row until its preview shows, then on Observações's while its thread is still read,",
        () {
          /// Rests [mouse] on Observações's row, Ctrl held, from Design
          /// pages' preview, for [warmRest] and a few frames after, its
          /// thread still read until what it returns completes, which the
          /// test's own clock runs.
          Future<Completer<void>> onObservacoes(
            WidgetTester tester,
            TestGesture mouse,
          ) async {
            final read = Completer<void>();
            backend.threadReadsWait[_observacoes] = read.future;
            await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
            await previewOf(tester, mouse, _designPages);
            await mouse.moveTo(tester.getCenter(rowOf(_observacoes)));
            await tester.pump(warmRest);
            await settle(tester);
            return read;
          }

          testWidgets(
            "then Design pages' preview stays whole in Search's place.",
            (tester) async {
              final mouse = await searchOverDesignPages(tester, backend, web);

              await onObservacoes(tester, mouse);

              expect(
                (
                  preview: find.text('Preview').evaluate().length,
                  view: opacityOf(tester, threadOf(_designPages)),
                  search: opacityOf(tester, threadOf(_search)),
                ),
                (preview: 1, view: 1.0, search: 0.0),
              );
            },
          );

          testWidgets(
            "and its thread is then read, "
            "then halfway through Design pages' preview and Observações's both show, each in part.",
            (tester) async {
              final mouse = await searchOverDesignPages(tester, backend, web);
              final read = await onObservacoes(tester, mouse);

              read.complete();
              await pumpUntil(tester, threadInSight(_observacoes));
              await tester.pump(midMotion);

              expect([
                opacityOf(tester, threadOf(_designPages)),
                opacityOf(tester, threadOf(_observacoes)),
              ], everyElement(inExclusiveRange(0, 1)));
            },
          );

          testWidgets(
            "and its thread is then read, "
            "then by motion.md's limit Observações's preview stands whole in Search's place, Search showing at no frame on the way.",
            (tester) async {
              final mouse = await searchOverDesignPages(tester, backend, web);
              final read = await onObservacoes(tester, mouse);

              read.complete();
              // Search's view at each frame, as Observações's comes in sight
              // and then for as long as anything moves.
              final search = <double>[];
              Future<void> frame() async {
                await tester.pump(const Duration(milliseconds: 16));
                search.add(opacityOf(tester, threadOf(_search)));
              }

              for (
                var frames = 0;
                frames < 60 && threadInSight(_observacoes).evaluate().isEmpty;
                frames++
              ) {
                await frame();
              }
              var moved = Duration.zero;
              while (moving(tester) && moved < const Duration(seconds: 10)) {
                await frame();
                moved += const Duration(milliseconds: 16);
              }
              await settle(tester);

              expect(
                (
                  inTime: moved <= motionLimit,
                  view: opacityOf(tester, threadOf(_observacoes)),
                  designPages: threadOf(_designPages).evaluate().length,
                  searchShown: search.any((opacity) => opacity > 0),
                ),
                (inTime: true, view: 1.0, designPages: 0, searchShown: false),
              );
            },
          );
        },
      );
    },
  );

  group(
    'Given Search open from its row, its state open under its header, and Design pages with its decisions page docked in its panel,',
    () {
      testWidgets(
        "when Ctrl is held and the pointer rests on Design pages' row until its preview shows and Escape is pressed, "
        "then Search's state closes, the preview gone.",
        (tester) async {
          final backend = PagesPage.backend();
          final mouse = await searchOverDesignPages(
            tester,
            backend,
            FakePageWeb(),
          );
          backend.tellState(_search, QuietPage.atRest);
          appIn(tester).read(openStateProvider.notifier).toggle(_search);
          await settle(tester);
          await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
          await previewOf(tester, mouse, _designPages);

          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await settle(tester);

          expect(
            (
              state: appIn(tester).read(openStateProvider),
              preview: find.text('Preview').evaluate().length,
            ),
            (state: null, preview: 0),
          );
        },
      );
    },
  );

  group(
    "Given Search open from its row, and Design pages with its decisions page docked in its panel, its thread sixty turns of yours and their answers, more than its first page holds, no page of it saying the turn it begins in,",
    () {
      testWidgets(
        "when Ctrl is held and the pointer rests on Design pages' row, "
        'then its preview shows.',
        (tester) async {
          final from = DateTime(2026, 11, 6, 14);
          final backend = PagesPage.backend(
            lines: [
              for (var turn = 0; turn < 60; turn++) ...[
                YourMessage(
                  id: 'yours:$turn',
                  at: from.add(Duration(minutes: 2 * turn)),
                  text: 'Is step $turn of the margin done?',
                ),
                AgentMessage(
                  id: 'answer:$turn',
                  at: from.add(Duration(minutes: 2 * turn + 1)),
                  text:
                      'Step $turn is done.\n'
                      'Its line is drawn in every state.\n'
                      'The page shows it.',
                ),
              ],
            ],
          );
          final mouse = await searchOverDesignPages(
            tester,
            backend,
            FakePageWeb(),
          );

          await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
          await restOn(tester, mouse, _designPages);
          await settle(tester);

          expect(find.text('Preview'), findsOneWidget);
        },
      );
    },
  );

  group(
    "Given Design pages opened with its decisions page docked in its panel, and Projects in the rail after it, its project's Overview in the chat area,",
    () {
      testWidgets(
        "when Ctrl is held and the pointer rests on Design pages' row until its preview shows and clicks it, "
        'then its chat opens once, in the web view the rest loaded its page in.',
        (tester) async {
          final web = FakePageWeb();
          await startWithPage(
            tester,
            PagesPage.backend(),
            web,
            frame: FakeFrame(),
          );
          await openPageIn(tester);
          await tester.tap(find.text('Projects').first);
          await settle(tester);
          final mouse = await tester.createGesture(
            kind: PointerDeviceKind.mouse,
          );
          await mouse.addPointer(
            location: tester.getCenter(rowOf(_designPages)),
          );
          addTearDown(mouse.removePointer);
          await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
          await tester.pump(warmRest);
          await pumpUntil(tester, find.text('Preview'));
          await settle(tester);
          final rested = web.shown;
          final surfaces = web.surfaces.length;

          await mouse.down(tester.getCenter(rowOf(_designPages)));
          await mouse.up();
          await settle(tester);

          expect(
            (
              preview: find.text('Preview').evaluate().length,
              threads: threadOf(_designPages).evaluate().length,
              newWebViews: web.surfaces.length - surfaces,
              sameWebView: identical(web.shown, rested),
            ),
            (preview: 0, threads: 1, newWebViews: 0, sameWebView: true),
          );
        },
      );
    },
  );

  group(
    'Given the system turns animations off, and Search open from its row with Design pages, its decisions page docked in its panel, the two alone in the rail,',
    () {
      testWidgets(
        "when Ctrl is held and the pointer rests on Design pages' row until its preview shows and Design pages leaves the rail, the pointer where its row was, "
        'then Search shows whole again, the preview gone.',
        (tester) async {
          setReducedMotion(tester);
          final backend = PagesPage.backend();
          backend.chats = [
            for (final chat in backend.chats)
              if (chat.id == _search || chat.id == _designPages) chat,
          ];
          final mouse = await searchOverDesignPages(
            tester,
            backend,
            FakePageWeb(),
          );
          await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
          await previewOf(tester, mouse, _designPages);

          backend.chats = [
            for (final chat in backend.chats)
              if (chat.id != _designPages) chat,
          ];
          await settle(tester);

          expect(
            (
              search: opacityOf(tester, threadOf(_search)),
              preview: find.text('Preview').evaluate().length,
            ),
            (search: 1.0, preview: 0),
          );
        },
      );
    },
  );
}
