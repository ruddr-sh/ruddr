import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/change.dart';
import 'package:ruddr_flutter/src/shell/clock_icon.dart';
import 'package:ruddr_flutter/src/shell/goes_on_closed.dart';
import 'package:ruddr_flutter/src/shell/reopen.dart';

import '../support/app.dart';
import '../support/calls.dart';
import '../support/chat_menu.dart' show inMenuToast, menuToast;
import '../support/clock_icon.dart';
import '../support/cut_off.dart';
import '../support/fixtures.dart';
import '../support/handed_view.dart' show closeRuddr;
import '../support/motion.dart';
import 'composer_test.dart' show written;
import 'new_version_closed_test.dart' show startB1;
import 'on_its_way_test.dart' show send;
import 'queue_test.dart' show inThread;

// A new version of Ruddr that can't start leaves the one you had on, and says
// so (platform.md; A665): the old one ends only once the new one says it's up.

/// Finds Reopen, which shows only while it's gold.
final reopen = find.byType(ReopenButton);

/// What a build of Ruddr [version] carries.
List<Change> carriedBy(String version) => [
  Change(
    file: '$version.md',
    kind: ChangeKind.added,
    text: 'What $version brings.',
    version: version,
  ),
];

/// Ruddr [version], installed as [build], of which each start stands as its
/// test says.
FakeInstall installed(String build, {required String version}) =>
    FakeInstall(build: build, carries: carriedBy(version), comesUp: false);

/// Presses Reopen, which starts the version installed.
Future<void> pressReopen(WidgetTester tester) async {
  await tester.tap(reopen);
  await deliver(tester);
}

/// Closes [frame] for as long as Ruddr waits before it takes a new version by
/// itself, which starts it.
Future<void> closeForAMinute(WidgetTester tester, ClosingFrame frame) async {
  frame.close();
  await tester.pump(renewsAfter);
  await deliver(tester);
}

/// What the toast says that [title] is the head of, over its line.
void expectSaid(String title) {
  expect(inMenuToast(find.text(title)), findsOneWidget);
  expect(
    inMenuToast(find.text('This version goes on. Reopen tries again.')),
    findsOneWidget,
  );
}

void main() {
  group('Given Ruddr open on b1, and 1.2.0 installed beside it,', () {
    late FakeInstall install;
    late ClosingFrame frame;
    late FakeClosedNote note;

    setUp(() {
      install = installed('b2', version: '1.2.0');
      frame = ClosingFrame();
      note = FakeClosedNote();
    });

    Future<void> start(WidgetTester tester) => startB1(
      tester,
      install: install,
      frame: frame,
      backend: callsBackend(),
      note: note,
    );

    testWidgets('when Reopen is clicked and 1.2.0 is starting, '
        'then this one stays meanwhile.', (tester) async {
      await start(tester);

      await pressReopen(tester);
      await tester.pump(Reopener.waits ~/ 2);
      final meanwhile = (
        runs: install.starting.single.runs,
        ended: frame.calls.isNotEmpty,
      );
      install.starting.single.saysUp();
      await deliver(tester);

      expect(meanwhile, (runs: true, ended: false));
    });

    testWidgets('when Reopen is clicked and 1.2.0 says it is up, '
        'then this one ends, and says nothing.', (tester) async {
      await start(tester);

      await pressReopen(tester);
      install.starting.single.saysUp();
      await settle(tester);

      expect(frame.calls, [FrameCall.quit]);
      expect(install.starting.single.runs, isTrue);
      expect(menuToast, findsNothing);
    });

    testWidgets('when Reopen is clicked and 1.2.0 ends before it is up, '
        "then this one stays, says 1.2.0 didn't start, and keeps Reopen.", (
      tester,
    ) async {
      await start(tester);

      await pressReopen(tester);
      install.starting.single.end();
      await settle(tester);

      expect(frame.calls, isEmpty);
      expectSaid("Ruddr 1.2.0 didn't start");
      expect(reopen, findsOneWidget);
    });

    testWidgets('when Reopen is clicked and 1.2.0 hangs, '
        "then this one ends it, stays, and says it didn't start.", (
      tester,
    ) async {
      await start(tester);

      await pressReopen(tester);
      await tester.pump(Reopener.waits);
      await settle(tester);

      expect(install.starting.single.runs, isFalse);
      expect(frame.calls, isEmpty);
      expectSaid("Ruddr 1.2.0 didn't start");
    });

    testWidgets('when Reopen is clicked and 1.2.0 says it is up a second late, '
        'then this one stays.', (tester) async {
      await start(tester);

      await pressReopen(tester);
      await tester.pump(Reopener.waits);
      await tester.pump(const Duration(seconds: 1));
      install.starting.single.saysUp();
      await settle(tester);

      expect(frame.calls, isEmpty);
    });

    testWidgets("when Reopen is clicked again after 1.2.0 didn't start, "
        'then 1.2.0 starts once more, and takes its place.', (tester) async {
      await start(tester);
      await pressReopen(tester);
      install.starting.single.end();
      await settle(tester);

      await pressReopen(tester);
      install.starting.last.saysUp();
      await settle(tester);

      expect(install.starting, hasLength(2));
      expect(frame.calls, [FrameCall.quit]);
    });

    testWidgets("when 1.2.0 didn't start, 1.3.0 comes and doesn't either, "
        'then this one stays, and says it of 1.3.0.', (tester) async {
      await start(tester);
      await pressReopen(tester);
      install.starting.single.end();
      await settle(tester);

      install
        ..carries = carriedBy('1.3.0')
        ..install('b3');
      await deliver(tester);
      await pressReopen(tester);
      install.starting.last.end();
      await settle(tester);

      expect(frame.calls, isEmpty);
      expectSaid("Ruddr 1.3.0 didn't start");
    });

    testWidgets("when 1.2.0 didn't start and you close Ruddr for a minute, "
        "then 1.2.0 isn't tried again.", (tester) async {
      await start(tester);
      await pressReopen(tester);
      install.starting.single.end();
      await settle(tester);

      await closeForAMinute(tester, frame);

      expect(install.starting, hasLength(1));
      expect(frame.closed.value, isTrue);
    });

    testWidgets('when Reopen is clicked and you close Ruddr as 1.2.0 starts, '
        'then 1.2.0 ends, and this one goes on by the clock.', (tester) async {
      await start(tester);

      await pressReopen(tester);
      frame.close();
      await deliver(tester);

      expect(install.starting.single.runs, isFalse);
      expect(frame.calls, isEmpty);
      expect(note.notStarted, isEmpty);
    });

    testWidgets('when Reopen is clicked and you quit Ruddr as 1.2.0 starts, '
        'then 1.2.0 ends with it.', (tester) async {
      await start(tester);

      await pressReopen(tester);
      await tester.binding.handleRequestAppExit();
      await deliver(tester);

      expect(install.starting.single.runs, isFalse);
    });
  });

  group('Given Ruddr on b1 with its server out of reach, '
      'and 1.2.0 starting in its place,', () {
    late CutOff backend;
    late FakeInstall install;

    /// This device's file of what waits, as b1 has it.
    late SendsOnDevice sends;

    setUp(() {
      backend = CutOff(
        chats: ChatState.atRest,
        threads: {ChatState.search.id: ChatState.searchThread},
        clock: drawingClock(CallsPage.at),
      );
      install = installed('b2', version: '1.2.0');
      sends = SendsOnDevice();
    });

    /// Has b1, on Search's chat, start 1.2.0 with the server away.
    Future<void> untilItStarts(WidgetTester tester) async {
      await startB1(
        tester,
        install: install,
        frame: ClosingFrame(),
        backend: backend,
        overrides: cutOffStart(backend, sends: sends),
      );
      backend.goAway();
      await pressReopen(tester);
    }

    /// 1.2.0 comes up on Search's chat, having found nothing that waits as it
    /// started; and b1 then ends, and leaves it what it keeps.
    Future<void> comesUp(WidgetTester tester) async {
      install.starting.single.saysUp();
      await deliver(tester);
      await closeRuddr(tester);
      final left = sends.holds;
      final gone = Completer<void>();
      // As 1.2.0 found it.
      sends.holds = null;
      await pumpApp(
        tester,
        backend: backend,
        frame: ClosingFrame(),
        clock: drawingClock(CallsPage.at),
        overrides: cutOffStart(backend, sends: sends, gone: gone.future),
      );
      await showChat(tester, ChatState.search.id);
      await settle(tester);
      sends.holds = left;
      gone.complete();
      await deliver(tester);
      await settle(tester);
    }

    testWidgets('when you write a line in b1 and 1.2.0 comes up, '
        'then the line is in its box, and this device keeps it still.', (
      tester,
    ) async {
      await untilItStarts(tester);
      await writeInComposer(tester, 'Both widths');
      await tester.pump();

      await comesUp(tester);

      expect(written(tester), 'Both widths');
      expect(sends.holds, contains('Both widths'));
    });

    testWidgets('when you send a message in b1, 1.2.0 comes up, '
        'and the server is back, '
        'then the server has it once, and it stands in the thread.', (
      tester,
    ) async {
      await untilItStarts(tester);
      await send(tester, 'B it is.');

      await comesUp(tester);
      final waits = inThread('B it is.').evaluate().length;
      await comeBack(tester, backend);

      expect(
        (
          waits: waits,
          sent: '${backend.sent}',
          shown: inThread('B it is.').evaluate().length,
          kept: sends.holds,
        ),
        (
          waits: 1,
          sent: '${[(ChatState.search.id, 'B it is.')]}',
          shown: 1,
          kept: null,
        ),
      );
    });

    testWidgets("when you write a line in b1 and 1.2.0 doesn't start, "
        'then the line is in the box of the one that stays.', (tester) async {
      await untilItStarts(tester);
      await writeInComposer(tester, 'Both widths');

      install.starting.single.end();
      await settle(tester);

      expect(written(tester), 'Both widths');
    });
  });

  group('Given Ruddr on b1, closed by the clock, '
      'and 1.2.0 installed beside it,', () {
    late FakeInstall install;
    late ClosingFrame frame;
    late FakeClockIcon icon;
    late FakeClosedNote note;

    setUp(() {
      install = installed('b2', version: '1.2.0');
      frame = ClosingFrame();
      icon = FakeClockIcon();
      note = FakeClosedNote();
    });

    /// Starts it, and closes it until it starts 1.2.0 by itself.
    Future<void> untilItStarts(WidgetTester tester) async {
      await startB1(
        tester,
        install: install,
        frame: frame,
        backend: callsBackend(),
        icon: icon,
        note: note,
      );
      await closeForAMinute(tester, frame);
    }

    testWidgets('when 1.2.0 hangs as it starts by itself, '
        'then it ends, and a notification says so, this one by the clock.', (
      tester,
    ) async {
      await untilItStarts(tester);

      await tester.pump(Reopener.waits);
      await deliver(tester);

      expect(install.starting.single.runs, isFalse);
      expect(note.notStarted, ["Ruddr 1.2.0 didn't start"]);
      expect(frame.calls, isEmpty);
      expect(icon.row, isNotNull);
    });

    testWidgets("when 1.2.0 didn't start and you open and close Ruddr again, "
        "then 1.2.0 isn't tried again, and nothing more is said.", (
      tester,
    ) async {
      await untilItStarts(tester);
      install.starting.single.end();
      await deliver(tester);

      icon.pick(ClockPick.open);
      await settle(tester);
      await closeForAMinute(tester, frame);

      expect(install.starting, hasLength(1));
      expect(note.notStartedTimes, 1);
    });

    testWidgets("when 1.2.0 didn't start and 1.3.0 comes, "
        'then 1.3.0 starts by itself, and takes its place.', (tester) async {
      await untilItStarts(tester);
      install.starting.single.end();
      await deliver(tester);

      install
        ..carries = carriedBy('1.3.0')
        ..install('b3');
      await deliver(tester);
      await tester.pump(renewsAfter);
      await deliver(tester);
      install.starting.last.saysUp();
      await settle(tester);

      expect(install.starting, hasLength(2));
      expect(note.notStarted, isEmpty);
      expect(frame.calls, [FrameCall.quit]);
    });

    testWidgets('when you open Ruddr as 1.2.0 starts, '
        'then 1.2.0 ends, and your window stays, with Reopen.', (tester) async {
      await untilItStarts(tester);

      icon.pick(ClockPick.open);
      await settle(tester);

      expect(install.starting.single.runs, isFalse);
      expect(frame.calls, isEmpty);
      expect(frame.closed.value, isFalse);
      expect(reopen, findsOneWidget);
      expect(note.notStarted, isEmpty);
    });
  });

  testWidgets('Given another build installed that names no version of its own, '
      "when Reopen is clicked and it doesn't start, "
      'then Ruddr says it of its new version.', (tester) async {
    final install = FakeInstall(build: 'b2', comesUp: false);
    await startB1(
      tester,
      install: install,
      frame: ClosingFrame(),
      backend: callsBackend(),
    );

    await pressReopen(tester);
    install.starting.single.end();
    await settle(tester);

    expectSaid("Ruddr's new version didn't start");
  });

  testWidgets('Given 1.2.0 installed, which the system refuses to run, '
      'when Reopen is clicked, '
      'then this one stays, and says it.', (tester) async {
    final frame = ClosingFrame();
    await startB1(
      tester,
      install: FakeInstall(
        build: 'b2',
        failure: Exception('refused'),
        carries: carriedBy('1.2.0'),
      ),
      frame: frame,
      backend: callsBackend(),
    );

    await pressReopen(tester);
    tester.takeException();
    await settle(tester);

    expect(frame.calls, isEmpty);
    expectSaid("Ruddr 1.2.0 didn't start");
  });
}
