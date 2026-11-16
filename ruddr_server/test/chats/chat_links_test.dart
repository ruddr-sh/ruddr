import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/chat_links.dart';
import 'package:test/test.dart';

import '../approvals/support/approval_world.dart' show claudeBashCall;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/chat_world.dart';
import 'support/compaction_world.dart'
    show
        claudeInterrupt,
        claudePrompt,
        claudeReply,
        claudeTurnEnd,
        codexPrompt,
        codexReply,
        codexTurnEnd;
import 'support/link_lines.dart';

/// A chat's artifacts and links, as its Pages lists them after its open
/// pages (S103; live.md, The chat's Pages): read from its agent's record,
/// each once, the newest first, local ones marked; its links only from the
/// messages its agent ends a turn with (L142), its artifacts from its
/// publishes and every message's links to one; one you remove kept off
/// until it goes by again. The transcripts are made up.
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
      'Given a Claude chat whose turn began with your message linking a page, '
      'whose agent linked drift\'s docs between its calls, '
      'whose command checked a local address and printed a local one and a public one, '
      'whose read of a file showed a link, '
      'whose agent published an artifact, '
      'whose agent ended the turn with words naming localhost:5173, linking Dart\'s guide and another artifact, and writing an address in code, '
      'whose next turn, another agent\'s message linking a page, ended with no words of its agent\'s, '
      'and whose turn after it, begun by your message linking a page, goes on, its agent\'s words so far linking one,',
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
              'Read https://example.com/yours and start the demo',
              at(9, 0),
            ),
            claudeReply(
              'first',
              'First the [drift docs](https://pub.dev/packages/drift).',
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
              'done',
              'It runs at localhost:5173, as '
                  '[Dart\'s guide](https://dart.dev/guide) says. The chart: '
                  'https://claude.ai/code/artifact/9f8e7d6c. '
                  '`http://in.code.dev/x` is only code.',
              at(9, 30),
              tokens: 31000,
            ),
            claudeTurnEnd('end', at(9, 31)),
            claudePrompt(
              'peer',
              '<hc from="t7 review">See https://example.com/from-a-peer</hc>',
              at(9, 40),
            ),
            claudeTurnEnd('peer-end', at(9, 41)),
            claudePrompt('again', 'And https://example.com/mine?', at(9, 50)),
            claudeReply(
              'working',
              'Looking at https://example.com/still-working',
              at(9, 55),
              tokens: 32000,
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
            'then only the links of the words that ended the turn are listed, '
            'none in code.',
            () {
              expect(
                [for (final link in listed.links) link.url],
                ['http://localhost:5173/', 'https://dart.dev/guide'],
              );
            },
          );

          test(
            'then Dart\'s guide carries the time of those words and the words of the Markdown link to it.',
            () {
              final guide = listed.links.last;
              expect((guide.at, guide.title), (at(9, 30), 'Dart\'s guide'));
            },
          );

          test(
            'then localhost:5173 is marked local, and Dart\'s guide not.',
            () {
              expect(
                {for (final link in listed.links) link.url: link.local},
                {
                  'http://localhost:5173/': true,
                  'https://dart.dev/guide': false,
                },
              );
            },
          );

          test(
            'then the artifact published and the one the words linked are listed, the newest first, '
            'the published one with its title, its file and its publish\'s number.',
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
                    'https://claude.ai/code/artifact/9f8e7d6c',
                    null,
                    at(9, 30),
                    null,
                    null,
                  ),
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
      'Given a Claude chat whose agent\'s words linking a page were stopped by your interrupt, '
      'and whose next turn, begun by your message, ended with words linking pub.dev,',
      () {
        late ChatWorld world;
        late int chatId;

        setUpAll(() async {
          world = await ChatWorld.start(builder);
          final agent = await world.launch();
          chatId = agent.chatId;
          final path = '${(await scratchFolder()).path}/interrupted.jsonl';
          await writeLines(path, [
            claudePrompt('ask', 'Look into the sync', at(9, 0)),
            claudeReply(
              'midway',
              'Reading https://example.com/half-way first',
              at(9, 5),
              tokens: 30000,
            ),
            claudeInterrupt('stop', at(9, 6)),
            claudePrompt('instead', 'Just say where drift lives', at(9, 7)),
            claudeReply(
              'answer',
              'At https://pub.dev/packages/drift',
              at(9, 8),
              tokens: 31000,
            ),
            claudeTurnEnd('end', at(9, 9)),
          ]);
          await world.labelSession(
            agent.id,
            sessionId: 'interrupted',
            path: path,
          );
        });

        test(
          'when its Pages lists them, then only pub.dev is listed.',
          () async {
            final listed = await world.streams.links(chatId);

            expect(
              [for (final link in listed.links) link.url],
              ['https://pub.dev/packages/drift'],
            );
          },
        );
      },
    );

    group(
      'Given a Codex chat whose turn began with your message linking a page, '
      'whose agent linked a page between its commands, '
      'whose command `npm run dev` printed a local address and a public preview, '
      'and whose agent ended the turn with words naming http://localhost:3000/ and https://dart.dev/,',
      () {
        late ChatWorld world;
        late int chatId;

        setUpAll(() async {
          world = await ChatWorld.start(builder);
          final agent = await world.launch(kind: AgentKind.codex);
          chatId = agent.chatId;
          final path = '${(await scratchFolder()).path}/codex.jsonl';
          await writeLines(path, [
            codexPrompt(
              'ask',
              'Serve it, as https://example.com/yours',
              at(11, 0),
            ),
            codexReply(
              'first',
              'Checking https://example.com/between first.',
              at(11, 1),
            ),
            codexCommand(
              'preview',
              'npm run dev',
              'Local: http://localhost:5173/\n'
                  'Preview: https://demo.example.test/review',
              at(11, 2),
            ),
            codexReply(
              'served',
              'Served at http://localhost:3000/, as https://dart.dev/ says.',
              at(11, 5),
            ),
            codexTurnEnd(at(11, 6)),
          ]);
          await world.labelSession(agent.id, sessionId: 'codex', path: path);
        });

        test(
          'when its Pages lists them, '
          'then only the two of the words that ended the turn are listed, the local one marked.',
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
              claudeTurnEnd('pr-end', at(10, 1)),
              claudeReply(
                'demo',
                'The demo runs at localhost:5173.',
                at(10, 5),
                tokens: 31000,
              ),
              claudeTurnEnd('demo-end', at(10, 6)),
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
              claudeTurnEnd('pr-end', at(10, 1)),
              claudeReply(
                'demo',
                'The demo runs at localhost:5173.',
                at(10, 5),
                tokens: 31000,
              ),
              claudeTurnEnd('demo-end', at(10, 6)),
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
              claudeTurnEnd('pr-again-end', at(10, 41)),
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
            claudeTurnEnd('docs-end', at(12, 1)),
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
            claudeTurnEnd('docs-end', at(12, 1)),
          ]);
          await appendLines(path, [
            claudeReply(
              'later',
              'And https://pub.dev/',
              at(12, 10),
              tokens: 31000,
            ),
            claudeTurnEnd('later-end', at(12, 11)),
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
            claudeTurnEnd('docs-end', at(13, 1)),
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

    /// A Claude chat on a server whose clock reads [now], keeping its
    /// readings in a folder of its own, its record at a file named for
    /// [session]: pull request 204 linked in the words ending a turn at
    /// 10:00, a command printing localhost:9100 at 10:10, and pull request
    /// 203 linked in the words ending a turn at 10:20; 204 removed from its
    /// Pages at 10:30; its record's readings kept as S103's rule read them,
    /// 9100 and both pull requests, as the server stopped: the folder, the
    /// stopped server, the chat, and the record's path.
    Future<(String, ChatWorld, int, String)> keptByS103(String session) async {
      final now = at(10, 30);
      final folder = (await scratchFolder()).path;
      final before = await ChatWorld.start(
        builder,
        now: () => now,
        links: ChatLinkReader(directory: folder),
      );
      final agent = await before.launch();
      final path = '${(await scratchFolder()).path}/$session.jsonl';
      await writeLines(path, [
        claudeReply(
          'pr204',
          'Up for review: https://github.com/acme/demo/pull/204',
          at(10, 0),
          tokens: 30000,
        ),
        claudeTurnEnd('pr204-end', at(10, 1)),
        claudeBashCall('serve', 'toolu_serve', 'npm run dev', at(10, 10)),
        claudeOutput(
          'served',
          'toolu_serve',
          'DevTools at http://localhost:9100/',
          at(10, 10),
        ),
        claudeReply(
          'pr203',
          'Up for review: https://github.com/acme/demo/pull/203',
          at(10, 20),
          tokens: 31000,
        ),
        claudeTurnEnd('pr203-end', at(10, 21)),
      ]);
      await before.labelSession(agent.id, sessionId: session, path: path);
      await before.agents.removeLink(
        agent.chatId,
        'https://github.com/acme/demo/pull/204',
      );
      await before.close();
      Map<String, Object?> went(DateTime at, String? from) => {
        'at': at.toIso8601String(),
        'title': null,
        'from': from,
      };
      await File('$folder/${agent.chatId}.json').writeAsString(
        jsonEncode({
          'transcripts': {
            path: {
              'readTo': await File(path).length(),
              'links': {
                'https://github.com/acme/demo/pull/204': went(at(10, 0), null),
                'http://localhost:9100/': went(at(10, 10), 'npm run dev'),
                'https://github.com/acme/demo/pull/203': went(at(10, 20), null),
              },
              'artifacts': <String, Object?>{},
              'calls': <String, Object?>{},
              'outputs': <String, Object?>{},
            },
          },
        }),
      );
      return (folder, before, agent.chatId, path);
    }

    group(
      'Given a Claude chat whose record\'s readings were kept by S103\'s rule, '
      'its command\'s localhost:9100 and pull requests 203 and 204 among them, '
      'and whose pull request 204 you removed,',
      () {
        late String folder;
        late ChatWorld before;
        late int chatId;

        setUpAll(() async {
          (folder, before, chatId, _) = await keptByS103('old-rule');
        });

        test(
          'when its Pages lists them after the server starts again, '
          'then only pull request 203 is listed.',
          () async {
            final after = await ChatWorld.start(
              builder,
              core: before.core,
              terminals: before.terminals,
              now: () => at(10, 30),
              links: ChatLinkReader(directory: folder),
            );

            final listed = await after.streams.links(chatId);

            expect(
              [for (final link in listed.links) link.url],
              ['https://github.com/acme/demo/pull/203'],
            );
          },
        );
      },
    );

    group(
      'Given a Claude chat whose record\'s readings were kept by S103\'s rule, '
      'its command\'s localhost:9100 and pull requests 203 and 204 among them, '
      'whose pull request 204 you removed, '
      'and whose links were listed after the server started again,',
      () {
        late String folder;
        late ChatWorld again;
        late int chatId;
        late String path;

        setUpAll(() async {
          final ChatWorld before;
          (folder, before, chatId, path) = await keptByS103('read-once');
          again = await ChatWorld.start(
            builder,
            core: before.core,
            terminals: before.terminals,
            now: () => at(10, 30),
            links: ChatLinkReader(directory: folder),
          );
          await again.streams.links(chatId);
          await again.close();
        });

        test(
          'when the words linking pull request 203 change in place, as no agent does, '
          'and its Pages lists them after another start, '
          'then pull request 203 is still listed, its record not read anew again.',
          () async {
            final text = await File(path).readAsString();
            await File(path).writeAsString(
              text.replaceFirst('/pull/203', '/pull/208'),
            );
            final after = await ChatWorld.start(
              builder,
              core: again.core,
              terminals: again.terminals,
              now: () => at(10, 30),
              links: ChatLinkReader(directory: folder),
            );

            final listed = await after.streams.links(chatId);

            expect(
              [for (final link in listed.links) link.url],
              ['https://github.com/acme/demo/pull/203'],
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
