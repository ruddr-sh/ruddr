import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/chats/chat_finds.dart';
import 'package:ruddr_server/src/chats/chat_images.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:ruddr_server/src/threads/thread_service.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart'
    show chatItem, resumeNoteOf, typedNote;
import 'package:ruddr_server/src/transcripts/find_scan.dart' show FindPace;
import 'package:ruddr_server/src/transcripts/kept_words.dart';
import 'package:test/test.dart';

import '../codex/support/codex_goals.dart' show codexGoalUpdated;
import '../grok/support/grok_lines.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/sessions.dart' show asOwner;
import '../threads/support/thread_world.dart';
import '../transcripts/support/agent_moves.dart';
import '../transcripts/support/fixtures.dart' show scratchFolder;
import 'support/chat_world.dart';
import 'support/compaction_world.dart'
    show
        claudeCompaction,
        claudeImagePrompt,
        claudeImageSources,
        claudePrompt,
        claudeReply,
        claudeTurnEnd,
        codexNote,
        codexPrompt,
        codexReply,
        takenWithImage;
import 'support/link_lines.dart' show claudeOutput, claudeToolUse, codexCommand;
import 'support/relaunch_fixtures.dart' show antigravityStep;
import 'support/resume_world.dart' show claudeApiError;

// A Find in a chat (S758; design page 129, *Find in a chat*): what you and
// its agent said, its mails, and its decisions, pages and threads by their
// names, the newest first, as its transcripts are read back.

DateTime at(int minute) => DateTime.utc(2026, 12, 23, 15, minute);

/// A chat of [agent]'s whose session s-1 holds [lines] (mechanics only).
Future<AgentMoves> chatOf(
  TestSessionBuilder builder,
  AgentKind agent,
  List<String> lines, {
  List<ChatItem> cards = const [],
  ChatImages? images,
  Map<String, Chat> others = const {},
  Map<AgentKind, String> homes = const {},
  String Function(AgentKind kind)? loginsOf,
}) async {
  final moves = await AgentMoves.start(
    builder,
    agent: agent,
    createdAt: at(0),
    recordedLines: (_) => cards,
    images: images,
    others: others,
    homes: homes,
    loginsOf: loginsOf,
  );
  await moves.writes('s-1', lines);
  await moves.labels(agent, 's-1', source: 'startup', at: at(0));
  return moves;
}

/// The searches of [moves]' chat, its cards named by [names], each read and
/// told at [pace] (mechanics only).
ChatFinds findsOf(
  AgentMoves moves, {
  KeptWords? kept,
  Map<String, CardName> names = const {},
  FindPace pace = const FindPace(),
}) {
  final finds = ChatFinds(
    transcripts: moves.service,
    kept: kept,
    nameOf: (card) => names[card.id],
    pace: pace,
  );
  addTearDown(finds.close);
  return finds;
}

/// All that [search] tells, until it ends (mechanics only).
Future<List<ChatFound>> toldBy(Stream<ChatFound> search) =>
    untilDone(search.toList(), 'the search to end');

/// All that a search of [moves]' chat for [words] finds, in the order it's
/// told, once what was said in it is kept, as a server has it (mechanics
/// only).
Future<List<ChatFoundItem>> found(
  AgentMoves moves,
  String words, {
  Map<String, CardName> names = const {},
}) async {
  final kept = KeptWords(
    folder: '${(await scratchFolder()).path}/words',
    transcripts: moves.service,
  );
  addTearDown(kept.close);
  await kept.start([moves.chat.id!], moves: const Stream.empty());
  await untilDone(kept.settled, 'what was said to be kept');
  return foundIn(
    await toldBy(
      findsOf(moves, names: names, kept: kept).find(moves.chat.id!, words),
    ),
  );
}

/// What [told] found, in the order it was told (mechanics only).
List<ChatFoundItem> foundIn(List<ChatFound> told) => [
  for (final each in told) ...each.items,
];

/// The words [item] marks (mechanics only).
List<String> marked(ChatFoundItem item) => [
  for (final mark in item.marks) item.text.substring(mark.start, mark.end),
];

/// Codex's line of your goal [words] at [at], too long for it, so in a file
/// under [home], which the line names in their place (S786).
Future<String> goalInFile(
  String words, {
  required String home,
  required DateTime at,
}) async {
  final file = File(
    '$home/attachments/da8b35c2-aa96-482a-bbd0-32df3b834c04/goal-objective.md',
  );
  await file.create(recursive: true);
  await file.writeAsString(words);
  return codexGoalUpdated(
    at,
    objective:
        'Read the Codex goal objective file at ${file.path} before continuing.',
    status: 'active',
  );
}

/// A card or a line of Ruddr's own, [id], of [kind] at [at] (mechanics
/// only).
ChatItem card(String id, ChatItemKind kind, DateTime at) =>
    chatItem(id: id, kind: kind, at: at);

/// Whether this process still reads the file at [path]: each file it holds
/// open is listed as a link, never followed, as another can close meanwhile.
bool reads(String path) =>
    Directory('/proc/self/fd').listSync(followLinks: false).any((entry) {
      try {
        return Link(entry.path).targetSync() == path;
      } on FileSystemException {
        return false;
      }
    });

void main() {
  withServerpod(
    'A Find in a chat',
    (builder, endpoints) {
      group(
        'Given a Claude chat that holds your "Where does the context stand?", its note "I\'ll read the context first.", its call that looked for "context" and printed it, and its answer "The ring is how full its context is.",',
        () {
          late AgentMoves moves;

          setUp(() async {
            moves = await chatOf(builder, AgentKind.claude, [
              claudePrompt('p1', 'Where does the context stand?', at(1)),
              claudeReply(
                'n1',
                "I'll read the context first.",
                at(2),
                tokens: 9,
              ),
              claudeToolUse('c1', 'Bash', {
                'command': 'grep -rn context lib',
                'description': 'Look for the context',
              }, at(3)),
              claudeOutput('o1', 'c1', 'lib/ring.dart: context', at(3)),
              claudeReply(
                'r1',
                'The ring is how full its context is.',
                at(4),
                tokens: 9,
              ),
            ]);
          });

          test(
            'when "context" is looked for, '
            'then its answer, its note and your message are found, the newest first, and neither its call nor what that printed.',
            () async {
              final items = await found(moves, 'context');

              expect(items.map((item) => item.itemId), ['r1', 'n1', 'p1']);
              expect(items.map((item) => item.kind), [
                ChatFoundKind.agent,
                ChatFoundKind.agent,
                ChatFoundKind.yours,
              ]);
            },
          );

          test(
            'when "context" is looked for, '
            'then each found has the id and the time the chat\'s page gives it.',
            () async {
              final items = await found(moves, 'context');

              final page = await moves.service.page(moves.chat.id!);
              final times = {for (final item in page.items) item.id: item.at};
              expect(
                {for (final item in items) item.itemId: item.at},
                {
                  for (final id in ['r1', 'n1', 'p1']) id: times[id],
                },
              );
            },
          );

          test(
            'when "FULL ring" is looked for, '
            'then only the answer that holds both words is found, each marked where it stands.',
            () async {
              final items = await found(moves, 'FULL ring');

              expect(items.map((item) => item.itemId), ['r1']);
              expect(items.single.text, 'The ring is how full its context is.');
              expect(marked(items.single), ['ring', 'full']);
            },
          );

          test(
            'when "the context" is looked for in quotes, '
            'then what holds the two words apart isn\'t found.',
            () async {
              final items = await found(moves, '"the context"');

              expect(items.map((item) => item.itemId), ['n1', 'p1']);
            },
          );

          test(
            'when nothing but spaces is looked for, '
            'then it ends at once, with nothing found.',
            () async {
              final told = await toldBy(
                findsOf(moves).find(moves.chat.id!, '  '),
              );

              expect(told.single.done, isTrue);
              expect(told.single.items, isEmpty);
            },
          );
        },
      );

      test(
        'Given a Claude chat whose answer says "Observações", '
        'when "observacoes" is looked for, '
        'then the answer is found, "Observações" marked in it.',
        () async {
          final moves = await chatOf(builder, AgentKind.claude, [
            claudeReply('r1', 'As Observações de maio.', at(1), tokens: 9),
          ]);

          final items = await found(moves, 'observacoes');

          expect(marked(items.single), ['Observações']);
        },
      );

      group(
        'Given a Claude chat whose answer writes "how **full** its `context` is", then a table with "harbor" and a block of code with "tide()",',
        () {
          late AgentMoves moves;

          setUp(() async {
            moves = await chatOf(builder, AgentKind.claude, [
              claudeReply(
                'r1',
                'It says how **full** its `context` is.\n\n'
                    '| Place | Boats |\n|---|---|\n| harbor | 3 |\n\n'
                    '```dart\nvoid tide() {}\n```',
                at(1),
                tokens: 9,
              ),
            ]);
          });

          test(
            'when "full its context" is looked for in quotes, '
            'then the answer is found, and what shows of it has none of the signs.',
            () async {
              final items = await found(moves, '"full its context"');

              expect(
                items.single.text,
                startsWith('It says how full its context is.'),
              );
              expect(marked(items.single), ['full its context']);
            },
          );

          test(
            'when "harbor" is looked for, '
            'then the table\'s cell is found.',
            () async {
              final items = await found(moves, 'harbor');

              expect(marked(items.single), ['harbor']);
            },
          );

          test(
            'when "tide()" is looked for, '
            'then the code is found.',
            () async {
              final items = await found(moves, 'tide()');

              expect(marked(items.single), ['tide()']);
            },
          );

          test(
            'when "**" is looked for, '
            'then nothing is found.',
            () async {
              final items = await found(moves, '**');

              expect(items, isEmpty);
            },
          );
        },
      );

      test(
        'Given a Claude chat that was typed a note of Ruddr\'s with "context" in it, '
        'when "context" is looked for, '
        'then nothing is found.',
        () async {
          final moves = await chatOf(builder, AgentKind.claude, [
            claudePrompt('w1', typedNote(['The context is yours.']), at(1)),
          ]);

          final items = await found(moves, 'context');

          expect(items, isEmpty);
        },
      );

      test(
        'Given a Claude chat that Ruddr resumed with "Go on from the context you had.", '
        'when "context" is looked for, '
        'then nothing is found.',
        () async {
          final moves = await chatOf(builder, AgentKind.claude, [
            claudePrompt(
              'w1',
              resumeNoteOf('Go on from the context you had.'),
              at(1),
            ),
          ]);

          final items = await found(moves, 'context');

          expect(items, isEmpty);
        },
      );

      test(
        'Given a Claude chat whose turn ended with its program\'s error "API Error: the context is too large", '
        'when "context" is looked for, '
        'then nothing is found.',
        () async {
          final moves = await chatOf(builder, AgentKind.claude, [
            claudeApiError(
              'e1',
              'API Error: the context is too large',
              at(1),
              error: 'invalid_request',
            ),
          ]);

          final items = await found(moves, 'context');

          expect(items, isEmpty);
        },
      );

      test(
        'Given a Claude chat of "The first tide.", an answer with a table on which the Markdown parser never goes on, "tide" in it, and "The second tide.", '
        'when "tide" is looked for, '
        'then all three are found.',
        () async {
          final moves = await chatOf(builder, AgentKind.claude, [
            claudePrompt('p1', 'The first tide.', at(1)),
            claudeReply(
              'r1',
              '[^1]| tide | b |\n|---|---|\n| c | d |\n',
              at(2),
              tokens: 9,
            ),
            claudePrompt('p2', 'The second tide.', at(3)),
          ]);

          final items = await found(moves, 'tide');

          expect(items.map((item) => item.itemId), ['p2', 'r1', 'p1']);
        },
      );

      group(
        'Given a Claude chat that got "The parser is ready." from the chat Harbor, in terminal t7, and sent "Check the parser." to its reviewer, chat Tide,',
        () {
          late AgentMoves moves;
          late Chat harbor;
          late Chat tide;

          setUp(() async {
            Future<Chat> chat(String name) => Chat.db.insertRow(
              builder.build(),
              Chat(
                agentKind: AgentKind.codex,
                cwd: '/work/atlas',
                createdAt: at(0),
                name: name,
                avatarSeed: 'the face of $name',
              ),
            );
            harbor = await chat('Harbor');
            tide = await chat('Tide');
            moves = await chatOf(
              builder,
              AgentKind.claude,
              [
                claudePrompt(
                  'm1',
                  '<hc from="t7">The parser is ready.</hc>',
                  at(1),
                ),
                claudeToolUse('c1', 'Bash', {
                  'command':
                      "ruddr agent send reviewer <<'MD'\nCheck the parser.\nMD",
                }, at(2)),
                claudeOutput(
                  'o1',
                  'c1',
                  'sent to reviewer, chat ${tide.id}',
                  at(2),
                ),
              ],
              others: {'t7': harbor, 't8': tide},
            );
          });

          test(
            'when "parser" is looked for, '
            'then both mails are found, each with whom it was to or from, and that one\'s face.',
            () async {
              final [sent, came] = await found(moves, 'parser');

              expect(
                (sent.itemId, sent.kind, sent.by, sent.bySeed),
                ('c1-call', ChatFoundKind.mailOut, 'reviewer', tide.avatarSeed),
              );
              expect(sent.text, 'Check the parser.');
              expect(
                (came.itemId, came.kind, came.by, came.bySeed),
                ('m1', ChatFoundKind.mailIn, 'Harbor', harbor.avatarSeed),
              );
              expect(came.text, 'The parser is ready.');
            },
          );
        },
      );

      group(
        'Given a Claude chat that said "context" at 15:02 and 15:06, with a thread on it opened at 15:01, a decision P4 asking "Where does the context count stand?" at 15:04, a page "The context\'s ring" at 15:08 and the issue #7 "Count the context twice" given to it at 15:09,',
        () {
          late AgentMoves moves;
          const names = {
            'thread:1': (name: 'A context with no window', code: 't1'),
            'decision:4': (
              name: 'Where does the context count stand?',
              code: 'p4',
            ),
            'page:9': (name: "The context's ring", code: null),
            'issue:3': (name: 'Count the context twice', code: '#7'),
          };

          setUp(() async {
            moves = await chatOf(
              builder,
              AgentKind.claude,
              [
                claudePrompt('p1', 'Is the context ours?', at(2)),
                claudeReply('r1', 'The context is ours.', at(6), tokens: 9),
              ],
              cards: [
                card('thread:1', ChatItemKind.threadLine, at(1)),
                card('decision:4', ChatItemKind.decisionCard, at(4)),
                card('page:9', ChatItemKind.pageCard, at(8)),
                card('issue:3', ChatItemKind.issueCard, at(9)),
              ],
            );
          });

          test(
            'when "context" is looked for, '
            'then each is found by its name, in its place among what was said.',
            () async {
              final items = await found(moves, 'context', names: names);

              expect(items.map((item) => item.itemId), [
                'issue:3',
                'page:9',
                'r1',
                'decision:4',
                'p1',
                'thread:1',
              ]);
            },
          );

          test(
            'when "P4" is looked for, '
            'then the decision is found by its code, its question shown with no mark.',
            () async {
              final items = await found(moves, 'P4', names: names);

              expect(
                (items.single.kind, items.single.code, items.single.text),
                (
                  ChatFoundKind.decision,
                  'p4',
                  'Where does the context count stand?',
                ),
              );
              expect(items.single.marks, isEmpty);
            },
          );

          test(
            'when "t1" is looked for, '
            'then the thread is found by its code.',
            () async {
              final items = await found(moves, 't1', names: names);

              expect(
                (items.single.itemId, items.single.kind, items.single.code),
                ('thread:1', ChatFoundKind.thread, 't1'),
              );
            },
          );

          test(
            'when "#7" is looked for, '
            'then the issue is found by its number, its title shown (A688).',
            () async {
              final items = await found(moves, '#7', names: names);

              expect(
                (items.single.kind, items.single.code, items.single.text),
                (ChatFoundKind.issue, '#7', 'Count the context twice'),
              );
            },
          );

          test(
            'when "p" is looked for, '
            'then no code that starts with it is found.',
            () async {
              final items = await found(moves, 'p', names: names);

              expect(
                items.map((item) => item.itemId),
                isNot(contains('decision:4')),
              );
            },
          );
        },
      );

      test(
        'Given a Codex chat whose message "Count the unlabelled moorings." went in with no line of its transcript, answered since, '
        'when "moorings" is looked for, '
        'then it is found as yours, by the id its page gives it (S752).',
        () async {
          final moves = await chatOf(
            builder,
            AgentKind.codex,
            [codexReply('r1', 'I will start at the quay.', at(2))],
            cards: [
              chatItem(
                id: 'sent:count',
                kind: ChatItemKind.userText,
                at: at(1),
                text: 'Count the unlabelled moorings.',
              ),
            ],
          );

          final items = await found(moves, 'moorings');

          expect(
            items.map((item) => (item.itemId, item.kind, item.text)),
            [
              (
                'sent:count',
                ChatFoundKind.yours,
                'Count the unlabelled moorings.',
              ),
            ],
          );
        },
      );

      group(
        'Given a Codex chat whose goal of over 4,000 characters, the last of them "to the kedge", is in a file of Codex\'s home, its line naming that file,',
        () {
          late AgentMoves moves;

          setUp(() async {
            final home = (await scratchFolder()).path;
            moves = await chatOf(
              builder,
              AgentKind.codex,
              [
                await goalInFile(
                  '${'Count the moorings. ' * 200}Then row to the kedge',
                  home: home,
                  at: at(1),
                ),
                codexReply('r1', 'I will start at the quay.', at(2)),
              ],
              homes: {AgentKind.codex: home},
            );
          });

          test(
            'when "kedge" is looked for, '
            'then the goal is found as yours, by the id its page gives it.',
            () async {
              final items = await found(moves, 'kedge');
              final page = await moves.service.page(moves.chat.id!);

              expect(
                [
                  for (final item in items)
                    (item.itemId, item.kind, marked(item).single),
                ],
                [(page.items.first.id, ChatFoundKind.yours, 'kedge')],
              );
            },
          );

          test(
            'when "attachments" is looked for, a word of that file\'s path alone, '
            'then nothing is found.',
            () async {
              final items = await found(moves, 'attachments');

              expect(items, isEmpty);
            },
          );
        },
      );

      test(
        'Given a Codex chat on a subscription whose goal of over 4,000 characters, the last of them "to the kedge", is in a file of that subscription\'s own home, '
        'when "kedge" is looked for, '
        'then the goal is found as yours.',
        () async {
          final logins = (await scratchFolder()).path;
          final moves = await chatOf(
            builder,
            AgentKind.codex,
            [
              await goalInFile(
                '${'Count the moorings. ' * 200}Then row to the kedge',
                home: '$logins/5ec0d5ec0d5ec0d5',
                at: at(1),
              ),
            ],
            homes: {AgentKind.codex: (await scratchFolder()).path},
            loginsOf: (_) => logins,
          );

          final items = await found(moves, 'kedge');

          expect(
            [for (final item in items) (item.kind, marked(item).single)],
            [(ChatFoundKind.yours, 'kedge')],
          );
        },
      );

      group(
        'Given a Claude chat whose message "Look at both." carried two images, harbor.png and chart.png,',
        () {
          late AgentMoves moves;

          setUp(() async {
            final images = ChatImages(directory: (await scratchFolder()).path);
            moves = await chatOf(
              builder,
              AgentKind.claude,
              const [],
              images: images,
            );
            final paths = [
              images.pathOf(moves.chat.id!, '20261223T150100.000Z-harbor.png'),
              images.pathOf(moves.chat.id!, '20261223T150100.001Z-chart.png'),
            ];
            for (final path in paths) {
              await File(path).create(recursive: true);
            }
            await moves.writes('s-1', [
              claudeImagePrompt(
                'p1',
                'Look at both.',
                at(1),
                images: 2,
                prompt: 'prompt-1',
              ),
              claudeImageSources('s1', paths, at(1), prompt: 'prompt-1'),
            ]);
          });

          test(
            'when "harbor chart" is looked for, which neither name holds, '
            'then nothing is found, whether what was said is kept or read back.',
            () async {
              final kept = await found(moves, 'harbor chart');
              final read = foundIn(
                await toldBy(
                  findsOf(moves).find(moves.chat.id!, 'harbor chart'),
                ),
              );

              expect([...kept, ...read], isEmpty);
            },
          );

          test(
            'when "chart" is looked for, '
            'then the message is found by that name alone, whether what was said is kept or read back.',
            () async {
              final kept = await found(moves, 'chart');
              final read = foundIn(
                await toldBy(findsOf(moves).find(moves.chat.id!, 'chart')),
              );

              expect(
                [
                  for (final item in [...kept, ...read]) item.text,
                ],
                ['chart.png', 'chart.png'],
              );
            },
          );

          test(
            'when "png" is looked for, which both names hold, '
            'then the message is found once by both, alike whether what was said is kept or read back.',
            () async {
              final kept = await found(moves, 'png');
              final read = foundIn(
                await toldBy(findsOf(moves).find(moves.chat.id!, 'png')),
              );

              expect(kept.single.text, read.single.text);
              expect(marked(kept.single), ['png', 'png']);
            },
          );
        },
      );

      group(
        'Given a Claude chat whose message "Look at [image 1] this, not at [image 2]." carried one image, diagram-1432.png,',
        () {
          late AgentMoves moves;

          setUp(() async {
            final images = ChatImages(directory: (await scratchFolder()).path);
            moves = await chatOf(
              builder,
              AgentKind.claude,
              const [],
              images: images,
            );
            const id = '20261223T150100.000Z-diagram-1432.png';
            final path = images.pathOf(moves.chat.id!, id);
            await File(path).create(recursive: true);
            await moves.writes('s-1', [
              claudeImagePrompt(
                'p1',
                'Look at [image 1] this, not at [image 2].',
                at(1),
                images: 1,
                prompt: 'prompt-1',
              ),
              claudeImageSources('s1', [path], at(1), prompt: 'prompt-1'),
              claudeReply('r1', 'A harbor.', at(2), tokens: 9),
            ]);
          });

          test(
            'when "diagram" is looked for, '
            'then the message is found by the image\'s name.',
            () async {
              final items = await found(moves, 'diagram');

              expect(
                (items.single.itemId, items.single.kind, items.single.text),
                ('p1', ChatFoundKind.attached, 'diagram-1432.png'),
              );
            },
          );

          test(
            'when "image 1" is looked for in quotes, '
            'then the mark that stands for it isn\'t found.',
            () async {
              final items = await found(moves, '"image 1"');

              expect(items, isEmpty);
            },
          );

          test(
            'when "image" is looked for, '
            'then the message is found by the mark that stands for none of its images, as you wrote it, the other left out.',
            () async {
              final items = await found(moves, 'image');

              expect(
                items.single.text,
                'Look at this, not at [image 2].',
              );
            },
          );
        },
      );

      test(
        'Given a Claude chat that took your "Look at this." mid-turn, with the image diagram-1432.png, whose line names no path, '
        'when "diagram" is looked for, '
        'then the message is found by the image\'s name.',
        () async {
          final images = ChatImages(
            directory: (await scratchFolder()).path,
            now: () => at(1),
          );
          final moves = await chatOf(builder, AgentKind.claude, [
            takenWithImage('q-7', 'Look at this.', at(2)),
          ], images: images);
          final chat = moves.chat.id!;
          final typed = ChatImages.messageWith('Look at this.', [
            images.pathOf(chat, '20261223T150100.000Z-diagram-1432.png'),
          ]);
          images
            ..typed(chat, typed, yours: typed)
            ..drawn(chat, 'q-7', '[Image #1]Look at this.', at: at(2));

          final items = await found(moves, 'diagram');

          expect(
            (items.single.itemId, items.single.kind, items.single.text),
            ('q-7', ChatFoundKind.attached, 'diagram-1432.png'),
          );
        },
      );

      test(
        'Given a Codex chat that holds your "Where is the context?", its note "Reading the context.", its command that printed "context" and its answer "The context is in ring.dart.", '
        'when "context" is looked for, '
        'then its answer, its note and your message are found, the newest first.',
        () async {
          final moves = await chatOf(builder, AgentKind.codex, [
            codexPrompt('q1', 'Where is the context?', at(1)),
            codexNote('n1', 'Reading the context.', at(2)),
            codexCommand('c1', 'grep context', 'the context', at(3)),
            codexReply('a1', 'The context is in ring.dart.', at(4)),
          ]);

          final items = await found(moves, 'context');

          expect(items.map((item) => (item.itemId, item.kind)), [
            ('a1', ChatFoundKind.agent),
            ('n1', ChatFoundKind.agent),
            ('q1', ChatFoundKind.yours),
          ]);
        },
      );

      test(
        'Given a Grok chat that holds your "Where is the context?", its call that read "context" and its answer "The context is in ring.dart.", '
        'when "context" is looked for, '
        'then its answer and your message are found, the newest first.',
        () async {
          final moves = await chatOf(builder, AgentKind.grok, [
            grokUser('g', 1, 'Where is the context?', at(1)),
            grokCall('g', 2, 'readToolCall', {'path': 'context.dart'}, at(2)),
            grokReply('g', 3, 'The context is in ring.dart.', at(3)),
          ]);

          final items = await found(moves, 'context');

          expect(items.map((item) => (item.itemId, item.kind)), [
            ('g:3', ChatFoundKind.agent),
            ('g:1', ChatFoundKind.yours),
          ]);
        },
      );

      test(
        'Given an Antigravity chat that holds your "Where is the context?" and its answer "The context is in ring.dart.", '
        'when "context" is looked for, '
        'then both are found by the ids the chat\'s page has them by, the newest first.',
        () async {
          final moves = await chatOf(builder, AgentKind.antigravity, [
            antigravityStep(
              0,
              'USER_INPUT',
              at(1),
              content: 'Where is the context?',
            ),
            antigravityStep(
              1,
              'PLANNER_RESPONSE',
              at(2),
              content: 'The context is in ring.dart.',
              model: 'gemini',
            ),
          ]);

          final items = await found(moves, 'context');

          final page = await moves.service.page(moves.chat.id!);
          expect(
            items.map((item) => item.itemId),
            page.items.reversed.map((item) => item.id),
          );
          expect(items.map((item) => item.kind), [
            ChatFoundKind.agent,
            ChatFoundKind.yours,
          ]);
        },
      );

      test(
        'Given a chat that said "tide" on Claude, before and after a compaction, then fresh in another session, then on Codex, and on Claude again as its session went on, '
        'when "tide" is looked for, '
        'then each is found once, the newest first, through every transcript.',
        () async {
          final moves = await chatOf(builder, AgentKind.claude, [
            claudePrompt('p1', 'The first tide.', at(1)),
            claudeCompaction(
              'k1',
              at(2),
              trigger: 'auto',
              before: 90,
              after: 9,
            ),
            claudePrompt('p2', 'The second tide.', at(3)),
          ]);
          await moves.writes('s-2', [
            claudePrompt('p3', 'The third tide.', at(5)),
          ]);
          await moves.labels(
            AgentKind.claude,
            's-2',
            source: 'clear',
            at: at(4),
          );
          moves.movesTo(AgentKind.codex);
          await moves.writes('x-1', [
            codexPrompt('q4', 'The fourth tide.', at(7)),
          ]);
          await moves.labels(
            AgentKind.codex,
            'x-1',
            source: 'startup',
            at: at(6),
          );
          moves.movesTo(AgentKind.claude);
          await moves.service.goesOn(
            moves.chat.id!,
            's-2',
            from: await File(moves.pathOf('s-2')).length(),
            at: at(8),
          );
          await moves.writes('s-2', [
            claudePrompt('p5', 'The fifth tide.', at(9)),
          ]);
          await moves.labels(
            AgentKind.claude,
            's-2',
            source: 'resume',
            at: at(8),
          );

          final items = await found(moves, 'tide');

          expect(items.map((item) => item.itemId), [
            'p5',
            'q4',
            'p3',
            'p2',
            'p1',
          ]);
        },
      );

      group(
        'Given a Claude chat that said "The first tide." and is halfway through the line of "The second tide.",',
        () {
          late AgentMoves moves;
          late String second;

          setUp(() async {
            moves = await chatOf(builder, AgentKind.claude, [
              claudeReply('r1', 'The first tide.', at(1), tokens: 9),
            ]);
            second = claudeReply('r2', 'The second tide.', at(2), tokens: 9);
            await File(moves.pathOf('s-1')).writeAsString(
              second.substring(0, second.indexOf('tide') + 4),
              mode: FileMode.append,
            );
          });

          test(
            'when "tide" is looked for, '
            'then the first alone is found.',
            () async {
              final items = await found(moves, 'tide');

              expect(items.map((item) => item.itemId), ['r1']);
            },
          );

          test(
            'when the line is written to its end and "tide" is looked for, '
            'then both are found.',
            () async {
              await File(moves.pathOf('s-1')).writeAsString(
                '${second.substring(second.indexOf('tide') + 4)}\n',
                mode: FileMode.append,
              );

              final items = await found(moves, 'tide');

              expect(items.map((item) => item.itemId), ['r2', 'r1']);
            },
          );
        },
      );

      test(
        'Given a Claude chat whose 501 messages each say "tide", '
        'when "tide" is looked for, '
        'then the newest 500 are found, and its last event says there is more.',
        () async {
          final moves = await chatOf(builder, AgentKind.claude, [
            for (var n = 1; n <= 501; n++)
              claudePrompt('p$n', 'Tide $n', at(0).add(Duration(seconds: n))),
          ]);

          final told = await toldBy(
            findsOf(moves).find(moves.chat.id!, 'tide'),
          );

          final items = foundIn(told);
          expect(items.length, 500);
          expect((items.first.itemId, items.last.itemId), ('p501', 'p2'));
          expect((told.last.done, told.last.more), (true, true));
        },
      );

      group(
        'Given a Claude chat with 40,000 messages, a minute apart, only its oldest saying "tide", read 1 KB at a time, each told,',
        () {
          late AgentMoves moves;
          late ChatFinds finds;

          setUp(() async {
            moves = await chatOf(builder, AgentKind.claude, [
              claudePrompt('p0', 'The tide', at(0)),
              for (var n = 1; n < 40000; n++)
                claudePrompt('p$n', 'Harbor $n', at(n)),
            ]);
            finds = findsOf(
              moves,
              pace: const FindPace(
                window: 1024,
                soon: Duration.zero,
                still: Duration.zero,
              ),
            );
          });

          test(
            'when "tide" is looked for, '
            'then it tells how far back it has read, each time further, before it finds it.',
            () async {
              final told = await toldBy(finds.find(moves.chat.id!, 'tide'));

              final before = [
                for (final each in told)
                  if (each.items.isEmpty) each.readBackTo!,
              ];
              expect(before, isNotEmpty);
              expect(
                before,
                [...before]..sort((a, b) => b.compareTo(a)),
              );
              expect(
                [
                  for (final each in told)
                    for (final item in each.items) item.itemId,
                ],
                ['p0'],
              );
            },
          );

          test(
            'when whoever looked for "tide" stops listening after its first event, '
            'then the transcript is read no more.',
            () async {
              final first = Completer<ChatFound>();
              final listening = finds.find(moves.chat.id!, 'tide').listen((
                told,
              ) {
                if (!first.isCompleted) first.complete(told);
              });
              final met = await untilDone(first.future, 'its first event');
              final read = reads(moves.pathOf('s-1'));

              await listening.cancel();
              await until(
                () => !reads(moves.pathOf('s-1')),
                what: 'its transcript let go',
              );

              expect((met.done, read), (false, true));
            },
          );

          test(
            'when the same device looks for "harbor 39999" as "tide" is still looked for, '
            'then the first search ends with no last word, and the second finds what it asks for.',
            () async {
              final first = toldBy(finds.find(moves.chat.id!, 'tide', app: 1));
              final second = toldBy(
                finds.find(moves.chat.id!, 'harbor 39999', app: 1),
              );

              final [cut, whole] = await Future.wait([first, second]);

              expect(cut.any((told) => told.done), isFalse);
              expect(foundIn(whole).map((item) => item.itemId), ['p39999']);
            },
          );

          test(
            'when another device looks for "harbor 39999" as "tide" is still looked for, '
            'then both find what they ask for.',
            () async {
              final first = toldBy(finds.find(moves.chat.id!, 'tide', app: 1));
              final second = toldBy(
                finds.find(moves.chat.id!, 'harbor 39999', app: 2),
              );

              final [older, newer] = await Future.wait([first, second]);

              expect(foundIn(older).map((item) => item.itemId), ['p0']);
              expect(foundIn(newer).map((item) => item.itemId), ['p39999']);
            },
          );
        },
      );

      test(
        'Given a Claude chat whose thread "Fixed notes" holds your "Which notes?" and its answer "The fixed notes.", and which said "No notes here." in the chat after, '
        'when "notes" is looked for, '
        'then the chat\'s own words are found, and the thread, once, by its newest message that says it (S836).',
        () async {
          final world = await ThreadWorld.start(builder, now: () => at(0));
          final chat = await world.claudeChat();
          final thread = await world.threads.begin(
            chat.chatId,
            'Which notes?',
            topic: 'Fixed notes',
          );
          // Its thread's lines are known as they're told, not as they're read
          // back.
          await until(
            () => world.chats.list.follows(chat.chatId),
            what: 'its transcript to be followed',
          );
          await world.write(chat, [
            claudePrompt('p1', '[thread t1 · Fixed notes] Which notes?', at(1)),
            claudeReply('r1', 'The fixed notes.', at(2), tokens: 9),
            claudeTurnEnd('e1', at(3)),
            claudePrompt('p2', 'And here?', at(4)),
            claudeReply('r2', 'No notes here.', at(5), tokens: 9),
            claudeTurnEnd('e2', at(6)),
          ], read: () => world.toldItem(chat, 'r2'));
          final finds = ChatFinds(
            transcripts: world.chats.transcripts,
            nameOf: world.threads.nameOf,
            threads: world.threads,
          );
          addTearDown(finds.close);

          final told = await toldBy(finds.find(chat.chatId, 'notes'));

          expect(
            [
              for (final each in told)
                for (final item in each.items)
                  (item.itemId, item.kind, item.text),
            ],
            [
              ('r2', ChatFoundKind.agent, 'No notes here.'),
              (
                'thread:${thread.id}',
                ChatFoundKind.thread,
                'The fixed notes.',
              ),
            ],
          );
        },
      );

      group(
        'Given a Claude chat that said "The tide is in.", with a thread "Fixed notes", its server started again, which has read neither its chats nor their threads yet,',
        () {
          late ThreadChat chat;
          late ChatThread thread;
          late Completer<void> reading;
          late ChatFinds finds;
          late Future<void> starting;

          setUp(() async {
            final before = await ThreadWorld.start(builder, now: () => at(0));
            chat = await before.claudeChat();
            thread = await before.threads.begin(
              chat.chatId,
              'Which moorings?',
              topic: 'Fixed notes',
            );
            await before.write(chat, [
              claudeReply('r1', 'The tide is in.', at(1), tokens: 9),
            ], read: () => before.toldItem(chat, 'r1'));
            await before.close();
            final read = reading = Completer<void>();
            final made = Completer<ChatWorld>();
            ThreadService? threads;
            // Its services start as `run` starts them, the chats' read held.
            starting = ChatWorld.start(
              builder,
              recordedLines: (chatId) => threads!.chatLinesOf(chatId),
              agentSessions: <T>(action) async {
                await untilDone(read.future, 'the chats to be read');
                return action(builder.build());
              },
              beforeHc: made.complete,
              beforeRows: (_) => threads!.start(),
            );
            final world = await untilDone(made.future, 'its services');
            threads = ThreadService(
              directory: before.directory.path,
              withSession: world.withSession,
              agents: world.agents,
              transcripts: world.transcripts,
              team: world.team,
              list: world.list,
            );
            finds = ChatFinds(
              transcripts: world.transcripts,
              nameOf: threads.nameOf,
              threads: threads,
              list: world.list,
            );
            addTearDown(finds.close);
          });

          test(
            'when "tide" is looked for in it, and then both are read, '
            'then what it said is found.',
            () async {
              final search = toldBy(finds.find(chat.chatId, 'tide'));
              reading.complete();
              await starting;

              final found = foundIn(await search);

              expect(found.map((item) => item.itemId), ['r1']);
            },
          );

          test(
            'when "fixed" is looked for in it, and then both are read, '
            'then its thread is found by its name.',
            () async {
              final search = toldBy(finds.find(chat.chatId, 'fixed'));
              reading.complete();
              await starting;

              final found = foundIn(await search);

              expect(
                found.map((item) => (item.itemId, item.kind)),
                [('thread:${thread.id}', ChatFoundKind.thread)],
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat that said "The tide is in.",',
        () {
          late AgentMoves moves;

          setUp(() async {
            moves = await chatOf(builder, AgentKind.claude, [
              claudeReply('r1', 'The tide is in.', at(1), tokens: 9),
            ]);
            RuddrServices.finds = findsOf(moves);
            addTearDown(() => RuddrServices.finds = null);
          });

          test(
            'when your app looks for "tide" through chat.find, '
            'then it is told the answer that says it, where the word stands, and that all is read.',
            () async {
              final told = await toldBy(
                endpoints.chat.find(asOwner(builder), moves.chat.id!, 'tide'),
              );

              expect(told.last.done, isTrue);
              final item = foundIn(told).single;
              expect(
                (item.itemId, item.kind, item.at, item.text),
                ('r1', ChatFoundKind.agent, at(1), 'The tide is in.'),
              );
              expect(marked(item), ['tide']);
            },
          );
        },
      );

      test(
        'Given no chat of a number, '
        'when words are looked for in it, '
        'then it is refused as not found.',
        () async {
          final moves = await chatOf(builder, AgentKind.claude, const []);

          final told = findsOf(moves).find(moves.chat.id! + 1, 'tide');

          await expectLater(
            told,
            emitsError(
              isA<AgentException>().having(
                (error) => error.kind,
                'kind',
                AgentErrorKind.notFound,
              ),
            ),
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
