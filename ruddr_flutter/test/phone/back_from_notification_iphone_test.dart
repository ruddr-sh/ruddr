import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/call.dart';
import 'package:ruddr_flutter/src/phone/decision_screen.dart';
import 'package:ruddr_flutter/src/phone/home.dart';

import '../support/decision_fixtures.dart' show DecisionsPage;
import '../support/edge_swipe.dart';
import '../support/page_fixtures.dart' show PagesPage;
import '../support/pages.dart';
import '../support/semantics.dart';
import '../support/way_back.dart';
import 'back_from_notification_test.dart'
    show
        Lists,
        chatDrawn,
        member,
        memberDecision,
        startPhone,
        tapNotification,
        teamBackend;
import 'edge_swipe_iphone_test.dart' show onTheEdge;

// A swipe from an iPhone's edge goes back from what a notification opened as
// Android's Back does (back_from_notification_test.dart; A586). By itself:
// the app keeps the platform it first drew on.

void main() {
  readsSemantics();
  final iPhone = TargetPlatformVariant.only(TargetPlatform.iOS);

  group('Given Ruddr just started on an iPhone, its PC yet to answer,', () {
    late FakeBackend backend;

    setUp(() => backend = teamBackend());

    testWidgets(
      "when P14 is tapped and swiped back from the edge, its PC never answering, "
      'then Home shows.',
      (tester) async {
        Lists(backend);
        final push = await startPhone(tester, backend);
        await tapNotification(
          tester,
          push,
          CallItem(CallType.decision, member, decision: memberDecision.id),
        );
        final opened = find.byType(DecisionScreen).hitTestable();
        final before = opened.evaluate().length;

        final finger = await holdFromEdge(tester, from: onTheEdge, across: .7);
        await finger.up();
        await letPageSettle(tester);

        expect(
          (
            before: before,
            decisions: opened.evaluate().length,
            homes: find.byType(Home).hitTestable().evaluate().length,
          ),
          (before: 1, decisions: 0, homes: 1),
        );
      },
      variant: iPhone,
    );

    testWidgets(
      "when app-implementer's Finished is tapped, the lists come and its chat is swiped back from the edge, "
      "then its coordinator's chat shows.",
      (tester) async {
        final lists = Lists(backend);
        final push = await startPhone(tester, backend);
        await tapNotification(
          tester,
          push,
          CallItem(CallType.finished, member),
        );
        await lists.come(tester);
        final members = chatDrawn(member).evaluate().length;

        final finger = await holdFromEdge(tester, from: onTheEdge, across: .7);
        await finger.up();
        await letPageSettle(tester);

        expect(
          (
            members: members,
            coordinators: chatDrawn(PagesPage.chat.id).evaluate().length,
          ),
          (members: 1, coordinators: 1),
        );
      },
      variant: iPhone,
    );
  });

  testWidgets(
    'Given Ruddr on an iPhone, its PC out of reach since before app-implementer was started, '
    "when app-implementer's P14 is tapped and swiped back from the edge, "
    'then Home shows.',
    (tester) async {
      final backend = teamBackend(chats: DecisionsPage.chats)
        ..decisionsHeld = Completer<void>().future;
      final push = await startPhone(tester, backend);
      backend.loseServer(after: const Duration(minutes: 1));
      await tapNotification(
        tester,
        push,
        CallItem(CallType.decision, member, decision: memberDecision.id),
      );
      final opened = find.byType(DecisionScreen).hitTestable();
      final before = opened.evaluate().length;

      final finger = await holdFromEdge(tester, from: onTheEdge, across: .7);
      await finger.up();
      await letPageSettle(tester);

      expect(
        (
          before: before,
          decisions: opened.evaluate().length,
          shows: phoneShows(tester),
        ),
        (before: 1, decisions: 0, shows: 'Home'),
      );
    },
    variant: iPhone,
  );
}
