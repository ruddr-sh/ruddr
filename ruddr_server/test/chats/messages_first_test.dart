import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart' show until, untilDone;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/sessions.dart' show asOwner;
import '../transcripts/support/fixtures.dart' show appendLines;
import 'support/compaction_world.dart' show claudePrompt, claudeReply;
import 'support/held_records.dart';
import 'support/model_world.dart';

/// A chat you open before your device's stream brought it is answered by its
/// messages first (S728; `chat.model`'s messagesFirst), whatever the stream
/// has under way, every other part left to the stream's own copy; and that
/// copy, which can be the older of the two, says by the answer's key when it
/// holds all that the answer does. The chats and their words are made up.
void main() {
  /// Your message "Draw it." at 09:00 and its reply "Drawn." a minute
  /// later.
  final drawn = [
    claudePrompt('p1', 'Draw it.', DateTime.utc(2026, 12, 17, 9)),
    claudeReply(
      'r1',
      'Drawn.',
      DateTime.utc(2026, 12, 17, 9, 1),
      tokens: 1000,
    ),
  ];

  /// The decision shell/p1, asking "Which way?", its options A, the
  /// recommendation, and B.
  const whichWay = '# Which way?\n## A. Left {rec}\n## B. Right';

  /// Every part of a model but its messages.
  final otherParts = {...ChatModelPart.values}..remove(ChatModelPart.unknown);

  /// The words of [items], in their order.
  List<String> wordsOf(Iterable<ChatItem> items) => [
    for (final item in items) ?item.text,
  ];

  /// The ids of [answer]'s messages, which are the server's own.
  List<String> idsOf(ChatModel answer) => [
    for (final item in answer.turn.items) item.id,
  ];

  /// [stream]'s events of chat [chatId].
  List<ChatModelEvent> toldOf(ModelStream stream, int chatId) => [
    for (final event in stream.events)
      if (event.chatId == chatId) event,
  ];

  /// Chat [chatId]'s messages as [stream]'s copy holds them once it says
  /// that it caught up with the answer [key], each by its id; null before.
  Map<String, ChatItem>? copyCaughtUp(
    ModelStream stream,
    int chatId,
    String key,
  ) {
    final told = toldOf(stream, chatId);
    final at = told.indexWhere((event) => event.answerKey == key);
    if (at < 0) return null;
    final copy = <String, ChatItem>{};
    for (final event in told.take(at)) {
      final turn = event.model?.turn ?? event.turn;
      if (turn != null) copy.clear();
      for (final item in [...?turn?.items, ...?event.items]) {
        copy[item.id] = item;
      }
    }
    return copy;
  }

  /// The messages [stream]'s copy of chat [chatId] holds once it says that
  /// it caught up with [answer].
  Future<Map<String, ChatItem>> copyPast(
    ModelStream stream,
    int chatId,
    ChatModel answer,
  ) async {
    await stream.until(
      (_) => copyCaughtUp(stream, chatId, answer.answerKey!) != null,
      what: 'the stream\'s copy caught up with the answer',
    );
    return copyCaughtUp(stream, chatId, answer.answerKey!)!;
  }

  withServerpod('A chat\'s messages first', (sessionBuilder, endpoints) {
    group(
      'Given chat Harbor, whose turn holds the card of its decision shell/p1 "Which way?", its decision\'s reads held, '
      'and the phone\'s stream, which brought its messages,',
      () {
        late HeldRecords held;
        late ModelWorld world;
        late int harbor;
        late ModelStream phone;

        setUpAll(() async {
          held = HeldRecords(({required page, required id}) => !page);
          world = await ModelWorld.start(sessionBuilder, recordPace: held.pace);
          addTearDown(held.open);
          final chat = await world.chatWith('harbor', drawn, last: 'Drawn.');
          harbor = chat.chatId;
          await world.world.decisions.open(
            chat.token,
            topic: 'shell',
            kind: DecisionKind.one,
            waits: true,
            markdown: whichWay,
          );
          phone = world.watch(app: 1, cards: true);
          await phone.until(
            (_) => toldOf(phone, harbor).isNotEmpty,
            what: 'Harbor\'s messages on the stream',
          );
        });

        group('when the phone asks for Harbor, its messages first,', () {
          late ChatModel answer;
          late Map<String, ChatItem> copy;

          setUpAll(() async {
            answer = await untilDone(
              world.models.model(harbor, cards: true, messagesFirstTo: 1),
              'Harbor\'s messages',
            );
            copy = await copyPast(phone, harbor, answer);
          });

          test('then it has them, with the decision\'s read still held.', () {
            expect(
              wordsOf(answer.turn.items),
              containsAll(['Draw it.', 'Drawn.']),
            );
            expect(answer.decisions, isEmpty);
          });

          test('then every other part is on its way.', () {
            expect(answer.follows!.toSet(), otherParts);
          });

          test('then the stream says that its copy holds them all.', () {
            expect(copy.keys, containsAll(idsOf(answer)));
          });

          test('then the stream brings Harbor once.', () {
            expect(
              toldOf(phone, harbor).where((event) => event.model != null),
              hasLength(1),
            );
          });
        });
      },
    );

    group(
      'Given chat Harbor, no stream of the phone\'s open, and the desktop\'s holding it,',
      () {
        late ModelWorld world;
        late int harbor;

        setUpAll(() async {
          world = await ModelWorld.start(sessionBuilder);
          harbor = (await world.chatWith(
            'harbor',
            drawn,
            last: 'Drawn.',
          )).chatId;
          final desktop = world.watch(app: 1);
          await desktop.modelOf(harbor);
        });

        test(
          'when the phone asks for Harbor, its messages first, '
          'then it comes whole, as nothing would bring the rest.',
          () async {
            final answer = await world.models.model(harbor, messagesFirstTo: 2);

            expect(answer.follows, isEmpty);
            expect(answer.answerKey, isNull);
          },
        );
      },
    );

    group(
      'Given chat Harbor, and the phone\'s stream, whose builds of its chats are held,',
      () {
        late Completer<void> builds;
        late ModelWorld world;
        late int harbor;
        late ModelStream phone;

        setUpAll(() async {
          builds = Completer<void>();
          addTearDown(() {
            if (!builds.isCompleted) builds.complete();
          });
          world = await ModelWorld.start(
            sessionBuilder,
            buildPace: () => builds.future,
          );
          harbor = (await world.chatWith(
            'harbor',
            drawn,
            last: 'Drawn.',
          )).chatId;
          phone = world.watch(app: 1);
          await phone.until(
            (events) => events.isNotEmpty,
            what: 'the chats listed',
          );
        });

        group(
          'when the phone asks for Harbor, its messages first, '
          'and the builds go on once it has them,',
          () {
            late ChatModel answer;
            late List<ChatModelEvent> before;
            late Map<String, ChatItem> copy;

            setUpAll(() async {
              answer = await untilDone(
                world.models.model(harbor, messagesFirstTo: 1),
                'Harbor\'s messages',
              );
              await pumpEventQueue();
              before = toldOf(phone, harbor);
              builds.complete();
              copy = await copyPast(phone, harbor, answer);
            });

            test('then they came before the stream had anything of it.', () {
              expect(
                wordsOf(answer.turn.items),
                containsAll(['Draw it.', 'Drawn.']),
              );
              expect(before, isEmpty);
            });

            test('then the stream\'s copy holds them as it says so.', () {
              expect(copy.keys, containsAll(idsOf(answer)));
            });

            test('then the stream brings its messages once.', () {
              expect(
                [
                  for (final event in toldOf(phone, harbor))
                    ?(event.model?.turn ?? event.turn),
                ],
                hasLength(1),
              );
            });
          },
        );
      },
    );

    group(
      'Given chat Harbor, its agent at work, and the phone\'s stream, which brought it before its agent replied "Moored.",',
      () {
        late ModelWorld world;
        late int harbor;
        late ModelStream phone;

        setUpAll(() async {
          world = await ModelWorld.start(sessionBuilder);
          harbor = (await world.chatWith(
            'harbor',
            drawn,
            last: 'Drawn.',
          )).chatId;
          phone = world.watch(app: 1);
          await phone.modelOf(harbor);
          await appendLines(
            (await world.chats.transcripts.transcriptsOf(harbor)).last.path,
            [
              claudeReply(
                'r2',
                'Moored.',
                DateTime.utc(2026, 12, 17, 9, 2),
                tokens: 1000,
              ),
            ],
          );
          await until(
            () => world.chats.list.rowOf(harbor)?.latestMessage == 'Moored.',
            what: 'the row to read "Moored."',
          );
        });

        group('when the phone asks for Harbor, its messages first,', () {
          late ChatModel answer;
          late Map<String, ChatItem> copy;

          setUpAll(() async {
            answer = await world.models.model(harbor, messagesFirstTo: 1);
            copy = await copyPast(phone, harbor, answer);
          });

          test(
            'then it has "Moored.", which the stream\'s copy came without.',
            () {
              expect(wordsOf(answer.turn.items), contains('Moored.'));
              expect(
                wordsOf(
                  toldOf(phone, harbor)
                      .firstWhere((event) => event.model != null)
                      .model!
                      .turn
                      .items,
                ),
                isNot(contains('Moored.')),
              );
            },
          );

          test(
            'then the copy holds "Moored." as it says that it caught up.',
            () {
              expect(wordsOf(copy.values), contains('Moored.'));
            },
          );
        });
      },
    );

    group(
      'Given chat Harbor, its agent ended, and the phone\'s stream, which brought it before its transcript gained "Cast off." from outside Ruddr,',
      () {
        late ModelWorld world;
        late int harbor;
        late ModelStream phone;

        setUpAll(() async {
          world = await ModelWorld.start(sessionBuilder);
          final chat = await world.chatWith('harbor', drawn, last: 'Drawn.');
          harbor = chat.chatId;
          world.chats.terminals.exit(chat.agent.id);
          await until(
            () => !(world.chats.agents.agents[chat.agent.id]?.live ?? false),
            what: 'Harbor\'s agent ended',
          );
          phone = world.watch(app: 1);
          await phone.modelOf(harbor);
          await appendLines(
            (await world.chats.transcripts.transcriptsOf(harbor)).last.path,
            [
              claudeReply(
                'r2',
                'Cast off.',
                DateTime.utc(2026, 12, 17, 9, 2),
                tokens: 1000,
              ),
            ],
          );
        });

        test(
          'when the phone asks for Harbor, its messages first, '
          'then the stream\'s copy holds what the answer does as it says that it caught up.',
          () async {
            final answer = await world.models.model(harbor, messagesFirstTo: 1);
            final copy = await copyPast(phone, harbor, answer);

            expect(copy.keys, containsAll(idsOf(answer)));
          },
        );
      },
    );

    group(
      'Given six made-up chats, and the phone\'s stream of them, the four most recently active ones\' builds running, each held as it reads,',
      () {
        late List<int> ids;
        late ModelWorld world;
        late ModelStream phone;
        late Completer<void> longReadsEnd;

        setUpAll(() async {
          final long = <int>{};
          final reading = <int>{};
          longReadsEnd = Completer<void>();
          addTearDown(() {
            if (!longReadsEnd.isCompleted) longReadsEnd.complete();
          });
          world = await ModelWorld.start(
            sessionBuilder,
            recordedLinesWait: (chatId) async {
              if (!long.contains(chatId)) return;
              reading.add(chatId);
              await untilDone(longReadsEnd.future, 'the long reads to end');
            },
          );
          ids = await chatsOf(world, 6);
          long.addAll(ids.skip(2));
          phone = world.watch(app: 1);
          await until(
            () => reading.length == long.length,
            what: 'the four builds to read',
          );
        });

        group(
          'when the phone asks for the two least recently active ones at once, their messages first, '
          'and the four end once it has both,',
          () {
            late List<ChatModel> answers;
            late List<int> before;
            late List<Map<String, ChatItem>> copies;

            setUpAll(() async {
              answers = await untilDone(
                Future.wait([
                  for (final id in ids.take(2))
                    world.models.model(id, messagesFirstTo: 1),
                ]),
                'both chats\' messages',
              );
              before = [
                for (final event in phone.events) ?event.model?.chatId,
              ];
              longReadsEnd.complete();
              copies = [
                for (final answer in answers)
                  await copyPast(phone, answer.chatId, answer),
              ];
            });

            test('then each is answered, the four still running.', () {
              expect(
                [for (final answer in answers) answer.chatId],
                ids.take(2),
              );
              expect(before.toSet().intersection(ids.toSet()), isEmpty);
            });

            test(
              'then the stream\'s copy of each catches up with its own.',
              () {
                expect(
                  [for (final copy in copies) copy.keys],
                  [
                    for (final answer in answers) containsAll(idsOf(answer)),
                  ],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given chat Harbor, and the phone asking for it, its messages first, as they are read,',
      () {
        late Completer<void> reads;
        late ModelWorld world;
        late int harbor;
        late ModelStream dropped;
        late Future<ChatModel> asked;

        setUpAll(() async {
          reads = Completer<void>();
          addTearDown(() {
            if (!reads.isCompleted) reads.complete();
          });
          var holds = false;
          final reading = Completer<void>();
          world = await ModelWorld.start(
            sessionBuilder,
            recordedLinesWait: (chatId) async {
              if (!holds) return;
              if (!reading.isCompleted) reading.complete();
              await untilDone(reads.future, 'the reads to go on');
            },
          );
          harbor = (await world.chatWith(
            'harbor',
            drawn,
            last: 'Drawn.',
          )).chatId;
          dropped = world.watch(app: 1);
          await dropped.modelOf(harbor);
          holds = true;
          asked = world.models.model(harbor, messagesFirstTo: 1);
          await untilDone(reading.future, 'Harbor\'s messages to be read');
        });

        test(
          'when the phone\'s stream drops, and the read goes on, '
          'then Harbor comes whole, naming nothing on its way.',
          () async {
            await dropped.cancel();
            reads.complete();
            final answer = await untilDone(asked, 'Harbor');

            expect(answer.follows, isEmpty);
            expect(answer.answerKey, isNull);
          },
        );
      },
    );

    group(
      'Given chat Harbor, and the phone\'s stream, which brought it through the server\'s calls,',
      () {
        late int harbor;
        late TestSessionBuilder phone;

        // Each test's own: the test server closes its streams after each.
        setUp(() async {
          final world = await ModelWorld.start(sessionBuilder);
          RuddrServices.chatModels = world.models;
          addTearDown(() => RuddrServices.chatModels = null);
          harbor = (await world.chatWith(
            'harbor',
            drawn,
            last: 'Drawn.',
          )).chatId;
          phone = asOwner(sessionBuilder, app: 2);
          final stream = ModelStream(
            endpoints.chats.watchModels(phone, null),
          );
          await stream.modelOf(harbor);
        });

        test(
          'when the phone asks for Harbor as an app from before does, '
          'then it comes whole.',
          () async {
            final answer = await endpoints.chat.model(phone, harbor);

            expect(answer.follows, isEmpty);
            expect(answer.answerKey, isNull);
          },
        );

        test(
          'when the phone asks for Harbor, its messages first, '
          'then the rest is on its way.',
          () async {
            final answer = await endpoints.chat.model(
              phone,
              harbor,
              messagesFirst: true,
            );

            expect(answer.follows!.toSet(), otherParts);
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
