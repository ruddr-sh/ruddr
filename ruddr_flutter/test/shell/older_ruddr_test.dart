import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/server_lacks.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/backend/reach.dart';
import 'package:ruddr_flutter/src/shell/sent_once.dart';

import '../support/app.dart' show deliver;
import '../support/chat_find.dart';
import '../support/issues.dart';
import '../support/keys.dart' show findTip;
import '../support/motion.dart';
import '../support/phone_issues.dart';
import '../support/project_terminals.dart' show waitOutMotion;
import '../support/semantics.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart';

// A phone that a store updated days before its PC's Ruddr (A642): where
// nothing can stand in for what that Ruddr lacks, the view says so, and shows
// it once the PC is back from its update.

void main() {
  readsSemantics();

  group("Given a phone whose PC's Ruddr is from before Issues,", () {
    late FakeBackend backend;

    setUp(
      () => backend = HarborIssues.backend()..lacks.add('issues.watchOpen'),
    );

    testWidgets(
      "when harbor's Issues open, "
      "then they say that the PC's Ruddr is older, and what its update brings.",
      (tester) async {
        await startOnIssuesPhone(tester, backend);

        expect(issuesWaitRead(tester), [
          "Your PC's Ruddr is older than this phone's",
          'Update it to see Issues',
        ]);
      },
    );

    testWidgets("when harbor's Issues open, "
        'then there is no Try again.', (tester) async {
      await startOnIssuesPhone(tester, backend);

      expect(findTip('Try again'), findsNothing);
    });

    testWidgets(
      "when harbor's Issues are open and the PC is back from its update, "
      'then they show.',
      (tester) async {
        await startOnIssuesPhone(tester, backend);

        backend.lacks.clear();
        backend.reach.heardAgain.value++;
        await deliver(tester);
        await waitOutMotion(tester);

        expect(issuesListed(tester), isNotEmpty);
      },
    );
  });

  group("Given a phone whose PC's Ruddr is from before Find in a chat,", () {
    late FakeBackend backend;

    setUp(() => backend = Threaded.backend()..lacks.add('chat.find'));

    /// Design pages on the phone, its Find open on *context*.
    Future<void> lookOnPhone(WidgetTester tester) async {
      await startThreadedPhone(tester, backend);
      await chooseChatFind(tester);
      await lookInChat(tester, 'context');
      await settle(tester);
    }

    testWidgets(
      'when Design pages is searched for context, '
      "then its list says that the PC's Ruddr is older, and what its update brings.",
      (tester) async {
        await lookOnPhone(tester);

        expect(foundList(tester), [
          "Your PC's Ruddr is older than this phone's",
          'Update it to search further back',
        ]);
      },
    );

    testWidgets('when Design pages is searched for context, '
        'then there is no Try again.', (tester) async {
      await lookOnPhone(tester);

      expect(findTip('Try again'), findsNothing);
    });

    testWidgets(
      'when Design pages is searched for context and the PC is back from its update, '
      'then it looks again by itself, and lists what it finds.',
      (tester) async {
        await lookOnPhone(tester);

        backend.lacks.clear();
        backend.reach.heardAgain.value++;
        await tester.pump();
        await tellFound(tester, backend, ContextFound.soFar);

        expect(foundRow(ContextFound.question.text), findsOneWidget);
      },
    );
  });

  group('Given a server older than the app,', () {
    late int asked;
    late Object? failed;

    /// Gives it a call that it lacks until it answers.
    Future<void> gives() async {
      asked = 0;
      failed = await sendOnce<void>(Reach(), () async {
        asked++;
        throw const ServerLacks('notes.move');
      }).then<Object?>((_) => null, onError: (Object error) => error);
    }

    test(
      'when a phone gives it a call that it lacks until it answers, '
      "then the call is refused, as the PC's Ruddr is older, and goes once.",
      () async {
        debugDefaultTargetPlatformOverride = TargetPlatform.android;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);

        await gives();

        expect(
          (asked, (failed as Refused?)?.reason),
          (1, "Your PC's Ruddr is older than this phone's"),
        );
      },
    );

    test('when a desktop gives it a call that it lacks until it answers, '
        "then the call is refused, as Ruddr's server is older.", () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);

      await gives();

      expect(
        (failed as Refused?)?.reason,
        "Ruddr's server is older than this app",
      );
    });
  });
}
