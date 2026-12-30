import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/call.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/shell/system_notifications.dart';

import '../phone/back_from_notification_test.dart'
    show Lists, startPhone, tapNotification;
import '../support/app.dart';
import '../support/calls.dart';
import '../support/page_fixtures.dart';
import '../support/semantics.dart';
import '../support/system.dart' show moveAppTo;
import '../support/way_back.dart' show phoneShows;

// The questions of one page that call you as one (S874): their notification
// stands until none of them waits for you, and a tap on it opens the page at
// the first that does.

/// Where Try it opens and what the built list shows, P9 and P10 of the
/// decisions page, as the server calls them at once: by P9, the first.
final questions = Call(
  id: 61,
  item: CallItem(
    CallType.decision,
    PagesPage.chat.id,
    decision: PagesPage.p9.id,
    also: [
      CallItem(
        CallType.decision,
        PagesPage.chat.id,
        decision: PagesPage.p10.id,
      ),
    ],
  ),
  at: CallsPage.at,
  showAs: CallShow.notification,
  chatName: PagesPage.chat.name,
  avatarSeed: 'design',
  title: PagesPage.p9Question,
);

/// [question] once you answered it: it waits on its agent.
Decision answered(Decision question) =>
    question.copyWith(waitsOn: () => WaitsOn.agent);

/// The call as its push names it on the phone: by P9 alone.
final pushed = CallItem(
  CallType.decision,
  PagesPage.chat.id,
  decision: PagesPage.p9.id,
  call: questions.id,
);

/// Answers [answers] on [backend] from another device.
void answerElsewhere(FakeBackend backend, List<Decision> answers) {
  final ids = {for (final answer in answers) answer.id};
  backend.decisions = [
    for (final each in backend.decisions)
      ids.contains(each.id) ? answered(each) : each,
  ];
}

void main() {
  readsSemantics();

  late FakeBackend backend;

  group(
    "Given Windows' notification of P9 and P10, the decisions page's questions, the window minimized,",
    () {
      late FakeNotifications notifications;

      setUp(() {
        backend = PagesPage.backend(questions: [PagesPage.p9, PagesPage.p10]);
        notifications = FakeNotifications();
      });

      Future<void> callBehind(WidgetTester tester) async {
        await startOnSearch(
          tester,
          backend,
          frame: FakeFrame(focused: false),
          notifications: notifications,
        );
        await deliverCall(tester, backend, questions);
        addTearDown(() => moveAppTo(tester, AppLifecycleState.resumed));
        await moveAppTo(tester, AppLifecycleState.hidden);
      }

      testWidgets('when you answer P9 on the phone, '
          'then the notification stands.', (tester) async {
        await callBehind(tester);

        answerElsewhere(backend, [PagesPage.p9]);
        await tester.idle();

        expect(notifications.removed, isEmpty);
      });

      testWidgets('when you answer P10 on the phone, then P9, '
          'then the notification goes with P9.', (tester) async {
        await callBehind(tester);

        answerElsewhere(backend, [PagesPage.p10]);
        await tester.idle();
        final before = [...notifications.removed];
        answerElsewhere(backend, [PagesPage.p9]);
        await tester.idle();

        expect(
          [before, notifications.removed],
          [
            <Call>[],
            [questions],
          ],
        );
      });
    },
  );

  test("Given Windows' notification of P9 and P10 as one call, "
      'when Ruddr starts again and reads back what it keeps, '
      'then it names both.', () {
    final kept = notifiedPayload(notifiedCallOf(questions));

    final read = notifiedOf(kept);

    expect(read?.item, questions.item);
  });

  group(
    "Given the phone on Home, with the notification of P9 and P10, the decisions page's questions,",
    () {
      setUp(
        () => backend = PagesPage.backend(
          questions: [PagesPage.p9, PagesPage.p10],
        ),
      );

      testWidgets('when you tap it, both still waiting, '
          'then the page opens at P9.', (tester) async {
        final push = await startPhone(tester, backend);

        await tapNotification(tester, push, pushed);

        expect(phoneShows(tester), 'P9 on Decisions page');
      });

      testWidgets(
        'when you answer P9 on your PC, the phone hears so, and you tap it, '
        'then the page opens at P10.',
        (tester) async {
          final push = await startPhone(tester, backend);

          answerElsewhere(backend, [PagesPage.p9]);
          await deliver(tester);
          await tapNotification(tester, push, pushed);

          expect(phoneShows(tester), 'P10 on Decisions page');
        },
      );

      testWidgets(
        'when you answer both on your PC, the phone hears so, and you tap it, '
        'then the page opens at P9.',
        (tester) async {
          final push = await startPhone(tester, backend);

          answerElsewhere(backend, [PagesPage.p9, PagesPage.p10]);
          await deliver(tester);
          await tapNotification(tester, push, pushed);

          expect(phoneShows(tester), 'P9 on Decisions page');
        },
      );
    },
  );

  group(
    'Given Ruddr closed on the phone, with the notification of P9 and P10, P9 answered on your PC since,',
    () {
      setUp(() {
        backend = PagesPage.backend(questions: [PagesPage.p9, PagesPage.p10]);
        answerElsewhere(backend, [PagesPage.p9]);
      });

      testWidgets(
        'when you tap it, which starts Ruddr, and your PC then answers, '
        'then the page opens at P10.',
        (tester) async {
          final lists = Lists(backend);
          final push = await startPhone(tester, backend);

          await tapNotification(tester, push, pushed);
          await lists.come(tester);

          expect(phoneShows(tester), 'P10 on Decisions page');
        },
      );
    },
  );
}
