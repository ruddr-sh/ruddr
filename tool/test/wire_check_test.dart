@Tags(['night'])
library;

import 'dart:io';

import 'package:test/test.dart';

import 'support/wire_repo.dart';

/// The check, compiled once for every run.
late String tool;

/// The changelog's tool, which an install runs, compiled once for every
/// run.
late String changelogTool;

const releaseWay = "The last release's client against the new server";
const newWay = "The new client against the last release's server";
const installWay = "The newest install's client against the new server";
const newOverInstallWay = "The new client against the newest install's server";
const flagsHeading = "Couldn't resolve, flags and not breaks";

void main() {
  setUpAll(() async {
    final build = await Directory.systemTemp.createTemp('wire-check-tool-');
    addTearDown(() => build.delete(recursive: true));
    tool = '${build.path}/wire_check.dill';
    changelogTool = '${build.path}/changelog.dill';
    for (final (source, out) in [
      ('wire_check.dart', tool),
      ('changelog.dart', changelogTool),
    ]) {
      final compiled = await Process.run(Platform.resolvedExecutable, [
        'compile',
        'kernel',
        source,
        '-o',
        out,
      ]);
      if (compiled.exitCode != 0) throw StateError('${compiled.stderr}');
    }
  });

  group('Given a release whose app streams chats and saves one, '
      'and a new version whose chat has a field added as optional, '
      'and whose save has an argument added as optional,', () {
    late WireRepo repo;

    setUpAll(() async {
      repo = await WireRepo.make();
      repo.model('ChatModel', {'id': 'int', 'title': 'String'});
      repo.client({
        'chats': [
          const EndpointMethod.stream('watchModels', returns: 'ChatModel'),
          const EndpointMethod.call('save', arguments: ['ChatModel model']),
        ],
      });
      repo.app(['chats.watchModels()', 'chats.save(model)']);
      await repo.release('0.186.0');
      repo.model('ChatModel', {
        'id': 'int',
        'title': 'String',
        'caughtUp': 'bool?',
      });
      repo.client({
        'chats': [
          const EndpointMethod.stream('watchModels', returns: 'ChatModel'),
          const EndpointMethod.call(
            'save',
            arguments: ['ChatModel model', 'String? sendId'],
          ),
        ],
      });
    });

    tearDownAll(() => repo.tearDown());

    group('when the wire is checked,', () {
      late ProcessResult result;

      setUpAll(() async {
        result = await repo.check(tool);
      });

      test('then it passes.', () {
        expect(result.exitCode, 0, reason: '${result.stdout}');
      });

      test('then it names no break either way.', () {
        expect(waysOf(result.stdout as String), isEmpty);
        expect(result.stdout, contains('No break: the wire holds both ways.'));
      });
    });
  });

  group('Given a release whose app streams chats and saves one, '
      'and a new version whose chat has a field added as required,', () {
    late WireRepo repo;

    setUpAll(() async {
      repo = await WireRepo.make();
      repo.model('ChatModel', {'id': 'int', 'title': 'String'});
      repo.client({
        'chats': [
          const EndpointMethod.stream('watchModels', returns: 'ChatModel'),
          const EndpointMethod.call('save', arguments: ['ChatModel model']),
        ],
      });
      repo.app(['chats.watchModels()', 'chats.save(model)']);
      await repo.release('0.186.0');
      repo.model('ChatModel', {
        'id': 'int',
        'title': 'String',
        'caughtUp': 'bool',
      });
    });

    tearDownAll(() => repo.tearDown());

    group('when the wire is checked,', () {
      late ProcessResult result;

      setUpAll(() async {
        result = await repo.check(tool);
      });

      test('then it fails.', () {
        expect(result.exitCode, 1, reason: '${result.stdout}');
      });

      test(
        "then it names the field the last release's client doesn't send to the new server.",
        () {
          expect(waysOf(result.stdout as String)[releaseWay], [
            "✗ ChatModel.caughtUp: added as required, and the last release's "
                "client doesn't send it (chats.save(model)).",
          ]);
        },
      );

      test(
        "then it names the field the last release's server doesn't send to the new client.",
        () {
          expect(waysOf(result.stdout as String)[newWay], [
            "✗ ChatModel.caughtUp: added as required, and the last release's "
                "server doesn't send it (chats.watchModels).",
          ]);
        },
      );
    });
  });

  group('Given a release whose app streams chats and saves one, '
      'and a new version whose chat has a field added with a default,', () {
    late WireRepo repo;

    setUpAll(() async {
      repo = await WireRepo.make();
      repo.model('ChatModel', {'id': 'int', 'title': 'String'});
      repo.client({
        'chats': [
          const EndpointMethod.stream('watchModels', returns: 'ChatModel'),
          const EndpointMethod.call('save', arguments: ['ChatModel model']),
        ],
      });
      repo.app(['chats.watchModels()', 'chats.save(model)']);
      await repo.release('0.186.0');
      repo.model(
        'ChatModel',
        {'id': 'int', 'title': 'String', 'held': 'bool'},
        defaults: {'held'},
      );
    });

    tearDownAll(() => repo.tearDown());

    test('when the wire is checked, '
        'then it passes with no break.', () async {
      final result = await repo.check(tool);

      expect(result.exitCode, 0, reason: '${result.stdout}');
      expect(waysOf(result.stdout as String), isEmpty);
    });
  });

  group('Given a release whose app streams chats with an int id, '
      'and a new version whose chat id is a String,', () {
    late WireRepo repo;

    setUpAll(() async {
      repo = await WireRepo.make();
      repo.model('ChatModel', {'id': 'int'});
      repo.client({
        'chats': [
          const EndpointMethod.stream('watchModels', returns: 'ChatModel'),
        ],
      });
      repo.app(['chats.watchModels()']);
      await repo.release('0.186.0');
      repo.model('ChatModel', {'id': 'String'});
    });

    tearDownAll(() => repo.tearDown());

    test('when the wire is checked, '
        'then it fails, naming the field and both its types.', () async {
      final result = await repo.check(tool);

      expect(result.exitCode, 1, reason: '${result.stdout}');
      expect(waysOf(result.stdout as String), {
        releaseWay: [
          '✗ ChatModel.id: now String, was int (chats.watchModels).',
        ],
        newWay: ['✗ ChatModel.id: now String, was int (chats.watchModels).'],
      });
    });
  });

  group(
    "Given a release whose app calls state.save() on its settings, which aren't a client, "
    'and a new version without the client\'s state endpoint and its save,',
    () {
      late WireRepo repo;

      setUpAll(() async {
        repo = await WireRepo.make();
        repo.model('ChatModel', {'id': 'int'});
        repo.client({
          'chats': [
            const EndpointMethod.stream('watchModels', returns: 'ChatModel'),
          ],
          'state': [const EndpointMethod.call('save')],
        });
        repo.app(['chats.watchModels()'], elsewhere: ['state.save()']);
        await repo.release('0.186.0');
        repo.client({
          'chats': [
            const EndpointMethod.stream('watchModels', returns: 'ChatModel'),
          ],
        });
      });

      tearDownAll(() => repo.tearDown());

      test('when the wire is checked, '
          'then it passes with no break.', () async {
        final result = await repo.check(tool);

        expect(result.exitCode, 0, reason: '${result.stdout}');
        expect(waysOf(result.stdout as String), isEmpty);
      });
    },
  );

  group('Given a release whose app streams chats with its large view, '
      'and a new version whose stream no longer takes a view,', () {
    late WireRepo repo;

    setUpAll(() async {
      repo = await WireRepo.make();
      repo.model('ChatModel', {'id': 'int'});
      repo.client({
        'chats': [
          const EndpointMethod.stream(
            'watchModels',
            arguments: ['String? view'],
            returns: 'ChatModel',
          ),
        ],
      });
      repo.app(["chats.watchModels(view: 'large')"]);
      await repo.release('0.186.0');
      repo.client({
        'chats': [
          const EndpointMethod.stream('watchModels', returns: 'ChatModel'),
        ],
      });
      repo.app(['chats.watchModels()']);
    });

    tearDownAll(() => repo.tearDown());

    group('when the wire is checked,', () {
      late ProcessResult result;

      setUpAll(() async {
        result = await repo.check(tool);
      });

      test('then it fails.', () {
        expect(result.exitCode, 1, reason: '${result.stdout}');
      });

      test(
        "then it names the argument the last release's app passes that the new server would ignore.",
        () {
          expect(waysOf(result.stdout as String)[releaseWay], [
            '✗ chats.watchModels(view): gone from the new server, '
                "and the last release's app passes it.",
          ]);
        },
      );
    });
  });

  group(
    'Given a release whose app streams chats without the view its stream takes, '
    'and a new version whose stream no longer takes a view,',
    () {
      late WireRepo repo;

      setUpAll(() async {
        repo = await WireRepo.make();
        repo.model('ChatModel', {'id': 'int'});
        repo.client({
          'chats': [
            const EndpointMethod.stream(
              'watchModels',
              arguments: ['String? view'],
              returns: 'ChatModel',
            ),
          ],
        });
        repo.app(['chats.watchModels()']);
        await repo.release('0.186.0');
        repo.client({
          'chats': [
            const EndpointMethod.stream('watchModels', returns: 'ChatModel'),
          ],
        });
      });

      tearDownAll(() => repo.tearDown());

      test('when the wire is checked, '
          'then it passes with no break.', () async {
        final result = await repo.check(tool);

        expect(result.exitCode, 0, reason: '${result.stdout}');
        expect(waysOf(result.stdout as String), isEmpty);
      });
    },
  );

  group(
    "Given a release whose app lists notes through a variable that holds the client's notes, "
    'and a new version without the notes endpoint,',
    () {
      late WireRepo repo;

      setUpAll(() async {
        repo = await WireRepo.make();
        repo.model('ChatModel', {'id': 'int'});
        repo.client({
          'chats': [
            const EndpointMethod.stream('watchModels', returns: 'ChatModel'),
          ],
          'notes': [const EndpointMethod.call('list', returns: 'String')],
        });
        repo.app(['chats.watchModels()']);
        repo.write('ruddr_flutter/lib/src/notes.dart', '''
import 'package:ruddr_client/ruddr_client.dart' as wire;

Future<String> listNotes(wire.Client client) {
  final notes = client.notes;
  return notes.list();
}
''');
        await repo.release('0.186.0');
        repo.client({
          'chats': [
            const EndpointMethod.stream('watchModels', returns: 'ChatModel'),
          ],
        });
        repo.delete('ruddr_flutter/lib/src/notes.dart');
      });

      tearDownAll(() => repo.tearDown());

      test('when the wire is checked, '
          'then it fails, naming the call the new server lacks.', () async {
        final result = await repo.check(tool);

        expect(result.exitCode, 1, reason: '${result.stdout}');
        expect(waysOf(result.stdout as String)[releaseWay], [
          '✗ notes.list: gone from the new server with its endpoint notes, '
              "and the last release's app calls it.",
        ]);
      });
    },
  );

  group(
    'Given a release whose app calls notes.list() on a client of its own, named client, '
    'and a new version without the generated client\'s notes endpoint,',
    () {
      late WireRepo repo;

      setUpAll(() async {
        repo = await WireRepo.make();
        repo.model('ChatModel', {'id': 'int'});
        repo.client({
          'chats': [
            const EndpointMethod.stream('watchModels', returns: 'ChatModel'),
          ],
          'notes': [const EndpointMethod.call('list', returns: 'String')],
        });
        repo.app(['chats.watchModels()']);
        repo.write('ruddr_flutter/lib/src/local_notes.dart', '''
class LocalClient {
  final notes = LocalNotes();
}

class LocalNotes {
  List<String> list() => const [];
}

List<String> listNotes(LocalClient client) => client.notes.list();
''');
        await repo.release('0.186.0');
        repo.client({
          'chats': [
            const EndpointMethod.stream('watchModels', returns: 'ChatModel'),
          ],
        });
      });

      tearDownAll(() => repo.tearDown());

      test('when the wire is checked, '
          'then it passes with no break.', () async {
        final result = await repo.check(tool);

        expect(result.exitCode, 0, reason: '${result.stdout}');
        expect(waysOf(result.stdout as String), isEmpty);
      });
    },
  );

  group('Given a release whose chat has a state that is an enum, '
      'and a new version whose ChatState is a model,', () {
    late WireRepo repo;

    setUpAll(() async {
      repo = await WireRepo.make();
      repo.enumeration('ChatState', [
        'idle',
        'working',
        'unknown',
      ], orDefault: 'unknown');
      repo.model('ChatModel', {'state': 'ChatState'});
      repo.client({
        'chats': [const EndpointMethod.call('model', returns: 'ChatModel')],
      });
      repo.app(['chats.model()']);
      await repo.release('0.186.0');
      repo.model('ChatState', {'word': 'String'});
    });

    tearDownAll(() => repo.tearDown());

    test(
      'when the wire is checked, '
      'then it fails, naming the field whose type changed kind, both ways.',
      () async {
        final result = await repo.check(tool);

        expect(result.exitCode, 1, reason: '${result.stdout}');
        expect(waysOf(result.stdout as String), {
          releaseWay: [
            '✗ ChatModel.state: ChatState is now a model, was an enum '
                '(chats.model).',
          ],
          newWay: [
            '✗ ChatModel.state: ChatState is now a model, was an enum '
                '(chats.model).',
          ],
        });
      },
    );
  });

  group('Given a release whose app lists notes, '
      'and a new version without the notes endpoint,', () {
    late WireRepo repo;

    setUpAll(() async {
      repo = await WireRepo.make();
      repo.model('ChatModel', {'id': 'int'});
      repo.client({
        'chats': [
          const EndpointMethod.stream('watchModels', returns: 'ChatModel'),
        ],
        'notes': [const EndpointMethod.call('list', returns: 'String')],
      });
      repo.app(['chats.watchModels()', 'notes.list()']);
      await repo.release('0.186.0');
      repo.client({
        'chats': [
          const EndpointMethod.stream('watchModels', returns: 'ChatModel'),
        ],
      });
      repo.app(['chats.watchModels()']);
    });

    tearDownAll(() => repo.tearDown());

    group('when the wire is checked,', () {
      late ProcessResult result;

      setUpAll(() async {
        result = await repo.check(tool);
      });

      test('then it fails.', () {
        expect(result.exitCode, 1, reason: '${result.stdout}');
      });

      test(
        "then it names the call the last release's app makes that the new server lacks.",
        () {
          expect(waysOf(result.stdout as String)[releaseWay], [
            '✗ notes.list: gone from the new server with its endpoint notes, '
                "and the last release's app calls it.",
          ]);
        },
      );
    });
  });

  group('Given a release whose app keeps a note by a call that answers nothing, '
      'and a new version whose call answers its words, or null,', () {
    late WireRepo repo;

    setUpAll(() async {
      repo = await WireRepo.make();
      repo.client({
        'notes': [
          const EndpointMethod.call('keep', arguments: ['String words']),
        ],
      });
      repo.app(["notes.keep('Fix it.')"]);
      await repo.release('0.186.0');
      repo.client({
        'notes': [
          const EndpointMethod.call(
            'keep',
            arguments: ['String words'],
            returns: 'String?',
          ),
        ],
      });
    });

    tearDownAll(() => repo.tearDown());

    group('when the wire is checked,', () {
      late ProcessResult result;

      setUpAll(() async {
        result = await repo.check(tool);
      });

      test('then it passes.', () {
        expect(result.exitCode, 0, reason: '${result.stdout}');
      });

      test(
        "then it names the answer alone, as growth the last release's client never reads (A804).",
        () {
          expect(waysOf(result.stdout as String), {
            releaseWay: [
              "+ notes.keep: answers String?, and the last release's client "
                  'takes nothing.',
            ],
          });
        },
      );
    });
  });

  group('Given a release whose app keeps a note by a call that answers nothing, '
      'and a new version whose call answers its words, never null,', () {
    late WireRepo repo;

    setUpAll(() async {
      repo = await WireRepo.make();
      repo.client({
        'notes': [
          const EndpointMethod.call('keep', arguments: ['String words']),
        ],
      });
      repo.app(["notes.keep('Fix it.')"]);
      await repo.release('0.186.0');
      repo.client({
        'notes': [
          const EndpointMethod.call(
            'keep',
            arguments: ['String words'],
            returns: 'String',
          ),
        ],
      });
    });

    tearDownAll(() => repo.tearDown());

    group('when the wire is checked,', () {
      late ProcessResult result;

      setUpAll(() async {
        result = await repo.check(tool);
      });

      test('then it fails.', () {
        expect(result.exitCode, 1, reason: '${result.stdout}');
      });

      test(
        "then it names the answer the last release's server doesn't give the new client (A804).",
        () {
          expect(waysOf(result.stdout as String)[newWay], [
            '✗ notes.keep: now String, was void.',
          ]);
        },
      );
    });
  });

  group(
    'Given a release whose app keeps a note by a call that answers its words, '
    'and a new version whose call answers nothing,',
    () {
      late WireRepo repo;

      setUpAll(() async {
        repo = await WireRepo.make();
        repo.client({
          'notes': [
            const EndpointMethod.call(
              'keep',
              arguments: ['String words'],
              returns: 'String',
            ),
          ],
        });
        repo.app(["notes.keep('Fix it.')"]);
        await repo.release('0.186.0');
        repo.client({
          'notes': [
            const EndpointMethod.call('keep', arguments: ['String words']),
          ],
        });
      });

      tearDownAll(() => repo.tearDown());

      group('when the wire is checked,', () {
        late ProcessResult result;

        setUpAll(() async {
          result = await repo.check(tool);
        });

        test('then it fails.', () {
          expect(result.exitCode, 1, reason: '${result.stdout}');
        });

        test(
          "then it names the answer the new server no longer gives the last release's client (A804).",
          () {
            expect(waysOf(result.stdout as String)[releaseWay], [
              '✗ notes.keep: now void, was String.',
            ]);
          },
        );
      });
    },
  );

  group(
    'Given a release whose app keeps a note by a call that answers its words, or null, '
    'and a new version whose call answers its number, or null,',
    () {
      late WireRepo repo;

      setUpAll(() async {
        repo = await WireRepo.make();
        repo.client({
          'notes': [
            const EndpointMethod.call(
              'keep',
              arguments: ['String words'],
              returns: 'String?',
            ),
          ],
        });
        repo.app(["notes.keep('Fix it.')"]);
        await repo.release('0.186.0');
        repo.client({
          'notes': [
            const EndpointMethod.call(
              'keep',
              arguments: ['String words'],
              returns: 'int?',
            ),
          ],
        });
      });

      tearDownAll(() => repo.tearDown());

      group('when the wire is checked,', () {
        late ProcessResult result;

        setUpAll(() async {
          result = await repo.check(tool);
        });

        test('then it fails.', () {
          expect(result.exitCode, 1, reason: '${result.stdout}');
        });

        test(
          'then it names the answer and both its types, each way (A804).',
          () {
            expect(waysOf(result.stdout as String), {
              releaseWay: ['✗ notes.keep: now int, was String.'],
              newWay: ['✗ notes.keep: now int, was String.'],
            });
          },
        );
      });
    },
  );

  group('Given a release whose app sends a chat its text, '
      'and a new version whose send has an argument added as required,', () {
    late WireRepo repo;

    setUpAll(() async {
      repo = await WireRepo.make();
      repo.client({
        'agents': [
          const EndpointMethod.call(
            'sendToChat',
            arguments: ['int chatId', 'String text'],
            returns: 'bool',
          ),
        ],
      });
      repo.app(["agents.sendToChat(1, 'Fix it.')"]);
      await repo.release('0.186.0');
      repo.client({
        'agents': [
          const EndpointMethod.call(
            'sendToChat',
            arguments: ['int chatId', 'String text', 'String sendId'],
            returns: 'bool',
          ),
        ],
      });
      repo.app(["agents.sendToChat(1, 'Fix it.', 'a1')"]);
    });

    tearDownAll(() => repo.tearDown());

    group('when the wire is checked,', () {
      late ProcessResult result;

      setUpAll(() async {
        result = await repo.check(tool);
      });

      test('then it fails.', () {
        expect(result.exitCode, 1, reason: '${result.stdout}');
      });

      test(
        "then it names the argument the last release's client doesn't send.",
        () {
          expect(waysOf(result.stdout as String)[releaseWay], [
            "✗ agents.sendToChat(sendId): added as required, and the last "
                "release's client doesn't send it.",
          ]);
        },
      );
    });
  });

  group(
    'Given a release whose app streams and saves chats with a state whose enum reads an unknown value as unknown, '
    'and a new version that adds the value paused,',
    () {
      late WireRepo repo;

      setUpAll(() async {
        repo = await WireRepo.make();
        repo.enumeration('ChatState', [
          'idle',
          'working',
          'unknown',
        ], orDefault: 'unknown');
        repo.model('ChatModel', {'id': 'int', 'state': 'ChatState'});
        repo.client({
          'chats': [
            const EndpointMethod.stream('watchModels', returns: 'ChatModel'),
            const EndpointMethod.call('save', arguments: ['ChatModel model']),
          ],
        });
        repo.app(['chats.watchModels()', 'chats.save(model)']);
        await repo.release('0.186.0');
        repo.enumeration('ChatState', [
          'idle',
          'working',
          'paused',
          'unknown',
        ], orDefault: 'unknown');
      });

      tearDownAll(() => repo.tearDown());

      test('when the wire is checked, '
          'then it passes with no break.', () async {
        final result = await repo.check(tool);

        expect(result.exitCode, 0, reason: '${result.stdout}');
        expect(waysOf(result.stdout as String), isEmpty);
      });
    },
  );

  group(
    'Given a release whose app streams chats with a state whose enum has no default, '
    'and a new version that adds the value paused,',
    () {
      late WireRepo repo;

      setUpAll(() async {
        repo = await WireRepo.make();
        repo.enumeration('ChatState', ['idle', 'working']);
        repo.model('ChatModel', {'id': 'int', 'state': 'ChatState'});
        repo.client({
          'chats': [
            const EndpointMethod.stream('watchModels', returns: 'ChatModel'),
          ],
        });
        repo.app(['chats.watchModels()']);
        await repo.release('0.186.0');
        repo.enumeration('ChatState', ['idle', 'working', 'paused']);
      });

      tearDownAll(() => repo.tearDown());

      group('when the wire is checked,', () {
        late ProcessResult result;

        setUpAll(() async {
          result = await repo.check(tool);
        });

        test('then it fails.', () {
          expect(result.exitCode, 1, reason: '${result.stdout}');
        });

        test(
          "then it names the value the last release's client can't read.",
          () {
            expect(waysOf(result.stdout as String)[releaseWay], [
              "✗ ChatState.paused: unknown to the last release's client, whose "
                  'ChatState has no default (chats.watchModels).',
            ]);
          },
        );
      });
    },
  );

  group(
    'Given a release whose app streams chats, '
    'and a new version whose app also streams threads from an endpoint method the release lacks,',
    () {
      late WireRepo repo;

      setUpAll(() async {
        repo = await WireRepo.make();
        repo.model('ChatModel', {'id': 'int'});
        repo.client({
          'chats': [
            const EndpointMethod.stream('watchModels', returns: 'ChatModel'),
          ],
        });
        repo.app(['chats.watchModels()']);
        await repo.release('0.186.0');
        repo.client({
          'chats': [
            const EndpointMethod.stream('watchModels', returns: 'ChatModel'),
            const EndpointMethod.stream('watchThreads', returns: 'String'),
          ],
        });
        repo.app(['chats.watchModels()', 'chats.watchThreads()']);
      });

      tearDownAll(() => repo.tearDown());

      group('when the wire is checked,', () {
        late ProcessResult result;

        setUpAll(() async {
          result = await repo.check(tool);
        });

        test('then it passes.', () {
          expect(result.exitCode, 0, reason: '${result.stdout}');
        });

        test(
          "then it lists the call the last release's server lacks as growth.",
          () {
            expect(waysOf(result.stdout as String)[newWay], [
              "+ chats.watchThreads: new, and the last release's server lacks it.",
            ]);
          },
        );
      });
    },
  );

  group('Given a release committed, and no CHANGELOG.md,', () {
    late WireRepo repo;
    late String release;

    setUpAll(() async {
      repo = await WireRepo.make();
      repo.model('ChatModel', {'id': 'int'});
      repo.client({
        'chats': [
          const EndpointMethod.stream('watchModels', returns: 'ChatModel'),
        ],
      });
      repo.app(['chats.watchModels()']);
      release = await repo.commit();
    });

    tearDownAll(() => repo.tearDown());

    test('when the wire is checked with no release named, '
        'then it refuses, as none is named.', () async {
      final result = await repo.check(tool);

      expect(result.exitCode, 2);
      expect(
        result.stderr,
        'No last release to check against: no CHANGELOG.md. '
        'Name one with --release <commit>.\n',
      );
    });

    test('when the wire is checked against the release by its commit, '
        'then it checks against that commit.', () async {
      final result = await repo.check(tool, ['--release', release]);

      expect(result.exitCode, 0, reason: '${result.stderr}');
      expect(
        result.stdout,
        startsWith(
          'The wire against the last release, ${release.substring(0, 8)}: ',
        ),
      );
    });
  });

  group('Given a CHANGELOG.md whose newest version names no commit,', () {
    late WireRepo repo;

    setUpAll(() async {
      repo = await WireRepo.make();
      repo.model('ChatModel', {'id': 'int'});
      repo.client({
        'chats': [
          const EndpointMethod.stream('watchModels', returns: 'ChatModel'),
        ],
      });
      repo.app(['chats.watchModels()']);
      await repo.commit();
      repo.write(
        'CHANGELOG.md',
        '# Changelog\n\n## 0.186.0\n\n- feat: Adds what it brought.\n',
      );
    });

    tearDownAll(() => repo.tearDown());

    test('when the wire is checked, '
        'then it refuses, naming the version.', () async {
      final result = await repo.check(tool);

      expect(result.exitCode, 2);
      expect(
        result.stderr,
        'No commit to check against: CHANGELOG.md names none for 0.186.0, '
        'the newest install, as `<!-- at <commit> -->` under its heading. '
        'Name one with --release <commit>.\n',
      );
    });
  });

  group('Given no release yet, but an install 0.2.0 whose app lists chats, '
      'and 0.1.0 before it whose app also lists notes, '
      'and a new version as 0.2.0 is,', () {
    late WireRepo repo;
    late String second;

    setUpAll(() async {
      repo = await WireRepo.make();
      repo.model('ChatModel', {'id': 'int'});
      repo.client({
        'chats': [
          const EndpointMethod.stream('watchModels', returns: 'ChatModel'),
        ],
        'notes': [const EndpointMethod.call('list', returns: 'String')],
      });
      repo.app(['chats.watchModels()', 'notes.list()']);
      await repo.install('0.1.0');
      repo.client({
        'chats': [
          const EndpointMethod.stream('watchModels', returns: 'ChatModel'),
        ],
      });
      repo.app(['chats.watchModels()']);
      second = await repo.install('0.2.0');
    });

    tearDownAll(() => repo.tearDown());

    test(
      'when the wire is checked, '
      'then it checks against 0.2.0 alone, as the newest install, and passes.',
      () async {
        final result = await repo.check(tool);

        expect(result.exitCode, 0, reason: '${result.stdout}');
        expect(
          result.stdout,
          'The wire against the newest install, '
          '0.2.0 at ${second.substring(0, 8)}: '
          '1 calls of its app, 1 of the new app.\n'
          'No break: the wire holds both ways.\n',
        );
      },
    );
  });

  // People outside keep the release's app through every install since, so
  // what two installs drop in two steps breaks it alone (S607).
  group("Given a release 1.0.0 whose app reads a chat's title, "
      'and an install 1.1.0-1 whose app no longer reads the chat, '
      'and a new version whose chat has no title,', () {
    late WireRepo repo;
    late String release;
    late String install;

    setUpAll(() async {
      repo = await WireRepo.make();
      repo.model('ChatModel', {'id': 'int', 'title': 'String'});
      repo.client({
        'chats': [
          const EndpointMethod.call('read', returns: 'ChatModel'),
          const EndpointMethod.call('count', returns: 'int'),
        ],
      });
      repo.app(['chats.read()', 'chats.count()']);
      release = await repo.release('1.0.0');
      repo.app(['chats.count()']);
      install = await repo.install('1.1.0-1');
      repo.model('ChatModel', {'id': 'int'});
    });

    tearDownAll(() => repo.tearDown());

    group('when the wire is checked,', () {
      late ProcessResult result;

      setUpAll(() async {
        result = await repo.check(tool);
      });

      test('then it fails.', () {
        expect(result.exitCode, 1, reason: '${result.stderr}');
      });

      test('then it checked the release, then the install.', () {
        expect(
          (result.stdout as String).split('\n'),
          containsAllInOrder([
            'The wire against the last release, '
                '1.0.0 at ${release.substring(0, 8)}: '
                '2 calls of its app, 1 of the new app.',
            'The wire against the newest install, '
                '1.1.0-1 at ${install.substring(0, 8)}: '
                '1 calls of its app, 1 of the new app.',
          ]),
        );
      });

      test(
        "then the one break it names is the title the release's app reads.",
        () {
          expect(waysOf(result.stdout as String), {
            releaseWay: [
              "✗ ChatModel.title: removed, and the last release's client "
                  'requires it (chats.read).',
            ],
          });
        },
      );

      test('then it ends by naming the release as what breaks.', () {
        expect(
          result.stdout,
          endsWith(
            '\n1 break against the last release: the wire only grows '
            '(startup.md).\n',
          ),
        );
      });
    });
  });

  group('Given a release 1.0.0 whose app lists notes, '
      'and a release 1.1.0 and an install 1.2.0-1 whose apps no longer do, '
      'and a new version with no notes,', () {
    late WireRepo repo;
    late String newestRelease;
    late String install;

    setUpAll(() async {
      repo = await WireRepo.make();
      const chats = [EndpointMethod.call('count', returns: 'int')];
      repo.client({
        'chats': chats,
        'notes': [const EndpointMethod.call('list', returns: 'String')],
      });
      repo.app(['chats.count()', 'notes.list()']);
      await repo.release('1.0.0');
      repo.app(['chats.count()']);
      newestRelease = await repo.release('1.1.0');
      repo.write('ruddr_flutter/lib/src/about.dart', 'const about = 1;\n');
      install = await repo.install('1.2.0-1');
      repo.client({'chats': chats});
    });

    tearDownAll(() => repo.tearDown());

    test(
      'when the wire is checked, '
      'then it checks against 1.1.0 and 1.2.0-1 alone, and passes.',
      () async {
        final result = await repo.check(tool);

        expect(result.exitCode, 0, reason: '${result.stdout}');
        expect(
          result.stdout,
          'The wire against the last release, '
          '1.1.0 at ${newestRelease.substring(0, 8)}: '
          '1 calls of its app, 1 of the new app.\n'
          'The wire against the newest install, '
          '1.2.0-1 at ${install.substring(0, 8)}: '
          '1 calls of its app, 1 of the new app.\n'
          'No break: the wire holds both ways.\n',
        );
      },
    );
  });

  group('Given a release 1.0.0 whose app counts chats, '
      'and an install 1.1.0-1 whose app also lists notes, '
      'and a new version as 1.0.0 is,', () {
    late WireRepo repo;

    setUpAll(() async {
      repo = await WireRepo.make();
      const chats = [EndpointMethod.call('count', returns: 'int')];
      repo.client({'chats': chats});
      repo.app(['chats.count()']);
      await repo.release('1.0.0');
      repo.client({
        'chats': chats,
        'notes': [const EndpointMethod.call('list', returns: 'String')],
      });
      repo.app(['chats.count()', 'notes.list()']);
      await repo.install('1.1.0-1');
      repo.client({'chats': chats});
      repo.app(['chats.count()']);
    });

    tearDownAll(() => repo.tearDown());

    group('when the wire is checked,', () {
      late ProcessResult result;

      setUpAll(() async {
        result = await repo.check(tool);
      });

      test('then it fails.', () {
        expect(result.exitCode, 1, reason: '${result.stderr}');
      });

      test(
        "then the one break it names is the notes list the install's app calls.",
        () {
          expect(waysOf(result.stdout as String), {
            installWay: [
              '✗ notes.list: gone from the new server with its endpoint notes, '
                  "and the newest install's app calls it.",
            ],
          });
        },
      );

      test('then it ends by naming the install as what breaks.', () {
        expect(
          result.stdout,
          endsWith(
            '\n1 break against the newest install: the wire only grows '
            '(startup.md).\n',
          ),
        );
      });
    });
  });

  group(
    'Given a release 1.0.0 and an install 1.1.0-1 whose apps both list notes, '
    'and a new version with neither the list nor its call,',
    () {
      late WireRepo repo;

      setUpAll(() async {
        repo = await WireRepo.make();
        const chats = [EndpointMethod.call('count', returns: 'int')];
        repo.client({
          'chats': chats,
          'notes': [const EndpointMethod.call('list', returns: 'String')],
        });
        repo.app(['chats.count()', 'notes.list()']);
        await repo.release('1.0.0');
        repo.write('ruddr_flutter/lib/src/about.dart', 'const about = 1;\n');
        await repo.install('1.1.0-1');
        repo.client({'chats': chats});
        repo.app(['chats.count()']);
      });

      tearDownAll(() => repo.tearDown());

      test('when the wire is checked, '
          'then it fails, naming the list under each.', () async {
        final result = await repo.check(tool);

        expect(result.exitCode, 1, reason: '${result.stderr}');
        expect(waysOf(result.stdout as String), {
          releaseWay: [
            '✗ notes.list: gone from the new server with its endpoint notes, '
                "and the last release's app calls it.",
          ],
          installWay: [
            '✗ notes.list: gone from the new server with its endpoint notes, '
                "and the newest install's app calls it.",
          ],
        });
      });
    },
  );

  group(
    'Given an install 1.1.0-1 whose server counts chats, '
    'and a new version whose app calls a list of notes its server added,',
    () {
      late WireRepo repo;

      setUpAll(() async {
        repo = await WireRepo.make();
        const chats = [EndpointMethod.call('count', returns: 'int')];
        repo.client({'chats': chats});
        repo.app(['chats.count()']);
        await repo.install('1.1.0-1');
        repo.client({
          'chats': chats,
          'notes': [const EndpointMethod.call('list', returns: 'String')],
        });
        repo.app(['chats.count()', 'notes.list()']);
      });

      tearDownAll(() => repo.tearDown());

      test(
        'when the wire is checked, '
        "then it passes, listing the call the install's server lacks.",
        () async {
          final result = await repo.check(tool);

          expect(result.exitCode, 0, reason: '${result.stdout}');
          expect(waysOf(result.stdout as String), {
            newOverInstallWay: [
              "+ notes.list: new, and the newest install's server lacks it.",
            ],
          });
        },
      );
    },
  );

  // The release is cut by the changelog's own tool, whose section the check
  // reads as it's written (S590).
  group('Given an install 0.1.0 whose app counts chats, '
      'and a new version as it is,', () {
    late WireRepo repo;
    late String installed;

    setUpAll(() async {
      repo = await WireRepo.make();
      repo.client({
        'chats': [const EndpointMethod.call('count', returns: 'int')],
      });
      repo.app(['chats.count()']);
      repo.write('changelog.d/README.md', '# Changelog.d\n');
      installed = await repo.install('0.1.0');
      repo.write('lines.md', '- feat: Counts your chats.\n');
    });

    tearDownAll(() => repo.tearDown());

    group('when 1.0.0 is cut from it, and the wire is checked,', () {
      late ProcessResult cut;
      late ProcessResult result;

      setUpAll(() async {
        cut = await repo.run(changelogTool, [
          'cut',
          '--at',
          installed,
          '--lines',
          'lines.md',
          '--version',
          '1.0.0',
        ]);
        result = await repo.check(tool);
      });

      test('then the release is cut.', () {
        expect(cut.stdout, '1.0.0+1\n', reason: '${cut.stderr}');
      });

      test('then it was checked once, against 1.0.0.', () {
        expect(
          result.stdout,
          'The wire against the last release, '
          '1.0.0 at ${installed.substring(0, 8)}: '
          '1 calls of its app, 1 of the new app.\n'
          'No break: the wire holds both ways.\n',
        );
      });
    });
  });

  // An install names the commit it builds as its version's, which the
  // check then finds (changelog/p4 D; L334).
  group('Given a commit on main whose app streams chats, '
      "and L80's entry file pending,", () {
    late WireRepo repo;
    late String built;

    setUpAll(() async {
      repo = await WireRepo.make();
      repo.model('ChatModel', {'id': 'int'});
      repo.client({
        'chats': [
          const EndpointMethod.stream('watchModels', returns: 'ChatModel'),
        ],
      });
      repo.app(['chats.watchModels()']);
      repo.write(
        'changelog.d/20261204080000-L80.md',
        '- feat: Adds what it brought.\n',
      );
      built = await repo.commit();
    });

    tearDownAll(() => repo.tearDown());

    group('when an install releases at that commit, '
        'and the wire is checked with no release named,', () {
      late ProcessResult released;
      late ProcessResult result;

      setUpAll(() async {
        released = await repo.run(changelogTool, ['release', '--at', built]);
        result = await repo.check(tool);
      });

      test('then the install builds 0.1.0, build 1.', () {
        expect(released.stdout, '0.1.0+1\n');
      });

      test('then the check is against 0.1.0 at that commit, and passes.', () {
        expect(result.exitCode, 0, reason: '${result.stdout}');
        expect(
          result.stdout,
          startsWith(
            'The wire against the newest install, '
            '0.1.0 at ${built.substring(0, 8)}: ',
          ),
        );
      });
    });
  });

  group(
    'Given a release whose app lists notes through a client getter of an extension, '
    'and a new version without the notes endpoint,',
    () {
      late WireRepo repo;

      setUpAll(() async {
        repo = await WireRepo.make();
        repo.model('ChatModel', {'id': 'int'});
        repo.client({
          'chats': [
            const EndpointMethod.stream('watchModels', returns: 'ChatModel'),
          ],
          'notes': [const EndpointMethod.call('list', returns: 'String')],
        });
        repo.app(['chats.watchModels()']);
        repo.write('ruddr_flutter/lib/src/notes.dart', '''
import 'package:ruddr_client/ruddr_client.dart' as wire;

class NotesConnection {
  NotesConnection(this.connection);

  final wire.Client connection;
}

extension Notes on NotesConnection {
  wire.Client get client => connection;

  Future<String> listNotes() => client.notes.list();
}
''');
        await repo.release('0.186.0');
        repo.client({
          'chats': [
            const EndpointMethod.stream('watchModels', returns: 'ChatModel'),
          ],
        });
        repo.delete('ruddr_flutter/lib/src/notes.dart');
      });

      tearDownAll(() => repo.tearDown());

      test('when the wire is checked, '
          'then it fails, naming the call the new server lacks.', () async {
        final result = await repo.check(tool);

        expect(result.exitCode, 1, reason: '${result.stdout}');
        expect(waysOf(result.stdout as String)[releaseWay], [
          '✗ notes.list: gone from the new server with its endpoint notes, '
              "and the last release's app calls it.",
        ]);
      });
    },
  );

  group(
    "Given a release whose page lists notes through the client of its widget, whose type only its base class's type argument gives, "
    'and a new version without the notes endpoint,',
    () {
      late WireRepo repo;

      setUpAll(() async {
        repo = await WireRepo.make();
        repo.model('ChatModel', {'id': 'int'});
        repo.client({
          'chats': [
            const EndpointMethod.stream('watchModels', returns: 'ChatModel'),
          ],
          'notes': [const EndpointMethod.call('list', returns: 'String')],
        });
        repo.app(['chats.watchModels()']);
        repo.write('ruddr_flutter/lib/src/notes_page.dart', '''
import 'package:ruddr_client/ruddr_client.dart' as wire;

abstract class PageState<W> {
  W get widget;
}

class NotesPage {
  NotesPage(this.client);

  final wire.Client client;
}

abstract class NotesPageState extends PageState<NotesPage> {
  Future<String> load() => widget.client.notes.list();
}
''');
        await repo.release('0.186.0');
        repo.client({
          'chats': [
            const EndpointMethod.stream('watchModels', returns: 'ChatModel'),
          ],
        });
        repo.delete('ruddr_flutter/lib/src/notes_page.dart');
      });

      tearDownAll(() => repo.tearDown());

      test('when the wire is checked, '
          'then it fails, naming the call the new server lacks.', () async {
        final result = await repo.check(tool);

        expect(result.exitCode, 1, reason: '${result.stdout}');
        expect(waysOf(result.stdout as String)[releaseWay], [
          '✗ notes.list: gone from the new server with its endpoint notes, '
              "and the last release's app calls it.",
        ]);
      });
    },
  );

  group(
    'Given a release whose app keeps the notes list as a callback that takes no argument, '
    'and a new version whose list no longer takes a category,',
    () {
      late WireRepo repo;

      setUpAll(() async {
        repo = await WireRepo.make();
        repo.model('ChatModel', {'id': 'int'});
        repo.client({
          'chats': [
            const EndpointMethod.stream('watchModels', returns: 'ChatModel'),
          ],
          'notes': [
            const EndpointMethod.call(
              'list',
              arguments: ['String? category'],
              returns: 'String',
            ),
          ],
        });
        repo.app(['chats.watchModels()']);
        repo.write('ruddr_flutter/lib/src/notes.dart', '''
import 'package:ruddr_client/ruddr_client.dart' as wire;

Future<String> listNotes(wire.Client client) {
  final Future<String> Function() reload = client.notes.list;
  return reload();
}
''');
        await repo.release('0.186.0');
        repo.client({
          'chats': [
            const EndpointMethod.stream('watchModels', returns: 'ChatModel'),
          ],
          'notes': [const EndpointMethod.call('list', returns: 'String')],
        });
      });

      tearDownAll(() => repo.tearDown());

      test('when the wire is checked, '
          'then it passes with no break.', () async {
        final result = await repo.check(tool);

        expect(result.exitCode, 0, reason: '${result.stdout}');
        expect(waysOf(result.stdout as String), isEmpty);
      });
    },
  );

  group(
    'Given a release whose app keeps the notes list as a callback that takes a category, '
    'and a new version whose list no longer takes a category,',
    () {
      late WireRepo repo;

      setUpAll(() async {
        repo = await WireRepo.make();
        repo.model('ChatModel', {'id': 'int'});
        repo.client({
          'chats': [
            const EndpointMethod.stream('watchModels', returns: 'ChatModel'),
          ],
          'notes': [
            const EndpointMethod.call(
              'list',
              arguments: ['String? category'],
              returns: 'String',
            ),
          ],
        });
        repo.app(['chats.watchModels()']);
        repo.write('ruddr_flutter/lib/src/notes.dart', '''
import 'package:ruddr_client/ruddr_client.dart' as wire;

Future<String> listNotes(wire.Client client) {
  final Future<String> Function({String? category}) reload =
      client.notes.list;
  return reload(category: 'work');
}
''');
        await repo.release('0.186.0');
        repo.client({
          'chats': [
            const EndpointMethod.stream('watchModels', returns: 'ChatModel'),
          ],
          'notes': [const EndpointMethod.call('list', returns: 'String')],
        });
      });

      tearDownAll(() => repo.tearDown());

      test(
        'when the wire is checked, '
        'then it fails, naming the argument the callback can pass.',
        () async {
          final result = await repo.check(tool);

          expect(result.exitCode, 1, reason: '${result.stdout}');
          expect(waysOf(result.stdout as String)[releaseWay], [
            '✗ notes.list(category): gone from the new server, '
                "and the last release's app passes it.",
          ]);
        },
      );
    },
  );

  group('Given a release whose app hands the notes list on as a plain object, '
      'and a new version whose list no longer takes a category,', () {
    late WireRepo repo;

    setUpAll(() async {
      repo = await WireRepo.make();
      repo.model('ChatModel', {'id': 'int'});
      repo.client({
        'chats': [
          const EndpointMethod.stream('watchModels', returns: 'ChatModel'),
        ],
        'notes': [
          const EndpointMethod.call(
            'list',
            arguments: ['String? category'],
            returns: 'String',
          ),
        ],
      });
      repo.app(['chats.watchModels()']);
      repo.write('ruddr_flutter/lib/src/notes.dart', '''
import 'package:ruddr_client/ruddr_client.dart' as wire;

Object notesList(wire.Client client) {
  final Object list = client.notes.list;
  return list;
}
''');
      await repo.release('0.186.0');
      repo.client({
        'chats': [
          const EndpointMethod.stream('watchModels', returns: 'ChatModel'),
        ],
        'notes': [const EndpointMethod.call('list', returns: 'String')],
      });
    });

    tearDownAll(() => repo.tearDown());

    test(
      'when the wire is checked, '
      'then it fails, as the list may be called with its category.',
      () async {
        final result = await repo.check(tool);

        expect(result.exitCode, 1, reason: '${result.stdout}');
        expect(waysOf(result.stdout as String)[releaseWay], [
          '✗ notes.list(category): gone from the new server, '
              "and the last release's app passes it.",
        ]);
      },
    );
  });

  group(
    'Given a release whose app lists notes on a class of its own named EndpointNotes, '
    "and a new version without the generated client's notes endpoint,",
    () {
      late WireRepo repo;

      setUpAll(() async {
        repo = await WireRepo.make();
        repo.model('ChatModel', {'id': 'int'});
        repo.client({
          'chats': [
            const EndpointMethod.stream('watchModels', returns: 'ChatModel'),
          ],
          'notes': [const EndpointMethod.call('list', returns: 'String')],
        });
        repo.app(['chats.watchModels()']);
        repo.write('ruddr_flutter/lib/src/local_notes.dart', '''
class EndpointNotes {
  String list() => '';
}

String listNotes(EndpointNotes notes) => notes.list();
''');
        await repo.release('0.186.0');
        repo.client({
          'chats': [
            const EndpointMethod.stream('watchModels', returns: 'ChatModel'),
          ],
        });
      });

      tearDownAll(() => repo.tearDown());

      test('when the wire is checked, '
          'then it passes with no break.', () async {
        final result = await repo.check(tool);

        expect(result.exitCode, 0, reason: '${result.stdout}');
        expect(waysOf(result.stdout as String), isEmpty);
      });
    },
  );

  group('Given a release whose app also imports a package the tree no longer has, '
      'and a new version as the release is,', () {
    late WireRepo repo;

    setUpAll(() async {
      repo = await WireRepo.make();
      repo.model('ChatModel', {'id': 'int'});
      repo.client({
        'chats': [
          const EndpointMethod.stream('watchModels', returns: 'ChatModel'),
        ],
      });
      repo.app(['chats.watchModels()']);
      repo.write('ruddr_flutter/lib/src/charts.dart', '''
import 'package:old_charts/old_charts.dart';

Object chart() => OldChart();
''');
      await repo.release('0.186.0');
      repo.delete('ruddr_flutter/lib/src/charts.dart');
    });

    tearDownAll(() => repo.tearDown());

    group('when the wire is checked,', () {
      late ProcessResult result;

      setUpAll(() async {
        result = await repo.check(tool);
      });

      test('then it passes.', () {
        expect(result.exitCode, 0, reason: '${result.stdout}');
      });

      test("then it lists the import it couldn't resolve as a flag.", () {
        expect(waysOf(result.stdout as String), {
          flagsHeading: [
            "? the last release's app, ruddr_flutter/lib/src/charts.dart:1: "
                "Target of URI doesn't exist: 'package:old_charts/old_charts.dart'. "
                '(uri_does_not_exist).',
            "? the last release's app, ruddr_flutter/lib/src/charts.dart:3: "
                "The function 'OldChart' isn't defined. (undefined_function).",
          ],
        });
      });
    });
  });

  group(
    'Given a release whose app lists notes through the Client a bridge package re-exports, '
    'and a new version whose bridge keeps its library but drops the re-export, '
    'and whose server drops the notes endpoint,',
    () {
      late WireRepo repo;

      setUpAll(() async {
        repo = await WireRepo.make();
        repo.model('ChatModel', {'id': 'int'});
        repo.client({
          'chats': [
            const EndpointMethod.stream('watchModels', returns: 'ChatModel'),
          ],
          'notes': [const EndpointMethod.call('list', returns: 'String')],
        });
        repo.app(['chats.watchModels()']);
        repo.package('bridge');
        repo.write(
          'bridge/lib/rpc.dart',
          "export 'package:ruddr_client/ruddr_client.dart' show Client;\n",
        );
        repo.write('ruddr_flutter/lib/src/list_notes.dart', '''
import 'package:bridge/rpc.dart' as wire;

Future<String> listNotes(wire.Client client) => client.notes.list();
''');
        await repo.release('0.186.0');
        repo.write('bridge/lib/rpc.dart', 'class LocalData {}\n');
        repo.client({
          'chats': [
            const EndpointMethod.stream('watchModels', returns: 'ChatModel'),
          ],
        });
        repo.delete('ruddr_flutter/lib/src/list_notes.dart');
      });

      tearDownAll(() => repo.tearDown());

      group('when the wire is checked,', () {
        late ProcessResult result;

        setUpAll(() async {
          result = await repo.check(tool);
        });

        test(
          "then it flags the type it couldn't resolve, by its file and line.",
          () {
            expect(waysOf(result.stdout as String), {
              flagsHeading: [
                "? the last release's app, ruddr_flutter/lib/src/list_notes.dart:3: "
                    "Undefined class 'Client'. (undefined_class).",
              ],
            });
          },
        );

        test('then it reports no clean wire.', () {
          expect(
            result.stdout,
            endsWith(
              "No break in what it could read, but 1 place it couldn't resolve "
              'may hide a call: see the flags.\n',
            ),
          );
        });
      });
    },
  );

  group(
    'Given a release whose app lists notes through the client an extension of a bridge package gives, '
    'and a new version whose bridge drops the extension, '
    'and whose server drops the notes endpoint,',
    () {
      late WireRepo repo;

      setUpAll(() async {
        repo = await WireRepo.make();
        repo.model('ChatModel', {'id': 'int'});
        repo.client({
          'chats': [
            const EndpointMethod.stream('watchModels', returns: 'ChatModel'),
          ],
          'notes': [const EndpointMethod.call('list', returns: 'String')],
        });
        repo.app(['chats.watchModels()']);
        repo.package('bridge');
        repo.write('bridge/lib/connection.dart', '''
import 'package:ruddr_client/ruddr_client.dart';

class Connection {
  Connection(this.raw);

  final Object raw;
}

extension ClientOf on Connection {
  Client get client => raw as Client;
}
''');
        repo.write('ruddr_flutter/lib/src/list_notes.dart', '''
import 'package:bridge/connection.dart';

Future<String> listNotes(Connection connection) =>
    connection.client.notes.list();
''');
        await repo.release('0.186.0');
        repo.write('bridge/lib/connection.dart', '''
class Connection {
  Connection(this.raw);

  final Object raw;
}
''');
        repo.client({
          'chats': [
            const EndpointMethod.stream('watchModels', returns: 'ChatModel'),
          ],
        });
        repo.delete('ruddr_flutter/lib/src/list_notes.dart');
      });

      tearDownAll(() => repo.tearDown());

      test(
        'when the wire is checked, '
        "then it flags the getter it couldn't resolve, by its file and line.",
        () async {
          final result = await repo.check(tool);

          expect(waysOf(result.stdout as String), {
            flagsHeading: [
              "? the last release's app, ruddr_flutter/lib/src/list_notes.dart:4: "
                  "The getter 'client' isn't defined for the type 'Connection'. "
                  '(undefined_getter).',
            ],
          });
        },
      );
    },
  );

  group("Given a release, and an app whose packages aren't fetched,", () {
    late WireRepo repo;

    setUpAll(() async {
      repo = await WireRepo.make();
      repo.model('ChatModel', {'id': 'int'});
      repo.client({
        'chats': [
          const EndpointMethod.stream('watchModels', returns: 'ChatModel'),
        ],
      });
      repo.app(['chats.watchModels()']);
      await repo.release('0.186.0');
      repo.delete('ruddr_flutter/.dart_tool/package_config.json');
    });

    tearDownAll(() => repo.tearDown());

    test('when the wire is checked, '
        'then it refuses, saying to fetch them.', () async {
      final result = await repo.check(tool);

      expect(result.exitCode, 2);
      expect(
        result.stderr,
        "The app's packages aren't fetched: run `flutter pub get` in "
        'ruddr_flutter first.\n',
      );
    });
  });

  group('Given an app that streams chats and sends to a chat,', () {
    late WireRepo repo;

    setUpAll(() async {
      repo = await WireRepo.make();
      repo.model('ChatModel', {'id': 'int'});
      repo.client({
        'chats': [
          const EndpointMethod.stream('watchModels', returns: 'ChatModel'),
        ],
        'agents': [
          const EndpointMethod.call(
            'sendToChat',
            arguments: ['int chatId', 'String text'],
            returns: 'bool',
          ),
        ],
      });
      repo.app(['chats.watchModels()', "agents.sendToChat(1, 'Fix it.')"]);
    });

    tearDownAll(() => repo.tearDown());

    test('when its calls are listed, '
        'then they are both, one a line, by their ids.', () async {
      final result = await repo.check(tool, ['--calls']);

      expect(result.exitCode, 0, reason: '${result.stderr}');
      expect(result.stdout, 'agents.sendToChat\nchats.watchModels\n');
    });
  });

  group(
    "Given this repository's own generated client and app as the release and as the new version,",
    () {
      late WireRepo repo;

      setUpAll(() async {
        repo = await WireRepo.make();
        repo.copy(Directory.current.parent.path);
        await repo.release('0.186.0');
      });

      tearDownAll(() => repo.tearDown());

      group('when the wire is checked,', () {
        late ProcessResult result;

        setUpAll(() async {
          result = await repo.check(tool);
        });

        test('then it passes with no break, growth or flag.', () {
          expect(result.exitCode, 0, reason: '${result.stdout}');
          expect(waysOf(result.stdout as String), isEmpty);
        });

        test(
          'then it reads as many calls of the release, from its commit, as of the new app.',
          () {
            final counts = RegExp(
              r': (\d+) calls of its app, (\d+) of the new app\.',
            ).firstMatch(result.stdout as String);
            expect(counts?[1], counts?[2]);
            expect(int.parse(counts![1]!), greaterThan(0));
          },
        );
      });
    },
    timeout: const Timeout(Duration(minutes: 10)),
  );
}
