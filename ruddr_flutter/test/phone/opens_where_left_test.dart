import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/newest_pages.dart' show fetchAfter;

import '../shell/opens_where_left_test.dart'
    show
        atWorkThread,
        callOf,
        holdNextRead,
        inThreadOf,
        notesAreIn,
        releaseNotes,
        releaseNotesAtWork,
        reopenAndWatch,
        repliesOf,
        scrollUpTo,
        topOf;
import '../shell/warm_chat_test.dart' show rowOf;
import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';

// L191 on the phone: a kept chat opens where you left it, nothing gliding
// to what came while it was closed, and the phone keeps its chats' pages
// through the trips to other apps that warn of memory running short.

/// Starts the phone on Home, and lets it fetch the active chats' pages.
Future<void> startOnHome(WidgetTester tester, FakeBackend backend) async {
  setPhoneDrawingSize(tester);
  await pumpApp(tester, backend: backend);
  await tester.pump(fetchAfter);
  await deliver(tester);
}

/// Taps [row]'s chat open from Home, and lets it settle.
Future<void> openFromHome(WidgetTester tester, Finder row) async {
  await tester.tap(row);
  await settle(tester);
}

/// Back to Home, and lets it settle.
Future<void> backHome(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await settle(tester);
}

void main() {
  group(
    'Given Release notes at work on "Go on with the rail." on the phone, left at its foot, '
    'whose agent ran four calls more and replied "The notes are in." while it was closed,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FakeBackend(
          chats: [ChatState.search, releaseNotesAtWork],
          threads: {releaseNotesAtWork.id: atWorkThread()},
        ),
      );

      testWidgets(
        'when it is tapped and the server answers its read a frame later, '
        'then "Go on with the rail." stays where that frame put it for the next second.',
        (tester) async {
          await startOnHome(tester, backend);
          await openFromHome(tester, rowOf(releaseNotesAtWork.id));
          await backHome(tester);
          backend.write(releaseNotesAtWork.id, [
            for (var n = 5; n <= 8; n++) callOf(n),
            notesAreIn,
          ]);
          await deliver(tester);

          final tops = await reopenAndWatch(
            tester,
            backend,
            releaseNotesAtWork,
            'Go on with the rail.',
          );

          expect(tops.toSet().length, 1);
        },
      );
    },
  );

  group(
    'Given Release notes on the phone, thirty replies read ten to a page, left scrolled up to "Reply 8:",',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FakeBackend(
          chats: [ChatState.search, releaseNotes],
          threads: {releaseNotes.id: repliesOf(30)},
          pageSize: 10,
        ),
      );

      testWidgets(
        'when it is tapped again while the server takes its time with its thread, '
        'then "Reply 8:" stands where it stood in the first frame.',
        (tester) async {
          await startOnHome(tester, backend);
          await openFromHome(tester, rowOf(releaseNotes.id));
          await scrollUpTo(tester, releaseNotes, 'Reply 8:');
          final stood = topOf(tester, releaseNotes, 'Reply 8:');
          await backHome(tester);
          holdNextRead(backend, releaseNotes);

          await tester.tap(rowOf(releaseNotes.id));
          await tester.pump();

          expect(
            (topOf(tester, releaseNotes, 'Reply 8:') - stood).abs() < 1,
            isTrue,
          );
        },
      );
    },
  );

  group(
    'Given Release notes on the phone, opened once, its last reply "Reply 30: …",',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FakeBackend(
          chats: [ChatState.search, releaseNotes],
          threads: {releaseNotes.id: repliesOf(30)},
        ),
      );

      testWidgets(
        'when the app goes to another app, the system warns that memory runs short, '
        'the app comes back and the chat is tapped while the server takes its time with its thread, '
        'then "Reply 30:" shows in the first frame.',
        (tester) async {
          await startOnHome(tester, backend);
          await openFromHome(tester, rowOf(releaseNotes.id));
          await backHome(tester);
          for (final state in [
            AppLifecycleState.inactive,
            AppLifecycleState.hidden,
            AppLifecycleState.paused,
          ]) {
            tester.binding.handleAppLifecycleStateChanged(state);
          }
          tester.binding.handleMemoryPressure();
          for (final state in [
            AppLifecycleState.hidden,
            AppLifecycleState.inactive,
            AppLifecycleState.resumed,
          ]) {
            tester.binding.handleAppLifecycleStateChanged(state);
          }
          await tester.pump();
          holdNextRead(backend, releaseNotes);

          await tester.tap(rowOf(releaseNotes.id));
          await tester.pump();

          expect(inThreadOf(releaseNotes, 'Reply 30:'), findsOneWidget);
        },
      );
    },
  );
}
