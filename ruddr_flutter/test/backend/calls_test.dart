import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/model/call.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/decision.dart';

import '../support/fake_api.dart';
import '../support/heard.dart';
import 'server_backend_test.dart' show backendOver;

/// Observações's screen, a check for you, as the server shows it in a toast.
final screenCheck = wire.CallView(
  id: 41,
  type: wire.CallType.decision,
  chatId: 4,
  decisionId: 31,
  at: DateTime.utc(2026, 11, 6, 17, 31),
  showAs: wire.CallShow.toast,
  chatName: 'Observações',
  avatarSeed: 'a2bu',
  projectName: 'field_notebook',
  decisionKind: wire.DecisionKind.check,
  title: 'Observações screen',
);

/// A call as the server sends it on the calls' stream.
wire.CallEvent called(wire.CallView view) =>
    wire.CallEvent(kind: wire.CallEventKind.call, call: view);

/// Each place the server heard on [watch], as its platform, whether in
/// front, and its chat.
List<(wire.DevicePlatform, bool, int?)> placesOn(
  ({StreamController<wire.CallEvent> stream, List<wire.AppPlace> places}) watch,
) => [
  for (final place in watch.places) (place.platform, place.front, place.chatId),
];

/// The app reading Search's chat, in front on Windows.
const readingSearch = AppPlace(
  platform: TargetPlatform.windows,
  front: true,
  chat: ChatId(2),
);

void main() {
  group('Given the app watching the calls, in front on Windows reading Search,', () {
    late FakeApi api;
    late StreamController<AppPlace> places;
    late Heard<Call> calls;

    setUp(() async {
      api = FakeApi();
      places = StreamController<AppPlace>();
      addTearDown(places.close);
      calls = Heard(backendOver(api).watchCalls(places.stream));
      places.add(readingSearch);
      await pumpEventQueue();
    });

    test('when the server calls a check on Observações, '
        'then the app has its item, its words and how to show it.', () async {
      await api.tellCall(called(screenCheck));
      final call = calls.said.single;

      expect(call.id, 41);
      expect(
        call.item,
        const CallItem(CallType.decision, ChatId(4), decision: DecisionId(31)),
      );
      expect(call.at, DateTime.utc(2026, 11, 6, 17, 31));
      expect(call.showAs, CallShow.toast);
      expect(
        (call.chatName, call.avatarSeed, call.project, call.title),
        ('Observações', 'a2bu', 'field_notebook', 'Observações screen'),
      );
      expect(call.kind, 'Ready to check');
    });

    test(
      "when the server calls an item of a kind the app doesn't know, before Observações's check, "
      "then the app has Observações's check alone.",
      () async {
        await api.tellCall(
          called(screenCheck.copyWith(id: 40, type: wire.CallType.unknown)),
        );
        await api.tellCall(called(screenCheck));

        expect([for (final call in calls.said) call.id], [41]);
      },
    );

    test(
      "when an event of a kind the app doesn't know comes with Observações's check, "
      'then the app has no call.',
      () async {
        await api.tellCall(
          wire.CallEvent(kind: wire.CallEventKind.unknown, call: screenCheck),
        );

        expect(calls.said, isEmpty);
      },
    );

    test(
      "when the server calls Observações's check with a way to show it the app doesn't know, "
      'then the app has the call, with no way to show it.',
      () async {
        await api.tellCall(
          called(screenCheck.copyWith(showAs: wire.CallShow.unknown)),
        );

        expect(calls.said.single.showAs, isNull);
      },
    );

    test(
      'when the app opens Observações, '
      'then the server hears its new place on the stream it watches.',
      () async {
        places.add(
          const AppPlace(
            platform: TargetPlatform.windows,
            front: true,
            chat: ChatId(4),
          ),
        );
        await pumpEventQueue();

        expect(placesOn(api.callWatches.single), [
          (wire.DevicePlatform.windows, true, 2),
          (wire.DevicePlatform.windows, true, 4),
        ]);
      },
    );

    test(
      'when the connection drops, '
      'then the stream the app watches again starts with its place, at once.',
      () async {
        final opened = api.callsOpened;
        await api.close();
        await opened;

        expect(placesOn(api.callWatches.last), [
          (wire.DevicePlatform.windows, true, 2),
        ]);
      },
    );

    test(
      'when the connection drops and the server calls the check on the stream watched again, '
      'then the app has the call.',
      () async {
        final opened = api.callsOpened;
        await api.close();
        await opened;
        await api.tellCall(called(screenCheck));

        expect([for (final call in calls.said) call.id], [41]);
      },
    );
  });

  group("Given the server's call of Observações's check,", () {
    late FakeApi api;

    setUp(() {
      api = FakeApi()
        ..callReads[(4, wire.CallType.decision, 31, null)] = screenCheck
            .copyWith(showAs: null);
    });

    test("when the phone reads the check's call, "
        'then it has its words.', () async {
      final call = await backendOver(api).readCall(
        const CallItem(CallType.decision, ChatId(4), decision: DecisionId(31)),
      );

      expect(
        (call?.heading, call?.title),
        ('Observações · Ready to check', 'Observações screen'),
      );
    });

    test('when the phone reads the call of a decision the server has none of, '
        'then it has no call.', () async {
      final call = await backendOver(api).readCall(
        const CallItem(CallType.decision, ChatId(4), decision: DecisionId(30)),
      );

      expect(call, isNull);
    });
  });

  test('Given a phone with an FCM token, '
      'when it registers the token, '
      'then the server registers it as an Android push target.', () async {
    final api = FakeApi();

    await backendOver(api).registerDevice('fcm-token-1');

    expect(api.calls, [
      ['registerDevice', wire.DevicePlatform.android, 'fcm-token-1'],
    ]);
  });

  group('Given an iPhone with an FCM token,', () {
    setUp(() => debugDefaultTargetPlatformOverride = TargetPlatform.iOS);

    tearDown(() => debugDefaultTargetPlatformOverride = null);

    test('when it registers the token, '
        'then the server registers it as an iOS push target.', () async {
      final api = FakeApi();

      await backendOver(api).registerDevice('fcm-token-2');

      expect(api.calls, [
        ['registerDevice', wire.DevicePlatform.iOS, 'fcm-token-2'],
      ]);
    });
  });

  test('Given the app in front on a Linux desktop, reading Search, '
      'when it watches the calls, '
      'then the server hears its place on Linux.', () async {
    final api = FakeApi();
    final places = StreamController<AppPlace>();
    addTearDown(places.close);
    Heard(backendOver(api).watchCalls(places.stream));

    places.add(
      const AppPlace(
        platform: TargetPlatform.linux,
        front: true,
        chat: ChatId(2),
      ),
    );
    await pumpEventQueue();

    expect(placesOn(api.callWatches.single), [
      (wire.DevicePlatform.linux, true, 2),
    ]);
  });

  test('Given the app in front on a Mac, reading Search, '
      'when it watches the calls, '
      'then the server hears its place on macOS.', () async {
    final api = FakeApi();
    final places = StreamController<AppPlace>();
    addTearDown(places.close);
    Heard(backendOver(api).watchCalls(places.stream));

    places.add(
      const AppPlace(
        platform: TargetPlatform.macOS,
        front: true,
        chat: ChatId(2),
      ),
    );
    await pumpEventQueue();

    expect(placesOn(api.callWatches.single), [
      (wire.DevicePlatform.macOS, true, 2),
    ]);
  });
}
