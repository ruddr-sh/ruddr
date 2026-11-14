import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/chat_links.dart';
import 'package:test/test.dart';

import '../approvals/support/approval_world.dart' show claudeBashCall;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/chat_world.dart';
import 'support/compaction_world.dart'
    show claudePrompt, claudeReply, codexReply;
import 'support/link_lines.dart';

/// A chat's artifacts and links, as its Pages lists them after its open
/// pages (S103; live.md, The chat's Pages): read from its agent's record,
/// each once, the newest first, local ones marked; every address a command
/// printed, and none another tool gave back; one you remove kept off until
/// it goes by again. The transcripts are made up.
void main() {
  withServerpod('A chat\'s links in its Pages', (builder, _) {
    DateTime at(int hour, int minute) =>
        DateTime.utc(2026, 11, 13, hour, minute);

    /// A Claude chat on a server whose clock reads [now], its record
    /// [lines] at a file named for [session], the link [removed] removed
    /// from its Pages, then that server stopped and another started on its
    /// hc: the later server, the chat, and the record's path.
    Future<(ChatWorld, int, String)> removedAcrossRestart(
      String session,
      List<String> lines, {
      required String removed,
      required DateTime now,
    }) async {
      final before = await ChatWorld.start(builder, now: () => now);
      final agent = await before.launch();
      final path = '${(await scratchFolder()).path}/$session.jsonl';
      await writeLines(path, lines);
      await before.labelSession(agent.id, sessionId: session, path: path);
      await before.agents.removeLink(agent.chatId, removed);
      await before.close();
      final after = await ChatWorld.start(
        builder,
        core: before.core,
        terminals: before.terminals,
        now: () => now,
      );
      return (after, agent.chatId, path);
    }

    group(
      'Given a Claude chat whose record links drift\'s page three times, '
      'whose agent named a local address and wrote one in code, '
      'whose command checked a local address and printed a local one and a public one, '
      'whose read of a file showed a link, '
      'and whose agent published an artifact,',
      () {
        late ChatWorld world;
        late int chatId;

        setUpAll(() async {
          world = await ChatWorld.start(builder);
          final agent = await world.launch();
          chatId = agent.chatId;
          final path = '${(await scratchFolder()).path}/links.jsonl';
          await writeLines(path, [
            claudePrompt(
              'ask',
              'Read https://pub.dev/packages/drift and start the demo',
              at(9, 0),
            ),
            claudeReply(
              'runs',
              'It runs at localhost:5173. The '
                  '[drift docs](https://pub.dev/packages/drift) say so; '
                  '`http://in.code.dev/x` is only code.',
              at(9, 5),
              tokens: 30000,
            ),
            claudeBashCall(
              'check',
              'toolu_check',
              'curl -s "http://localhost:8740/health"',
              at(9, 10),
            ),
            claudeOutput(
              'checked',
              'toolu_check',
              'DevTools at http://127.0.0.1:9100/ and docs at '
                  'https://docs.flutter.dev/testing',
              at(9, 11),
            ),
            claudeToolUse('toolu_read', 'Read', {
              'file_path': '/work/demo/README.md',
            }, at(9, 15)),
            claudeOutput(
              'read',
              'toolu_read',
              '1\tSee https://example.com/from-the-readme',
              at(9, 16),
            ),
            ...claudePublish(
              'toolu_chart',
              url: 'https://claude.ai/code/artifact/0a1b2c3d',
              title: 'Sync time by batch size',
              path: '/work/demo/charts/batch_sizes.html',
              seq: 3,
              at: at(9, 20),
            ),
            claudeReply(
              'again',
              'Back to https://pub.dev/packages/drift.',
              at(9, 30),
              tokens: 31000,
            ),
          ]);
          await world.labelSession(agent.id, sessionId: 'links', path: path);
        });

        group('when its Pages lists them,', () {
          late ChatLinks listed;

          setUpAll(() async {
            listed = await world.streams.links(chatId);
          });

          test(
            'then each link that went by is listed once, the newest first, '
            'none in code nor the one the file read showed.',
            () {
              expect(
                [for (final link in listed.links) link.url],
                [
                  'https://pub.dev/packages/drift',
                  'http://127.0.0.1:9100/',
                  'https://docs.flutter.dev/testing',
                  'http://localhost:8740/health',
                  'http://localhost:5173/',
                ],
              );
            },
          );

          test(
            'then drift\'s page carries the last time it went by and the words of the Markdown link to it.',
            () {
              final drift = listed.links.first;
              expect((drift.at, drift.title), (at(9, 30), 'drift docs'));
            },
          );

          test(
            'then the local ones are marked, '
            'and drift\'s page and Flutter\'s docs not.',
            () {
              expect(
                {for (final link in listed.links) link.url: link.local},
                {
                  'https://pub.dev/packages/drift': false,
                  'http://127.0.0.1:9100/': true,
                  'https://docs.flutter.dev/testing': false,
                  'http://localhost:8740/health': true,
                  'http://localhost:5173/': true,
                },
              );
            },
          );

          test(
            'then the check\'s address and those its output printed carry the call, '
            'and those in words none.',
            () {
              expect(
                {for (final link in listed.links) link.url: link.from},
                {
                  'https://pub.dev/packages/drift': null,
                  'http://127.0.0.1:9100/':
                      'curl -s "http://localhost:8740/health"',
                  'https://docs.flutter.dev/testing':
                      'curl -s "http://localhost:8740/health"',
                  'http://localhost:8740/health':
                      'curl -s "http://localhost:8740/health"',
                  'http://localhost:5173/': null,
                },
              );
            },
          );

          test(
            'then the artifact is listed as one, '
            'with its title, its file and its publish\'s number.',
            () {
              expect(
                [
                  for (final chart in listed.artifacts)
                    (
                      chart.url,
                      chart.title,
                      chart.at,
                      chart.path,
                      chart.version,
                    ),
                ],
                [
                  (
                    'https://claude.ai/code/artifact/0a1b2c3d',
                    'Sync time by batch size',
                    at(9, 20),
                    '/work/demo/charts/batch_sizes.html',
                    3,
                  ),
                ],
              );
            },
          );
        });
      },
    );

    group(
      'Given a Claude chat whose build printed localhost:3000 before 600 lines of its log and localhost:5173 after them,',
      () {
        late ChatWorld world;
        late int chatId;

        setUpAll(() async {
          world = await ChatWorld.start(builder);
          final agent = await world.launch();
          chatId = agent.chatId;
          final path = '${(await scratchFolder()).path}/build.jsonl';
          await writeLines(path, [
            claudeBashCall('build', 'toolu_build', 'npm run build', at(9, 50)),
            claudeOutput(
              'built',
              'toolu_build',
              'First http://localhost:3000/\n'
                  '${'build step\n' * 600}'
                  'Ready http://localhost:5173/',
              at(9, 51),
            ),
          ]);
          await world.labelSession(agent.id, sessionId: 'build', path: path);
        });

        test(
          'when its Pages lists them, then both are listed.',
          () async {
            final listed = await world.streams.links(chatId);

            expect(
              [for (final link in listed.links) link.url],
              ['http://localhost:3000/', 'http://localhost:5173/'],
            );
          },
        );
      },
    );

    group(
      'Given a Claude chat whose command `npm run dev` ran in the background, '
      'and whose read of that command\'s output file showed localhost:5173,',
      () {
        late ChatWorld world;
        late int chatId;

        setUpAll(() async {
          world = await ChatWorld.start(builder);
          final agent = await world.launch();
          chatId = agent.chatId;
          final path = '${(await scratchFolder()).path}/serve.jsonl';
          await writeLines(path, [
            claudeBashCall('serve', 'toolu_serve', 'npm run dev', at(9, 40)),
            claudeOutput(
              'serving',
              'toolu_serve',
              'Command running in background with ID: b5173. '
                  'Output is being written to: '
                  '/tmp/claude-1000/demo/tasks/b5173.output. '
                  'You will be notified when it completes.',
              at(9, 40),
            ),
            claudeToolUse('toolu_peek', 'Read', {
              'file_path': '/tmp/claude-1000/demo/tasks/b5173.output',
            }, at(9, 41)),
            claudeOutput(
              'peeked',
              'toolu_peek',
              '1\t  VITE ready\n2\t  Local:   http://localhost:5173/',
              at(9, 41),
            ),
          ]);
          await world.labelSession(agent.id, sessionId: 'serve', path: path);
        });

        test(
          'when its Pages lists them, '
          'then localhost:5173 is listed with the command\'s call.',
          () async {
            final listed = await world.streams.links(chatId);

            expect(
              [for (final link in listed.links) (link.url, link.from)],
              [('http://localhost:5173/', 'npm run dev')],
            );
          },
        );
      },
    );

    group(
      'Given a Claude chat whose command `npm run dev` ran in the background, '
      'whose links were listed once, '
      'and whose record\'s readings were kept in a folder of the server\'s as the server stopped,',
      () {
        late ChatWorld before;
        late String folder;
        late String path;
        late int chatId;

        setUpAll(() async {
          folder = (await scratchFolder()).path;
          before = await ChatWorld.start(
            builder,
            links: ChatLinkReader(directory: folder),
          );
          final agent = await before.launch();
          chatId = agent.chatId;
          path = '${(await scratchFolder()).path}/served.jsonl';
          await writeLines(path, [
            claudeBashCall('serve', 'toolu_serve', 'npm run dev', at(9, 40)),
            claudeOutput(
              'serving',
              'toolu_serve',
              'Command running in background with ID: b5174. '
                  'Output is being written to: '
                  '/tmp/claude-1000/demo/tasks/b5174.output. '
                  'You will be notified when it completes.',
              at(9, 40),
            ),
          ]);
          await before.labelSession(agent.id, sessionId: 'served', path: path);
          await before.streams.links(chatId);
          await before.close();
        });

        group(
          'when the agent reads that command\'s output file, showing localhost:5174, after the server starts again,',
          () {
            late List<(String, String?)> listed;

            setUpAll(() async {
              final after = await ChatWorld.start(
                builder,
                core: before.core,
                terminals: before.terminals,
                links: ChatLinkReader(directory: folder),
              );
              await appendLines(path, [
                claudeToolUse('toolu_peek', 'Read', {
                  'file_path': '/tmp/claude-1000/demo/tasks/b5174.output',
                }, at(9, 41)),
                claudeOutput(
                  'peeked',
                  'toolu_peek',
                  '1\t  Local:   http://localhost:5174/',
                  at(9, 41),
                ),
              ]);
              listed = [
                for (final link in (await after.streams.links(chatId)).links)
                  (link.url, link.from),
              ];
            });

            test(
              'then localhost:5174 is listed with the command\'s call.',
              () {
                expect(listed, [('http://localhost:5174/', 'npm run dev')]);
              },
            );
          },
        );
      },
    );

    group(
      'Given a Codex chat whose command `npm run dev` printed a local address, 600 lines of its log and a public preview,',
      () {
        late ChatWorld world;
        late int chatId;

        setUpAll(() async {
          world = await ChatWorld.start(builder);
          final agent = await world.launch(kind: AgentKind.codex);
          chatId = agent.chatId;
          final path = '${(await scratchFolder()).path}/preview.jsonl';
          await writeLines(path, [
            codexCommand(
              'preview',
              'npm run dev',
              'Local: http://localhost:5173/\n'
                  '${'build step\n' * 600}'
                  'Preview: https://demo.example.test/review',
              at(10, 50),
            ),
          ]);
          await world.labelSession(agent.id, sessionId: 'preview', path: path);
        });

        test(
          'when its Pages lists them, '
          'then both are listed with the command, the local one marked.',
          () async {
            final listed = await world.streams.links(chatId);

            expect(
              [
                for (final link in listed.links)
                  (link.url, link.from, link.local),
              ],
              [
                ('http://localhost:5173/', 'npm run dev', true),
                ('https://demo.example.test/review', 'npm run dev', false),
              ],
            );
          },
        );
      },
    );

    group(
      'Given a Claude chat whose agent linked pull request 203 at 10:00, '
      'whose agent named localhost:5173 at 10:05, '
      'whose pull request link you removed at 10:30 by the server\'s clock, '
      'and whose server started again since,',
      () {
        late ChatWorld after;
        late int chatId;

        setUpAll(() async {
          (after, chatId, _) = await removedAcrossRestart(
            'removed',
            [
              claudeReply(
                'pr',
                'Up for review: https://github.com/acme/demo/pull/203',
                at(10, 0),
                tokens: 30000,
              ),
              claudeReply(
                'demo',
                'The demo runs at localhost:5173.',
                at(10, 5),
                tokens: 31000,
              ),
            ],
            removed: 'https://github.com/acme/demo/pull/203',
            now: at(10, 30),
          );
        });

        test(
          'when its Pages lists them, then only localhost:5173 is listed.',
          () async {
            final listed = await after.streams.links(chatId);

            expect(
              [for (final link in listed.links) link.url],
              ['http://localhost:5173/'],
            );
          },
        );
      },
    );

    group(
      'Given a Claude chat whose agent linked pull request 203 at 10:00, '
      'whose agent named localhost:5173 at 10:05, '
      'whose pull request link you removed at 10:30 by the server\'s clock, '
      'and whose server started again since,',
      () {
        late ChatWorld after;
        late int chatId;
        late String path;

        setUpAll(() async {
          (after, chatId, path) = await removedAcrossRestart(
            'returned',
            [
              claudeReply(
                'pr',
                'Up for review: https://github.com/acme/demo/pull/203',
                at(10, 0),
                tokens: 30000,
              ),
              claudeReply(
                'demo',
                'The demo runs at localhost:5173.',
                at(10, 5),
                tokens: 31000,
              ),
            ],
            removed: 'https://github.com/acme/demo/pull/203',
            now: at(10, 30),
          );
        });

        group('when the agent links the pull request again at 10:40,', () {
          late List<(String, DateTime)> listed;

          setUpAll(() async {
            await appendLines(path, [
              claudeReply(
                'pr-again',
                'Merged: https://github.com/acme/demo/pull/203',
                at(10, 40),
                tokens: 32000,
              ),
            ]);
            listed = [
              for (final link in (await after.streams.links(chatId)).links)
                (link.url, link.at),
            ];
          });

          test('then it is listed again first, at 10:40.', () {
            expect(listed, [
              ('https://github.com/acme/demo/pull/203', at(10, 40)),
              ('http://localhost:5173/', at(10, 5)),
            ]);
          });
        });
      },
    );

    group(
      'Given a Codex chat whose agent\'s reply names http://localhost:3000/ and https://dart.dev/,',
      () {
        late ChatWorld world;
        late int chatId;

        setUpAll(() async {
          world = await ChatWorld.start(builder);
          final agent = await world.launch(kind: AgentKind.codex);
          chatId = agent.chatId;
          final path = '${(await scratchFolder()).path}/codex.jsonl';
          await writeLines(path, [
            codexReply(
              'served',
              'Served at http://localhost:3000/, as https://dart.dev/ says.',
              at(11, 0),
            ),
          ]);
          await world.labelSession(agent.id, sessionId: 'codex', path: path);
        });

        test(
          'when its Pages lists them, '
          'then both are listed, the local one marked.',
          () async {
            final listed = await world.streams.links(chatId);

            expect(
              {for (final link in listed.links) link.url: link.local},
              {'http://localhost:3000/': true, 'https://dart.dev/': false},
            );
          },
        );
      },
    );

    group(
      'Given a Claude chat whose links were listed once, '
      'whose record\'s readings were kept in a folder of the server\'s, '
      'whose record\'s line then changed in place, as no agent does, '
      'and whose record had a line added after it,',
      () {
        late ChatWorld before;
        late String folder;
        late int chatId;

        setUpAll(() async {
          folder = (await scratchFolder()).path;
          before = await ChatWorld.start(
            builder,
            links: ChatLinkReader(directory: folder),
          );
          final agent = await before.launch();
          chatId = agent.chatId;
          final path = '${(await scratchFolder()).path}/kept.jsonl';
          await writeLines(path, [
            claudeReply(
              'docs',
              'Docs at https://dart.dev/aaaa',
              at(12, 0),
              tokens: 30000,
            ),
          ]);
          await before.labelSession(agent.id, sessionId: 'kept', path: path);
          await before.streams.links(chatId);
          // The same length, so only a read anew would tell it.
          await writeLines(path, [
            claudeReply(
              'docs',
              'Docs at https://dart.dev/bbbb',
              at(12, 0),
              tokens: 30000,
            ),
          ]);
          await appendLines(path, [
            claudeReply(
              'later',
              'And https://pub.dev/',
              at(12, 10),
              tokens: 31000,
            ),
          ]);
          await before.close();
        });

        group('when its Pages lists them after the server starts again,', () {
          late List<String> listed;

          setUpAll(() async {
            final after = await ChatWorld.start(
              builder,
              core: before.core,
              terminals: before.terminals,
              links: ChatLinkReader(directory: folder),
            );
            listed = [
              for (final link in (await after.streams.links(chatId)).links)
                link.url,
            ];
          });

          test(
            'then they are what the first listing read and the added line\'s, '
            'the line read before not read again.',
            () {
              expect(listed, ['https://pub.dev/', 'https://dart.dev/aaaa']);
            },
          );
        });
      },
    );

    group(
      'Given a Claude chat whose links were listed once, '
      'and whose record\'s readings, kept in a folder of the server\'s, were then made unreadable,',
      () {
        late ChatWorld before;
        late String folder;
        late int chatId;

        setUpAll(() async {
          folder = (await scratchFolder()).path;
          before = await ChatWorld.start(
            builder,
            links: ChatLinkReader(directory: folder),
          );
          final agent = await before.launch();
          chatId = agent.chatId;
          final path = '${(await scratchFolder()).path}/spoilt.jsonl';
          await writeLines(path, [
            claudeReply(
              'docs',
              'Docs at https://dart.dev/',
              at(13, 0),
              tokens: 30000,
            ),
          ]);
          await before.labelSession(
            agent.id,
            sessionId: 'spoilt',
            path: path,
          );
          await before.streams.links(chatId);
          await before.close();
          await writeLines('$folder/$chatId.json', ['{"transcripts": [']);
        });

        test(
          'when its Pages lists them after the server starts again, '
          'then it reads them anew from the record.',
          () async {
            final after = await ChatWorld.start(
              builder,
              core: before.core,
              terminals: before.terminals,
              links: ChatLinkReader(directory: folder),
            );

            final listed = await after.streams.links(chatId);

            expect(
              [for (final link in listed.links) link.url],
              [
                'https://dart.dev/',
              ],
            );
          },
        );
      },
    );

    group('Given a Claude chat,', () {
      late ChatWorld world;
      late int chatId;

      setUpAll(() async {
        world = await ChatWorld.start(builder);
        chatId = (await world.launch()).chatId;
      });

      test(
        'when you remove something that is no web page\'s address, '
        'then it is refused as invalid.',
        () async {
          await expectLater(
            world.agents.removeLink(chatId, 'file:///work/demo/notes.md'),
            throwsA(
              isA<AgentException>().having(
                (error) => error.kind,
                'kind',
                AgentErrorKind.invalid,
              ),
            ),
          );
        },
      );
    });
  }, rollbackDatabase: RollbackDatabase.disabled);
}
