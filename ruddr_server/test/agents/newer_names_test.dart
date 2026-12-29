@Timeout(Duration(minutes: 4))
library;

import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/agents/agent_machine.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

import '../support/server_process.dart';
import 'support/every_name.dart';

/// A record a newer Ruddr wrote, with a name this one doesn't know in any of
/// its places (S888): where the name only tells something, it's passed over;
/// where the agent's state hangs on it, the record isn't read, and is left as
/// it is; and the server starts on it all the same, so that the Ruddr before
/// can always go on from what the next one wrote.
void main() {
  /// [record] as its row's text reads back, [from] in it replaced by [to].
  AgentRecord readWith(AgentRecord record, String from, String to) {
    final written = jsonEncode(record.toJson());
    expect(written, contains(from));
    return AgentRecord.fromJson(
      (jsonDecode(written.replaceFirst(from, to)) as Map).cast(),
    );
  }

  group('Given a record with a name in each place one can stand,', () {
    late AgentRecord record;

    setUp(() => record = recordOfEveryName(_at));

    test(
      'when a restart ended its turn and "hopes", which only a newer Ruddr knows, '
      'then it\'s read with its turn alone.',
      () {
        final read = readWith(record, '"commands"', '"hopes"');

        expect(read.interruptions.single.ended, {RestartEnded.turn});
      },
    );

    test(
      'when what asked for its state is "a guest", which only a newer Ruddr knows, '
      'then it\'s read, asked by the server and none of you.',
      () {
        final read = readWith(record, '"who":"you"', '"who":"a guest"');

        expect(read.cause.who, Asker.server);
      },
    );

    test(
      'when its news is of a kind only a newer Ruddr knows, '
      'then it\'s read with the time of its news.',
      () {
        final read = readWith(record, '"kind":"answer"', '"kind":"gift"');

        expect(read.forYou!.at, _at);
      },
    );

    test(
      'when its pause is at "handoff", a step only a newer Ruddr knows, '
      'then it isn\'t read, naming the step.',
      () {
        expect(
          () => readWith(record, '"step":"stop"', '"step":"handoff"'),
          throwsA(
            isA<UnknownName>()
                .having((it) => it.what, 'what', 'PauseStep')
                .having((it) => it.name, 'name', 'handoff'),
          ),
        );
      },
    );

    test(
      'when it\'s read, '
      'then no name is read by byName, which a newer Ruddr\'s would stop at.',
      () {
        expect(_recordSources(), everyElement(isNot(contains('.byName('))));
      },
    );

    test(
      'when a newer Ruddr\'s name takes each of its places in turn, '
      'then every kind of name the records are read by is among them.',
      () {
        final met = <String>{};
        for (final json in withEachStranger(
          jsonDecode(jsonEncode(record.toJson())),
          'hibernating',
        ).values) {
          try {
            AgentRecord.fromJson((json! as Map).cast());
          } on UnknownName catch (unknown) {
            met.add(unknown.what);
          }
        }
        final read = {
          for (final source in _recordSources())
            for (final match in RegExp(
              r'_known\(\s*(\w+)\.values',
            ).allMatches(source))
              match[1]!,
        };

        expect(met, containsAll(read));
      },
    );
  });

  group(
    'Given a database whose chats\' records each hold a newer Ruddr\'s name in another of their places, and beside them "Atlas", paused,',
    () {
      late Directory scratch;
      late String database;
      late Map<String, String> written;

      setUpAll(() async {
        scratch = await Directory.systemTemp.createTemp('newer-names.');
        addTearDown(() => scratch.delete(recursive: true));
        database = '${scratch.path}/ruddr_dev.db';
        final known = jsonEncode(recordOfEveryName(_at).toJson());
        written = {
          for (final MapEntry(key: place, value: json) in withEachStranger(
            jsonDecode(known),
            'hibernating',
          ).entries)
            place: jsonEncode(json),
        };
        final db = sqlite3.open(database);
        try {
          db.execute(
            File(
              '${_newestMigration()}/definition.sql',
            ).readAsStringSync(),
          );
          for (final MapEntry(key: name, value: record) in {
            ...written,
            'Atlas': known,
          }.entries) {
            db.execute(
              'INSERT INTO "chat" ("agentKind", "cwd", "createdAt", '
              '"avatarSeed", "name", "sessionId", "tokenSecret", '
              '"agentRecord") VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
              [
                'claude',
                '/work/atlas',
                _at.millisecondsSinceEpoch,
                name,
                name,
                's888-$name',
                'secret-$name',
                record,
              ],
            );
          }
        } finally {
          db.close();
        }
      });

      group('when the server starts on it,', () {
        late int readyz;
        late String output;
        late int chatsLeftOut;
        late Map<String, String> after;

        /// How many chats the server hasn't taken in yet: it keeps which tab
        /// each one follows once it has read them all.
        int chatsLeft() {
          final db = sqlite3.open(database, mode: OpenMode.readOnly);
          try {
            db.execute('PRAGMA busy_timeout = 5000');
            return db
                    .select(
                      'SELECT count(*) AS "left" FROM "chat" '
                      'WHERE "followsKept" IS NOT 1',
                    )
                    .single['left']
                as int;
          } finally {
            db.close();
          }
        }

        setUpAll(() async {
          (readyz, output) = await startAndStop(
            scratch.path,
            until: () async => chatsLeft() == 0,
          );
          chatsLeftOut = chatsLeft();
          final db = sqlite3.open(database, mode: OpenMode.readOnly);
          try {
            after = {
              for (final row in db.select(
                'SELECT "name", "agentRecord" FROM "chat"',
              ))
                row['name'] as String: row['agentRecord'] as String,
            };
          } finally {
            db.close();
          }
        });

        test('then it started.', () {
          expect(readyz, 200, reason: output);
        });

        test('then it took in every chat.', () {
          expect(chatsLeftOut, 0, reason: output);
        });

        test('then "Atlas" is paused still.', () {
          final record = AgentRecord.fromJson(
            (jsonDecode(after['Atlas']!) as Map).cast(),
          );

          expect(record.stand, isA<Paused>());
        });

        test('then each record it couldn\'t read is as it was.', () {
          final unread = {
            for (final MapEntry(key: place, value: record) in written.entries)
              if (!_reads(record)) place: record,
          };

          expect(
            {for (final place in unread.keys) place: after[place]},
            unread,
          );
        });
      });
    },
  );
}

/// When the records were last moved.
final _at = DateTime.utc(2026, 12, 28, 9);

/// The sources of what reads a record.
List<String> _recordSources() => [
  for (final file in [
    'agent_machine_moves',
    'agent_machine_record',
    'agent_machine_records',
  ])
    File('lib/src/agents/$file.dart').readAsStringSync(),
];

/// Whether this Ruddr reads [record].
bool _reads(String record) {
  try {
    AgentRecord.fromJson((jsonDecode(record) as Map).cast());
    return true;
  } on UnknownName {
    return false;
  }
}

/// The newest migration's folder, whose schema the server starts on.
String _newestMigration() =>
    'migrations/'
    '${File('migrations/migration_registry.txt').readAsLinesSync().lastWhere((line) => RegExp(r'^\d+$').hasMatch(line))}';
