import 'dart:async';
import 'dart:math' as math;

import 'package:clock/clock.dart';
import 'package:ruddr_flutter/src/app.dart';
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/phone/home.dart';
import 'package:ruddr_flutter/src/phone/phone_page.dart' show PhonePage;
import 'package:ruddr_flutter/src/phone/phone_shell.dart' show PhonePlaceKey;
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/shell/composer.dart';
import 'package:ruddr_flutter/src/shell/new_chat.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/shell/time.dart';
import 'package:ruddr_flutter/src/shell/trail.dart' show PlaceKind;
import 'package:ruddr_flutter/src/theme/form_factor.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/theme/theme.dart';
import 'package:ruddr_flutter/src/widgets/wheel_glide.dart'
    show GlideScrollView;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/in_turn.dart' show turnsProvider;

import 'app.dart';

/// The size of the design pages' phone drawings (app.css's `.phone`): an
/// Android phone's screen.
const phoneDrawing = Size(412, 915);

/// The narrowest phone the app is drawn for, upright, as A425's acts are
/// tested at.
const narrowPhone = Size(360, 780);

/// The phone's drawing turned sideways (design page 8's round 2, side).
const phoneSideways = Size(915, 412);

/// The screens the phone's stack holds, Home first, each by its kind:
/// `Home`, `ChatScreen`, `PagesScreen`, `PageScreen`, `ProjectScreen`,
/// `DecisionScreen` and the rest, as Back would take them off one by one: not
/// the chats you left, which stay built where they stood, hidden
/// ([PhonePage.hidden]).
List<String> phoneStack(WidgetTester tester) => [
  for (final page
      in tester
          .widgetList<Navigator>(find.byType(Navigator))
          .firstWhere(
            (navigator) =>
                navigator.pages.any((page) => page.key == const ValueKey(Home)),
          )
          .pages)
    if (page is! PhonePage || !page.hidden)
      switch (page.key) {
        ValueKey<Type>(:final value) => '$value',
        PhonePlaceKey(:final kind) => switch (kind) {
          PlaceKind.agentScreen => 'EmergencyScreen',
          PlaceKind.view => 'ProjectScreen',
          PlaceKind.issue => 'IssueScreen',
          PlaceKind.file => 'FilesFileScreen',
          PlaceKind.pages => 'PagesScreen',
          PlaceKind.decisions => 'DecisionsScreen',
          PlaceKind.threads => 'ThreadsScreen',
          PlaceKind.find => 'FindScreen',
          PlaceKind.subagent || PlaceKind.command => 'RunScreen',
          PlaceKind.code => 'ChatCodeScreen',
          PlaceKind.page => 'PageScreen',
          PlaceKind.site => 'LivePageScreen',
          PlaceKind.newPage => 'NewPageAsked',
          PlaceKind.decision => 'DecisionScreen',
          PlaceKind.history => 'DecisionHistoryScreen',
          PlaceKind.version => 'DecisionVersionScreen',
          PlaceKind.review || PlaceKind.reviewAsked => 'ReviewScreen',
          // None of these is a screen with such a key.
          PlaceKind.home ||
          PlaceKind.chat ||
          PlaceKind.newChat ||
          PlaceKind.terminals ||
          PlaceKind.routines ||
          PlaceKind.routine ||
          PlaceKind.background => '$kind',
        },
        _ => 'ChatScreen',
      },
];

/// Sizes the test's window as the phone's drawing, at one pixel per point,
/// until the test ends.
void setPhoneDrawingSize(WidgetTester tester) =>
    setWindowSize(tester, phoneDrawing);

/// Sizes the test's window [size] logical px, at one pixel per point, until
/// the test ends.
void setWindowSize(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// The phone's largest text: Android 14's, 200 %.
const largestText = 2.0;

/// Android's Largest before 14, 130 %.
const largestBefore14 = 1.3;

/// Sets the phone's text to [scale] of its size until the test ends.
void setTextScale(WidgetTester tester, double scale) =>
    setTextScaleOfPhone(scale);

/// Sets the phone's text to [scale] of its size until the test ends, before
/// its tester comes, as a group's own set-up does.
void setTextScaleOfPhone(double scale) {
  final phone = TestWidgetsFlutterBinding.instance.platformDispatcher;
  phone.textScaleFactorTestValue = scale;
  addTearDown(phone.clearTextScaleFactorTestValue);
}

/// The phone's gesture bar at the screen's foot [height] logical px tall,
/// as Android tells it, until the test ends: the room the system's bars
/// take, and the room they leave the app, which the keyboard covers as it
/// rises (A178). The owner's phone has one 15 px tall.
void gestureBar(WidgetTester tester, double height) {
  final bottom = height * tester.view.devicePixelRatio;
  tester.view.viewPadding = FakeViewPadding(bottom: bottom);
  tester.view.padding = FakeViewPadding(bottom: bottom);
  addTearDown(tester.view.resetViewPadding);
  addTearDown(tester.view.resetPadding);
}

/// Sets the phone's keyboard [height] logical px tall, as Android tells it:
/// its inset, and the bars' room it covers taken out of the padding.
void _keyboard(WidgetTester tester, double height) {
  final ratio = tester.view.devicePixelRatio;
  final bar = tester.view.viewPadding.bottom;
  final padding = tester.view.padding;
  tester.view.viewInsets = FakeViewPadding(bottom: height * ratio);
  tester.view.padding = FakeViewPadding(
    left: padding.left,
    top: padding.top,
    right: padding.right,
    bottom: math.max(0, bar - height * ratio),
  );
}

/// Raises the phone's keyboard to [height] logical px in [steps] even steps,
/// a frame each, as Android's inset rises under the box that took the
/// focus (A178).
Future<void> raiseKeyboard(
  WidgetTester tester,
  double height, {
  int steps = 5,
}) async {
  for (var step = 1; step <= steps; step++) {
    _keyboard(tester, height * step / steps);
    await tester.pump();
  }
}

/// Sets the keyboard's inset [height] logical px tall, as iOS tells it,
/// the bars' room left as it is, and draws a frame: as its keyboard goes,
/// a height just under zero (L511).
Future<void> keyboardInsetAt(WidgetTester tester, double height) async {
  tester.view.viewInsets = FakeViewPadding(
    bottom: height * tester.view.devicePixelRatio,
  );
  addTearDown(tester.view.resetViewInsets);
  await tester.pump();
}

/// Lowers the phone's keyboard from [height] logical px to none in [steps]
/// even steps, a frame each, as Android's inset falls once the box lets the
/// focus go, calling [each] with the keyboard's height after each frame,
/// and waiting for it (A178).
Future<void> lowerKeyboard(
  WidgetTester tester,
  double height, {
  int steps = 5,
  FutureOr<void> Function(double keyboard)? each,
}) async {
  for (var step = steps - 1; step >= 0; step--) {
    final keyboard = height * step / steps;
    _keyboard(tester, keyboard);
    await tester.pump();
    await each?.call(keyboard);
  }
}

/// Starts [frame] as the app's frame, under the app's root as the app has
/// it, on [backend], telling the time by [clock], or by the page's when none
/// is given, and drawing new avatars from [seeds] when given, with what
/// else the test [overrides]. A chat in it opens whole in its first frame, as
/// in [pumpApp]'s ([turnsProvider]). The phone's own frame is the phone
/// team's: these tests hold the shared widgets in one that stands for it.
Future<void> pumpFrame(
  WidgetTester tester,
  Widget frame, {
  Backend? backend,
  Clock? clock,
  String Function()? seeds,
  List<Override> overrides = const [],
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        backendProvider.overrideWithValue(backend ?? FakeBackend()),
        turnsProvider.overrideWithValue(null),
        clockProvider.overrideWithValue(clock ?? drawingClock()),
        if (seeds != null) seedProvider.overrideWithValue(seeds),
        onPhoneProvider.overrideWithValue(startsOnPhone(tester)),
        ...overrides,
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeAnimationDuration: Duration.zero,
        builder: (context, child) => AppRoot(child: child!),
        home: frame,
      ),
    ),
  );
  // The backend's first list arrives after the first frame.
  await tester.pump();
}

/// The page's ground, as a frame lays its content on it, in the window's type
/// the app's root gives it.
class Ground extends StatelessWidget {
  const Ground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(color: Palette.of(context).page, child: child);
  }
}

/// The phone's list as its Home holds it (the shell page's phone, Home):
/// every chat, what waits on you riding on its row, from the top of the
/// screen; through Focus's lens with [focus] (needs-you/p2 E).
class PhoneList extends ConsumerWidget {
  const PhoneList({super.key, this.focus = false});

  final bool focus;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chats = ref.watch(chatsProvider).value ?? const <Chat>[];
    return Ground(
      child: GlideScrollView.slivers(
        // app.css's `.ph-list`.
        padding: const EdgeInsets.only(top: 4),
        slivers: [ChatList(chats: chats, focus: focus)],
      ),
    );
  }
}

/// [chat]'s thread over its composer, the whole screen's width, as the
/// phone's chat holds them under its app bar.
class PhoneChat extends ConsumerWidget {
  const PhoneChat({super.key, required this.chat});

  final ChatId chat;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chats = ref.watch(chatsProvider).value ?? const <Chat>[];
    final open = chats.where((chat) => chat.id == this.chat).firstOrNull;
    return Ground(
      child: open == null
          ? const SizedBox.expand()
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: ThreadView(chat: open.id)),
                Composer(
                  draft: open.id,
                  hint: 'Message ${open.name}…',
                  onSend: (text, images, chips) => ref
                      .read(backendProvider)
                      .send(open.id, text, images: images, chips: chips),
                ),
              ],
            ),
    );
  }
}
