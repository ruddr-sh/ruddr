import 'package:ruddr_server/src/chats/chat_list.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart' show writeIn;
import '../hc/support/waits.dart' show until;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../reviews/support/review_repos.dart';
import '../team/support/team_support.dart';
import 'support/compaction_world.dart' show claudePrompt, claudeReply;
import 'support/model_world.dart';

/// Your message "Plan the parser." and its reply "Planned.", at 09:00.
final planned = [
  claudePrompt('p1', 'Plan the parser.', DateTime.utc(2026, 12, 6, 9)),
  claudeReply(
    'r1',
    'Planned.',
    DateTime.utc(2026, 12, 6, 9, 1),
    tokens: 1000,
  ),
];

/// A thread as the chat's bar names it: its kind, its title, when its
/// answer came, its page or decision, and its note.
typedef Named = (AnsweredThreadKind, String, DateTime, int?, int?, String);

/// Each of [threads] as the chat's bar names it.
List<Named> named(List<AnsweredThread>? threads) => [
  for (final thread in threads ?? const <AnsweredThread>[])
    (
      thread.kind,
      thread.title,
      thread.at.toUtc(),
      thread.pageId,
      thread.decisionId,
      thread.note,
    ),
];

/// What a rail of [list] told of chat [chatId]'s answered threads, as it
/// watches from now: its row's first, then each change of them, each
/// [named] (mechanics only).
Future<List<List<Named>>> railOf(ChatList list, int chatId) async {
  final told = <List<Named>>[];
  final watching = list.watchList().listen((event) {
    for (final row in [...?event.rows, ?event.row]) {
      if (row.chatId != chatId) continue;
      final threads = named(row.answeredThreads);
      if (told.isEmpty || '${told.last}' != '$threads') told.add(threads);
    }
  });
  addTearDown(watching.cancel);
  await until(() => told.isNotEmpty, what: 'chat $chatId\'s row');
  return told;
}

/// What [stream] told of chat [chatId]'s answered threads, in order: its
/// model's, then each change of them, each [named] (mechanics only).
List<List<Named>> toldBy(ModelStream stream, int chatId) => [
  for (final event in stream.events)
    if (event.model case final model? when model.chatId == chatId)
      named(model.answeredThreads)
    else if (event.chatId == chatId &&
        event.kind == ChatModelEventKind.answered)
      named(event.answeredThreads),
];

/// A chat's model and its row carry the threads where its agent answered
/// words of yours, and you haven't read its answer (S356; threads.md, *A
/// reply to your note says where it is*): a note's on its page or its
/// review, and a decision's, the newest answer first, each naming what your
/// note is on. Each goes by the read that takes its dot, and your own words
/// put none there. Each is read as a device reads it: the chats' list a
/// rail follows, and the models' stream.
void main() {
  withServerpod('A chat\'s answered threads', (sessionBuilder, _) {
    /// Opens [topic]/index.html, titled [title], in [repository] as
    /// [chat]'s page on [topic], and returns its row's id (mechanics only).
    Future<int> openPage(
      ModelWorld world,
      Teammate chat,
      String repository,
      String topic, {
      required String title,
    }) async {
      await writeIn(
        repository,
        '$topic/index.html',
        '<title>$title</title><p>$topic</p>',
      );
      await world.world.pages.open(
        chat.token,
        file: '$repository/$topic/index.html',
        topic: topic,
      );
      return (await world.world.pageRowsOf(
        chat,
      )).singleWhere((row) => row.topic == topic).id!;
    }

    /// Opens [topic]/p1 "Which window?" for [chat], waiting on you, and
    /// returns its row's id (mechanics only).
    Future<int> openDecision(
      ModelWorld world,
      Teammate chat,
      String topic,
    ) async {
      await world.world.decisions.open(
        chat.token,
        topic: topic,
        kind: DecisionKind.one,
        waits: true,
        markdown: '# Which window?\n## A. Fixed',
      );
      return (await world.world.rowsOf(
        chat,
      )).singleWhere((row) => row.topic == topic).id!;
    }

    /// Notes [text] on [page]'s rules, as you do (mechanics only).
    Future<void> notePage(ModelWorld world, int page, String text) =>
        world.world.pages.note(
          page,
          version: 1,
          path: '#rules',
          element: 'Rules',
          text: text,
        );

    /// Notes [text] on [decision]'s option A, as you do (mechanics only).
    Future<void> noteDecision(ModelWorld world, int decision, String text) =>
        world.world.decisions.note(
          decision,
          version: 1,
          pin: 'A',
          text: text,
        );

    group(
      'Given a device following the chats\' list and models, and a chat with its page "design", titled "Design page", and its decision shell/p1, '
      'and your note "Fewer?" on design and "Too small" on shell/p1,',
      () {
        late ModelWorld world;
        late Teammate chat;
        late int design;
        late int decision;
        late List<List<Named>> rail;
        late ModelStream stream;
        var now = DateTime.utc(2026, 12, 6, 9, 2);

        setUpAll(() async {
          world = await ModelWorld.start(sessionBuilder, now: () => now);
          final repository = await gitRepository(name: 'app');
          chat = await world.chatWith(
            'app',
            planned,
            last: 'Planned.',
            repository: repository,
          );
          design = await openPage(
            world,
            chat,
            repository,
            'design',
            title: 'Design page',
          );
          decision = await openDecision(world, chat, 'shell');
          await notePage(world, design, 'Fewer?');
          await noteDecision(world, decision, 'Too small');
          rail = await railOf(world.chats.list, chat.chatId);
          stream = world.watch();
          await stream.modelOf(chat.chatId);
        });

        test(
          'when its agent answers design\'s note at 09:03 and shell/p1\'s at 09:04, '
          'then the rail\'s row and the models\' stream each name shell/p1\'s thread, then design\'s note n1\'s, the newest first.',
          () async {
            now = DateTime.utc(2026, 12, 6, 9, 3);
            await world.world.pages.reply(
              chat.token,
              'design/n1',
              'Fewer now.',
            );
            now = DateTime.utc(2026, 12, 6, 9, 4);
            await world.world.decisions.reply(
              chat.token,
              'shell/p1',
              'n1',
              'Made it resizable.',
            );
            await until(
              () =>
                  rail.last.length == 2 &&
                  toldBy(stream, chat.chatId).last.length == 2,
              what: 'both answers told on the rail and the stream',
            );

            final both = [
              (
                AnsweredThreadKind.decision,
                'shell/p1',
                DateTime.utc(2026, 12, 6, 9, 4),
                null,
                decision,
                'n1',
              ),
              (
                AnsweredThreadKind.page,
                'Design page',
                DateTime.utc(2026, 12, 6, 9, 3),
                design,
                null,
                'n1',
              ),
            ];
            expect(
              [rail.last, toldBy(stream, chat.chatId).last],
              [both, both],
            );
          },
        );
      },
    );

    group(
      'Given a chat whose agent answered your note "Fewer?" on its page "design", titled "Design page", at 09:03, '
      'and your note "Too small" on its decision shell/p1 at 09:04, '
      'and both told to a device following the chats\' list and models,',
      () {
        late ModelWorld world;
        late Teammate chat;
        late int design;
        late int decision;
        late List<List<Named>> rail;
        late ModelStream stream;

        setUp(() async {
          var now = DateTime.utc(2026, 12, 6, 9, 2);
          world = await ModelWorld.start(sessionBuilder, now: () => now);
          final repository = await gitRepository(name: 'app');
          chat = await world.chatWith(
            'app',
            planned,
            last: 'Planned.',
            repository: repository,
          );
          design = await openPage(
            world,
            chat,
            repository,
            'design',
            title: 'Design page',
          );
          decision = await openDecision(world, chat, 'shell');
          await notePage(world, design, 'Fewer?');
          await noteDecision(world, decision, 'Too small');
          now = DateTime.utc(2026, 12, 6, 9, 3);
          await world.world.pages.reply(chat.token, 'design/n1', 'Fewer now.');
          now = DateTime.utc(2026, 12, 6, 9, 4);
          await world.world.decisions.reply(
            chat.token,
            'shell/p1',
            'n1',
            'Made it resizable.',
          );
          rail = await railOf(world.chats.list, chat.chatId);
          stream = world.watch();
          await stream.modelOf(chat.chatId);
          await until(
            () =>
                rail.last.length == 2 &&
                toldBy(stream, chat.chatId).last.length == 2,
            what: 'both answers told on the rail and the stream',
          );
        });

        test(
          'when you read design\'s note n1, '
          'then the rail\'s row and the models\' stream each name shell/p1\'s thread alone.',
          () async {
            final (onRail, onStream) = (
              rail.length,
              toldBy(stream, chat.chatId).length,
            );
            await world.world.pages.read(design, 'n1');
            await until(
              () =>
                  rail.length > onRail &&
                  toldBy(stream, chat.chatId).length > onStream,
              what: 'the read told on the rail and the stream',
            );

            final shell = [
              (
                AnsweredThreadKind.decision,
                'shell/p1',
                DateTime.utc(2026, 12, 6, 9, 4),
                null,
                decision,
                'n1',
              ),
            ];
            expect(
              [rail.last, toldBy(stream, chat.chatId).last],
              [shell, shell],
            );
          },
        );

        test(
          'when you see shell/p1, '
          'then the rail\'s row and the models\' stream each name design\'s note n1\'s thread alone.',
          () async {
            final (onRail, onStream) = (
              rail.length,
              toldBy(stream, chat.chatId).length,
            );
            await world.world.decisions.seen(decision);
            await until(
              () =>
                  rail.length > onRail &&
                  toldBy(stream, chat.chatId).length > onStream,
              what: 'the read told on the rail and the stream',
            );

            final page = [
              (
                AnsweredThreadKind.page,
                'Design page',
                DateTime.utc(2026, 12, 6, 9, 3),
                design,
                null,
                'n1',
              ),
            ];
            expect(
              [rail.last, toldBy(stream, chat.chatId).last],
              [page, page],
            );
          },
        );
      },
    );

    group(
      'Given a device following the chats\' list and models, and a chat on the branch "picker", one commit beyond main, '
      'and whose review holds your note "Why a picker?" on lib/picker.dart\'s line 1,',
      () {
        late ModelWorld world;
        late Teammate chat;
        late int review;
        late String note;
        late List<List<Named>> rail;
        late ModelStream stream;
        var now = DateTime.utc(2026, 12, 6, 10);

        setUp(() async {
          now = DateTime.utc(2026, 12, 6, 10);
          world = await ModelWorld.start(sessionBuilder, now: () => now);
          final repository = await gitRepository(name: 'app');
          await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-12-06T09:00:00Z',
            files: {'lib/picker.dart': numberedLines(3)},
          );
          chat = await world.chatWith(
            'app',
            planned,
            last: 'Planned.',
            repository: repository,
          );
          review = (await world.world.reviews.openForChat(chat.chatId)).id!;
          await world.world.reviewViewing(review);
          note = (await world.world.pages.note(
            review,
            version: 0,
            path: 'lib/picker.dart:1',
            element: '',
            text: 'Why a picker?',
          )).id!;
          rail = await railOf(world.chats.list, chat.chatId);
          stream = world.watch();
          await stream.modelOf(chat.chatId);
        });

        test(
          'when its agent answers the note at 10:05, '
          'then the rail\'s row and the models\' stream each name the review\'s thread, titled with its note\'s file and lines.',
          () async {
            now = DateTime.utc(2026, 12, 6, 10, 5);
            await world.world.pages.reply(
              chat.token,
              'review-picker/$note',
              'It holds the choice.',
            );
            await until(
              () =>
                  rail.last.isNotEmpty &&
                  toldBy(stream, chat.chatId).last.isNotEmpty,
              what: 'the answer told on the rail and the stream',
            );

            final answered = [
              (
                AnsweredThreadKind.review,
                'lib/picker.dart:1',
                DateTime.utc(2026, 12, 6, 10, 5),
                review,
                null,
                note,
              ),
            ];
            expect(
              [rail.last, toldBy(stream, chat.chatId).last],
              [answered, answered],
            );
          },
        );

        group(
          'and its agent\'s answer at 10:05, told on the rail and the stream,',
          () {
            setUp(() async {
              now = DateTime.utc(2026, 12, 6, 10, 5);
              await world.world.pages.reply(
                chat.token,
                'review-picker/$note',
                'It holds the choice.',
              );
              await until(
                () =>
                    rail.last.isNotEmpty &&
                    toldBy(stream, chat.chatId).last.isNotEmpty,
                what: 'the answer told on the rail and the stream',
              );
            });

            test(
              'when you read the note, '
              'then the rail\'s row and the models\' stream each name no thread.',
              () async {
                final (onRail, onStream) = (
                  rail.length,
                  toldBy(stream, chat.chatId).length,
                );
                await world.world.pages.read(review, note);
                await until(
                  () =>
                      rail.length > onRail &&
                      toldBy(stream, chat.chatId).length > onStream,
                  what: 'the read told on the rail and the stream',
                );

                expect(
                  [rail.last, toldBy(stream, chat.chatId).last],
                  [isEmpty, isEmpty],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given a device following the chats\' list and models, and a chat with its page "design", titled "Design page", and its decision shell/p1, '
      'and your note "Fewer?" on design and "Too small" on shell/p1, the thread of shell/p1 holding your words alone,',
      () {
        late ModelWorld world;
        late Teammate chat;
        late int design;
        late List<List<Named>> rail;
        late ModelStream stream;
        var now = DateTime.utc(2026, 12, 6, 9, 2);

        setUpAll(() async {
          world = await ModelWorld.start(sessionBuilder, now: () => now);
          final repository = await gitRepository(name: 'app');
          chat = await world.chatWith(
            'app',
            planned,
            last: 'Planned.',
            repository: repository,
          );
          design = await openPage(
            world,
            chat,
            repository,
            'design',
            title: 'Design page',
          );
          final decision = await openDecision(world, chat, 'shell');
          await notePage(world, design, 'Fewer?');
          await noteDecision(world, decision, 'Too small');
          rail = await railOf(world.chats.list, chat.chatId);
          stream = world.watch();
          await stream.modelOf(chat.chatId);
        });

        test(
          'when its agent answers design\'s note at 09:03, '
          'then the rail\'s row and the models\' stream each name design\'s note n1\'s thread alone: your words put none there.',
          () async {
            now = DateTime.utc(2026, 12, 6, 9, 3);
            await world.world.pages.reply(
              chat.token,
              'design/n1',
              'Fewer now.',
            );
            await until(
              () =>
                  rail.last.isNotEmpty &&
                  toldBy(stream, chat.chatId).last.isNotEmpty,
              what: 'the answer told on the rail and the stream',
            );

            final page = [
              (
                AnsweredThreadKind.page,
                'Design page',
                DateTime.utc(2026, 12, 6, 9, 3),
                design,
                null,
                'n1',
              ),
            ];
            expect(
              [rail.last, toldBy(stream, chat.chatId).last],
              [page, page],
            );
          },
        );
      },
    );
    // Each world's services write in the background as they start and as
    // they stop, beside its test's own calls.
  }, rollbackDatabase: RollbackDatabase.disabled);
}
