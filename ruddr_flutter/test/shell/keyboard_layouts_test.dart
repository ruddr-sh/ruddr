import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/go_to.dart';
import '../support/keys.dart';
import '../support/motion.dart';
import '../support/review_fixtures.dart';
import 'keys_sheet_test.dart' show keysSheet;
import 'live_terminal_test.dart' show openChatOf, screenView;
import 'mac_keys_test.dart' show mac;
import 'review_go_to_test.dart' show openInCode;

// The shortcuts of a sign on the keyboards people have (L636): Ctrl+`,
// Ctrl+Shift+` and Ctrl+/, ⌘/ on a Mac, whose signs each layout puts on a
// key of its own. Each key is told of as Flutter's engine tells of it on
// that system: on Windows by the number Windows gives it there, and with no
// character while Ctrl is held; on a Mac and Linux by what it types, with
// Shift, but a digit's always by its digit.

final windows = TargetPlatformVariant.only(TargetPlatform.windows);
final linux = TargetPlatformVariant.only(TargetPlatform.linux);

/// Retry fix, its agent in t7, with no terminal of yours.
FakeBackend retryFix() => FakeBackend(
  chats: FailedState.atRest(FailedState.blocked),
  threads: {ChatState.retryFix.id: FailedState.thread},
)..screens[ChatState.retryFix.id] = FailedState.screen;

/// Lets what a key opened, or started on the server, come to rest.
Future<void> letItOpen(WidgetTester tester) async {
  await deliver(tester);
  await settle(tester);
}

void main() {
  group('Given Retry fix open on Windows with a US keyboard,', () {
    late FakeBackend backend;

    setUp(() => backend = retryFix());

    testWidgets('when Ctrl+` is pressed, '
        'then its live terminal shows.', (tester) async {
      await openChatOf(tester, backend, ChatState.retryFix.id);

      await pressTold(
        tester,
        at: PhysicalKeyboardKey.backquote,
        logical: 0x60,
        ctrl: true,
      );
      await letItOpen(tester);

      expect(screenView, findsOneWidget);
    }, variant: windows);

    testWidgets('when Ctrl+Shift+` is pressed, '
        'then a terminal of yours starts.', (tester) async {
      await openChatOf(tester, backend, ChatState.retryFix.id);

      await pressTold(
        tester,
        at: PhysicalKeyboardKey.backquote,
        logical: 0x60,
        ctrl: true,
        shift: true,
      );
      await letItOpen(tester);

      expect(backend.chatTerminals, hasLength(1));
    }, variant: windows);

    testWidgets('when Ctrl+/ is pressed, '
        'then Keys\' sheet shows.', (tester) async {
      await openChatOf(tester, backend, ChatState.retryFix.id);

      await pressTold(
        tester,
        at: PhysicalKeyboardKey.slash,
        logical: 0x2f,
        ctrl: true,
      );
      await letItOpen(tester);

      expect(keysSheet, findsOneWidget);
    }, variant: windows);

    testWidgets('when Ctrl+Shift+/, which types ?, is pressed, '
        'then Keys\' sheet shows.', (tester) async {
      await openChatOf(tester, backend, ChatState.retryFix.id);

      await pressTold(
        tester,
        at: PhysicalKeyboardKey.slash,
        logical: 0x2f,
        ctrl: true,
        shift: true,
      );
      await letItOpen(tester);

      expect(keysSheet, findsOneWidget);
    }, variant: windows);
  });

  group('Given Retry fix open on Windows with a Brazilian keyboard,', () {
    late FakeBackend backend;

    setUp(() => backend = retryFix());

    testWidgets('when Ctrl+\', the key left of 1, is pressed, '
        'then its live terminal shows.', (tester) async {
      await openChatOf(tester, backend, ChatState.retryFix.id);

      await pressTold(
        tester,
        at: PhysicalKeyboardKey.backquote,
        logical: 0x60,
        ctrl: true,
      );
      await letItOpen(tester);

      expect(screenView, findsOneWidget);
    }, variant: windows);

    testWidgets('when Ctrl+Shift+\', the key left of 1, is pressed, '
        'then a terminal of yours starts.', (tester) async {
      await openChatOf(tester, backend, ChatState.retryFix.id);

      await pressTold(
        tester,
        at: PhysicalKeyboardKey.backquote,
        logical: 0x60,
        ctrl: true,
        shift: true,
      );
      await letItOpen(tester);

      expect(backend.chatTerminals, hasLength(1));
    }, variant: windows);

    testWidgets('when Ctrl+/, on the key beside the right Shift, is pressed, '
        'then Keys\' sheet shows.', (tester) async {
      await openChatOf(tester, backend, ChatState.retryFix.id);

      await pressTold(
        tester,
        at: PhysicalKeyboardKey.intlRo,
        logical: 0xe1,
        ctrl: true,
      );
      await letItOpen(tester);

      expect(keysSheet, findsOneWidget);
    }, variant: windows);

    testWidgets('when Ctrl+;, as on a keyboard with no / key, is pressed, '
        'then Keys\' sheet shows.', (tester) async {
      await openChatOf(tester, backend, ChatState.retryFix.id);

      await pressTold(
        tester,
        at: PhysicalKeyboardKey.slash,
        logical: 0x2f,
        ctrl: true,
      );
      await letItOpen(tester);

      expect(keysSheet, findsOneWidget);
    }, variant: windows);
  });

  group('Given Retry fix open on Windows with a German keyboard,', () {
    late FakeBackend backend;

    setUp(() => backend = retryFix());

    testWidgets('when Ctrl+^, the key left of 1, is pressed, '
        'then its live terminal shows.', (tester) async {
      await openChatOf(tester, backend, ChatState.retryFix.id);

      await pressTold(
        tester,
        at: PhysicalKeyboardKey.backquote,
        logical: 0x5c,
        ctrl: true,
      );
      await letItOpen(tester);

      expect(screenView, findsOneWidget);
    }, variant: windows);

    testWidgets('when Ctrl+Shift+^, the key left of 1, is pressed, '
        'then a terminal of yours starts.', (tester) async {
      await openChatOf(tester, backend, ChatState.retryFix.id);

      await pressTold(
        tester,
        at: PhysicalKeyboardKey.backquote,
        logical: 0x5c,
        ctrl: true,
        shift: true,
      );
      await letItOpen(tester);

      expect(backend.chatTerminals, hasLength(1));
    }, variant: windows);

    testWidgets('when Ctrl+Ö, which Windows gives `\'s number, is pressed, '
        'then its live terminal shows.', (tester) async {
      await openChatOf(tester, backend, ChatState.retryFix.id);

      await pressTold(
        tester,
        at: PhysicalKeyboardKey.semicolon,
        logical: 0x60,
        ctrl: true,
      );
      await letItOpen(tester);

      expect(screenView, findsOneWidget);
    }, variant: windows);

    testWidgets('when Ctrl+#, which Windows gives /\'s number, is pressed, '
        'then Keys\' sheet shows.', (tester) async {
      await openChatOf(tester, backend, ChatState.retryFix.id);

      await pressTold(
        tester,
        at: PhysicalKeyboardKey.backslash,
        logical: 0x2f,
        ctrl: true,
      );
      await letItOpen(tester);

      expect(keysSheet, findsOneWidget);
    }, variant: windows);
  });

  group('Given Retry fix open on Windows with a French keyboard,', () {
    late FakeBackend backend;

    setUp(() => backend = retryFix());

    testWidgets('when Ctrl+², the key left of 1, is pressed, '
        'then its live terminal shows.', (tester) async {
      await openChatOf(tester, backend, ChatState.retryFix.id);

      await pressTold(
        tester,
        at: PhysicalKeyboardKey.backquote,
        logical: 0x22,
        ctrl: true,
      );
      await letItOpen(tester);

      expect(screenView, findsOneWidget);
    }, variant: windows);

    testWidgets('when Ctrl+Shift+², the key left of 1, is pressed, '
        'then a terminal of yours starts.', (tester) async {
      await openChatOf(tester, backend, ChatState.retryFix.id);

      await pressTold(
        tester,
        at: PhysicalKeyboardKey.backquote,
        logical: 0x22,
        ctrl: true,
        shift: true,
      );
      await letItOpen(tester);

      expect(backend.chatTerminals, hasLength(1));
    }, variant: windows);

    testWidgets('when Ctrl+Ù, which Windows gives `\'s number, is pressed, '
        'then its live terminal shows.', (tester) async {
      await openChatOf(tester, backend, ChatState.retryFix.id);

      await pressTold(
        tester,
        at: PhysicalKeyboardKey.quote,
        logical: 0x60,
        ctrl: true,
      );
      await letItOpen(tester);

      expect(screenView, findsOneWidget);
    }, variant: windows);

    testWidgets('when Ctrl+Shift+:, which types /, is pressed, '
        'then Keys\' sheet shows.', (tester) async {
      await openChatOf(tester, backend, ChatState.retryFix.id);

      await pressTold(
        tester,
        at: PhysicalKeyboardKey.period,
        logical: 0x2f,
        ctrl: true,
        shift: true,
      );
      await letItOpen(tester);

      expect(keysSheet, findsOneWidget);
    }, variant: windows);
  });

  group('Given Retry fix open on a Mac with a US keyboard,', () {
    late FakeBackend backend;

    setUp(() => backend = retryFix());

    testWidgets('when ⌃` is pressed, '
        'then its live terminal shows.', (tester) async {
      await openChatOf(tester, backend, ChatState.retryFix.id);

      await pressTold(
        tester,
        at: PhysicalKeyboardKey.backquote,
        logical: 0x60,
        types: '`',
        ctrl: true,
      );
      await letItOpen(tester);

      expect(screenView, findsOneWidget);
    }, variant: mac);

    testWidgets('when ⌃⇧`, which types ~, is pressed, '
        'then a terminal of yours starts.', (tester) async {
      await openChatOf(tester, backend, ChatState.retryFix.id);

      await pressTold(
        tester,
        at: PhysicalKeyboardKey.backquote,
        logical: 0x7e,
        types: '~',
        ctrl: true,
        shift: true,
      );
      await letItOpen(tester);

      expect(backend.chatTerminals, hasLength(1));
    }, variant: mac);

    testWidgets('when ⌘/ is pressed, '
        'then Keys\' sheet shows.', (tester) async {
      await openChatOf(tester, backend, ChatState.retryFix.id);

      await pressTold(
        tester,
        at: PhysicalKeyboardKey.slash,
        logical: 0x2f,
        types: '/',
        command: true,
      );
      await letItOpen(tester);

      expect(keysSheet, findsOneWidget);
    }, variant: mac);
  });

  group('Given Retry fix open on a Mac with a Brazilian keyboard,', () {
    late FakeBackend backend;

    setUp(() => backend = retryFix());

    testWidgets('when ⌃\', the key left of 1, is pressed, '
        'then its live terminal shows.', (tester) async {
      await openChatOf(tester, backend, ChatState.retryFix.id);

      await pressTold(
        tester,
        at: PhysicalKeyboardKey.intlBackslash,
        logical: 0x27,
        types: "'",
        ctrl: true,
      );
      await letItOpen(tester);

      expect(screenView, findsOneWidget);
    }, variant: mac);

    testWidgets('when ⌃⇧\', the key left of 1, is pressed, '
        'then a terminal of yours starts.', (tester) async {
      await openChatOf(tester, backend, ChatState.retryFix.id);

      await pressTold(
        tester,
        at: PhysicalKeyboardKey.intlBackslash,
        logical: 0x22,
        types: '"',
        ctrl: true,
        shift: true,
      );
      await letItOpen(tester);

      expect(backend.chatTerminals, hasLength(1));
    }, variant: mac);

    testWidgets('when ⌘/, on the key beside the right Shift, is pressed, '
        'then Keys\' sheet shows.', (tester) async {
      await openChatOf(tester, backend, ChatState.retryFix.id);

      await pressTold(
        tester,
        at: PhysicalKeyboardKey.intlRo,
        logical: 0x200000021,
        types: '/',
        command: true,
      );
      await letItOpen(tester);

      expect(keysSheet, findsOneWidget);
    }, variant: mac);
  });

  group('Given Retry fix open on a Mac with a German keyboard,', () {
    late FakeBackend backend;

    setUp(() => backend = retryFix());

    testWidgets('when ⌃^, the key left of 1, is pressed, '
        'then its live terminal shows.', (tester) async {
      await openChatOf(tester, backend, ChatState.retryFix.id);

      await pressTold(
        tester,
        at: PhysicalKeyboardKey.intlBackslash,
        logical: 0x5e,
        types: '^',
        ctrl: true,
      );
      await letItOpen(tester);

      expect(screenView, findsOneWidget);
    }, variant: mac);

    testWidgets('when ⌃⇧^, the key left of 1, is pressed, '
        'then a terminal of yours starts.', (tester) async {
      await openChatOf(tester, backend, ChatState.retryFix.id);

      await pressTold(
        tester,
        at: PhysicalKeyboardKey.intlBackslash,
        logical: 0xb0,
        types: '°',
        ctrl: true,
        shift: true,
      );
      await letItOpen(tester);

      expect(backend.chatTerminals, hasLength(1));
    }, variant: mac);

    testWidgets('when ⇧⌘7, which types /, is pressed, '
        'then Keys\' sheet shows.', (tester) async {
      await openChatOf(tester, backend, ChatState.retryFix.id);

      await pressTold(
        tester,
        at: PhysicalKeyboardKey.digit7,
        logical: 0x37,
        types: '/',
        command: true,
        shift: true,
      );
      await letItOpen(tester);

      expect(keysSheet, findsOneWidget);
    }, variant: mac);
  });

  group('Given Retry fix open on a Mac with a French keyboard,', () {
    late FakeBackend backend;

    setUp(() => backend = retryFix());

    testWidgets('when ⌃`, on the key beside Enter, is pressed, '
        'then its live terminal shows.', (tester) async {
      await openChatOf(tester, backend, ChatState.retryFix.id);

      await pressTold(
        tester,
        at: PhysicalKeyboardKey.backslash,
        logical: 0x60,
        types: '`',
        ctrl: true,
      );
      await letItOpen(tester);

      expect(screenView, findsOneWidget);
    }, variant: mac);

    testWidgets('when ⌃⇧@, the key left of 1, is pressed, '
        'then a terminal of yours starts.', (tester) async {
      await openChatOf(tester, backend, ChatState.retryFix.id);

      await pressTold(
        tester,
        at: PhysicalKeyboardKey.intlBackslash,
        logical: 0x23,
        types: '#',
        ctrl: true,
        shift: true,
      );
      await letItOpen(tester);

      expect(backend.chatTerminals, hasLength(1));
    }, variant: mac);

    testWidgets('when ⇧⌘:, which types /, is pressed, '
        'then Keys\' sheet shows.', (tester) async {
      await openChatOf(tester, backend, ChatState.retryFix.id);

      await pressTold(
        tester,
        at: PhysicalKeyboardKey.period,
        logical: 0x2f,
        types: '/',
        command: true,
        shift: true,
      );
      await letItOpen(tester);

      expect(keysSheet, findsOneWidget);
    }, variant: mac);
  });

  group('Given Retry fix open on Linux with a US keyboard,', () {
    late FakeBackend backend;

    setUp(() => backend = retryFix());

    testWidgets('when Ctrl+` is pressed, '
        'then its live terminal shows.', (tester) async {
      await openChatOf(tester, backend, ChatState.retryFix.id);

      await pressTold(
        tester,
        at: PhysicalKeyboardKey.backquote,
        logical: 0x60,
        types: '`',
        ctrl: true,
      );
      await letItOpen(tester);

      expect(screenView, findsOneWidget);
    }, variant: linux);

    testWidgets('when Ctrl+Shift+`, which types ~, is pressed, '
        'then a terminal of yours starts.', (tester) async {
      await openChatOf(tester, backend, ChatState.retryFix.id);

      await pressTold(
        tester,
        at: PhysicalKeyboardKey.backquote,
        logical: 0x7e,
        types: '~',
        ctrl: true,
        shift: true,
      );
      await letItOpen(tester);

      expect(backend.chatTerminals, hasLength(1));
    }, variant: linux);

    testWidgets('when Ctrl+/ is pressed, '
        'then Keys\' sheet shows.', (tester) async {
      await openChatOf(tester, backend, ChatState.retryFix.id);

      await pressTold(
        tester,
        at: PhysicalKeyboardKey.slash,
        logical: 0x2f,
        types: '/',
        ctrl: true,
      );
      await letItOpen(tester);

      expect(keysSheet, findsOneWidget);
    }, variant: linux);

    testWidgets('when Ctrl+Shift+/, which types ?, is pressed, '
        'then Keys\' sheet shows.', (tester) async {
      await openChatOf(tester, backend, ChatState.retryFix.id);

      await pressTold(
        tester,
        at: PhysicalKeyboardKey.slash,
        logical: 0x3f,
        types: '?',
        ctrl: true,
        shift: true,
      );
      await letItOpen(tester);

      expect(keysSheet, findsOneWidget);
    }, variant: linux);
  });

  group('Given Retry fix open on Linux with a Brazilian keyboard,', () {
    late FakeBackend backend;

    setUp(() => backend = retryFix());

    testWidgets('when Ctrl+\', the key left of 1, is pressed, '
        'then its live terminal shows.', (tester) async {
      await openChatOf(tester, backend, ChatState.retryFix.id);

      await pressTold(
        tester,
        at: PhysicalKeyboardKey.backquote,
        logical: 0x27,
        types: "'",
        ctrl: true,
      );
      await letItOpen(tester);

      expect(screenView, findsOneWidget);
    }, variant: linux);

    testWidgets('when Ctrl+Shift+\', the key left of 1, is pressed, '
        'then a terminal of yours starts.', (tester) async {
      await openChatOf(tester, backend, ChatState.retryFix.id);

      await pressTold(
        tester,
        at: PhysicalKeyboardKey.backquote,
        logical: 0x22,
        types: '"',
        ctrl: true,
        shift: true,
      );
      await letItOpen(tester);

      expect(backend.chatTerminals, hasLength(1));
    }, variant: linux);

    testWidgets('when Ctrl+/, on the key beside the right Shift, is pressed, '
        'then Keys\' sheet shows.', (tester) async {
      await openChatOf(tester, backend, ChatState.retryFix.id);

      await pressTold(
        tester,
        at: PhysicalKeyboardKey.intlRo,
        logical: 0x2f,
        types: '/',
        ctrl: true,
      );
      await letItOpen(tester);

      expect(keysSheet, findsOneWidget);
    }, variant: linux);
  });

  group('Given Retry fix open on Linux with a German keyboard,', () {
    late FakeBackend backend;

    setUp(() => backend = retryFix());

    testWidgets('when Ctrl+^, the key left of 1, is pressed, '
        'then its live terminal shows.', (tester) async {
      await openChatOf(tester, backend, ChatState.retryFix.id);

      await pressTold(
        tester,
        at: PhysicalKeyboardKey.backquote,
        logical: 0x150000fe52,
        ctrl: true,
      );
      await letItOpen(tester);

      expect(screenView, findsOneWidget);
    }, variant: linux);

    testWidgets('when Ctrl+Shift+^, the key left of 1, is pressed, '
        'then a terminal of yours starts.', (tester) async {
      await openChatOf(tester, backend, ChatState.retryFix.id);

      await pressTold(
        tester,
        at: PhysicalKeyboardKey.backquote,
        logical: 0xb0,
        types: '°',
        ctrl: true,
        shift: true,
      );
      await letItOpen(tester);

      expect(backend.chatTerminals, hasLength(1));
    }, variant: linux);

    testWidgets('when Ctrl+Shift+7, which types /, is pressed, '
        'then Keys\' sheet shows.', (tester) async {
      await openChatOf(tester, backend, ChatState.retryFix.id);

      await pressTold(
        tester,
        at: PhysicalKeyboardKey.digit7,
        logical: 0x37,
        types: '/',
        ctrl: true,
        shift: true,
      );
      await letItOpen(tester);

      expect(keysSheet, findsOneWidget);
    }, variant: linux);
  });

  group('Given Retry fix open on Linux with a French keyboard,', () {
    late FakeBackend backend;

    setUp(() => backend = retryFix());

    testWidgets('when Ctrl+², the key left of 1, is pressed, '
        'then its live terminal shows.', (tester) async {
      await openChatOf(tester, backend, ChatState.retryFix.id);

      await pressTold(
        tester,
        at: PhysicalKeyboardKey.backquote,
        logical: 0xb2,
        types: '²',
        ctrl: true,
      );
      await letItOpen(tester);

      expect(screenView, findsOneWidget);
    }, variant: linux);

    testWidgets('when Ctrl+Shift+², the key left of 1, is pressed, '
        'then a terminal of yours starts.', (tester) async {
      await openChatOf(tester, backend, ChatState.retryFix.id);

      await pressTold(
        tester,
        at: PhysicalKeyboardKey.backquote,
        logical: 0x7e,
        types: '~',
        ctrl: true,
        shift: true,
      );
      await letItOpen(tester);

      expect(backend.chatTerminals, hasLength(1));
    }, variant: linux);

    testWidgets('when Ctrl+Shift+:, which types /, is pressed, '
        'then Keys\' sheet shows.', (tester) async {
      await openChatOf(tester, backend, ChatState.retryFix.id);

      await pressTold(
        tester,
        at: PhysicalKeyboardKey.period,
        logical: 0x2f,
        types: '/',
        ctrl: true,
        shift: true,
      );
      await letItOpen(tester);

      expect(keysSheet, findsOneWidget);
    }, variant: linux);
  });

  testWidgets(
    "Given the picker's review open on Windows, the keys in its code, "
    'when AltGr+W, which types ? on a Brazilian keyboard, is pressed, '
    'then Go to lists every key of the review.',
    (tester) async {
      await openInCode(tester, ReviewPage.backend());

      await pressTold(
        tester,
        at: PhysicalKeyboardKey.keyW,
        logical: 0x77,
        types: '?',
        altGr: true,
      );
      await letItOpen(tester);

      expect(goToShown(tester).firstOrNull, 'EVERY KEY');
    },
    variant: windows,
  );
}
