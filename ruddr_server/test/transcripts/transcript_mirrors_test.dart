import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/server_hc.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/grok/grok_adapter.dart';
import 'package:ruddr_server/src/grok/grok_mirror.dart';
import 'package:ruddr_server/src/grok/grok_reader.dart';
import 'package:ruddr_server/src/grok/grok_reads.dart' show GrokCommands;
import 'package:ruddr_server/src/grok/grok_sdk.dart';
import 'package:ruddr_server/src/grok/grok_sessions.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:ruddr_server/src/transcripts/summary.dart';
import 'package:ruddr_server/src/transcripts/transcript_mirror.dart';
import 'package:sqlite3/sqlite3.dart' show sqlite3;
import 'package:test/test.dart';

import '../agents/support/fake_terminals.dart';
import '../grok/support/grok_kit.dart';
import '../grok/support/grok_mirrors.dart';
import '../grok/support/sdk_registry.dart';
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../machine/support/disk_heard.dart';
import '../support/scratch_files.dart' show newScratch, writeFiles;
import 'support/counted_reads.dart';
import 'support/fixtures.dart' show fixtureLines, writeLines;
import 'support/mirror_lists.dart';

/// The transcripts the server writes itself (S317; grok/p2 B), for an agent
/// that writes none of its own conversation as lines, as Grok's: it labels
/// the agent's terminal with the session its command line names, as a
/// SessionStart hook would, its transcript a file of the server's own; it
/// follows that session's store, writing each line new or changed as it
/// comes, once, a restart's follow adding nothing twice; and at each rest
/// hc reports, it reads what the agent keeps beside its store and adds its
/// lines, which the follow takes in where their times fall, each rest read
/// in the order it came.
void main() {
  late FakeHcCore core;
  late FakeTerminals terminals;
  late HcGateway gateway;

  setUp(() async {
    core = await FakeHcCore.start();
    addTearDown(core.stop);
    terminals = FakeTerminals(core);
    gateway = HcGateway(
      socketPath: core.socketPath,
      filter: ServerHc.filter,
      requiredFeatures: ServerHc.requiredFeatures,
      minBackoff: const Duration(milliseconds: 10),
      maxBackoff: const Duration(milliseconds: 40),
    );
    gateway.start();
    addTearDown(gateway.stop);
    await until(() => gateway.connected);
  });

  /// Runs [argv] in a new terminal of the app's, as [agent]'s; its address.
  Future<String> runs(String agent, List<String> argv) async =>
      (await gateway.run(
        argv: argv,
        labels: {'app': 'ruddr', 'ruddr.agent': agent},
      )).address;

  /// The session [address] is labelled with as its hook would tell it,
  /// once it is.
  Future<Map<String, Object?>> toldOn(String address, String session) async {
    final terminal = await hcHolds(
      gateway,
      address: address,
      shows: (terminal) => terminal.labels['ruddr.s.$session'] != null,
      what: 'its session\'s label',
    );
    return {
      ...jsonDecode(terminal.labels['ruddr.s.$session']!)
          as Map<String, Object?>,
      'ruddr.started': terminal.labels['ruddr.started'],
    };
  }

  /// The session of Grok's recorded first turns, as its kit's store holds
  /// it.
  const session = '8cd064c0-d6b0-4345-8351-548bfd753347';

  /// [lines], a transcript's, by their kinds: the reader's `type`, the
  /// server's own `grok:<kind>`.
  List<String> kinds(List<String> lines) => [
    for (final line in lines)
      switch (jsonDecode(line) as Map<String, Object?>) {
        {'grok': final String kind} => 'grok:$kind',
        final json => '${json['type']}',
      },
  ];

  group('Given the server following hc for the transcripts it writes,', () {
    late GrokMirrors grok;

    setUp(() async {
      grok = await GrokMirrors.follow(gateway);
    });

    test(
      'when a Grok starts the new session c0ffee00-0000-4000-8000-000000000317, '
      'then its terminal is labelled with it as a hook would tell its start, its transcript the server\'s own file, empty.',
      () async {
        final address = await runs('grok', [
          'grok',
          '-s',
          'c0ffee00-0000-4000-8000-000000000317',
          '--trust',
        ]);
        final told = await toldOn(
          address,
          'c0ffee00-0000-4000-8000-000000000317',
        );

        expect(
          [
            told,
            File(
              grok.mirrors.fileOf('c0ffee00-0000-4000-8000-000000000317'),
            ).readAsStringSync(),
          ],
          [
            {
              'session_id': 'c0ffee00-0000-4000-8000-000000000317',
              'transcript_path': grok.mirrors.fileOf(
                'c0ffee00-0000-4000-8000-000000000317',
              ),
              'source': 'startup',
              'ruddr.started': 'c0ffee00-0000-4000-8000-000000000317',
            },
            '',
          ],
        );
      },
    );

    test(
      'when a Grok resumes the session c0ffee00-0000-4000-8000-000000000317, '
      'then its terminal is labelled with it as a hook would tell a resume.',
      () async {
        final address = await runs('grok', [
          'grok',
          '--resume',
          'c0ffee00-0000-4000-8000-000000000317',
          '--trust',
        ]);

        expect(
          (await toldOn(
            address,
            'c0ffee00-0000-4000-8000-000000000317',
          ))['source'],
          'resume',
        );
      },
    );

    test(
      'when a Claude starts, and a Grok after it, '
      'then only the Grok\'s terminal is labelled with a session.',
      () async {
        final claude = await runs('claude', [
          'claude',
          '--session-id',
          'c0ffee00-0000-4000-8000-000000000268',
        ]);
        final grokTerminal = await runs('grok', [
          'grok',
          '-s',
          'c0ffee00-0000-4000-8000-000000000317',
          '--trust',
        ]);
        await toldOn(grokTerminal, 'c0ffee00-0000-4000-8000-000000000317');

        expect(
          gateway.terminals[claude]!.labels.keys.where(
            (key) => key.startsWith('ruddr.s.'),
          ),
          isEmpty,
        );
      },
    );
  });

  group(
    'Given a Grok whose transcript was caught up at your first message, and the server, started again with no SDK of Cursor\'s, following it, the registry holding its answer (S575),',
    () {
      const waits = '5e55e540-c11c-4a1a-8a1a-000000000575';
      final asked = DateTime.utc(2026, 12, 21, 9);
      late SdkRegistry registry;
      late void Function({int? refused}) letGo;
      late GrokSdk sdk;
      late GrokMirrors grok;
      late String address;
      late DateTime now;

      /// Has Grok hold [turns], the last of which it just ended, each with
      /// its end, as it keeps them.
      Future<void> holds(
        List<({StoredTurn turn, DateTime ended})> turns,
      ) async {
        await storesTurns(grokSessionsFolder(grok.home), waits, [
          for (final (:turn, ended: _) in turns) turn,
        ]);
        await grok.keeps(
          waits,
          'usage.json',
          grokUsage([
            for (final (index, (turn: _, :ended)) in turns.indexed)
              (
                number: index + 1,
                ended: ended,
                model: 'grok-4.7',
                calls: 2,
                tokens: 9000,
              ),
          ]),
        );
        now = turns.last.ended;
      }

      /// Has Grok hold its reply to your first message, "There are two.",
      /// and the end of that turn, as it keeps them.
      Future<void> replies() => holds([
        (
          turn: (
            asked: 'Count the files.',
            at: asked,
            reply: 'There are two.',
          ),
          ended: asked.add(const Duration(minutes: 1)),
        ),
      ]);

      /// Has Grok work, then rest, as hc reports each.
      Future<void> rests() async {
        for (final state in ['working', 'done']) {
          terminals.status(address, state);
          await hcHolds(
            gateway,
            address: address,
            shows: (terminal) => terminal.status?.state == state,
            what: 'it $state',
          );
        }
      }

      /// Has Grok end each of [turns], one after another, resting after each.
      Future<void> ends(List<({StoredTurn turn, DateTime ended})> turns) async {
        for (var ended = 1; ended <= turns.length; ended++) {
          await holds(turns.take(ended).toList());
          await rests();
        }
      }

      /// Two turns: your first message's, which ended at 09:01, and the one
      /// you asked for at 09:02, which ended at 09:03.
      final twoTurns = [
        (
          turn: (
            asked: 'Count the files.',
            at: asked,
            reply: 'There are two.',
          ),
          ended: DateTime.utc(2026, 12, 21, 9, 1),
        ),
        (
          turn: (
            asked: 'Count the folders.',
            at: DateTime.utc(2026, 12, 21, 9, 2),
            reply: 'There are three.',
          ),
          ended: DateTime.utc(2026, 12, 21, 9, 3),
        ),
      ];

      /// When Grok last answered you, as its row reads it.
      Future<DateTime?> answeredAt() async => (await summarize([
        TranscriptFile(key: waits, path: grok.mirrors.fileOf(waits)),
      ], const GrokAdapter())).answeredAt;

      /// What its transcript says: your messages and its replies by their
      /// words, any other line by its kind.
      List<String> says() => [
        for (final line in grok.linesOf(waits))
          switch (jsonDecode(line) as Map<String, Object?>) {
            {'text': final String text} => text,
            {'grok': final String kind} => 'grok:$kind',
            final json => '${json['type']}',
          },
      ];

      setUp(() async {
        final package = packedSdk();
        registry = await SdkRegistry.start()
          ..gives('@cursor/sdk', package);
        letGo = registry.holdsOnce('@cursor/sdk');
        addTearDown(letGo);
        final root = await newScratch('mirrors-no-sdk');
        await writeFiles(root, {
          'grok/package-lock.json': registry.locks({'@cursor/sdk': package}),
        });
        sdk = GrokSdk(
          lock: '$root/grok/package-lock.json',
          folder: '$root/sdk',
          // None of its own tries again while a test waits.
          pause: (_) => const Duration(days: 1),
          log: printOnFailure,
        );
        addTearDown(sdk.close);
        final before = GrokSdk.here;
        GrokSdk.here = sdk;
        addTearDown(() => GrokSdk.here = before);
        now = asked;
        grok = await GrokMirrors.follow(
          gateway,
          node: grokNodeAlone(),
          now: () => now,
        );
        await storesTurns(grokSessionsFolder(grok.home), waits, [
          (asked: 'Count the files.', at: asked, reply: null),
        ]);
        await writeFiles(grok.mirrors.folder, {
          '$waits.jsonl':
              '${jsonEncode({'type': 'userText', 'id': 'turn-1', 'at': asked.toIso8601String(), 'text': 'Count the files.'})}\n',
          '$waits.version': '${const GrokMirror().linesVersion}',
        });
        address = await runs('grok', ['grok', '-s', waits, '--trust']);
        await toldOn(address, waits);
        await until(() => registry.asked.isNotEmpty, what: 'the SDK asked for');
      });

      group(
        'when it replies and rests, and the SDK comes after,',
        () {
          setUp(() async {
            await replies();
            terminals.status(address, 'working');
            terminals.status(address, 'done');
            await hcHolds(
              gateway,
              address: address,
              shows: (terminal) => terminal.status?.state == 'done',
              what: 'its rest',
            );
            letGo();
            await until(() => says().length == 3, what: 'its turn whole');
          });

          test(
            'then its transcript holds its reply, and its turn\'s end after it.',
            () {
              expect(says(), [
                'Count the files.',
                'There are two.',
                'grok:turn',
              ]);
            },
          );

          test('then the SDK came at the first ask.', () {
            expect(registry.asked, ['@cursor/sdk']);
          });
        },
      );

      group(
        'when it replies, rests and exits, and the SDK comes after,',
        () {
          setUp(() async {
            await replies();
            terminals.status(address, 'working');
            terminals.status(address, 'done');
            terminals.exit(address, exitCode: 0);
            await hcHolds(
              gateway,
              address: address,
              shows: (terminal) => !terminal.live,
              what: 'its end',
            );
            letGo();
            await sdk.get();
          });

          test(
            'and its transcript is caught up, '
            'then it holds its reply, and its turn\'s end after it.',
            () async {
              await grok.mirrors.catchUp(AgentKind.grok, waits);

              expect(says(), [
                'Count the files.',
                'There are two.',
                'grok:turn',
              ]);
            },
          );

          test(
            'and a Grok resumes it, '
            'then its transcript holds its reply, and its turn\'s end after it.',
            () async {
              await runs('grok', ['grok', '--resume', waits, '--trust']);
              await until(() => says().length == 3, what: 'its turn whole');

              expect(says(), [
                'Count the files.',
                'There are two.',
                'grok:turn',
              ]);
            },
          );
        },
      );

      group(
        'when it ends two turns, at 09:01 and at 09:03, and the SDK comes after,',
        () {
          late DateTime? answered;

          setUp(() async {
            await ends(twoTurns);
            final caughtUp = grok.mirrors.caughtUp(address);
            letGo();
            await caughtUp;
            answered = await answeredAt();
          });

          test(
            'then each turn\'s end comes after its reply, before your next message.',
            () {
              expect(says(), [
                'Count the files.',
                'There are two.',
                'grok:turn',
                'Count the folders.',
                'There are three.',
                'grok:turn',
              ]);
            },
          );

          test('then it last answered you at 09:03.', () {
            expect(answered, DateTime.utc(2026, 12, 21, 9, 3));
          });
        },
      );

      group(
        'when it ends two turns, at 09:01 and at 09:03, and exits, and the SDK comes after,',
        () {
          setUp(() async {
            await ends(twoTurns);
            terminals.exit(address, exitCode: 0);
            await hcHolds(
              gateway,
              address: address,
              shows: (terminal) => !terminal.live,
              what: 'its end',
            );
            letGo();
            await sdk.get();
          });

          test(
            'and its transcript is caught up, '
            'then each turn\'s end comes after its reply, before your next message.',
            () async {
              await grok.mirrors.catchUp(AgentKind.grok, waits);

              expect(says(), [
                'Count the files.',
                'There are two.',
                'grok:turn',
                'Count the folders.',
                'There are three.',
                'grok:turn',
              ]);
            },
          );

          test(
            'and its transcript is caught up, '
            'then it last answered you at 09:03.',
            () async {
              await grok.mirrors.catchUp(AgentKind.grok, waits);

              expect(await answeredAt(), DateTime.utc(2026, 12, 21, 9, 3));
            },
          );

          test(
            'and a Grok resumes it, '
            'then each turn\'s end comes after its reply, before your next message.',
            () async {
              await runs('grok', ['grok', '--resume', waits, '--trust']);
              await until(() => says().length == 6, what: 'its turns whole');

              expect(says(), [
                'Count the files.',
                'There are two.',
                'grok:turn',
                'Count the folders.',
                'There are three.',
                'grok:turn',
              ]);
            },
          );
        },
      );

      test(
        'when the server stops, it replies and exits, the SDK comes, and the next server catches its transcript up, '
        'then it holds its reply.',
        () async {
          await grok.mirrors.close();
          await replies();
          terminals.exit(address, exitCode: 0);
          letGo();
          await sdk.get();
          final next = await grok.restarted(gateway);

          await next.mirrors.catchUp(AgentKind.grok, waits);

          expect(says(), ['Count the files.', 'There are two.']);
        },
      );

      test(
        'when a resume catches up on it, and the registry answers 503, '
        'then the resume goes on without its reply.',
        () async {
          await replies();
          final caughtUp = grok.mirrors.caughtUp(address);

          letGo(refused: 503);
          await caughtUp;

          expect(says(), ['Count the files.']);
        },
      );

      test(
        'when it replies, the registry answers 503, and its row is read again, as you open the chat, '
        'then the SDK is asked for again at once, and its transcript gains its reply.',
        () async {
          await replies();
          letGo(refused: 503);
          await until(() => sdk.failure != null, what: 'the try to fail');

          await grok.mirrors.catchUp(AgentKind.grok, waits);
          await until(() => says().length == 2, what: 'its reply');

          expect(
            {'says': says(), 'asked': registry.asked},
            {
              'says': ['Count the files.', 'There are two.'],
              'asked': ['@cursor/sdk', '@cursor/sdk'],
            },
          );
        },
      );
    },
  );

  group(
    'Given the server following hc for the transcripts it writes, and a Grok on session 8cd064c0-d6b0-4345-8351-548bfd753347, labelled with it, whose store holds what Grok kept at the end of its recorded first turn, and its files as that turn\'s rest found them,',
    () {
      late GrokMirrors grok;
      late String address;
      late List<MirrorRest> read;

      setUp(() async {
        read = [];
        grok = await GrokMirrors.follow(
          gateway,
          onRead: (_, rest) => read.add(rest),
        );
        await grok.storesAsAt(session, 'turn');
        await grok.keepsAsAt(session, grokRest(1));
        address = await runs('grok', ['grok', '-s', session, '--trust']);
        await toldOn(address, session);
      });

      test(
        'when the server follows it, '
        'then its transcript gains the store\'s lines, in order: its title, what it runs on, your message, its thought, its note, its call, its thought on it and its reply, and no call\'s result.',
        () async {
          await until(
            () => grok.linesOf(session).length == 8,
            what: 'the store\'s eight lines',
          );

          expect(kinds(grok.linesOf(session)), [
            'title',
            'runsOn',
            'userText',
            'thinking',
            'assistantText',
            'toolCall',
            'thinking',
            'assistantText',
          ]);
        },
      );

      test(
        'when hc reports it working, then done, '
        'then its transcript gains its turn\'s end, after its reply, and what it runs on.',
        () async {
          await until(
            () => grok.linesOf(session).length == 8,
            what: 'the store\'s eight lines',
          );
          terminals.status(address, 'working');
          terminals.status(address, 'done');
          await until(
            () => grok.linesOf(session).length == 10,
            what: 'its rest\'s two lines',
          );

          expect(kinds(grok.linesOf(session)).skip(7), [
            'assistantText',
            'grok:turn',
            'grok:runs_on',
          ]);
        },
      );

      test(
        'when hc reports it working, then done, and done again after it worked again with nothing new, '
        'then its rest lines gain nothing the second time.',
        () async {
          terminals.status(address, 'working');
          terminals.status(address, 'done');
          await until(() => read.length == 1, what: 'its first rest read');
          await grok.mirrors.settled;
          final first = grok.restLinesOf(session);
          terminals.status(address, 'working');
          terminals.status(address, 'done');
          await until(() => read.length == 2, what: 'its second rest read');
          await grok.mirrors.settled;

          expect(grok.restLinesOf(session), allOf(equals(first), isNotEmpty));
        },
      );

      test(
        'when hc reports it working, then done, then the turn it counted, as hc tells a turn after its status, '
        'then its rest is read once.',
        () async {
          final counted = gateway.changes.firstWhere(
            (change) =>
                change is HcChanged &&
                change.terminal.address == address &&
                change.terminal.turn == 1,
          );
          terminals.status(address, 'working');
          terminals.status(address, 'done');
          terminals.records[address]!['turn'] = 1;
          terminals.push(address, 'turn', {'turn': 1, 'state': 'done'});
          await counted;
          await grok.mirrors.settled;

          expect([for (final rest in read) rest.state], ['done']);
        },
      );

      test(
        'when hc reports it done at its first turn, goes away while Grok writes its second turn and ends it, and comes back with it done a turn later, '
        'then its rest lines end both its turns.',
        () async {
          terminals.status(address, 'working');
          terminals.status(address, 'done', turn: 1);
          await until(() => read.length == 1, what: 'its first rest read');
          await core.down();
          final running = RunningGrok(grokSessionsFolder(grok.home), session);
          addTearDown(running.end);
          await running.writes('image');
          await grok.keepsAsAt(session, grokRest(2));
          terminals.status(address, 'working');
          terminals.status(address, 'done', turn: 2);
          final back = gateway.changes.firstWhere(
            (change) => change is HcResync,
          );
          await core.restart(
            seq: core.seq,
            terminals: terminals.records.values.toList(),
          );
          await back;
          await grok.mirrors.settled;

          expect(
            [
              for (final line in grok.restLinesOf(session))
                if (jsonDecode(line) case {
                  'grok': 'turn',
                  'turn': final int turn,
                })
                  turn,
            ],
            [1, 2],
          );
        },
      );

      test(
        'when hc reports it done, then working and idle, then working and blocked, '
        'then each rest is read, in the order it came: done, idle, blocked.',
        () async {
          terminals.status(address, 'working');
          terminals.status(address, 'done');
          terminals.status(address, 'working');
          terminals.status(address, 'idle');
          terminals.status(address, 'working');
          terminals.status(address, 'blocked');
          await until(() => read.length == 3, what: 'its three rests read');

          expect(
            [for (final rest in read) rest.state],
            [
              'done',
              'idle',
              'blocked',
            ],
          );
        },
      );

      test(
        'when hc reports it working, then blocked on a permission, then blocked on its sign-in, '
        'then each block is read, in the order it came: on the permission, then on its sign-in.',
        () async {
          terminals.status(address, 'working');
          terminals.status(address, 'blocked', kind: 'permission');
          terminals.status(address, 'blocked', kind: 'auth');
          await until(() => read.length == 2, what: 'its two blocks read');

          expect(
            [for (final rest in read) (rest.state, rest.kind)],
            [('blocked', 'permission'), ('blocked', 'auth')],
          );
        },
      );

      test(
        'when hc reports it done, and it is read at once again, as after a pick typed at its rest, '
        'then it is read twice.',
        () async {
          terminals.status(address, 'working');
          terminals.status(address, 'done');
          await until(() => read.length == 1, what: 'its rest read');
          await grok.mirrors.settled;
          grok.mirrors.readNow(address);
          await until(() => read.length == 2, what: 'its read at once');

          expect([for (final rest in read) rest.state], ['done', 'done']);
        },
      );

      test(
        'when the server restarts, following it anew, and Grok writes its second turn, '
        'then its transcript holds each line once: the first turn\'s, its end and what it runs on, which its Grok kept (S880), then the second\'s.',
        () async {
          await until(
            () => grok.linesOf(session).length == 8,
            what: 'the store\'s eight lines',
          );
          final restarted = HcGateway(
            socketPath: core.socketPath,
            filter: ServerHc.filter,
            requiredFeatures: ServerHc.requiredFeatures,
          );
          final again = await grok.restarted(restarted);
          restarted.start();
          addTearDown(restarted.stop);
          final running = RunningGrok(grokSessionsFolder(grok.home), session);
          addTearDown(running.end);
          await running.writes('image');
          await until(
            () => again.linesOf(session).any((line) => line.contains('"blue"')),
            what: 'the second turn\'s words',
          );

          expect(
            kinds(again.linesOf(session)).where((kind) => kind != 'title'),
            [
              'runsOn',
              'userText',
              'thinking',
              'assistantText',
              'toolCall',
              'thinking',
              'assistantText',
              'grok:turn',
              'grok:runs_on',
              'userText',
              'thinking',
              'toolCall',
              'thinking',
              'assistantText',
            ],
          );
        },
      );
    },
  );
  group(
    'Given a Grok on session 8cd064c0-d6b0-4345-8351-548bfd753347, at work, its recorded first turn\'s reply in its transcript, whose reader stops as soon as its next rest is read,',
    () {
      late GrokMirrors grok;
      late String address;

      setUp(() async {
        late void Function() stops;
        grok = await GrokMirrors.follow(gateway, onRead: (_, _) => stops());
        stops = await grok.stopsReader();
        await grok.storesAsAt(session, 'turn');
        await grok.keepsAsAt(session, grokRest(1));
        address = await runs('grok', ['grok', '-s', session, '--trust']);
        await toldOn(address, session);
        terminals.status(address, 'working');
        await until(
          () => kinds(grok.wholeLinesOf(session)).contains('assistantText'),
          what: 'its reply',
        );
      });

      test(
        'when hc reports it done, '
        'then its transcript ends with its turn\'s end and what it runs on, which no reader gave (S880).',
        () async {
          terminals.status(address, 'done');
          await until(
            () => kinds(grok.wholeLinesOf(session)).contains('grok:runs_on'),
            what: 'its rest\'s lines',
          );

          expect(kinds(grok.linesOf(session)).skip(8), [
            'grok:turn',
            'grok:runs_on',
          ]);
        },
      );
    },
  );

  group(
    'Given a Grok on session 8cd064c0-d6b0-4345-8351-548bfd753347, whose transcript holds two thousand lines of before and its recorded first turn\'s, that turn\'s rest read (S868),',
    () {
      late CountedReads reads;
      late GrokMirrors grok;
      late String address;
      late RunningGrok running;

      /// How many of its rests were read.
      late int rests;

      /// The turns [session]'s rest lines end, by their numbers, each with how
      /// many messages went in by its end.
      List<(int, int)> turnsEnded() => [
        for (final line in grok.restLinesOf(session))
          if (jsonDecode(line) case {
            'grok': 'turn',
            'turn': final int turn,
            'sent': final int sent,
          })
            (turn, sent),
      ];

      /// Has Grok write its recorded second turn and end it, and hc report it
      /// working, then done, that rest read (mechanics only).
      Future<void> endsItsSecond() async {
        await running.writes('image');
        await grok.keepsAsAt(session, grokRest(2));
        terminals.status(address, 'working');
        terminals.status(address, 'done');
        await until(() => rests == 2, what: 'its second rest read');
        await grok.mirrors.settled;
      }

      setUp(() async {
        reads = CountedReads(only: (path) => path.endsWith('$session.jsonl'));
        rests = 0;
        grok = await reads.run(
          () => GrokMirrors.follow(gateway, onRead: (_, _) => rests++),
        );
        await Directory(grok.mirrors.folder).create(recursive: true);
        await writeLines(grok.mirrors.fileOf(session), [
          for (var line = 1; line <= 2000; line++)
            jsonEncode({
              'type': 'assistantText',
              'id': 'before-$line',
              'at': '2026-12-17T06:00:00.000Z',
              'text': 'The file $line is read.',
            }),
        ]);
        await grok.storesAsAt(session, 'turn');
        await grok.keepsAsAt(session, grokRest(1));
        address = await runs('grok', ['grok', '-s', session, '--trust']);
        await toldOn(address, session);
        terminals.status(address, 'working');
        terminals.status(address, 'done');
        await until(() => rests == 1, what: 'its first rest read');
        await grok.mirrors.settled;
        running = RunningGrok(grokSessionsFolder(grok.home), session);
        addTearDown(running.end);
      });

      group('when it writes its second turn, and hc reports it done,', () {
        late int held;

        setUp(() async {
          held = await File(grok.mirrors.fileOf(session)).length();
          reads.ranges.clear();
          await endsItsSecond();
        });

        test('then its rest lines end each turn once, in order.', () {
          expect(turnsEnded(), [(1, 1), (2, 2)]);
        });

        test(
          'then less of its transcript was read than it held before.',
          () {
            expect(reads.bytes, lessThan(held));
          },
        );
      });

      test(
        'when its rest lines are lost, and it writes its second turn, and hc reports it done, '
        'then its rest lines end both turns at once, after its two messages.',
        () async {
          await writeLines(grok.mirrors.restLinesOf(session), const []);
          await endsItsSecond();

          expect(turnsEnded(), [(1, 2)]);
        },
      );
    },
  );

  group(
    'Given a Grok whose transcript holds its recorded first turn\'s eight lines, on a disk that\'s full since (S749),',
    () {
      late String address;

      setUp(() async {
        final disk = _FullDisk();
        final grok = await IOOverrides.runWithIOOverrides(
          () => GrokMirrors.follow(gateway),
          disk,
        );
        await grok.storesAsAt(session, 'turn');
        await grok.keepsAsAt(session, grokRest(1));
        address = await runs('grok', ['grok', '-s', session, '--trust']);
        await toldOn(address, session);
        await until(
          () => grok.linesOf(session).length == 8,
          what: 'the store\'s eight lines',
        );
        disk.full = grok.mirrors.fileOf(session);
      });

      test(
        'when its turn ends, '
        'then the server\'s disk is tried.',
        () async {
          final tried = await diskTried();
          terminals.status(address, 'working');
          terminals.status(address, 'done');

          await expectLater(tried.future, completes);
        },
      );
    },
  );
  group(
    'Given a Grok whose transcript holds its recorded first turn\'s eight lines, on a disk that takes no more writes (S749),',
    () {
      late GrokMirrors grok;
      late String address;
      late List<String> logged;

      setUp(() async {
        logged = [];
        grok = await GrokMirrors.follow(gateway, onLog: logged.add);
        await grok.storesAsAt(session, 'turn');
        await grok.keepsAsAt(session, grokRest(1));
        address = await runs('grok', ['grok', '-s', session, '--trust']);
        await toldOn(address, session);
        await until(
          () => grok.linesOf(session).length == 8,
          what: 'the store\'s eight lines',
        );
        await _mode(grok.mirrors.fileOf(session), '444');
      });

      test(
        'when its turn ends, then the disk takes writes again, '
        'then its transcript takes its turn\'s end and what it runs on, and nothing twice.',
        () async {
          terminals.status(address, 'working');
          terminals.status(address, 'done');
          await until(
            () => logged.any((line) => line.startsWith('session $session: ')),
            what: 'the write that failed',
          );
          await _mode(grok.mirrors.fileOf(session), '644');
          grok.mirrors.writeAgain();
          await until(
            () => grok.wholeLinesOf(session).length >= 10,
            what: 'its rest\'s two lines',
          );
          await grok.mirrors.caughtUp(address);

          expect(kinds(grok.linesOf(session)), [
            'title',
            'runsOn',
            'userText',
            'thinking',
            'assistantText',
            'toolCall',
            'thinking',
            'assistantText',
            'grok:turn',
            'grok:runs_on',
          ]);
        },
      );

      test(
        'when its turn ends once the disk is back, its last write cut short in the middle of a line, '
        'then each line that comes stands whole on its own.',
        () async {
          final file = File(grok.mirrors.fileOf(session));
          await _mode(file.path, '644');
          await file.writeAsString('{"id":"cut', mode: FileMode.append);
          terminals.status(address, 'working');
          terminals.status(address, 'done');
          await until(
            () => grok.wholeLinesOf(session).length >= 11,
            what: 'its rest\'s two lines',
          );

          expect(kinds(grok.linesOf(session).skip(9).toList()), [
            'grok:turn',
            'grok:runs_on',
          ]);
        },
      );
    },
  );

  group(
    'Given the server following hc for the transcripts it writes, and a Grok on session 8cd064c0-d6b0-4345-8351-548bfd753347, labelled with it, whose store holds what Grok kept at the end of its recorded first turn, its turns taken on grok-4.7 at 500k as Grok 2.0.21\'s store names them, and whose files name grok-4.7 at high (S499),',
    () {
      late GrokMirrors grok;
      late List<MirrorRest> read;
      late String address;

      setUp(() async {
        read = [];
        grok = await GrokMirrors.follow(
          gateway,
          onRead: (_, rest) => read.add(rest),
        );
        await grok.storesAsAt(session, 'turn');
        sqlite3.open(
            '${grokSessionFolder(grok.home, session)}/session.sqlite',
          )
          ..execute('INSERT OR REPLACE INTO ItemTable VALUES (?, ?)', [
            'agentHost:turnModel',
            '{"modelId":"grok-4.7","maxMode":true,"parameters":[{"id":"context","value":"500k"},{"id":"reasoning_effort","value":"high"}]}',
          ])
          ..close();
        await grok.keepsAsAt(session, grokRest(1));
        await grok.keeps(session, 'grok-session-model', 'grok-4.7');
        await grok.keeps(session, 'grok-session-effort', 'grok-4.7\nhigh');
        address = await runs('grok', ['grok', '-s', session, '--trust']);
        await toldOn(address, session);
        await until(
          () => grok.linesOf(session).length == 8,
          what: 'the store\'s eight lines',
        );
      });

      group('when hc reports it working, then done,', () {
        setUp(() async {
          terminals.status(address, 'working');
          terminals.status(address, 'done');
          await until(() => read.length == 1, what: 'its rest read');
          await grok.mirrors.settled;
        });

        test(
          'then the rest it read says its turns ran on grok-4.7 at 500k, as its transcript\'s reader named them.',
          () {
            expect(read.single.runsOn, (model: 'grok-4.7', context: '500k'));
          },
        );

        test(
          'then its rest lines say it runs on Grok 4.7 by its 500k, at high.',
          () {
            expect(
              [
                for (final line in grok.restLinesOf(session))
                  if (jsonDecode(line) case {
                    'grok': 'runs_on',
                    'model': final String model,
                    'effort': final String effort,
                  })
                    '$model at $effort',
              ],
              ['grok-4.7[context=500k] at high'],
            );
          },
        );
      });
    },
  );
  group(
    'Given the server following hc for the transcripts it writes, and a Grok on session 8cd064c0-d6b0-4345-8351-548bfd753347, labelled with it, whose store holds what Grok kept at the end of its recorded first turn, and its files as that turn\'s rest found them, the server\'s follow held in its first read of that store, as one just started with the server,',
    () {
      late GrokMirrors grok;
      late HeldMeta held;
      late String address;

      setUp(() async {
        grok = await GrokMirrors.follow(gateway);
        await grok.storesAsAt(session, 'turn');
        await grok.keepsAsAt(session, grokRest(1));
        held = await HeldMeta.hold(grokSessionsFolder(grok.home), session);
        address = await runs('grok', ['grok', '-s', session, '--trust']);
        await toldOn(address, session);
        await held.waited;
      });

      group(
        'when hc reports it working, then done, and the follow\'s read goes on after the server took that rest,',
        () {
          setUp(() async {
            terminals.status(address, 'working');
            terminals.status(address, 'done');
            await hcHolds(
              gateway,
              address: address,
              shows: (terminal) => terminal.status?.state == 'done',
              what: 'its rest',
            );
            await held.putBack(grokSessionsFolder(grok.home), 'turn', session);
            await held.release('turn', session);
            await until(
              () => grok
                  .linesOf(session)
                  .any((line) => line.contains('"grok":"turn"')),
              what: 'its turn\'s end',
            );
          });

          test(
            'then its transcript gains its turn\'s end, after its reply, and what it runs on.',
            () {
              expect(kinds(grok.linesOf(session)).skip(7), [
                'assistantText',
                'grok:turn',
                'grok:runs_on',
              ]);
            },
          );
        },
      );
    },
  );

  group(
    'Given the server following hc for the transcripts it writes, and Grok\'s recorded session, which no terminal runs, its transcript written before its reader named the window, what it runs on naming grok-4.7 alone, its store as its first turn left it, naming a 256k context,',
    () {
      late GrokMirrors grok;

      setUp(() async {
        grok = await GrokMirrors.follow(gateway);
        await grok.storesAsAt(session, 'turn');
        await Directory(grok.mirrors.folder).create(recursive: true);
        await writeLines(grok.mirrors.fileOf(session), [
          grokRunsOn('grok-4.7'),
          ...grokOneCallTurn(),
        ]);
      });

      test(
        'when its transcript is caught up, '
        'then it gains what its session runs on with that 256k context, after what it held.',
        () async {
          await grok.mirrors.catchUp(AgentKind.grok, session);

          expect(
            [
              for (final line in grok.linesOf(session))
                if (jsonDecode(line) case {'type': 'runsOn'} && final json)
                  (json['model'], json['context']),
            ],
            [('grok-4.7', null), ('grok-4.7', '256k')],
          );
        },
      );
    },
  );

  group(
    'Given the server following hc for the transcripts it writes, and a Grok session that ran outside Ruddr alone, its store and its files as its first turn\'s end left them, with no transcript of it here,',
    () {
      late GrokMirrors grok;

      setUp(() async {
        grok = await GrokMirrors.follow(gateway);
        await grok.storesAsAt(session, 'turn');
        await grok.keepsAsAt(session, grokRest(1));
      });

      group('when it is about to come in,', () {
        late ({String path, int offset})? cameIn;

        setUp(() async {
          cameIn = await grok.mirrors.comingIn(AgentKind.grok, session);
        });

        test('then its transcript here ends with that turn\'s end.', () {
          expect(kinds(grok.linesOf(session)), [
            'title',
            'runsOn',
            'userText',
            'thinking',
            'assistantText',
            'toolCall',
            'thinking',
            'assistantText',
            'grok:turn',
            'grok:runs_on',
          ]);
        });

        test('then what it says next stands after where it came in.', () {
          final transcript = File(grok.mirrors.fileOf(session));

          expect(cameIn, (
            path: transcript.path,
            offset: transcript.lengthSync(),
          ));
        });
      });
    },
  );

  group(
    'Given the server following hc for the transcripts it writes, and a Grok session that no terminal of Ruddr\'s runs, its transcript here ending with its first turn\'s end,',
    () {
      late GrokMirrors grok;
      late String before;

      setUp(() async {
        grok = await GrokMirrors.follow(gateway);
        await grok.storesAsAt(session, 'turn');
        await grok.keepsAsAt(session, grokRest(1));
        await grok.mirrors.comingIn(AgentKind.grok, session);
        before = await File(grok.mirrors.fileOf(session)).readAsString();
      });

      test(
        'when a terminal of yours took it through its second turn, and it is about to come back, '
        'then its transcript here ends with that turn\'s end, at 06:06:55.788430.',
        () async {
          await grok.storesAsAt(session, 'image');
          await grok.keepsAsAt(session, grokRest(2));
          await grok.mirrors.comingIn(AgentKind.grok, session);
          final read = await summarize([
            TranscriptFile(key: session, path: grok.mirrors.fileOf(session)),
          ], const GrokAdapter());

          expect(
            read.lastTurnEndedAt,
            DateTime.utc(2026, 12, 17, 6, 6, 55, 788, 430),
          );
        },
      );

      test(
        'when it is about to come back with nothing said since, '
        'then its transcript here stays as it was.',
        () async {
          await grok.mirrors.comingIn(AgentKind.grok, session);

          expect(
            await File(grok.mirrors.fileOf(session)).readAsString(),
            before,
          );
        },
      );
    },
  );

  group(
    'Given the server following hc for the transcripts it writes, and Grok\'s recorded notices session (history/notices), which no terminal runs, its transcript written before S429, each of Grok\'s seven messages there a userText line, and marked as of its mirror\'s lines\' version 1,',
    () {
      const notices = '2c217070-d26e-4b03-8120-0cc0de1d631e';
      late GrokMirrors grok;
      late Set<String> grokOwn;
      late List<DateTime> sentBefore;

      setUp(() async {
        grok = await GrokMirrors.follow(gateway);
        await grok.storesAsAt(notices, 'notices');
        final read = await GrokReader(
          node: grokNode(),
          sessions: await sessionsAt('notices', notices),
        ).read(notices);
        grokOwn = {
          for (final line in read)
            if (line['type'] == 'notice') line['id']! as String,
        };
        final before = [
          for (final line in read)
            jsonEncode(switch (line) {
              {'type': 'notice', 'id': final id, 'at': final at} => {
                'type': 'userText',
                'id': id,
                'at': at,
                'text':
                    '<system-reminder>\nA task of Grok\'s\n</system-reminder>',
              },
              _ => line,
            }),
        ];
        await Directory(grok.mirrors.folder).create(recursive: true);
        await writeLines(grok.mirrors.fileOf(notices), before);
        await File(grok.mirrors.versionOf(notices)).writeAsString('1');
        sentBefore = const GrokMirror().sentIn(before);
      });

      group('when its transcript is caught up,', () {
        setUp(() async {
          await grok.mirrors.catchUp(AgentKind.grok, notices);
        });

        test(
          'then each of Grok\'s seven messages is still the one userText line it was written as, with no notice line beside it.',
          () {
            expect(
              [
                for (final line in grok.linesOf(notices))
                  if (jsonDecode(line)
                      case {'id': final String id} && final json
                      when grokOwn.contains(id))
                    json['type'],
              ],
              List.filled(7, 'userText'),
            );
          },
        );

        test(
          'then its mirror reads the thirteen messages that went in before, each once.',
          () {
            expect(
              [
                sentBefore.length,
                const GrokMirror().sentIn(grok.linesOf(notices)),
              ],
              [13, sentBefore],
            );
          },
        );

        test(
          'then a page of it draws each of Grok\'s seven messages once.',
          () async {
            final page = await const TranscriptPager(adapter: GrokAdapter())
                .page([
                  TranscriptFile(
                    key: notices,
                    path: grok.mirrors.fileOf(notices),
                  ),
                ]);

            expect(
              [
                for (final item in page.items)
                  if (grokOwn.contains(item.id)) item.id,
              ],
              grokOwn.toList(),
            );
          },
        );
      });
    },
  );

  group(
    'Given the server following hc for the transcripts it writes, and Grok\'s recorded notices session (history/notices), which no terminal runs, its transcript written before S429 through charlie\'s end, alpha\'s, bravo\'s and charlie\'s ends there userText lines holding their whole texts (notices-before.jsonl), and marked as of its mirror\'s lines\' version 1,',
    () {
      const notices = '2c217070-d26e-4b03-8120-0cc0de1d631e';
      late GrokMirrors grok;

      setUp(() async {
        grok = await GrokMirrors.follow(gateway);
        await grok.storesAsAt(notices, 'notices');
        final read = await GrokReader(
          node: grokNode(),
          sessions: await sessionsAt('notices', notices),
        ).read(notices);
        final written = {
          for (final line in fixtureLines('grok/notices-before.jsonl'))
            if (jsonDecode(line) case {
              'type': 'userText',
              'id': final String id,
            })
              id: line,
        };
        final through = read.indexWhere(
          (line) => '${line['text']}'.startsWith('Start one subagent'),
        );
        await Directory(grok.mirrors.folder).create(recursive: true);
        await writeLines(grok.mirrors.fileOf(notices), [
          for (final line in read.take(through))
            switch (line) {
              {'type': 'notice', 'id': final String id} => written[id]!,
              _ => jsonEncode(line),
            },
        ]);
        await File(grok.mirrors.versionOf(notices)).writeAsString('1');
      });

      group('when its transcript is caught up and a page of it is read,', () {
        late List<ChatItem> page;

        setUp(() async {
          await grok.mirrors.catchUp(AgentKind.grok, notices);
          page = (await const TranscriptPager(adapter: GrokAdapter()).page([
            TranscriptFile(key: notices, path: grok.mirrors.fileOf(notices)),
          ])).items;
        });

        test(
          'then it draws each of Grok\'s seven messages once, as its notice, the three ends written before S429 tied to no call and the four written after them to their calls.',
          () {
            expect(
              [
                for (final item in page)
                  if (item.kind == ChatItemKind.notice)
                    (item.text, item.toolCallId),
              ],
              [
                (
                  'Background command "Background sleep then echo alpha" completed (exit code 0)',
                  null,
                ),
                (
                  'Background command "Background sleep then echo bravo" completed (exit code 0)',
                  null,
                ),
                (
                  'Background command "Background sleep then echo charlie" completed (exit code 0)',
                  null,
                ),
                (
                  'Background agent "Reply with the word hello and nothing else." completed',
                  'b13e775c-4c3e-405a-bac7-bad66e48c67b:4',
                ),
                (
                  'Monitor event: "tick output"',
                  'ab23e757-8352-40ee-b493-4464fbf62ca0:2',
                ),
                (
                  'Monitor event: "tick output"',
                  'ab23e757-8352-40ee-b493-4464fbf62ca0:2',
                ),
                (
                  'Background command "ticks" completed (exit code 0)',
                  'ab23e757-8352-40ee-b493-4464fbf62ca0:2',
                ),
              ],
            );
          },
        );

        test('then it draws your six messages, each once.', () {
          expect(
            [
              for (final item in page)
                if (item.kind == ChatItemKind.userText) item.at,
            ],
            [
              DateTime.utc(2026, 12, 11, 13, 27, 23, 765),
              DateTime.utc(2026, 12, 11, 13, 28, 24, 119),
              DateTime.utc(2026, 12, 11, 13, 29, 0, 302),
              DateTime.utc(2026, 12, 11, 13, 29, 31, 944),
              DateTime.utc(2026, 12, 11, 13, 34, 6, 252),
              DateTime.utc(2026, 12, 11, 13, 36, 37, 947),
            ],
          );
        });
      });
    },
  );

  group(
    'Given the server following hc for the transcripts it writes, and Grok\'s recorded background session (history/background), which no terminal runs, where Grok left `sleep 600; echo foxtrot` running when a restart ended its terminal, its transcript written before S453, no call\'s line naming a task, and marked as of its mirror\'s lines\' version 2,',
    () {
      const background = '4e1ea49c-4373-483e-bef7-ff6a089c8101';
      late GrokMirrors grok;

      setUp(() async {
        grok = await GrokMirrors.follow(gateway);
        await grok.storesAsAt(background, 'background');
        await Directory(grok.mirrors.folder).create(recursive: true);
        await writeLines(grok.mirrors.fileOf(background), [
          for (final line in fixtureLines('grok/background.jsonl'))
            jsonEncode(
              (jsonDecode(line) as Map<String, Object?>)
                ..remove('background')
                ..remove('ends'),
            ),
        ]);
        await File(grok.mirrors.versionOf(background)).writeAsString('2');
      });

      test(
        'when its transcript is caught up, as the server does for a chat it lost before reading what it left running, '
        'then Grok\'s commands read `sleep 600; echo foxtrot` left running, as code, since its call (S453).',
        () async {
          await grok.mirrors.catchUp(AgentKind.grok, background);
          final left = await GrokCommands(
            grok.mirrors.fileOf(background),
          ).left();

          expect(left.commands, [
            (
              command: 'sleep 600; echo foxtrot',
              code: true,
              since: DateTime.parse('2026-12-14T05:16:35.764Z'),
            ),
          ]);
        },
      );
    },
  );

  group(
    'Given the server following hc for the transcripts it writes, and a Grok on Grok\'s recorded notices session (history/notices), labelled with it, your six messages and Grok\'s seven of its own going in from 13:27:23 to 13:37:00, '
    'and whose usage.json ends three turns, at 13:27:34, 13:28:00 and 13:37:05,',
    () {
      const notices = '2c217070-d26e-4b03-8120-0cc0de1d631e';
      late GrokMirrors grok;
      late String address;
      late List<MirrorRest> read;

      setUp(() async {
        read = [];
        grok = await GrokMirrors.follow(
          gateway,
          onRead: (_, rest) => read.add(rest),
        );
        await grok.storesAsAt(notices, 'notices');
        await grok.keeps(
          notices,
          'usage.json',
          grokUsage([
            (
              number: 1,
              ended: DateTime.utc(2026, 12, 11, 13, 27, 34),
              model: 'grok-4.7',
              calls: 2,
              tokens: 20000,
            ),
            (
              number: 2,
              ended: DateTime.utc(2026, 12, 11, 13, 28),
              model: 'grok-4.7',
              calls: 2,
              tokens: 21000,
            ),
            (
              number: 3,
              ended: DateTime.utc(2026, 12, 11, 13, 37, 5),
              model: 'grok-4.7',
              calls: 2,
              tokens: 22000,
            ),
          ]),
        );
        address = await runs('grok', ['grok', '-s', notices, '--trust']);
        await toldOn(address, notices);
      });

      test(
        'when hc reports it working, then done, '
        'then its rest lines end its turn at the newest\'s end, 13:37:05, after all thirteen messages, with what the three turns ran: 63,000 tokens over six calls.',
        () async {
          terminals.status(address, 'working');
          terminals.status(address, 'done');
          await until(() => read.length == 1, what: 'its rest read');
          await grok.mirrors.settled;

          expect(
            [
              for (final line in grok.restLinesOf(notices))
                if (jsonDecode(line)
                    case {
                          'grok': 'turn',
                          'turn': final turn,
                          'sent': final sent,
                          'at': final at,
                        } &&
                        final json)
                  (turn, sent, at, json['tokens'], json['calls']),
            ],
            [(1, 13, '2026-12-11T13:37:05.000Z', 63000, 6)],
          );
        },
      );

      test(
        'when hc reports it working, then done, and the server restarts, following it anew, which reads its rest again, '
        'then its rest lines are those it wrote before the restart, each once.',
        () async {
          terminals.status(address, 'working');
          terminals.status(address, 'done');
          await until(() => read.length == 1, what: 'its rest read');
          await grok.mirrors.settled;
          final first = grok.restLinesOf(notices);
          final restarted = HcGateway(
            socketPath: core.socketPath,
            filter: ServerHc.filter,
            requiredFeatures: ServerHc.requiredFeatures,
          );
          final again = await grok.restarted(
            restarted,
            onRead: (_, rest) => read.add(rest),
          );
          restarted.start();
          addTearDown(restarted.stop);
          await until(
            () => read.length == 2,
            what: 'its rest read after the restart',
          );
          await again.mirrors.settled;

          expect(
            again.restLinesOf(notices),
            allOf(equals(first), hasLength(1)),
          );
        },
      );
    },
  );

  test(
    'Given the server following hc for the transcripts it writes, and a Grok on session 8cd064c0-d6b0-4345-8351-548bfd753347, labelled with it, whose store holds both its recorded turns, both replies written, and its files as its second turn\'s rest found them, '
    'when hc reports it done once for both turns, and the rail reads its transcript, '
    'then Grok last answered you at its second turn\'s end, 06:06:55.788430, the rest\'s one turn end, after both replies.',
    () async {
      final grok = await GrokMirrors.follow(gateway);
      await grok.storesAsAt(session, 'image');
      await grok.keepsAsAt(session, grokRest(2));
      final address = await runs('grok', ['grok', '-s', session, '--trust']);
      await toldOn(address, session);
      terminals.status(address, 'working');
      await until(
        () =>
            kinds(
              grok.linesOf(session),
            ).where((kind) => kind == 'assistantText').length ==
            3,
        what: 'both replies written, and the first turn\'s note',
      );

      terminals.status(address, 'done');
      await until(
        () => kinds(grok.linesOf(session)).contains('grok:turn'),
        what: 'the rest\'s turn end',
      );
      await grok.mirrors.settled;
      final read = await summarize([
        TranscriptFile(key: session, path: grok.mirrors.fileOf(session)),
      ], const GrokAdapter());

      expect(
        (read.lastTurnEndedAt, read.answeredAt),
        (
          DateTime.utc(2026, 12, 17, 6, 6, 55, 788, 430),
          DateTime.utc(2026, 12, 17, 6, 6, 55, 788, 430),
        ),
      );
    },
  );

  group(
    'Given the server following hc for the transcripts it writes, and a Grok session it never wrote a transcript of,',
    () {
      late GrokMirrors grok;

      setUp(() async {
        grok = await GrokMirrors.follow(gateway);
        await grok.storesAsAt(session, 'turn');
      });

      test(
        'when its transcript is caught up, '
        'then none is written.',
        () async {
          await grok.mirrors.catchUp(AgentKind.grok, session);

          expect(File(grok.mirrors.fileOf(session)).existsSync(), isFalse);
        },
      );
    },
  );

  /// The session of Grok's recorded goals, as its kit's store holds it.
  const goals = 'fbcd94d2-8b1d-4b5e-b818-06c8f9694417';

  /// Its last goal's line, "reply with the word replaced", as its reader
  /// gives it, holding [status].
  String goalLine(String status) => jsonEncode({
    'type': 'goal',
    'id': 'goal',
    'goalId': 'ffda5a61-6050-5f0b-9ce3-e19ada5a3661',
    'objective': 'reply with the word replaced',
    'status': status,
    'idleRounds': 0,
    'activeMs': 5547,
    'continuations': 0,
    'tokens': 86,
  });

  /// [lines]' goal steps, each its step and who took it, no one for the
  /// mark of a pause its process's end made (S541).
  List<(Object?, Object?)> stepsIn(List<String> lines) => [
    for (final line in lines)
      if (jsonDecode(line)
          case {'type': 'goalStep', 'step': final step} && final json)
        (step, json['by']),
  ];

  /// The status of [lines]' last goal line, the store's goal as its reader
  /// gave it last.
  Object? goalStatusIn(List<String> lines) => [
    for (final line in lines)
      if (jsonDecode(line) case {'type': 'goal', 'status': final status})
        status,
  ].lastOrNull;

  /// The server following hc for the transcripts it writes, each rest
  /// read told [onRead], Grok's recorded goal session, which no terminal
  /// runs, its transcript written before its reader gave its goal, or by
  /// this server's mirror where [current], holding [held], and its store
  /// holding [stored] after [idleRounds] rounds with no call (mechanics
  /// only).
  Future<GrokMirrors> goalSession({
    required String held,
    required String stored,
    required int idleRounds,
    bool current = false,
    void Function(String session, MirrorRest rest)? onRead,
  }) async {
    final grok = await GrokMirrors.follow(gateway, onRead: onRead);
    await grok.storesAsAt(goals, 'goal');
    grok.goalHolds(goals, status: stored, idleRounds: idleRounds);
    await Directory(grok.mirrors.folder).create(recursive: true);
    await File(grok.mirrors.versionOf(goals)).writeAsString(
      current ? '${const GrokMirror().linesVersion}' : '3',
    );
    await writeLines(grok.mirrors.fileOf(goals), [goalLine(held)]);
    return grok;
  }

  group(
    'Given the server following hc for the transcripts it writes, and Grok\'s recorded goal session, which no terminal runs, its transcript holding its goal active, its store holding it paused after one round with no call,',
    () {
      late GrokMirrors grok;

      setUp(() async {
        grok = await goalSession(
          held: 'active',
          stored: 'paused',
          idleRounds: 1,
        );
      });

      test(
        'when its transcript is caught up, '
        'then it gains no pause by you, as no process of its ran as it changed, but the mark of the pause its process\'s end made, then the goal paused (S541, the coordinator\'s answer 4).',
        () async {
          await grok.mirrors.catchUp(AgentKind.grok, goals);
          final lines = grok.linesOf(goals);

          expect(
            [
              stepsIn(lines),
              (jsonDecode(lines.last) as Map)['status'],
            ],
            [
              [('pausedAtEnd', null)],
              'paused',
            ],
          );
        },
      );
    },
  );

  group(
    'Given the server following hc for the transcripts it writes, and Grok\'s recorded goal session, which no terminal runs, its transcript holding its goal active, its store holding it paused after three rounds with no call,',
    () {
      late GrokMirrors grok;

      setUp(() async {
        grok = await goalSession(
          held: 'active',
          stored: 'paused',
          idleRounds: 3,
        );
      });

      test(
        'when its transcript is caught up, '
        'then it gains the goal\'s pause by Grok itself.',
        () async {
          await grok.mirrors.catchUp(AgentKind.grok, goals);

          expect(stepsIn(grok.linesOf(goals)), [('paused', 'program')]);
        },
      );
    },
  );

  group(
    'Given the server following hc for the transcripts it writes, and Grok\'s recorded goal session, which no terminal runs, its transcript holding its goal paused, its store holding it active,',
    () {
      late GrokMirrors grok;

      setUp(() async {
        grok = await goalSession(
          held: 'paused',
          stored: 'active',
          idleRounds: 0,
        );
      });

      test(
        'when its transcript is caught up, '
        'then it gains the goal\'s resume, by you.',
        () async {
          await grok.mirrors.catchUp(AgentKind.grok, goals);

          expect(stepsIn(grok.linesOf(goals)), [('resumed', 'you')]);
        },
      );
    },
  );

  group(
    'Given the server following hc for the transcripts it writes, and Grok\'s recorded goal session, which no terminal runs, its transcript holding its goal active, its store holding it complete,',
    () {
      late GrokMirrors grok;

      setUp(() async {
        grok = await goalSession(
          held: 'active',
          stored: 'complete',
          idleRounds: 0,
        );
      });

      test(
        'when its transcript is caught up, '
        'then it gains the goal met, by its agent, with the time active and the tokens its store holds.',
        () async {
          await grok.mirrors.catchUp(AgentKind.grok, goals);
          final lines = grok.linesOf(goals);
          final stored = jsonDecode(lines.last) as Map;

          expect(
            [
              for (final line in lines)
                if (jsonDecode(line) case {'type': 'goalStep'} && final step)
                  (step['step'], step['by'], step['activeMs'], step['tokens']),
            ],
            [('met', 'agent', stored['activeMs'], stored['tokens'])],
          );
        },
      );
    },
  );

  group(
    'Given the server following hc for the transcripts it writes, and a Grok on Grok\'s recorded goal session, labelled with it, its transcript caught up with its store, which holds its goal active,',
    () {
      late GrokMirrors grok;
      late List<MirrorRest> read;
      late String address;

      setUp(() async {
        read = [];
        grok = await GrokMirrors.follow(
          gateway,
          onRead: (_, rest) => read.add(rest),
        );
        await grok.storesAsAt(goals, 'goal');
        grok.goalHolds(goals, status: 'active');
        address = await runs('grok', ['grok', '-s', goals, '--trust']);
        await toldOn(address, goals);
        await until(
          () => goalStatusIn(grok.wholeLinesOf(goals)) == 'active',
          what: 'its goal active',
        );
      });

      test(
        'when its store holds the goal paused after no goal turn that called nothing, as Grok writes it as its process ends, and hc reports that process exited, '
        'then its transcript gains no pause by you, but the mark of the pause its end made (S541, the coordinator\'s answer 4).',
        () async {
          grok.goalHolds(goals, status: 'paused');
          await until(
            () => goalStatusIn(grok.wholeLinesOf(goals)) == 'paused',
            what: 'its goal paused',
          );
          terminals.exit(address, exitCode: 0);
          await until(
            () => stepsIn(grok.wholeLinesOf(goals)).isNotEmpty,
            what: 'a step of its goal',
          );
          await grok.mirrors.settled;

          expect(stepsIn(grok.linesOf(goals)), [('pausedAtEnd', null)]);
        },
      );

      test(
        'when its store holds the goal paused after no goal turn that called nothing, and the server asks its mirror to catch up with the session its terminal runs, '
        'then once that resolves its transcript holds the goal paused (S541).',
        () async {
          grok.goalHolds(goals, status: 'paused');
          await grok.mirrors.caughtUp(address);

          expect(goalStatusIn(grok.linesOf(goals)), 'paused');
        },
      );

      test(
        'when its store holds the goal paused after no goal turn that called nothing, as your /goal pause writes it, and hc reports it working, then done, '
        'then its transcript gains the goal\'s pause, by you, at that rest.',
        () async {
          grok.goalHolds(goals, status: 'paused');
          await until(
            () => goalStatusIn(grok.wholeLinesOf(goals)) == 'paused',
            what: 'its goal paused',
          );
          terminals.status(address, 'working');
          terminals.status(address, 'done');
          await until(() => read.length == 1, what: 'its rest read');
          await grok.mirrors.settled;

          expect(stepsIn(grok.linesOf(goals)), [('paused', 'you')]);
        },
      );
    },
  );

  group(
    'Given the server following hc for the transcripts it writes, and a Grok on Grok\'s recorded goal session, labelled with it, its reader\'s first ask held, its transcript caught up with its store, which holds its goal active,',
    () {
      late GrokMirrors grok;
      late List<MirrorRest> read;
      late String address;
      late Future<void> Function() letGo;

      setUp(() async {
        read = [];
        grok = await GrokMirrors.follow(
          gateway,
          onRead: (_, rest) => read.add(rest),
        );
        await grok.storesAsAt(goals, 'goal');
        grok.goalHolds(goals, status: 'active');
        letGo = await grok.holdsReaderAsks();
        address = await runs('grok', ['grok', '-s', goals, '--trust']);
        await toldOn(address, goals);
        await until(
          () => goalStatusIn(grok.wholeLinesOf(goals)) == 'active',
          what: 'its goal active',
        );
      });

      test(
        'when its store holds the goal paused after no goal turn that called nothing, as your /goal pause writes it, before its reader takes that ask, then the ask goes on, and hc reports it working, then done, '
        'then its transcript gains the goal\'s pause, by you, at that rest.',
        () async {
          grok.goalHolds(goals, status: 'paused');
          await until(
            () => goalStatusIn(grok.wholeLinesOf(goals)) == 'paused',
            what: 'its goal paused',
          );
          await letGo();
          terminals.status(address, 'working');
          terminals.status(address, 'done');
          await until(() => read.length == 1, what: 'its rest read');
          await grok.mirrors.settled;

          expect(stepsIn(grok.linesOf(goals)), [('paused', 'you')]);
        },
      );
    },
  );

  group(
    'Given the server following hc for the transcripts it writes, and a Grok on Grok\'s recorded goal session, labelled with it, its transcript caught up with its store, which holds its goal active, and the server stopped,',
    () {
      late GrokMirrors grok;
      late String address;
      late HcGateway restarted;
      late GrokMirrors again;
      late List<MirrorRest> read;

      setUp(() async {
        grok = await GrokMirrors.follow(gateway);
        await grok.storesAsAt(goals, 'goal');
        grok.goalHolds(goals, status: 'active');
        address = await runs('grok', ['grok', '-s', goals, '--trust']);
        await toldOn(address, goals);
        await until(
          () => goalStatusIn(grok.wholeLinesOf(goals)) == 'active',
          what: 'its goal active',
        );
        read = [];
        restarted = HcGateway(
          socketPath: core.socketPath,
          filter: ServerHc.filter,
          requiredFeatures: ServerHc.requiredFeatures,
        );
        again = await grok.restarted(
          restarted,
          onRead: (_, rest) => read.add(rest),
        );
      });

      test(
        'when its store holds the goal paused after no goal turn that called nothing, as your /goal pause writes it, hc reports it working, then done, and the server starts again, '
        'then its transcript gains the goal\'s pause, by you, at that rest.',
        () async {
          grok.goalHolds(goals, status: 'paused');
          terminals.status(address, 'working');
          terminals.status(address, 'done');
          await hcHolds(
            gateway,
            address: address,
            shows: (terminal) => terminal.status?.state == 'done',
            what: 'its rest',
          );
          restarted.start();
          addTearDown(restarted.stop);
          await until(() => read.length == 1, what: 'its rest read');
          await again.mirrors.settled;

          expect(stepsIn(again.linesOf(goals)), [('paused', 'you')]);
        },
      );
    },
  );

  group(
    'Given the server following hc for the transcripts it writes, and Grok\'s recorded goal session, its transcript, this server\'s, holding its goal active as its process ended while no server ran, its store holding it paused after no goal turn that called nothing, as that end paused it,',
    () {
      late GrokMirrors grok;
      late List<MirrorRest> read;

      setUp(() async {
        read = [];
        grok = await goalSession(
          held: 'active',
          stored: 'paused',
          idleRounds: 0,
          current: true,
          onRead: (_, rest) => read.add(rest),
        );
      });

      test(
        'when a Grok resumed on it is labelled with it, and hc reports it working, then done, '
        'then its transcript gains no pause by you, but the mark of the pause its end made (S541, the coordinator\'s answer 4).',
        () async {
          final address = await runs('grok', ['grok', '-s', goals, '--trust']);
          await toldOn(address, goals);
          await until(
            () => goalStatusIn(grok.wholeLinesOf(goals)) == 'paused',
            what: 'its goal paused',
          );
          terminals.status(address, 'working');
          terminals.status(address, 'done');
          await until(() => read.length == 1, what: 'its rest read');
          await grok.mirrors.settled;

          expect(stepsIn(grok.linesOf(goals)), [('pausedAtEnd', null)]);
        },
      );

      test(
        'when a Grok resumed on it is labelled with it while its store is gone a moment, as Grok writes it anew, its follow finding none of it, its store comes back, and hc reports it working, then done, '
        'then its transcript gains no pause by you, but the mark of the pause its end made (S541, the coordinator\'s answer 4).',
        () async {
          final store = File(
            '${grokSessionFolder(grok.home, goals)}/session.sqlite',
          );
          final aside = await store.rename('${store.path}.aside');
          final address = await runs('grok', ['grok', '-s', goals, '--trust']);
          await toldOn(address, goals);
          await grok.mirrors.caughtUp(address);
          await aside.rename(store.path);
          await until(
            () => goalStatusIn(grok.wholeLinesOf(goals)) == 'paused',
            what: 'its goal paused',
          );
          terminals.status(address, 'working');
          terminals.status(address, 'done');
          await until(() => read.length == 1, what: 'its rest read');
          await grok.mirrors.settled;

          expect(stepsIn(grok.linesOf(goals)), [('pausedAtEnd', null)]);
        },
      );
    },
  );
}

/// Gives the file at [path] the mode [mode], as chmod does: with no write in
/// it, an append to it fails, as one does on a disk that takes none.
Future<void> _mode(String path, String mode) async {
  final set = await Process.run('chmod', [mode, path]);
  if (set.exitCode != 0) throw StateError('chmod: ${set.stderr}');
}

/// A disk whose file at [full] takes no more, as a full one says it, and is
/// read all the same (mechanics only): no device stands in for it, as
/// `/dev/full` never ends a read.
final class _FullDisk extends IOOverrides {
  String? full;

  @override
  File createFile(String path) =>
      path == full ? _FullFile(super.createFile(path)) : super.createFile(path);
}

/// [_file] as a full disk has it: every write ends with ENOSPC.
final class _FullFile implements File {
  _FullFile(this._file);

  final File _file;

  @override
  String get path => _file.path;

  @override
  bool existsSync() => _file.existsSync();

  @override
  Future<FileStat> stat() => _file.stat();

  @override
  Stream<List<int>> openRead([int? start, int? end]) =>
      _file.openRead(start, end);

  @override
  Future<List<String>> readAsLines({Encoding encoding = utf8}) =>
      _file.readAsLines(encoding: encoding);

  @override
  Future<File> create({bool recursive = false, bool exclusive = false}) async =>
      this;

  @override
  Future<RandomAccessFile> open({FileMode mode = FileMode.read}) =>
      _file.open(mode: mode);

  @override
  Future<File> writeAsString(
    String contents, {
    FileMode mode = FileMode.write,
    Encoding encoding = utf8,
    bool flush = false,
  }) => throw FileSystemException(
    'writeFrom failed',
    path,
    const OSError('No space left on device', 28),
  );

  @override
  Object? noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('${invocation.memberName}');
}
