import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/phone_shell.dart';
import 'package:ruddr_flutter/src/shell.dart';
import 'package:ruddr_flutter/src/shell/chat_avatar.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/shell/rail.dart';
import 'package:ruddr_flutter/src/theme/form_factor.dart';
import 'package:ruddr_flutter/src/theme/sizes.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/phone.dart';

/// Finds the avatar of the chat row whose first line reads [line].
Finder avatarOf(String line) => find.descendant(
  of: find.ancestor(of: find.text(line), matching: find.byType(ChatRow)),
  matching: find.byType(ChatAvatar),
);

void main() {
  testWidgets(
    'Given a phone frame with a widget that reads only the shared sizes, '
    'when the keyboard changes the height available to the frame, '
    'then that widget keeps its existing build.',
    (tester) async {
      setPhoneDrawingSize(tester);
      var builds = 0;
      await pumpFrame(
        tester,
        Builder(
          builder: (context) {
            builds++;
            final sizes = Sizes.of(context);
            return SizedBox(width: sizes.avatar);
          },
        ),
      );
      final before = builds;

      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pump();
      await tester.pumpAndSettle();

      expect(builds, before);
    },
  );

  testWidgets(
    'Given a phone frame with a widget that reads only the shared sizes, '
    'when the window grows but remains below the desktop boundary, '
    'then that widget keeps its existing build.',
    (tester) async {
      setPhoneDrawingSize(tester);
      var builds = 0;
      await pumpFrame(
        tester,
        Builder(
          builder: (context) {
            builds++;
            final sizes = Sizes.of(context);
            return SizedBox(width: sizes.avatar);
          },
        ),
      );
      final before = builds;

      tester.view.physicalSize = const Size(500, 915);
      await tester.pump();
      await tester.pumpAndSettle();

      expect(builds, before);
    },
  );

  testWidgets('Given a desktop window 599 px wide, '
      'when the app starts, '
      'then its window is the phone\'s.', (tester) async {
    setWindowSize(tester, const Size(599, 800));

    await pumpApp(
      tester,
      backend: FakeBackend(chats: ChatState.atRest),
      frame: FakeFrame(),
      onPhone: false,
    );

    expect(
      FormFactor.of(tester.element(find.byType(PhoneShell))),
      FormFactor.phone,
    );
  });

  testWidgets('Given a desktop window 600 px wide, '
      'when the app starts, '
      'then its window is the desktop\'s.', (tester) async {
    setWindowSize(tester, const Size(600, 800));

    await pumpApp(
      tester,
      backend: FakeBackend(chats: ChatState.atRest),
      frame: FakeFrame(),
      onPhone: false,
    );

    expect(
      FormFactor.of(tester.element(find.byType(Shell))),
      FormFactor.desktop,
    );
  });

  testWidgets('Given a desktop window 600 px wide and 479 px tall, '
      'when the app starts, '
      'then its window is the phone\'s.', (tester) async {
    setWindowSize(tester, const Size(600, 479));

    await pumpApp(
      tester,
      backend: FakeBackend(chats: ChatState.atRest),
      frame: FakeFrame(),
      onPhone: false,
    );

    expect(
      FormFactor.of(tester.element(find.byType(PhoneShell))),
      FormFactor.phone,
    );
  });

  testWidgets('Given a desktop window 600 px wide and 480 px tall, '
      'when the app starts, '
      'then its window is the desktop\'s.', (tester) async {
    setWindowSize(tester, const Size(600, 480));

    await pumpApp(
      tester,
      backend: FakeBackend(chats: ChatState.atRest),
      frame: FakeFrame(),
      onPhone: false,
    );

    expect(
      FormFactor.of(tester.element(find.byType(Shell))),
      FormFactor.desktop,
    );
  });

  testWidgets('Given a phone turned sideways, 915 by 412, '
      'when the app starts, '
      'then it draws the phone\'s frame, with no rail.', (tester) async {
    setWindowSize(tester, const Size(915, 412));

    await pumpApp(
      tester,
      backend: FakeBackend(chats: ChatState.atRest),
      onPhone: true,
    );

    expect(find.byType(PhoneShell), findsOneWidget);
    expect(find.byType(Rail), findsNothing);
  });

  testWidgets('Given a tablet, 1,280 by 800, '
      'when the app starts, '
      "then it draws the phone's frame, with no rail (A655).", (tester) async {
    setWindowSize(tester, const Size(1280, 800));

    await pumpApp(
      tester,
      backend: FakeBackend(chats: ChatState.atRest),
      onPhone: true,
    );

    expect(
      FormFactor.of(tester.element(find.byType(PhoneShell))),
      FormFactor.phone,
    );
    expect(find.byType(Rail), findsNothing);
  });

  testWidgets(
    'Given a window 1,280 by 800 on Android or an iPhone, '
    'when the app starts, '
    "then it draws the phone's frame, by what it runs on alone (A655).",
    (tester) async {
      setWindowSize(tester, const Size(1280, 800));

      await pumpApp(
        tester,
        backend: FakeBackend(chats: ChatState.atRest),
        asItsPlatform: true,
      );

      expect(
        (
          phone: find.byType(PhoneShell).evaluate().length,
          desktop: find.byType(Shell).evaluate().length,
        ),
        (phone: 1, desktop: 0),
      );
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );

  testWidgets('Given a window 1,280 by 800 on Windows, a Mac or Linux, '
      'when the app starts, '
      "then it draws the desktop's frame, by what it runs on alone (A655).", (
    tester,
  ) async {
    setWindowSize(tester, const Size(1280, 800));

    await pumpApp(
      tester,
      backend: FakeBackend(chats: ChatState.atRest),
      frame: FakeFrame(),
      asItsPlatform: true,
    );

    expect(
      (
        phone: find.byType(PhoneShell).evaluate().length,
        desktop: find.byType(Shell).evaluate().length,
      ),
      (phone: 0, desktop: 1),
    );
  }, variant: TargetPlatformVariant.desktop());

  testWidgets('Given a desktop window 915 by 412, '
      'when the app starts, '
      'then it draws the phone\'s frame, with no rail.', (tester) async {
    setWindowSize(tester, const Size(915, 412));

    await pumpApp(
      tester,
      backend: FakeBackend(chats: ChatState.atRest),
      frame: FakeFrame(),
      onPhone: false,
    );

    expect(find.byType(PhoneShell), findsOneWidget);
    expect(find.byType(Rail), findsNothing);
  });

  testWidgets('Given a desktop window 1,280 by 800, '
      'when the app starts, '
      'then it draws the desktop\'s frame, with its rail.', (tester) async {
    setWindowSize(tester, const Size(1280, 800));

    await pumpApp(
      tester,
      backend: FakeBackend(chats: ChatState.atRest),
      frame: FakeFrame(),
      onPhone: false,
    );

    expect(find.byType(Shell), findsOneWidget);
    expect(find.byType(Rail), findsOneWidget);
  });

  testWidgets('Given a window 600 px wide, '
      'when the app starts, '
      'then the rail\'s rows, 272 px wide, are the desktop\'s too.', (
    tester,
  ) async {
    setWindowSize(tester, const Size(600, 800));

    await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));

    final row = find.byType(ChatRow).first;
    expect(tester.getSize(row).width, lessThan(FormFactor.desktopFrom));
    expect(FormFactor.of(tester.element(row)), FormFactor.desktop);
  });

  testWidgets('Given the app in a window 600 px wide, '
      'when the window narrows to 599 px, '
      'then a chat row\'s avatar takes the phone\'s size.', (tester) async {
    setWindowSize(tester, const Size(600, 800));
    await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));

    tester.view.physicalSize = const Size(599, 800);
    await tester.pump();

    expect(
      tester.getSize(avatarOf('Search · Larch')),
      Size.square(Sizes.phone.avatar),
    );
  });

  testWidgets('Given the app in a window 599 px wide, '
      'when the window widens to 600 px, '
      'then a chat row\'s avatar is back to the desktop\'s size.', (
    tester,
  ) async {
    setWindowSize(tester, const Size(599, 800));
    await pumpApp(
      tester,
      backend: FakeBackend(chats: ChatState.atRest),
      onPhone: false,
    );

    tester.view.physicalSize = const Size(600, 800);
    await tester.pump();

    expect(
      tester.getSize(avatarOf('Search · Larch')),
      Size.square(Sizes.desktop.avatar),
    );
  });

  testWidgets('Given no app around it, in a window 412 px wide, '
      'when a widget asks its form factor, '
      'then it is the phone\'s, from the window\'s width.', (tester) async {
    setPhoneDrawingSize(tester);
    late FormFactor formFactor;

    await tester.pumpWidget(
      MediaQuery(
        data: MediaQueryData.fromView(tester.view),
        child: Builder(
          builder: (context) {
            formFactor = FormFactor.of(context);
            return const SizedBox();
          },
        ),
      ),
    );

    expect(formFactor, FormFactor.phone);
  });
}
