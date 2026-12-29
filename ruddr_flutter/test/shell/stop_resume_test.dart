import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/attention.dart';
import 'package:ruddr_flutter/src/shell/info_run.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/stops.dart';

// A stopped agent comes back on its session from its card (unbuilt/p1 (4)):
// after an error, an exit and no status, the card's Resume asks the server
// once, takes no other press meanwhile, says why under its foot when the
// server refuses, and goes once the agent runs, on the desktop and the
// phone. An interruption's card keeps its own Resume.

/// Presses the stopped agent's card's Resume, and lets what it asked reach
/// the window.
Future<void> pressResume(WidgetTester tester) async {
  await tester.tap(cardButton('Resume'));
  await deliver(tester);
  await tester.pump(motionLimit);
  await tester.pump();
}

/// The chats [backend] was asked to resume, in order, each after a comma.
String resumesOf(FakeBackend backend) => backend.resumes.join(', ');

/// What the server was asked to resume, and what the stop's piece shows:
/// the buttons its card offers, and how many lines it folded into.
({String asked, String offers, int lines}) resumeOf(
  WidgetTester tester,
  FakeBackend backend,
) => (
  asked: resumesOf(backend),
  offers: cardOf(tester).offers,
  lines: find
      .descendant(
        of: find.byType(AttentionPiece),
        matching: find.byType(InfoLineRow),
      )
      .evaluate()
      .length,
);

void main() {
  testWidgets(
    'Given Design pages open on the desktop, its agent stopped with no status 20 s after launch, '
    'when the thread shows, '
    'then its card says It wasn\'t ready within 20 s and offers Resume, then Open its terminal.',
    (tester) async {
      await showOnDesktop(
        tester,
        withDesignPages(
          designPagesStopped(AgentStop.noStatus, screen: errorScreen),
        ),
      );

      expect(cardOf(tester), (
        says: "It wasn't ready within 20 s",
        offers: 'Resume / Open its terminal',
      ));
    },
  );

  testWidgets(
    'Given Design pages open on the desktop, its agent stopped on an error, '
    'when you press its card\'s Resume, '
    'then the server is asked once to resume Design pages, and the card folds into its line as the agent runs.',
    (tester) async {
      final backend = withDesignPages(
        designPagesStopped(AgentStop.error, screen: errorScreen),
      );
      await showOnDesktop(tester, backend);

      await pressResume(tester);

      expect(resumeOf(tester, backend), (
        asked: '${ChatState.designPages.id}',
        offers: '',
        lines: 1,
      ));
    },
  );

  testWidgets(
    'Given Design pages open on the desktop, its agent stopped as its program exited, '
    'when you press its card\'s Resume, '
    'then the server is asked once to resume Design pages, and the card folds into its line as the agent runs.',
    (tester) async {
      final backend = withDesignPages(
        designPagesStopped(AgentStop.exited, screen: exitScreen),
      );
      await showOnDesktop(tester, backend);

      await pressResume(tester);

      expect(resumeOf(tester, backend), (
        asked: '${ChatState.designPages.id}',
        offers: '',
        lines: 1,
      ));
    },
  );

  testWidgets(
    'Given Design pages open on the desktop, its agent stopped with no status 20 s after launch, '
    'when you press its card\'s Resume, '
    'then the server is asked once to resume Design pages, and the card folds into its line as the agent runs.',
    (tester) async {
      final backend = withDesignPages(
        designPagesStopped(AgentStop.noStatus, screen: errorScreen),
      );
      await showOnDesktop(tester, backend);

      await pressResume(tester);

      expect(resumeOf(tester, backend), (
        asked: '${ChatState.designPages.id}',
        offers: '',
        lines: 1,
      ));
    },
  );

  testWidgets(
    'Given Design pages open on the desktop, its agent stopped on an error, on a server that hasn\'t answered its resume yet, '
    'when you press its card\'s Resume, '
    'then the server is asked once, and Resume takes no other press while its agent stays stopped.',
    (tester) async {
      final backend = withDesignPages(
        designPagesStopped(AgentStop.error, screen: errorScreen),
        server: SlowResume.new,
      );
      await showOnDesktop(tester, backend);

      await pressResume(tester);

      expect(
        (asked: resumesOf(backend), takes: takesPress(tester, 'Resume')),
        (asked: '${ChatState.designPages.id}', takes: false),
      );
    },
  );

  testWidgets(
    'Given Design pages open on the desktop, its agent stopped on an error, on a server that refuses its resume for no session, '
    'when you press its card\'s Resume, '
    'then under its card\'s foot it says Not resumed · stopped with no session to resume, the refusal is reported, and Resume takes a press again.',
    (tester) async {
      final backend = withDesignPages(
        designPagesStopped(AgentStop.error, screen: errorScreen),
      )..chatMenuRefusal = const Refused('stopped with no session to resume');
      await showOnDesktop(tester, backend);

      await pressResume(tester);
      final reported = tester.takeException();

      expect(
        (
          reported: reported is Refused ? reported.reason : reported,
          says: find
              .descendant(
                of: find.byType(AttentionPiece),
                matching: find.text(
                  'Not resumed · stopped with no session to resume',
                ),
              )
              .evaluate()
              .length,
          takes: takesPress(tester, 'Resume'),
        ),
        (reported: 'stopped with no session to resume', says: 1, takes: true),
      );
    },
  );

  testWidgets(
    'Given Design pages open on the desktop, its agent waiting for you after 6 hours of tries at capacity, '
    'when you press its card\'s Resume, '
    'then Ruddr tries its interruption again, and no resume on its session is asked.',
    (tester) async {
      final backend = interruptedFor6Hours();
      await showOnDesktop(tester, backend);

      await pressResume(tester);

      expect(
        (
          tried: backend.resumedInterrupted.join(', '),
          asked: resumesOf(backend),
        ),
        (tried: '${ChatState.designPages.id}', asked: ''),
      );
    },
  );

  testWidgets(
    'Given Design pages pushed on the phone, its agent stopped with no status 20 s after launch, '
    'when the thread shows, '
    'then its card says It wasn\'t ready within 20 s and offers Resume, then Open its terminal.',
    (tester) async {
      await showOnPhone(
        tester,
        withDesignPages(
          designPagesStopped(AgentStop.noStatus, screen: errorScreen),
        ),
      );

      expect(cardOf(tester), (
        says: "It wasn't ready within 20 s",
        offers: 'Resume / Open its terminal',
      ));
    },
  );

  testWidgets(
    'Given Design pages pushed on the phone, its agent stopped on an error, '
    'when you press its card\'s Resume, '
    'then the server is asked once to resume Design pages, and the card folds into its line as the agent runs.',
    (tester) async {
      final backend = withDesignPages(
        designPagesStopped(AgentStop.error, screen: errorScreen),
      );
      await showOnPhone(tester, backend);

      await pressResume(tester);

      expect(resumeOf(tester, backend), (
        asked: '${ChatState.designPages.id}',
        offers: '',
        lines: 1,
      ));
    },
  );

  testWidgets(
    'Given Design pages pushed on the phone, its agent stopped as its program exited, '
    'when you press its card\'s Resume, '
    'then the server is asked once to resume Design pages, and the card folds into its line as the agent runs.',
    (tester) async {
      final backend = withDesignPages(
        designPagesStopped(AgentStop.exited, screen: exitScreen),
      );
      await showOnPhone(tester, backend);

      await pressResume(tester);

      expect(resumeOf(tester, backend), (
        asked: '${ChatState.designPages.id}',
        offers: '',
        lines: 1,
      ));
    },
  );

  testWidgets(
    'Given Design pages pushed on the phone, its agent stopped on an error, on a server that hasn\'t answered its resume yet, '
    'when you press its card\'s Resume, '
    'then the server is asked once, and Resume takes no other press while its agent stays stopped.',
    (tester) async {
      final backend = withDesignPages(
        designPagesStopped(AgentStop.error, screen: errorScreen),
        server: SlowResume.new,
      );
      await showOnPhone(tester, backend);

      await pressResume(tester);

      expect(
        (asked: resumesOf(backend), takes: takesPress(tester, 'Resume')),
        (asked: '${ChatState.designPages.id}', takes: false),
      );
    },
  );

  testWidgets(
    'Given Design pages pushed on the phone, its agent stopped on an error, on a server that refuses its resume for no session, '
    'when you press its card\'s Resume, '
    'then under its card\'s foot it says Not resumed · stopped with no session to resume, the refusal is reported, and Resume takes a press again.',
    (tester) async {
      final backend = withDesignPages(
        designPagesStopped(AgentStop.error, screen: errorScreen),
      )..chatMenuRefusal = const Refused('stopped with no session to resume');
      await showOnPhone(tester, backend);

      await pressResume(tester);
      final reported = tester.takeException();

      expect(
        (
          reported: reported is Refused ? reported.reason : reported,
          says: find
              .descendant(
                of: find.byType(AttentionPiece),
                matching: find.text(
                  'Not resumed · stopped with no session to resume',
                ),
              )
              .evaluate()
              .length,
          takes: takesPress(tester, 'Resume'),
        ),
        (reported: 'stopped with no session to resume', says: 1, takes: true),
      );
    },
  );

  testWidgets(
    'Given Design pages pushed on the phone, its agent waiting for you after 6 hours of tries at capacity, '
    'when you press its card\'s Resume, '
    'then Ruddr tries its interruption again, and no resume on its session is asked.',
    (tester) async {
      final backend = interruptedFor6Hours();
      await showOnPhone(tester, backend);

      await pressResume(tester);

      expect(
        (
          tried: backend.resumedInterrupted.join(', '),
          asked: resumesOf(backend),
        ),
        (tried: '${ChatState.designPages.id}', asked: ''),
      );
    },
  );
}
