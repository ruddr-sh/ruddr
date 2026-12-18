import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart' show writeIn;
import '../hc/support/waits.dart' show until;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import '../transcripts/support/fixtures.dart' show appendLines;
import 'support/compaction_world.dart' show claudePrompt, claudeReply;
import 'support/model_world.dart';

/// Your message "Plan the parser." and its reply "Planned.", at 09:00.
final planned = [
  claudePrompt('p1', 'Plan the parser.', DateTime.utc(2026, 11, 20, 9)),
  claudeReply(
    'r1',
    'Planned.',
    DateTime.utc(2026, 11, 20, 9, 1),
    tokens: 1000,
  ),
];

/// A chat's model holds every page its chat holds that its agent hasn't
/// dropped (S166), its card in the turn or above it, kept current by the
/// pages' own changes, so the Pages list draws whole in its first frame;
/// a page that leaves the chat goes once the turn holds no card or line
/// of it, and the turn's own pages read as before (S154).
void main() {
  withServerpod('A chat\'s model\'s pages', (sessionBuilder, _) {
    /// Pages of a chat's history two items long, so that a card opened
    /// before three more messages and their replies stands above its turn.
    TranscriptPager twoItems(TranscriptAdapter adapter) => TranscriptPager(
      adapter: adapter,
      minItems: 2,
      window: 400,
      firstWindow: 400,
    );

    /// Opens [topic]/index.html in [repository] as [chat]'s page on
    /// [topic], and returns its row's id (mechanics only).
    Future<int> openPage(
      ModelWorld world,
      Teammate chat,
      String repository,
      String topic,
    ) async {
      await writeIn(repository, '$topic/index.html', '<p>$topic</p>');
      await world.world.pages.open(
        chat.token,
        file: '$repository/$topic/index.html',
        topic: topic,
      );
      return (await world.world.pageRowsOf(
        chat,
      )).singleWhere((row) => row.topic == topic).id!;
    }

    /// Appends your messages "Step N." and their replies "Done N." to
    /// [chat]'s record, one pair at each of [minutes] past nine, and waits
    /// for its row to read the last reply (mechanics only).
    Future<void> stepsAt(
      ModelWorld world,
      Teammate chat,
      List<({int step, int minute})> minutes,
    ) async {
      final path = (await world.chats.transcripts.transcriptsOf(
        chat.chatId,
      )).last.path;
      await appendLines(path, [
        for (final (:step, :minute) in minutes) ...[
          claudePrompt(
            'p$step',
            'Step $step.',
            DateTime.utc(2026, 11, 20, 9, minute),
          ),
          claudeReply(
            'r$step',
            'Done $step.',
            DateTime.utc(2026, 11, 20, 9, minute + 1),
            tokens: 1000,
          ),
        ],
      ]);
      final last = 'Done ${minutes.last.step}.';
      await until(
        () => world.chats.list.rowOf(chat.chatId)?.latestMessage == last,
        what: 'the row to read "$last"',
      );
    }

    /// The pages [stream] told of chat [chatId] after its model, by topic,
    /// the last told of each.
    Map<String, ChatPageState> toldAfter(ModelStream stream, int chatId) => {
      for (final page in [
        for (final event in stream.after(chatId)) ?event.page,
      ])
        page.page.topic: page,
    };

    group(
      'Given a chat whose pages "design" and "docs" are open and "old" dropped, all above its turn, its pages two items long, and your note "Fewer?" on design, which its agent answered "Fewer now.",',
      () {
        late ModelWorld world;
        late Teammate chat;
        var now = DateTime.utc(2026, 11, 20, 9, 2);

        setUpAll(() async {
          world = await ModelWorld.start(
            sessionBuilder,
            now: () => now,
            pager: twoItems,
          );
          final repository = await gitRepository(name: 'app');
          chat = await world.chatWith(
            'app',
            planned,
            last: 'Planned.',
            repository: repository,
          );
          final design = await openPage(world, chat, repository, 'design');
          await openPage(world, chat, repository, 'docs');
          await openPage(world, chat, repository, 'old');
          now = DateTime.utc(2026, 11, 20, 9, 3);
          await world.world.pages.note(
            design,
            version: 1,
            path: '#rules',
            element: 'Rules',
            text: 'Fewer?',
          );
          await world.world.pages.reply(chat.token, 'design/n1', 'Fewer now.');
          await world.world.pages.drop(chat.token, topic: 'old');
          await stepsAt(world, chat, [
            (step: 2, minute: 10),
            (step: 3, minute: 20),
            (step: 4, minute: 30),
          ]);
        });

        test(
          'when its model is read whole, '
          'then its pages are design and docs, in the order they were opened, and not old.',
          () async {
            final model = await world.models.model(chat.chatId);

            expect(
              [for (final page in model.pages) page.page.topic],
              ['design', 'docs'],
            );
          },
        );

        group('when a device opens the models\' stream,', () {
          late ChatModel model;

          setUpAll(() async {
            model = await world.watch().modelOf(chat.chatId);
          });

          test('then its turn holds no card or line of a page.', () {
            expect(
              model.turn.items.where((item) => item.pageId != null),
              isEmpty,
            );
          });

          test(
            'then its pages are design and docs, each as it was read, and not old (chat-open/p1 A).',
            () {
              expect(
                [for (final page in model.pages) page.page.topic],
                unorderedEquals(['design', 'docs']),
              );
            },
          );

          test(
            'then design\'s thread holds your note and its agent\'s answer, which you haven\'t read.',
            () {
              final design = model.pages.singleWhere(
                (page) => page.page.topic == 'design',
              );
              expect(
                [
                  [for (final entry in design.thread) entry.kind],
                  design.unread,
                ],
                [
                  [PageEntryKind.note, PageEntryKind.reply],
                  ['n1'],
                ],
              );
            },
          );
        });
      },
    );

    group(
      'Given a device\'s stream holding the model of a chat whose page "design" is open above its turn, its pages two items long, and its notes set to go together,',
      () {
        late ModelWorld world;
        late Teammate chat;
        late ModelStream stream;
        late int design;

        setUpAll(() async {
          world = await ModelWorld.start(
            sessionBuilder,
            now: () => DateTime.utc(2026, 11, 20, 9, 2),
            pager: twoItems,
          );
          final repository = await gitRepository(name: 'app');
          chat = await world.chatWith(
            'app',
            planned,
            last: 'Planned.',
            repository: repository,
          );
          design = await openPage(world, chat, repository, 'design');
          await world.world.pages.setNotes(design, PageNotes.together);
          await stepsAt(world, chat, [
            (step: 2, minute: 10),
            (step: 3, minute: 20),
            (step: 4, minute: 30),
          ]);
          stream = world.watch();
          await stream.modelOf(chat.chatId);
        });

        group('when you note "Fewer?" on design\'s #rules,', () {
          late ChatPageState told;

          setUpAll(() async {
            await world.world.pages.note(
              design,
              version: 1,
              path: '#rules',
              element: 'Rules',
              text: 'Fewer?',
            );
            await stream.until(
              (_) =>
                  toldAfter(stream, chat.chatId)['design']?.thread.any(
                    (entry) => entry.kind == PageEntryKind.note,
                  ) ??
                  false,
              what: 'design told with your note',
            );
            told = toldAfter(stream, chat.chatId)['design']!;
          });

          test(
            'then the stream tells design with your note n1 "Fewer?" in its thread, though no line of it is in the turn.',
            () {
              expect(
                [
                  for (final entry in told.thread)
                    if (entry.kind == PageEntryKind.note)
                      [entry.id, entry.text],
                ],
                [
                  ['n1', 'Fewer?'],
                ],
              );
            },
          );
        });
      },
    );

    group(
      'Given a device\'s stream holding the model of a chat whose page "design" is open above its turn, its pages two items long, with your note n1 "Fewer?" on it,',
      () {
        late ModelWorld world;
        late Teammate chat;
        late ModelStream stream;

        setUpAll(() async {
          world = await ModelWorld.start(
            sessionBuilder,
            now: () => DateTime.utc(2026, 11, 20, 9, 2),
            pager: twoItems,
          );
          final repository = await gitRepository(name: 'app');
          chat = await world.chatWith(
            'app',
            planned,
            last: 'Planned.',
            repository: repository,
          );
          final design = await openPage(world, chat, repository, 'design');
          await world.world.pages.note(
            design,
            version: 1,
            path: '#rules',
            element: 'Rules',
            text: 'Fewer?',
          );
          await stepsAt(world, chat, [
            (step: 2, minute: 10),
            (step: 3, minute: 20),
            (step: 4, minute: 30),
          ]);
          stream = world.watch();
          await stream.modelOf(chat.chatId);
        });

        group('when its agent answers "Fewer now." in n1,', () {
          late ChatPageState told;

          setUpAll(() async {
            await world.world.pages.reply(
              chat.token,
              'design/n1',
              'Fewer now.',
            );
            await stream.until(
              (_) =>
                  toldAfter(stream, chat.chatId)['design']?.unread.isNotEmpty ??
                  false,
              what: 'design told with the answer unread',
            );
            told = toldAfter(stream, chat.chatId)['design']!;
          });

          test(
            'then the stream tells design with the answer, n1 unread.',
            () {
              expect(
                [
                  [
                    for (final entry in told.thread)
                      if (entry.kind == PageEntryKind.reply) entry.text,
                  ],
                  told.unread,
                ],
                [
                  ['Fewer now.'],
                  ['n1'],
                ],
              );
            },
          );
        });
      },
    );

    group(
      'Given a device\'s stream holding the model of a chat whose pages "design" and "docs" are open above its turn, its pages two items long,',
      () {
        late ModelWorld world;
        late Teammate chat;
        late ModelStream stream;
        var now = DateTime.utc(2026, 11, 20, 9, 2);

        setUpAll(() async {
          world = await ModelWorld.start(
            sessionBuilder,
            now: () => now,
            pager: twoItems,
          );
          final repository = await gitRepository(name: 'app');
          chat = await world.chatWith(
            'app',
            planned,
            last: 'Planned.',
            repository: repository,
          );
          await openPage(world, chat, repository, 'design');
          await openPage(world, chat, repository, 'docs');
          await stepsAt(world, chat, [
            (step: 2, minute: 10),
            (step: 3, minute: 20),
            (step: 4, minute: 30),
          ]);
          stream = world.watch();
          await stream.modelOf(chat.chatId);
        });

        group(
          'when its agent drops docs, and your messages "Step 5." and "Step 6." and their replies take its turn past the drop\'s line,',
          () {
            late ChatPageState? docsTold;
            late ChatModel after;

            setUpAll(() async {
              now = DateTime.utc(2026, 11, 20, 9, 35);
              await world.world.pages.drop(chat.token, topic: 'docs');
              await stream.until(
                (_) =>
                    toldAfter(stream, chat.chatId)['docs']?.page.droppedAt !=
                    null,
                what: 'docs told dropped',
              );
              docsTold = toldAfter(stream, chat.chatId)['docs'];
              await stepsAt(world, chat, [
                (step: 5, minute: 40),
                (step: 6, minute: 50),
              ]);
              after = await world.watch().modelOf(chat.chatId);
            });

            test('then the stream tells docs, its row dropped.', () {
              expect(docsTold?.page.droppedAt, isNotNull);
            });

            test(
              'then the model a device opens then holds design alone, its turn no line of docs.',
              () {
                expect(
                  [
                    [for (final page in after.pages) page.page.topic],
                    [
                      for (final item in after.turn.items)
                        if (item.pageId != null) item.id,
                    ],
                  ],
                  [
                    ['design'],
                    <String>[],
                  ],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given a chat whose page "design" is open, its page "old" dropped, and its page "notes" taken by another chat of its project, their cards and lines all in its turn,',
      () {
        late ModelWorld world;
        late Teammate chat;

        setUpAll(() async {
          world = await ModelWorld.start(
            sessionBuilder,
            now: () => DateTime.utc(2026, 11, 20, 9, 2),
          );
          final repository = await gitRepository(name: 'app');
          chat = await world.chatWith(
            'app',
            planned,
            last: 'Planned.',
            repository: repository,
          );
          await openPage(world, chat, repository, 'design');
          await openPage(world, chat, repository, 'notes');
          await openPage(world, chat, repository, 'old');
          await world.world.pages.drop(chat.token, topic: 'old');
          final other = await world.world.coordinatorBeside(chat);
          await world.world.pages.open(
            other.token,
            file: '$repository/notes/index.html',
            topic: 'notes',
          );
        });

        group('when a device opens the models\' stream,', () {
          late ChatModel model;

          setUpAll(() async {
            model = await world.watch().modelOf(chat.chatId);
          });

          test(
            'then its pages are the three its turn draws, each as it was read: design, its own, notes, held by the other chat, and old, dropped (chat-open/p1 A).',
            () {
              expect(
                [
                  for (final page in model.pages)
                    [
                      page.page.topic,
                      page.page.chatId == chat.chatId,
                      page.page.droppedAt != null,
                    ],
                ],
                unorderedEquals([
                  ['design', true, false],
                  ['notes', false, false],
                  ['old', true, true],
                ]),
              );
            },
          );
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
