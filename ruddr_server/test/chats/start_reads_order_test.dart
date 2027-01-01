import 'dart:async';

import 'package:ruddr_server/src/chats/start_reads.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';

/// A chat that shows holds back the reads not begun until its own ends
/// (S520; StartReads): the start's reads and each device's stream's builds
/// of the chats' models, the chat you look at first, then the rest, the
/// most recently active first, a few at a time. A test that holds a read
/// lets go of it and waits for the reads to end as it ends: a batch runs
/// the next files in the same isolate, where a read still held fails its
/// wait minutes after its test passed (S560).
void main() {
  const leastRecent = 1;
  const middle = 2;
  const newest = 3;

  test(
    'Given the start\'s reads told as a device shows a chat, and a device\'s stream of its own, '
    'when one device shows a chat, a stream opens on another, and a third is told on a stream\'s order alone, '
    'then the first two are told, each with the chats shown by then (S1022).',
    () {
      final reads = StartReads(activityOf: (_) => null);
      addTearDown(reads.close);
      final told = <List<int>>[];
      reads.showed = () => told.add([...reads.shown]);
      final device = reads.alike(device: 3);
      addTearDown(device.close);

      reads
        ..show(leastRecent, device: 1)
        ..opensOn(middle, device: 2);
      device.show(newest, device: 3);

      expect(told, [
        [leastRecent],
        [leastRecent, middle],
      ]);
    },
  );

  group(
    'Given the reads of three chats asked, two at a time, the least recently active chat shown, its read held,',
    () {
      late StartReads reads;
      late Completer<void> shownRead;
      late List<int> begun;

      setUp(() {
        final activity = {
          leastRecent: DateTime.utc(2026, 12, 18, 9),
          middle: DateTime.utc(2026, 12, 18, 10),
          newest: DateTime.utc(2026, 12, 18, 11),
        };
        reads = StartReads(
          activityOf: (chatId) => activity[chatId],
          atOnce: 2,
        )..show(leastRecent);
        shownRead = Completer<void>();
        begun = <int>[];
        for (final chatId in [leastRecent, middle, newest]) {
          unawaited(
            reads.run(chatId, () async {
              begun.add(chatId);
              if (chatId == leastRecent) {
                await untilDone(shownRead.future, 'the shown read to end');
              }
            }),
          );
        }
      });

      tearDown(() async {
        if (!shownRead.isCompleted) shownRead.complete();
        await reads.idle;
      });

      test(
        'when the reads are taken, '
        'then only the shown chat\'s begins, though two may run at once.',
        () async {
          await pumpEventQueue();

          expect(begun, [leastRecent]);
        },
      );

      test(
        'when the reads are taken, and the shown chat\'s ends, '
        'then the other two begin, the most recently active chat\'s first.',
        () async {
          await pumpEventQueue();
          shownRead.complete();
          await reads.idle;

          expect(begun, [leastRecent, newest, middle]);
        },
      );
    },
  );

  group(
    'Given two devices that show two chats, and a third chat\'s read asked before theirs, one at a time,',
    () {
      late StartReads reads;
      late Completer<void> shownReads;
      late List<int> begun;

      setUp(() {
        reads =
            StartReads(
                activityOf: (chatId) => chatId == newest
                    ? DateTime.utc(2026, 12, 18, 11)
                    : DateTime.utc(2026, 12, 18, 9),
                atOnce: 1,
              )
              ..show(leastRecent, device: 1)
              ..show(middle, device: 2);
        shownReads = Completer<void>();
        begun = <int>[];
        for (final chatId in [newest, leastRecent, middle]) {
          unawaited(
            reads.run(chatId, () async {
              begun.add(chatId);
              if (chatId != newest) {
                await untilDone(shownReads.future, 'the shown reads to end');
              }
            }),
          );
        }
      });

      tearDown(() async {
        if (!shownReads.isCompleted) shownReads.complete();
        await reads.idle;
      });

      test(
        'when the reads are taken, '
        'then the two shown chats\' run at once, and the third\'s waits (S840).',
        () async {
          await pumpEventQueue();

          expect(begun, unorderedEquals([leastRecent, middle]));
        },
      );
    },
  );

  group(
    'Given a coordinator\'s chat with one member, a newer chat of no team, and the reads of all three asked while a read that began before them is held, one at a time,',
    () {
      const coordinator = leastRecent;
      const member = middle;
      late StartReads reads;
      late Completer<void> earlier;
      late List<int> begun;

      setUp(() async {
        final activity = {
          coordinator: DateTime.utc(2026, 12, 18, 9),
          member: DateTime.utc(2026, 12, 18, 10),
          newest: DateTime.utc(2026, 12, 18, 11),
        };
        reads = StartReads(
          activityOf: (chatId) => activity[chatId],
          coordinatorOf: (chatId) => chatId == member ? coordinator : null,
          atOnce: 1,
        );
        earlier = Completer<void>();
        begun = <int>[];
        unawaited(
          reads.run(4, () async {
            await untilDone(earlier.future, 'the earlier read to end');
          }),
        );
        // It begins on a later turn, and takes what goes first then.
        await pumpEventQueue();
        for (final chatId in [newest, member, coordinator]) {
          unawaited(reads.run(chatId, () async => begun.add(chatId)));
        }
      });

      tearDown(() async {
        if (!earlier.isCompleted) earlier.complete();
        await reads.idle;
      });

      test(
        'when a device shows the coordinator\'s chat, and the earlier read ends, '
        'then its read goes first, its member\'s next, and the newer chat\'s last (S840).',
        () async {
          reads.show(coordinator);
          earlier.complete();
          await reads.idle;

          expect(begun, [coordinator, member, newest]);
        },
      );

      test(
        'when a device shows the coordinator\'s chat, the earlier read still held, '
        'then its read and its member\'s run without waiting for it, and the newer chat\'s waits (S840).',
        () async {
          reads.show(coordinator);
          await pumpEventQueue();

          expect(begun, [coordinator, member]);
        },
      );
    },
  );

  group(
    'Given a coordinator\'s chat with six members, their reads asked two at a time, two of other chats\' held, and each member\'s held as it runs,',
    () {
      const coordinator = 1;
      const members = [11, 12, 13, 14, 15, 16];
      late StartReads reads;
      late Completer<void> held;
      late List<int> begun;

      setUp(() async {
        reads = StartReads(
          activityOf: (chatId) => DateTime.utc(2026, 12, 18, 9, chatId),
          coordinatorOf: (chatId) =>
              members.contains(chatId) ? coordinator : null,
          atOnce: 2,
        );
        held = Completer<void>();
        begun = <int>[];
        for (final other in [21, 22]) {
          unawaited(
            reads.run(other, () => untilDone(held.future, 'the others\' end')),
          );
        }
        // They begin on a later turn.
        await pumpEventQueue();
        for (final member in members) {
          unawaited(
            reads.run(member, () async {
              begun.add(member);
              await untilDone(held.future, 'the member\'s end');
            }),
          );
        }
      });

      tearDown(() async {
        if (!held.isCompleted) held.complete();
        await reads.idle;
      });

      test(
        'when a device shows the coordinator\'s chat, '
        'then two members\' reads run past the others, the latest active first, and the rest wait for theirs (S840).',
        () async {
          reads.show(coordinator);
          await pumpEventQueue();

          expect(begun, [16, 15]);
        },
      );
    },
  );

  group(
    'Given a coordinator\'s chat shown, its own reads over, two of its three members\' reads running and held, two at a time, the third\'s waiting, and a read of a chat of no team waiting behind it,',
    () {
      const coordinator = 1;
      const members = [11, 12, 13];
      const other = 21;
      late StartReads reads;
      late Completer<void> held;
      late Future<void> othersRead;
      late List<int> begun;

      setUp(() async {
        reads = StartReads(
          activityOf: (chatId) => DateTime.utc(2026, 12, 18, 9, chatId),
          coordinatorOf: (chatId) =>
              members.contains(chatId) ? coordinator : null,
          atOnce: 2,
        )..show(coordinator);
        held = Completer<void>();
        begun = <int>[];
        for (final member in members) {
          unawaited(
            reads.run(member, () async {
              begun.add(member);
              await untilDone(held.future, 'the member\'s end');
            }),
          );
        }
        othersRead = reads.run(other, () async => begun.add(other));
        await pumpEventQueue();
      });

      tearDown(() async {
        if (!held.isCompleted) held.complete();
        await reads.idle;
      });

      test(
        'when something waits for that chat\'s read, '
        'then it begins past the two held, and the third member\'s still waits (S984).',
        () async {
          final before = [...begun];
          unawaited(reads.awaited(other, othersRead));
          await pumpEventQueue();

          expect(
            [before, begun],
            [
              [13, 12],
              [13, 12, other],
            ],
          );
        },
      );
    },
  );

  group(
    'Given the least recently active chat shown, its read running and held, and the reads of two newer chats asked, two at a time,',
    () {
      late StartReads reads;
      late Completer<void> shownRead;
      late Future<void> middlesRead;
      late List<int> begun;

      setUp(() async {
        final activity = {
          leastRecent: DateTime.utc(2026, 12, 18, 9),
          middle: DateTime.utc(2026, 12, 18, 10),
          newest: DateTime.utc(2026, 12, 18, 11),
        };
        reads = StartReads(
          activityOf: (chatId) => activity[chatId],
          atOnce: 2,
        )..show(leastRecent);
        shownRead = Completer<void>();
        begun = <int>[];
        unawaited(
          reads.run(leastRecent, () async {
            begun.add(leastRecent);
            await untilDone(shownRead.future, 'the shown read to end');
          }),
        );
        unawaited(reads.run(newest, () async => begun.add(newest)));
        middlesRead = reads.run(middle, () async => begun.add(middle));
        await pumpEventQueue();
      });

      tearDown(() async {
        if (!shownRead.isCompleted) shownRead.complete();
        await reads.idle;
      });

      test(
        'when something waits for the middle one\'s read, '
        'then it begins while the shown chat\'s runs, and the newest\'s still waits (S984).',
        () async {
          final before = [...begun];
          unawaited(reads.awaited(middle, middlesRead));
          await pumpEventQueue();

          expect(
            [before, begun],
            [
              [leastRecent],
              [leastRecent, middle],
            ],
          );
        },
      );
    },
  );

  group(
    'Given the reads of three chats asked, one at a time once the test lets them go, the least recently active chat shown, and something waiting for the middle one\'s,',
    () {
      late StartReads reads;
      late Completer<void> letGo;
      late List<int> begun;

      setUp(() async {
        final activity = {
          leastRecent: DateTime.utc(2026, 12, 18, 9),
          middle: DateTime.utc(2026, 12, 18, 10),
          newest: DateTime.utc(2026, 12, 18, 11),
        };
        letGo = Completer<void>();
        reads = StartReads(
          activityOf: (chatId) => activity[chatId],
          atOnce: 1,
          pace: () => letGo.future,
        )..show(leastRecent);
        begun = <int>[];
        unawaited(reads.run(newest, () async => begun.add(newest)));
        final middlesRead = reads.run(middle, () async => begun.add(middle));
        unawaited(reads.awaited(middle, middlesRead));
        unawaited(reads.run(leastRecent, () async => begun.add(leastRecent)));
      });

      tearDown(() async {
        if (!letGo.isCompleted) letGo.complete();
        await reads.idle;
      });

      test(
        'when the test lets them go, '
        'then the shown chat\'s begins first, then the one waited for, then the newest\'s (S984).',
        () async {
          letGo.complete();
          await reads.idle;

          expect(begun, [leastRecent, middle, newest]);
        },
      );
    },
  );

  test(
    'Given a phone\'s stream opening on the least recently active of two chats, and another of its streams opening on it as the connection comes back, '
    'when the first stream ends, and both chats\' reads are asked, '
    'then the chat it opened on goes first still (S840).',
    () async {
      final activity = {
        leastRecent: DateTime.utc(2026, 12, 18, 9),
        newest: DateTime.utc(2026, 12, 18, 11),
      };
      final reads = StartReads(
        activityOf: (chatId) => activity[chatId],
        atOnce: 1,
      );
      final first = reads.show(leastRecent, device: 7);
      reads.show(leastRecent, device: 7);
      final begun = <int>[];

      reads.hide(leastRecent, device: 7, place: first);
      for (final chatId in [newest, leastRecent]) {
        unawaited(reads.run(chatId, () async => begun.add(chatId)));
      }
      await reads.idle;

      expect(begun, [leastRecent, newest]);
    },
  );

  group(
    'Given a phone\'s stream building one model at a time, a chat of no team\'s held, and those of a newer chat and of a coordinator\'s member asked,',
    () {
      const coordinator = leastRecent;
      const member = middle;
      late StartReads start;
      late StartReads phone;
      late Completer<void> held;
      late List<int> begun;

      setUp(() async {
        final activity = {
          coordinator: DateTime.utc(2026, 12, 18, 9),
          member: DateTime.utc(2026, 12, 18, 10),
          newest: DateTime.utc(2026, 12, 18, 11),
        };
        start = StartReads(
          activityOf: (chatId) => activity[chatId],
          coordinatorOf: (chatId) => chatId == member ? coordinator : null,
        );
        phone = start.alike(device: 7, atOnce: 1);
        held = Completer<void>();
        begun = <int>[];
        unawaited(
          phone.run(4, () => untilDone(held.future, 'the held build')),
        );
        // It begins on a later turn.
        await pumpEventQueue();
        for (final chatId in [newest, member]) {
          unawaited(phone.run(chatId, () async => begun.add(chatId)));
        }
      });

      tearDown(() async {
        if (!held.isCompleted) held.complete();
        await phone.idle;
        phone.close();
      });

      test(
        'when the phone shows the coordinator\'s chat, the build still held, '
        'then the member\'s model is built past it, and the newer chat\'s waits (S840).',
        () async {
          start.show(coordinator, device: 7);
          await pumpEventQueue();

          expect(begun, [member]);
        },
      );
    },
  );

  group(
    'Given three chats\' reads asked while an earlier one is held, one at a time, the agent of the least recently active at work, the others\' at rest,',
    () {
      late StartReads reads;
      late Completer<void> earlier;
      late List<int> begun;

      setUp(() {
        final activity = {
          leastRecent: DateTime.utc(2026, 12, 18, 9),
          middle: DateTime.utc(2026, 12, 18, 10),
          newest: DateTime.utc(2026, 12, 18, 11),
        };
        reads = StartReads(
          activityOf: (chatId) => activity[chatId],
          atWork: (chatId) => chatId == leastRecent,
          atOnce: 1,
        );
        earlier = Completer<void>();
        begun = <int>[];
        unawaited(
          reads.run(4, () async {
            await untilDone(earlier.future, 'the earlier read to end');
          }),
        );
        for (final chatId in [middle, newest, leastRecent]) {
          unawaited(reads.run(chatId, () async => begun.add(chatId)));
        }
      });

      tearDown(() async {
        if (!earlier.isCompleted) earlier.complete();
        await reads.idle;
      });

      test(
        'when the earlier read ends, no chat showing, '
        'then the one at work goes first, then the others by last use (S840).',
        () async {
          earlier.complete();
          await reads.idle;

          expect(begun, [leastRecent, newest, middle]);
        },
      );
    },
  );

  group(
    'Given the reads of two chats asked, one at a time, the first asked in one zone and held, the second in another,',
    () {
      late Completer<void> firstRead;
      late Future<Object?> secondsZone;

      setUp(() {
        final reads = StartReads(activityOf: (_) => null, atOnce: 1);
        firstRead = Completer<void>();
        runZoned(
          () => unawaited(
            reads.run(1, () async {
              await untilDone(firstRead.future, 'the first read to end');
            }),
          ),
          zoneValues: {#asker: 'first'},
        );
        secondsZone = runZoned(
          () => reads.run(2, () async => Zone.current[#asker]),
          zoneValues: {#asker: 'second'},
        );
      });

      test(
        'when the first read ends, '
        'then the second runs in the zone it was asked in.',
        () async {
          firstRead.complete();
          final zone = await untilDone(secondsZone, 'the second read');

          expect(zone, 'second');
        },
      );
    },
  );

  group(
    'Given the least recently active chat shown, its own read of its turn running and held, and a newer chat\'s read asked, one at a time,',
    () {
      late StartReads reads;
      late Completer<void> turnRead;
      late List<int> begun;
      late Future<void> opening;

      setUp(() {
        reads = StartReads(
          activityOf: (chatId) => chatId == newest
              ? DateTime.utc(2026, 12, 18, 11)
              : DateTime.utc(2026, 12, 18, 9),
          atOnce: 1,
        )..show(leastRecent);
        turnRead = Completer<void>();
        begun = <int>[];
        opening = reads.opening(leastRecent, () async {
          await untilDone(turnRead.future, 'the shown turn\'s read to end');
        });
        unawaited(reads.run(newest, () async => begun.add(newest)));
      });

      tearDown(() async {
        if (!turnRead.isCompleted) turnRead.complete();
        await reads.idle;
      });

      test(
        'when the reads are taken, '
        'then the newer chat\'s waits while the shown chat\'s own read runs.',
        () async {
          await pumpEventQueue();

          expect(begun, isEmpty);
        },
      );

      test(
        'when the reads are taken, and the shown chat\'s own read ends, '
        'then the newer chat\'s begins.',
        () async {
          await pumpEventQueue();
          turnRead.complete();
          await untilDone(opening, 'the shown turn\'s read');
          await reads.idle;

          expect(begun, [newest]);
        },
      );
    },
  );

  group(
    'Given the least recently active chat shown, its read running and held, and a newer chat\'s read asked, two at a time,',
    () {
      late StartReads reads;
      late Completer<void> shownRead;
      late List<int> begun;

      setUp(() {
        reads = StartReads(activityOf: (_) => null, atOnce: 2)
          ..show(leastRecent);
        shownRead = Completer<void>();
        begun = <int>[];
        unawaited(
          reads.run(leastRecent, () async {
            await untilDone(shownRead.future, 'the shown read to end');
          }),
        );
        unawaited(reads.run(newest, () async => begun.add(newest)));
      });

      tearDown(() async {
        if (!shownRead.isCompleted) shownRead.complete();
        await reads.idle;
      });

      test(
        'when the chat stops showing, its read still running, '
        'then the newer chat\'s begins.',
        () async {
          await pumpEventQueue();
          reads.hide(leastRecent);
          await pumpEventQueue();

          expect(begun, [newest]);
        },
      );
    },
  );

  group(
    'Given the least recently active chat shown, its read waiting to be ready, as for its tail to open, and a newer chat\'s read ready, two at a time,',
    () {
      late StartReads reads;
      late Completer<void> tailOpens;
      late List<int> begun;

      setUp(() {
        reads = StartReads(
          activityOf: (chatId) => chatId == newest
              ? DateTime.utc(2026, 12, 18, 11)
              : DateTime.utc(2026, 12, 18, 9),
          atOnce: 2,
        )..show(leastRecent);
        tailOpens = Completer<void>();
        begun = <int>[];
        unawaited(
          reads.run(
            leastRecent,
            () async => begun.add(leastRecent),
            ready: tailOpens.future,
          ),
        );
        unawaited(reads.run(newest, () async => begun.add(newest)));
      });

      test(
        'when the reads are taken, and the shown chat\'s gets ready, '
        'then the shown chat\'s begins first, the newer one\'s waiting until then.',
        () async {
          await pumpEventQueue();
          final beforeReady = [...begun];
          tailOpens.complete();
          await reads.idle;

          expect(
            [beforeReady, begun],
            [
              isEmpty,
              [leastRecent, newest],
            ],
          );
        },
      );
    },
  );

  group(
    'Given the least recently active chat shown, its read waiting to be ready, as for its tail to open, and a newer chat\'s read ready, one at a time,',
    () {
      late StartReads reads;
      late Completer<void> tailOpens;
      late List<int> begun;

      setUp(() {
        reads = StartReads(
          activityOf: (chatId) => chatId == newest
              ? DateTime.utc(2026, 12, 18, 11)
              : DateTime.utc(2026, 12, 18, 9),
          atOnce: 1,
        )..show(leastRecent);
        tailOpens = Completer<void>();
        begun = <int>[];
        unawaited(
          reads.run(
            leastRecent,
            () async => begun.add(leastRecent),
            ready: tailOpens.future,
          ),
        );
        unawaited(reads.run(newest, () async => begun.add(newest)));
      });

      test(
        'when the newer chat shows in its place before it gets ready, and it gets ready then, '
        'then the newer chat\'s read begins first.',
        () async {
          await pumpEventQueue();
          reads.show(newest);
          tailOpens.complete();
          await reads.idle;

          expect(begun, [newest, leastRecent]);
        },
      );
    },
  );

  group(
    'Given the least recently active chat shown, its read waiting to be ready, as for its tail to open, two at a time,',
    () {
      late StartReads reads;
      late Completer<void> tailOpens;
      late Completer<void> newerRead;
      late List<int> begun;

      setUp(() {
        reads = StartReads(
          activityOf: (chatId) => chatId == newest
              ? DateTime.utc(2026, 12, 18, 11)
              : DateTime.utc(2026, 12, 18, 9),
          atOnce: 2,
        )..show(leastRecent);
        tailOpens = Completer<void>();
        newerRead = Completer<void>();
        begun = <int>[];
        unawaited(
          reads.run(
            leastRecent,
            () async => begun.add(leastRecent),
            ready: tailOpens.future,
          ),
        );
      });

      tearDown(() async {
        if (!newerRead.isCompleted) newerRead.complete();
        await reads.idle;
      });

      test(
        'when a newer chat shows in its place, its read asked and running, held, and the first gets ready then, '
        'then the first chat\'s read waits for the newer one\'s to end.',
        () async {
          reads.show(newest);
          unawaited(
            reads.run(newest, () async {
              begun.add(newest);
              await untilDone(newerRead.future, 'the newer read to end');
            }),
          );
          await pumpEventQueue();
          tailOpens.complete();
          await pumpEventQueue();
          final whileNewerRan = [...begun];
          newerRead.complete();
          await reads.idle;

          expect(
            [whileNewerRan, begun],
            [
              [newest],
              [newest, leastRecent],
            ],
          );
        },
      );
    },
  );

  group(
    'Given two devices\' orders of the same reads, alike, one at a time, the desktop showing the least recently active chat and the phone the middle one,',
    () {
      late List<int> desktopBegun;
      late List<int> phoneBegun;
      late StartReads desktop;
      late StartReads phone;

      setUp(() {
        final activity = {
          leastRecent: DateTime.utc(2026, 12, 18, 9),
          middle: DateTime.utc(2026, 12, 18, 10),
          newest: DateTime.utc(2026, 12, 18, 11),
        };
        const desktopApp = 1;
        const phoneApp = 2;
        final start = StartReads(activityOf: (chatId) => activity[chatId])
          ..show(leastRecent, device: desktopApp)
          ..show(middle, device: phoneApp);
        desktop = start.alike(device: desktopApp, atOnce: 1);
        phone = start.alike(device: phoneApp, atOnce: 1);
        desktopBegun = <int>[];
        phoneBegun = <int>[];
        for (final chatId in [leastRecent, middle, newest]) {
          unawaited(desktop.run(chatId, () async => desktopBegun.add(chatId)));
          unawaited(phone.run(chatId, () async => phoneBegun.add(chatId)));
        }
      });

      test(
        'when each takes its reads, '
        'then each takes its own device\'s shown chat first, then the most recently active.',
        () async {
          await desktop.idle;
          await phone.idle;

          expect(
            [desktopBegun, phoneBegun],
            [
              [leastRecent, newest, middle],
              [middle, newest, leastRecent],
            ],
          );
        },
      );
    },
  );

  group(
    'Given the desktop showing the least recently active chat, its stream\'s order of reads open,',
    () {
      late StartReads start;
      late StartReads stream;

      setUp(() {
        const desktopApp = 1;
        start = StartReads(
          activityOf: (chatId) => chatId == newest
              ? DateTime.utc(2026, 12, 18, 11)
              : DateTime.utc(2026, 12, 18, 9),
          atOnce: 1,
        )..show(leastRecent, device: desktopApp);
        stream = start.alike(device: desktopApp);
      });

      test(
        'when its stream ends, as its connection drops, and the start reads both chats, '
        'then the newer chat\'s goes first: the desktop shows none.',
        () async {
          stream.close();
          final begun = <int>[];
          for (final chatId in [leastRecent, newest]) {
            unawaited(start.run(chatId, () async => begun.add(chatId)));
          }
          await start.idle;

          expect(begun, [newest, leastRecent]);
        },
      );
    },
  );

  group(
    'Given the phone showing the least recently active chat, its stream\'s order of reads open,',
    () {
      const phoneApp = 2;
      late StartReads start;
      late StartReads stream;

      setUp(() {
        start = StartReads(
          activityOf: (chatId) => chatId == newest
              ? DateTime.utc(2026, 12, 18, 11)
              : DateTime.utc(2026, 12, 18, 9),
          atOnce: 1,
        )..show(leastRecent, device: phoneApp);
        stream = start.alike(device: phoneApp);
      });

      test(
        'when another stream of the phone\'s opens, as its connection comes back before the server sees it drop, '
        'and the old one ends then, and the start reads both chats, '
        'then the newer chat\'s goes first: the phone shows none till it tells again.',
        () async {
          final again = start.alike(device: phoneApp);
          addTearDown(again.close);
          stream.close();
          final begun = <int>[];
          for (final chatId in [leastRecent, newest]) {
            unawaited(start.run(chatId, () async => begun.add(chatId)));
          }
          await start.idle;

          expect(begun, [newest, leastRecent]);
        },
      );
    },
  );

  group(
    'Given the reads of five chats asked, no number at once given, each held as it runs,',
    () {
      late StartReads reads;
      late Map<int, Completer<void>> ends;
      late List<int> begun;

      setUp(() {
        // The higher a chat's number, the more recently active it is.
        reads = StartReads(
          activityOf: (chatId) => DateTime.utc(2026, 12, 24, 9 + chatId),
        );
        ends = {
          for (var chatId = 1; chatId <= 5; chatId++) chatId: Completer(),
        };
        begun = <int>[];
        for (final MapEntry(key: chatId, value: end) in ends.entries) {
          unawaited(
            reads.run(chatId, () async {
              begun.add(chatId);
              await untilDone(end.future, 'chat $chatId\'s read to end');
            }),
          );
        }
      });

      tearDown(() async {
        for (final end in ends.values) {
          if (!end.isCompleted) end.complete();
        }
        await reads.idle;
      });

      test(
        'when the reads are taken, '
        'then the four most recently active chats\' run at once, whatever the machine\'s cores, and the fifth waits (S715).',
        () async {
          await pumpEventQueue();

          expect(begun, [5, 4, 3, 2]);
        },
      );

      test(
        'when the reads are taken, and one of them ends, '
        'then the fifth chat\'s begins.',
        () async {
          await pumpEventQueue();
          ends[3]!.complete();
          await pumpEventQueue();

          expect(begun, [5, 4, 3, 2, 1]);
        },
      );
    },
  );

  group(
    'Given four long reads running, as many as run at once, and the reads of two other chats waiting,',
    () {
      const leastRecentWaits = 1;
      const newestWaits = 6;
      late StartReads reads;
      late Completer<void> longReadsEnd;
      late List<int> begun;

      setUp(() async {
        reads = StartReads(
          activityOf: (chatId) => DateTime.utc(2026, 12, 24, 9 + chatId),
        );
        longReadsEnd = Completer<void>();
        begun = <int>[];
        for (final chatId in [2, 3, 4, 5]) {
          unawaited(
            reads.run(
              chatId,
              () => untilDone(longReadsEnd.future, 'the long reads to end'),
            ),
          );
        }
        await pumpEventQueue();
        for (final chatId in [leastRecentWaits, newestWaits]) {
          unawaited(reads.run(chatId, () async => begun.add(chatId)));
        }
        await pumpEventQueue();
      });

      tearDown(() async {
        if (!longReadsEnd.isCompleted) longReadsEnd.complete();
        await reads.idle;
      });

      test(
        'when a device shows the least recently active of the two, '
        'then its read runs at once, the four still running, and the other one\'s waits (S715).',
        () async {
          reads.show(leastRecentWaits);
          await pumpEventQueue();

          expect(begun, [leastRecentWaits]);
        },
      );

      test(
        'when a device shows it, and shows none again before its read begins, '
        'then both wait for the four.',
        () async {
          reads
            ..show(leastRecentWaits)
            ..hide(leastRecentWaits);
          await pumpEventQueue();

          expect(begun, isEmpty);
        },
      );
    },
  );

  group(
    'Given the desktop\'s stream and the phone\'s, each with four builds running, as many as run at once, and one chat\'s waiting on both,',
    () {
      const desktopApp = 1;
      const phoneApp = 2;
      const waiting = 5;
      late StartReads start;
      late Completer<void> buildsEnd;
      late List<int> begunOn;

      setUp(() async {
        start = StartReads(activityOf: (_) => null);
        buildsEnd = Completer<void>();
        begunOn = <int>[];
        for (final app in [desktopApp, phoneApp]) {
          final stream = start.alike(device: app);
          addTearDown(stream.close);
          for (final chatId in [1, 2, 3, 4]) {
            unawaited(
              stream.run(
                chatId,
                () => untilDone(buildsEnd.future, 'the builds to end'),
              ),
            );
          }
          await pumpEventQueue();
          unawaited(stream.run(waiting, () async => begunOn.add(app)));
        }
        await pumpEventQueue();
      });

      tearDown(() async {
        if (!buildsEnd.isCompleted) buildsEnd.complete();
        await start.idle;
      });

      test(
        'when the desktop shows that chat, '
        'then its build runs at once on the desktop\'s stream, and waits on the phone\'s.',
        () async {
          start.show(waiting, device: desktopApp);
          await pumpEventQueue();

          expect(begunOn, [desktopApp]);
        },
      );
    },
  );

  group(
    'Given none of the start\'s reads left, and a device\'s stream with a build running and held,',
    () {
      late StartReads stream;
      late Completer<void> buildEnds;
      late bool goesOn;

      setUp(() async {
        final start = StartReads(activityOf: (_) => null);
        stream = start.alike(device: 1);
        addTearDown(stream.close);
        buildEnds = Completer<void>();
        unawaited(
          stream.run(
            newest,
            () => untilDone(buildEnds.future, 'the build to end'),
          ),
        );
        await pumpEventQueue();
        goesOn = false;
        unawaited(start.idle.then((_) => goesOn = true));
      });

      tearDown(() async {
        if (!buildEnds.isCompleted) buildEnds.complete();
        await stream.idle;
      });

      test(
        'when the build runs on, '
        'then what goes behind the start\'s reads waits for it (S715).',
        () async {
          await pumpEventQueue();

          expect(goesOn, isFalse);
        },
      );

      test(
        'when the build ends, '
        'then what goes behind the start\'s reads goes on.',
        () async {
          buildEnds.complete();
          await pumpEventQueue();

          expect(goesOn, isTrue);
        },
      );

      test(
        'when the stream ends with its build under way, as its connection drops, '
        'then what goes behind the start\'s reads goes on.',
        () async {
          stream.close();
          await pumpEventQueue();

          expect(goesOn, isTrue);
        },
      );
    },
  );
}
