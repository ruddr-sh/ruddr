import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/agents/outside_sessions.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/reads_aside.dart';
import 'package:test/test.dart';

import '../transcripts/support/counted_reads.dart';
import '../transcripts/support/packed.dart';
import 'support/outside_homes.dart';

/// Where the sessions outside Ruddr ran, kept from one start of the server to
/// the next, and read apart from the loop it answers on (S1004): a session
/// Codex packed away is unpacked once, however often the server starts. The
/// sessions are made up, in scratch homes, and the files opened counted.
void main() {
  const pool = '10040000-0000-4a1a-8a1a-000000000001';
  const nav = '10040000-0000-4a1a-8a1a-000000000002';

  /// Whether the file at a path is a session Codex packed away.
  bool packed(String path) => path.endsWith('.zst');

  group(
    'Given a session Codex ran in "pool" and packed away, which a server listed before it stopped,',
    () {
      late OutsideHomes homes;
      late String rollout;

      setUp(() async {
        homes = await OutsideHomes.create();
        rollout = await homes.codexRollout(
          pool,
          cwd: await homes.folder('pool'),
          firstMessage: 'Fill the pool',
        );
        await packsAway(rollout);
        final server = _server(homes);
        await server.all(words: false);
        await server.keepNow();
      });

      group('when the next server lists the sessions for their folders,', () {
        late CountedReads reads;
        late List<OutsideSession> listed;

        setUp(() async {
          reads = CountedReads(listed: true, only: packed);
          listed = await reads.run(() => _server(homes).all(words: false));
        });

        test('then it unpacks none.', () {
          expect(reads.opened, isEmpty);
        });

        test('then the session is listed in "pool".', () {
          expect(_folders(listed), {pool: '${homes.root}/work/pool'});
        });
      });

      test(
        'when the next server lists the sessions with their titles, '
        'then the session is listed by its first message, "Fill the pool".',
        () async {
          final listed = await _server(homes).all();

          expect(_titles(listed), {pool: 'Fill the pool'});
        },
      );

      test(
        'when it is packed away anew as run in "nav", and the next server lists the sessions, '
        'then the session is listed in "nav".',
        () async {
          await homes.codexRollout(
            pool,
            cwd: await homes.folder('nav'),
            at: DateTime.utc(2026, 12, 30, 9),
          );
          await packsAway(rollout);

          final listed = await _server(homes).all(words: false);

          expect(_folders(listed), {pool: '${homes.root}/work/nav'});
        },
      );

      test(
        'when one run in "quay", as long and written at the same time, is put in its place, and the next server lists the sessions, '
        'then the session is listed in "quay".',
        () async {
          final before = await FileStat.stat('$rollout.zst');
          await homes.codexRollout(
            pool,
            cwd: await homes.folder('quay'),
            firstMessage: 'Fill the pool',
            at: before.modified,
          );
          await packsAway(rollout);

          final listed = await _server(homes).all(words: false);

          expect(_folders(listed), {pool: '${homes.root}/work/quay'});
        },
      );

      test(
        'when Codex writes it again and goes on in it, and the next server lists the sessions, '
        'then the session is listed in "pool", written then.',
        () async {
          writesAgain(rollout);
          final file = File(rollout);
          await file.writeAsString(
            '${jsonEncode({'type': 'event_msg', 'payload': null})}\n',
            mode: FileMode.append,
          );
          await file.setLastModified(DateTime.utc(2026, 12, 30, 9));

          final listed = await _server(homes).all(words: false);

          expect(
            [
              for (final session in listed)
                (session.folder, session.lastActivityAt),
            ],
            [('${homes.root}/work/pool', DateTime.utc(2026, 12, 30, 9))],
          );
        },
      );

      test(
        'when what the server kept is cut short, and the next server lists the sessions, '
        'then the session is listed in "pool".',
        () async {
          final kept = File(_keptAt(homes));
          final text = await kept.readAsString();
          await kept.writeAsString(text.substring(0, text.length ~/ 2));

          final listed = await _server(homes).all(words: false);

          expect(_folders(listed), {pool: '${homes.root}/work/pool'});
        },
      );
    },
  );

  group(
    'Given a Claude session of "nav" and one Codex ran in "pool" and packed away, and a server that reads them in an isolate of its own,',
    () {
      late OutsideHomes homes;
      late ReadsAside aside;

      setUp(() async {
        homes = await OutsideHomes.create();
        await homes.claudeSession(
          nav,
          cwd: await homes.folder('nav'),
          firstMessage: 'Draw the nav',
        );
        await packsAway(
          await homes.codexRollout(
            pool,
            cwd: await homes.folder('pool'),
            firstMessage: 'Fill the pool',
          ),
        );
        aside = ReadsAside(most: 1, log: printOnFailure);
        addTearDown(aside.close);
      });

      group('when it lists the sessions with their titles,', () {
        late CountedReads reads;
        late List<OutsideSession> listed;

        setUp(() async {
          reads = CountedReads(listed: true);
          listed = await reads.run(_server(homes, readAside: aside.run).all);
        });

        test('then its own loop opens no transcript.', () {
          expect(reads.opened, isEmpty);
        });

        test('then each is listed by its first message.', () {
          expect(_titles(listed), {
            nav: 'Draw the nav',
            pool: 'Fill the pool',
          });
        });

        test('then each is listed in the folder it ran in.', () {
          expect(_folders(listed), {
            nav: '${homes.root}/work/nav',
            pool: '${homes.root}/work/pool',
          });
        });
      });
    },
  );

  group(
    'Given 130 sessions Codex ran in "pool" and packed away,',
    () {
      late OutsideHomes homes;

      setUp(() async {
        homes = await OutsideHomes.create();
        final folder = await homes.folder('pool');
        for (var n = 0; n < 130; n++) {
          await packsAway(await homes.codexRollout(_session(n), cwd: folder));
        }
      });

      group(
        'when a server stops while it lists them, once it has read some, and the next server lists them,',
        () {
          late Object? ended;
          late CountedReads reads;
          late List<OutsideSession> listed;

          setUp(() async {
            // What it kept before, then the first of the sessions.
            final server = _server(homes, readAside: _stopsAfter(2));
            ended = await server
                .all(words: false)
                .then<Object?>((_) => null, onError: (Object error) => error);
            await server.keepNow();
            reads = CountedReads(listed: true, only: packed);
            listed = await reads.run(() => _server(homes).all(words: false));
          });

          test('then the first server\'s list ends as no more is read.', () {
            expect(ended, isA<ReadsOver>());
          });

          test('then the next unpacks only those the first had not read.', () {
            expect(reads.opened.toSet(), hasLength(inExclusiveRange(0, 130)));
          });

          test('then the next lists all 130.', () {
            expect(listed, hasLength(130));
          });
        },
      );
    },
  );
}

/// The sessions of [homes] as a server that starts now reads them, each start
/// by [readAside], what it kept of them in [_keptAt]. It has written that by
/// the time its homes go.
OutsideSessions _server(
  OutsideHomes homes, {
  ReadAside readAside = readOnLoop,
}) {
  final server = OutsideSessions(
    homes: {AgentKind.claude: homes.claude, AgentKind.codex: homes.codex},
    readAside: readAside,
    keptAt: _keptAt(homes),
    log: printOnFailure,
  );
  addTearDown(server.keepNow);
  return server;
}

String _keptAt(OutsideHomes homes) => '${homes.root}/data/sessions.jsonl';

/// Makes the first [reads] it's asked, and then none, as a server's reads aside
/// do once it stops.
ReadAside _stopsAfter(int reads) {
  var made = 0;
  return <R>(FutureOr<R> Function() read) async =>
      made++ < reads ? await read() : throw ReadsOver();
}

/// The id of the session [n].
String _session(int n) => '10040000-0000-4a1a-8a1a-${'$n'.padLeft(12, '0')}';

/// The folder each of [sessions] is listed in, by its id.
Map<String, String> _folders(List<OutsideSession> sessions) => {
  for (final session in sessions) session.id: session.folder,
};

/// The title each of [sessions] is listed by, by its id.
Map<String, String?> _titles(List<OutsideSession> sessions) => {
  for (final session in sessions) session.id: session.title,
};
