import 'dart:convert';
import 'dart:io';

import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/outside_sessions.dart';
import 'package:ruddr_server/src/agents/server_hc.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/reads_aside.dart' show ReadsOver;
import 'package:ruddr_server/src/transcripts/session_files.dart';
import 'package:ruddr_server/src/transcripts/session_starts.dart';
import 'package:test/test.dart';

import '../agents/support/fake_terminals.dart';
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../support/cut_reads.dart';
import 'support/fixtures.dart' show scratchFolder;

/// Which file a session's labels name (S778; SPEC §9.1): the one its
/// transcript is in, whatever its agent named as it started. Claude, resumed
/// from another folder than the one it keeps a session under, names a file
/// in its own, where none is; and one that enters a worktree takes its file
/// there, which its status line alone says.
void main() {
  const session = '11111111-7778-4111-8111-111111111111';

  /// The server's sessions following a new hc whose terminal t8 runs [kind],
  /// which keeps its sessions in [home]: what a test acts on, what they
  /// logged, and the terminals they were told rest with nothing to read.
  /// With [named], a server from before S778 labelled t8 with [session] in
  /// that file, and its agent worked there since and rests.
  Future<
    ({
      FakeTerminals terminals,
      SessionStarts starts,
      HcGateway gateway,
      List<String> log,
      List<String> unread,
    })
  >
  followed(AgentKind kind, {required String home, String? named}) async {
    final core = await FakeHcCore.start();
    addTearDown(core.stop);
    final terminals = FakeTerminals(core);
    terminals.records['t8'] = terminalRecord(
      't8',
      labels: {
        'app': 'ruddr',
        'ruddr.agent': kind.name,
        'ruddr.chat': '8',
        if (named != null) ...{
          'ruddr.session': session,
          'ruddr.transcript': named,
          'ruddr.source': 'resume',
          'ruddr.s.$session': jsonEncode({
            'path': named,
            'source': 'resume',
            'at': 1794034700000,
          }),
        },
      },
      status: named == null ? null : {'state': 'idle'},
      turn: named == null ? 0 : 1,
    );
    core.terminals = terminals.records.values.toList();
    final gateway = HcGateway(
      socketPath: core.socketPath,
      filter: ServerHc.filter,
      requiredFeatures: ServerHc.requiredFeatures,
    );
    final log = <String>[];
    final unread = <String>[];
    final starts =
        SessionStarts(
            gateway: gateway,
            now: () => DateTime.utc(2026, 12, 25, 19, 39),
            files: SessionFiles(
              outside: OutsideSessions(homes: {kind: home}),
              log: log.add,
            ),
          )
          ..unread = ((terminal) => unread.add(terminal.address))
          ..start();
    gateway.start();
    addTearDown(() async {
      await starts.close();
      await gateway.stop();
    });
    await until(() => gateway.connected, what: 'hc');
    return (
      terminals: terminals,
      starts: starts,
      gateway: gateway,
      log: log,
      unread: unread,
    );
  }

  /// Has t8's SessionStart hook tell [session], started as [source] says,
  /// its transcript at [path], and waits for the server's labels of it
  /// (mechanics only).
  Future<void> hookTells(
    FakeTerminals terminals,
    HcGateway gateway, {
    required String path,
    required String source,
  }) async {
    terminals.label('t8', {
      'ruddr.s.$session': jsonEncode({
        'session_id': session,
        'transcript_path': path,
        'source': source,
      }),
      'ruddr.started': session,
    });
    await hcHolds(
      gateway,
      address: 't8',
      shows: (terminal) => terminal.labels['ruddr.source'] == source,
    );
  }

  /// What t8's labels say of [session]: the file it's on, and the one the
  /// session's own label names, with how it started.
  List<Object?> namedIn(HcGateway gateway) {
    final labels = gateway.terminals['t8']!.labels;
    final own = jsonDecode(labels['ruddr.s.$session']!) as Map;
    return [labels['ruddr.transcript'], own['path'], own['source']];
  }

  /// An empty file at [path], its folders made (mechanics only).
  Future<String> fileAt(String path) async {
    await File(path).create(recursive: true);
    return path;
  }

  group(
    'Given a session its agent keeps in another folder than the one it named,',
    () {
      late String home;
      late List<String> log;

      setUp(() async {
        home = (await scratchFolder()).path;
        log = [];
      });

      /// What a look for [session] of [kind], named at [told], gives as the
      /// server stops: the error it ends with, or the file it found.
      Future<Object?> lookedForAtStop(AgentKind kind, String told) =>
          withReadsCut(
            () =>
                SessionFiles(
                      outside: OutsideSessions(homes: {kind: home}),
                      log: log.add,
                    )
                    .of(kind, session, told)
                    .then<Object?>(
                      (found) => found,
                      onError: (Object error) => error,
                    ),
          );

      test(
        'when a Codex one is looked for as the server stops, '
        'then the look ends as no more is read, and tells nothing of it.',
        () async {
          await fileAt(
            '$home/sessions/2026/12/25/rollout-2026-12-25T19-39-00-$session.jsonl',
          );
          final ended = await lookedForAtStop(
            AgentKind.codex,
            '$home/gone/rollout-2026-12-25T19-39-00-$session.jsonl',
          );

          expect([ended, log], [isA<ReadsOver>(), isEmpty]);
        },
      );

      test(
        'when a Claude one is looked for as the server stops, '
        'then the look ends as no more is read, and tells nothing of it.',
        () async {
          await fileAt('$home/projects/-scratchpad/$session.jsonl');
          final ended = await lookedForAtStop(
            AgentKind.claude,
            '$home/projects/-work/$session.jsonl',
          );

          expect([ended, log], [isA<ReadsOver>(), isEmpty]);
        },
      );
    },
  );

  test(
    'Given a session named in a file that\'s gone, and Codex\'s folder of sessions with none in it, '
    'when it\'s looked for as the server stops, '
    'then the look ends as no more is read, and tells nothing of it.',
    () async {
      final home = (await scratchFolder()).path;
      await Directory('$home/sessions').create();
      final log = <String>[];
      final ended = await withReadsCut<Object?>(
        () =>
            SessionFiles(
                  outside: OutsideSessions(homes: {AgentKind.codex: home}),
                  log: log.add,
                )
                .of(AgentKind.codex, session, '$home/gone/$session.jsonl')
                .then<Object?>(
                  (found) => found,
                  onError: (Object error) => error,
                ),
      );

      expect([ended, log], [isA<ReadsOver>(), isEmpty]);
    },
  );

  group(
    'Given a Claude session Claude keeps under a scratchpad\'s folder, and a terminal that runs in "work",',
    () {
      late String home;
      late String kept;
      late String told;
      late FakeTerminals terminals;
      late SessionStarts starts;
      late HcGateway gateway;
      late List<String> log;

      setUp(() async {
        home = (await scratchFolder()).path;
        kept = await fileAt('$home/projects/-scratchpad/$session.jsonl');
        told = '$home/projects/-work/$session.jsonl';
        (:terminals, :starts, :gateway, :log, unread: _) = await followed(
          AgentKind.claude,
          home: home,
        );
      });

      test(
        'when its hook tells it resumed, in a file of the folder "work" where none is, '
        'then its labels name the file it\'s in, resumed.',
        () async {
          await hookTells(terminals, gateway, path: told, source: 'resume');

          expect(namedIn(gateway), [kept, kept, 'resume']);
        },
      );

      test(
        'when its hook tells it resumed, in a file of the folder "work" where none is, '
        'then the log says where it was looked for, and where it is.',
        () async {
          await hookTells(terminals, gateway, path: told, source: 'resume');

          expect(log, ['session $session isn\'t at $told: it\'s in $kept']);
        },
      );

      test(
        'when its hook tells it resumed, in a file of the folder "work" that is there, '
        'then its labels name that one.',
        () async {
          await fileAt(told);
          await hookTells(terminals, gateway, path: told, source: 'resume');

          expect(namedIn(gateway), [told, told, 'resume']);
        },
      );

      test(
        'when its file is taken to a worktree\'s folder, which its status line names, '
        'then its labels name it there.',
        () async {
          await hookTells(terminals, gateway, path: kept, source: 'startup');
          final moved = '$home/projects/-work-tree/$session.jsonl';
          await Directory(File(moved).parent.path).create();
          await File(kept).rename(moved);
          await starts.named('t8', session, moved);

          expect(namedIn(gateway), [moved, moved, 'startup']);
        },
      );

      test(
        'when its status line names the file of another session, '
        'then its labels stay as they are.',
        () async {
          await hookTells(terminals, gateway, path: kept, source: 'startup');
          final other = await fileAt('$home/projects/-work/other.jsonl');
          await starts.named(
            't8',
            '22222222-7778-4222-8222-222222222222',
            other,
          );

          expect(namedIn(gateway), [kept, kept, 'startup']);
        },
      );

      test(
        'when its status line names a file that isn\'t there, '
        'then its labels stay as they are.',
        () async {
          await hookTells(terminals, gateway, path: kept, source: 'startup');
          await starts.named('t8', session, told);

          expect(namedIn(gateway), [kept, kept, 'startup']);
        },
      );
    },
  );

  test(
    'Given a Claude session with no file left in any folder, '
    'when its hook tells it resumed, '
    'then the log says that none of Claude\'s folders holds it.',
    () async {
      final home = (await scratchFolder()).path;
      final told = '$home/projects/-work/$session.jsonl';
      final (
        :terminals,
        starts: _,
        :gateway,
        :log,
        unread: _,
      ) = await followed(
        AgentKind.claude,
        home: home,
      );
      await hookTells(terminals, gateway, path: told, source: 'resume');

      expect(log, [
        'session $session isn\'t at $told: none of claude\'s folders '
            'holds it',
      ]);
    },
  );

  group(
    'Given a new Claude session, whose hook names a file that isn\'t there yet,',
    () {
      late String home;
      late String told;
      late FakeTerminals terminals;
      late HcGateway gateway;
      late List<String> log;
      late List<String> unread;

      setUp(() async {
        home = (await scratchFolder()).path;
        told = '$home/projects/-work/$session.jsonl';
        (:terminals, starts: _, :gateway, :log, :unread) = await followed(
          AgentKind.claude,
          home: home,
        );
        await hookTells(terminals, gateway, path: told, source: 'startup');
      });

      test(
        'when it rests, waiting for its first message, '
        'then its labels name that file, and the log says nothing of it.',
        () async {
          terminals.status('t8', 'idle');
          await hcHolds(
            gateway,
            address: 't8',
            shows: (terminal) => terminal.status?.state == 'idle',
          );
          // A session told after its rest is labelled past that rest's look.
          await hookTells(terminals, gateway, path: told, source: 'clear');

          expect(
            [...namedIn(gateway), ...log, ...unread],
            [told, told, 'clear'],
          );
        },
      );

      test(
        'when it works, and its file appears in another folder before it rests, '
        'then its labels name it there.',
        () async {
          terminals.status('t8', 'working');
          final late = await fileAt(
            '$home/projects/-scratchpad/$session.jsonl',
          );
          terminals.status('t8', 'idle');
          await hcHolds(
            gateway,
            address: 't8',
            shows: (terminal) => terminal.labels['ruddr.transcript'] == late,
          );

          expect(namedIn(gateway), [late, late, 'startup']);
        },
      );

      test(
        'when it works and rests twice, its file nowhere, '
        'then each rest is told as one with nothing to read, and the log says so once.',
        () async {
          terminals
            ..status('t8', 'working')
            ..status('t8', 'idle');
          await until(() => unread.length == 1, what: 'its first rest');
          terminals
            ..status('t8', 'working')
            ..status('t8', 'done');
          await until(() => unread.length == 2, what: 'its second rest');

          expect(
            [...unread, ...log],
            [
              't8',
              't8',
              'session $session isn\'t at $told: none of claude\'s folders '
                  'holds it',
            ],
          );
        },
      );

      test(
        'when its file appears where its hook named it, and it works and rests, '
        'then no rest of its is told as one with nothing to read.',
        () async {
          await fileAt(told);
          terminals.status('t8', 'working');
          await hcHolds(
            gateway,
            address: 't8',
            shows: (terminal) => terminal.status?.state == 'working',
          );
          terminals.status('t8', 'idle');
          // A session told after its rest is labelled past that rest's look.
          await hookTells(terminals, gateway, path: told, source: 'clear');

          expect([...unread, ...log], isEmpty);
        },
      );
    },
  );

  test(
    'Given a Claude session at rest under a scratchpad\'s folder, which a server from before S778 labelled with a file of the folder "work" where none is, '
    'when the server starts, '
    'then its labels name the file it\'s in, resumed as before.',
    () async {
      final home = (await scratchFolder()).path;
      final kept = await fileAt('$home/projects/-scratchpad/$session.jsonl');
      final (
        terminals: _,
        starts: _,
        :gateway,
        log: _,
        unread: _,
      ) = await followed(
        AgentKind.claude,
        home: home,
        named: '$home/projects/-work/$session.jsonl',
      );
      await hcHolds(
        gateway,
        address: 't8',
        shows: (terminal) => terminal.labels['ruddr.transcript'] == kept,
      );

      expect(namedIn(gateway), [kept, kept, 'resume']);
    },
  );

  test(
    'Given a Claude session at rest after its work, its file gone from every folder, '
    'when the server starts, '
    'then its rest is told as one with nothing to read.',
    () async {
      final home = (await scratchFolder()).path;
      final (
        terminals: _,
        starts: _,
        gateway: _,
        log: _,
        :unread,
      ) = await followed(
        AgentKind.claude,
        home: home,
        named: '$home/projects/-work/$session.jsonl',
      );
      await until(() => unread.isNotEmpty, what: 'its rest');

      expect(unread, ['t8']);
    },
  );

  group(
    'Given a Grok session, whose transcript Ruddr writes itself and hasn\'t yet,',
    () {
      late String told;
      late FakeTerminals terminals;
      late HcGateway gateway;
      late List<String> log;
      late List<String> unread;

      setUp(() async {
        final home = (await scratchFolder()).path;
        told = '$home/mirrors/$session.jsonl';
        (:terminals, starts: _, :gateway, :log, :unread) = await followed(
          AgentKind.grok,
          home: home,
        );
        await hookTells(terminals, gateway, path: told, source: 'startup');
      });

      test(
        'when it works and rests, '
        'then no rest of its is told as one with nothing to read.',
        () async {
          terminals.status('t8', 'working');
          await hcHolds(
            gateway,
            address: 't8',
            shows: (terminal) => terminal.status?.state == 'working',
          );
          terminals.status('t8', 'idle');
          // A session told after its rest is labelled past that rest's look.
          await hookTells(terminals, gateway, path: told, source: 'clear');

          expect([...unread, ...log], isEmpty);
        },
      );
    },
  );

  group(
    'Given a Codex session whose rollout Codex packed,',
    () {
      late String told;
      late FakeTerminals terminals;
      late HcGateway gateway;
      late List<String> log;
      late List<String> unread;

      setUp(() async {
        final home = (await scratchFolder()).path;
        told =
            '$home/sessions/2026/12/18/'
            'rollout-2026-12-18T10-00-00-$session.jsonl';
        await fileAt('$told.zst');
        (:terminals, starts: _, :gateway, :log, :unread) = await followed(
          AgentKind.codex,
          home: home,
        );
        await hookTells(terminals, gateway, path: told, source: 'resume');
      });

      test(
        'when it works and rests, '
        'then no rest of its is told as one with nothing to read: it\'s read packed.',
        () async {
          terminals.status('t8', 'working');
          await hcHolds(
            gateway,
            address: 't8',
            shows: (terminal) => terminal.status?.state == 'working',
          );
          terminals.status('t8', 'idle');
          // A session told after its rest is labelled past that rest's look.
          await hookTells(terminals, gateway, path: told, source: 'clear');

          expect([...unread, ...log], isEmpty);
        },
      );
    },
  );

  group(
    'Given a Claude session with a file under each of two folders,',
    () {
      late SessionFiles files;
      late String written;

      setUp(() async {
        final home = (await scratchFolder()).path;
        final before = await fileAt('$home/projects/-before/$session.jsonl');
        written = await fileAt('$home/projects/-written/$session.jsonl');
        await File(before).setLastModified(DateTime.utc(2026, 12, 24));
        await File(written).setLastModified(DateTime.utc(2026, 12, 25));
        files = SessionFiles(
          outside: OutsideSessions(homes: {AgentKind.claude: home}),
        );
      });

      test(
        'when it\'s looked for, named in a third where none is, '
        'then the one written last is its file.',
        () async {
          expect(
            await files.of(AgentKind.claude, session, '/none/$session.jsonl'),
            written,
          );
        },
      );
    },
  );
}
