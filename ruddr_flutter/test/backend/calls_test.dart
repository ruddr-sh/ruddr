import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/model/call.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/chat_thread.dart';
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

/// The calls each place the server heard on [watch] says the app showed;
/// null where it says nothing of them.
List<List<int>?> shownOn(
  ({StreamController<wire.CallEvent> stream, List<wire.AppPlace> places}) watch,
) => [for (final place in watch.places) place.shown];

/// The server saying it hears which calls the app showed (S834).
final hearsShown = wire.CallEvent(kind: wire.CallEventKind.hearsShown);

/// The server saying that, and that it tells which of the calls the app asks
/// about have gone (A643).
final tellsGone = wire.CallEvent(
  kind: wire.CallEventKind.hearsShown,
  tellsGone: true,
);

/// A desktop app behind another, call 41's notification standing there.
const asking = AppPlace(
  platform: TargetPlatform.windows,
  front: false,
  asks: [41],
);

/// The app reading Search's chat, in front on Windows.
const readingSearch = AppPlace(
  platform: TargetPlatform.windows,
  front: true,
  chat: ChatId(2),
);

/// The app there still, having shown you the calls [shown].
AppPlace readingSearchShown(List<int> shown) => AppPlace(
  platform: TargetPlatform.windows,
  front: true,
  chat: const ChatId(2),
  shown: shown,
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
      calls = Heard(
        backendOver(
          api,
        ).watchCalls(places.stream).where((news) => news is Call).cast<Call>(),
      );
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
      'when the server calls a check whose title names Jan 5 by the PC\'s clock, for a login that ends at 00:30 on Jan 6 by this device\'s, '
      'then the app has it with Jan 6 in its title (S846).',
      () async {
        await api.tellCall(
          called(
            screenCheck.copyWith(
              title: 'Log Claude in before Jan 5',
              titleDay: wire.SaidDay(
                said: 'Jan 5',
                at: DateTime(2027, 1, 6, 0, 30),
              ),
            ),
          ),
        );

        expect(calls.said.single.title, 'Log Claude in before Jan 6');
      },
    );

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
      "when it shows call 41, the server from before S834 having said nothing of it, "
      'then the server hears no word of what it showed.',
      () async {
        places.add(readingSearchShown([41]));
        await pumpEventQueue();

        expect(shownOn(api.callWatches.single), [null, null]);
      },
    );

    test(
      'when the server says it hears what the app shows, and the app shows call 41, '
      'then the server hears its place again at once, with none shown, then with call 41 (S834).',
      () async {
        await api.tellCall(hearsShown);
        places.add(readingSearchShown([41]));
        await pumpEventQueue();

        expect(shownOn(api.callWatches.single), [
          null,
          <int>[],
          [41],
        ]);
      },
    );

    test(
      'when the app showed call 41, and its stream opens again, on a server that says it hears it, '
      'then that server hears of call 41 once it said so, and not before (S834).',
      () async {
        await api.tellCall(hearsShown);
        places.add(readingSearchShown([41]));
        final opened = api.callsOpened;
        await api.close();
        await opened;
        await api.tellCall(hearsShown);

        expect(shownOn(api.callWatches.last), [
          null,
          [41],
        ]);
      },
    );

    test(
      "when the server calls a turn that answered in Observações's side thread 9, "
      'then the call names that thread (S834).',
      () async {
        await api.tellCall(
          called(
            screenCheck.copyWith(
              type: wire.CallType.finished,
              decisionId: null,
              decisionKind: null,
              threadId: 9,
            ),
          ),
        );

        expect(calls.said.single.item.thread, const ChatThreadId(9));
      },
    );

    test(
      'when the server calls a page\'s questions, decisions 7 and 8, as one, by 7, '
      'then the call stands for 8 too (S874).',
      () async {
        await api.tellCall(
          called(
            screenCheck.copyWith(
              decisionId: 7,
              also: [
                wire.CallNamed(type: wire.CallType.decision, decisionId: 8),
              ],
            ),
          ),
        );

        final item = calls.said.single.item;
        expect(
          [item.decision, for (final each in item.also) each.decision],
          const [DecisionId(7), DecisionId(8)],
        );
      },
    );

    test(
      "when Observações's decision opens over its chat, "
      'then the server hears that the decision is what you read (A674).',
      () async {
        places.add(
          const AppPlace(
            platform: TargetPlatform.windows,
            front: true,
            chat: ChatId(4),
            reads: ['decision:7'],
          ),
        );
        await pumpEventQueue();

        final told = api.callWatches.single.places.last;
        expect((told.chatId, told.reads?.join()), (4, 'decision:7'));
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

  test('Given the app you left, which showed call 41 to nobody, '
      'when it watches the calls, and the server says it hears those shown, '
      'then the server hears of 41 from then on alone (S838).', () async {
    final api = FakeApi();
    final places = StreamController<AppPlace>();
    addTearDown(places.close);
    Heard(backendOver(api).watchCalls(places.stream));

    places.add(
      const AppPlace(
        platform: TargetPlatform.windows,
        front: false,
        unseen: [41],
      ),
    );
    await pumpEventQueue();
    await api.tellCall(hearsShown);
    await pumpEventQueue();

    expect(
      [for (final place in api.callWatches.single.places) place.unseen],
      [
        null,
        [41],
      ],
    );
  });

  group(
    "Given a desktop app behind another, call 41's notification standing there,",
    () {
      late FakeApi api;
      late Heard<CallNews> heard;

      setUp(() async {
        api = FakeApi();
        final places = StreamController<AppPlace>();
        addTearDown(places.close);
        heard = Heard(backendOver(api).watchCalls(places.stream));
        places.add(asking);
        await pumpEventQueue();
      });

      test('when the server says it tells which calls have gone, '
          'then the server hears that the app asks about 41 (A643).', () async {
        await api.tellCall(tellsGone);
        await pumpEventQueue();

        expect(
          [for (final place in api.callWatches.single.places) place.asks],
          [
            null,
            [41],
          ],
        );
      });

      test(
        "when an older server says it hears the calls shown alone, "
        'then it hears of none asked about, and the app that it tells of none gone (A643).',
        () async {
          await api.tellCall(hearsShown);
          await pumpEventQueue();

          expect(
            (
              asks: [
                for (final place in api.callWatches.single.places) ?place.asks,
              ].length,
              told: heard.said.single,
            ),
            (asks: 0, told: const GonesTold(false)),
          );
        },
      );

      test('when the server says 41 has gone, '
          'then the app hears it (A643).', () async {
        await api.tellCall(tellsGone);
        await api.tellCall(
          wire.CallEvent(kind: wire.CallEventKind.gone, gone: [41]),
        );
        await pumpEventQueue();

        expect(heard.said, [
          const GonesTold(true),
          const CallsGone([41]),
        ]);
      });

      test(
        'when the line drops, and the server on it again says it tells which have gone, '
        'then the server hears once more that the app asks about 41 (A643).',
        () async {
          await api.tellCall(tellsGone);
          final opened = api.callsOpened;
          await api.close();
          await opened;
          await api.tellCall(tellsGone);
          await pumpEventQueue();

          expect(api.callWatches.last.places.last.asks, [41]);
        },
      );
    },
  );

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
