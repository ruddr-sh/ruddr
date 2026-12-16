import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/machine.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import 'app.dart';
import 'machine_fixtures.dart';
import 'picker_fixtures.dart';

/// The limits page's `#pin` (design/subscriptions/limits.html; S221,
/// A166): an agent's card at 11:12 on Friday 27 November 2026, with
/// Claude's two subscriptions, Main, the stored login, and Second, a token.
/// Design pages, kestrel's coordinator on Claude running Opus · max (design
/// page 12), stands in the page's app-implementer's place.
abstract final class LimitsPin {
  /// When the page's lines were drawn.
  static final now = DateTime(2026, 11, 27, 11, 12);

  /// When Main's week comes back: Monday at 11:00.
  static final mainBack = DateTime(2026, 11, 30, 11);

  /// Main, the stored login, with no week left until [mainBack].
  static final mainOut = Subscription(
    vendor: AgentKind.claude,
    name: 'Main',
    login: true,
    outUntil: mainBack,
    weekOutUntil: mainBack,
    weekOutWindow: RoomWindow.week,
  );

  /// Main, with room.
  static const main = Subscription(
    vendor: AgentKind.claude,
    name: 'Main',
    login: true,
  );

  /// Second, a token, with room.
  static const second = Subscription(
    vendor: AgentKind.claude,
    name: 'Second',
    id: 2,
  );

  /// Design pages at rest on [subscription].
  static Chat designPagesOn(String subscription) =>
      PickerPage.designPages.copyWith(subscription: subscription);

  /// A backend at [now] with [chat] in Design pages' place among design
  /// page 12's rail, its thread [thread], else Design pages' own, and
  /// [subscriptions] as Claude's.
  static FakeBackend backend(
    Chat chat, {
    required List<Subscription> subscriptions,
    List<ThreadItem>? thread,
  }) => FakeBackend(
    chats: [chat, ...PickerPage.others],
    threads: {chat.id: thread ?? PickerPage.thread},
    machine: ProvidersDrawn.machine.copyWith(subscriptions: subscriptions),
    clock: drawingClock(now),
  );
}
