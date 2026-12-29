import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/chats/chat_marks.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show Teammate;
import '../transcripts/support/fixtures.dart' show appendLines;
import 'support/holding_app.dart';
import 'support/model_world.dart';
import 'support/question_turns.dart';

/// An app that comes back after its server restarted gets what changed
/// alone (S819): the server's marks are made with a key it keeps with its
/// data, so a mark holds as long as what it marks is the same, whichever
/// start gave it. The chats and their words are made up.
void main() {
  withServerpod(
    'What an app that comes back after a restart is sent',
    (sessionBuilder, _) {
      group(
        'Given a phone gone away holding atlas, whose twenty turns are more than its view, and harbor, its server then stopped,',
        () {
          late ModelWorld before;
          late Teammate atlas;
          late Teammate harbor;
          late String harborsRecord;
          late HoldingApp phone;

          /// The server started again on what the one before left, reading
          /// pages of [items] items.
          Future<ModelWorld> startsAgain({int items = 2}) => ModelWorld.start(
            sessionBuilder,
            after: before,
            pager: pagesOf(items),
            keepsViews: true,
          );

          setUp(() async {
            before = await ModelWorld.start(
              sessionBuilder,
              pager: twoItemPages,
              keepsViews: true,
            );
            atlas = await before.chatWith(
              'atlas',
              turnsOfYours(1, 20),
              last: 'Answer 20.',
            );
            harbor = await before.chatWith(
              'harbor',
              turnsOfYours(1, 1),
              last: 'Answer 1.',
            );
            harborsRecord = (await before.chats.transcripts.transcriptsOf(
              harbor.chatId,
            )).last.path;
            phone = HoldingApp(view: viewOf('phone', height: 90));
            // Its turns kept whole by its first opening, as its second
            // finds them.
            for (var opening = 0; opening < 2; opening++) {
              phone.opens(before);
              await phone.caughtUp();
              await before.chats.transcripts.keptWhole(atlas.chatId);
              await phone.leaves();
            }
            await before.close();
          });

          test(
            'when the server starts again, and it comes back, '
            'then each chat is as it holds it, every part of it, with no model sent.',
            () async {
              final held = phone.everything;
              final again = await startsAgain();

              phone.opens(again);
              await phone.caughtUp();

              expect(
                [
                  for (final chat in [atlas, harbor])
                    [
                      phone.answerFor(chat.chatId).kind,
                      phone.asHeldOf(chat.chatId),
                    ],
                ],
                everyElement([
                  ChatModelEventKind.held,
                  {
                    ChatModelPart.map,
                    ChatModelPart.state,
                    ChatModelPart.threads,
                  },
                ]),
              );
              expect(phone.everything, held);
            },
          );

          test(
            'when harbor\'s agent replies "Answer 2." before the server starts again, and it comes back, '
            'then harbor comes whole, and atlas is as it holds it.',
            () async {
              await appendLines(harborsRecord, turnsOfYours(2, 2));
              final again = await startsAgain();

              phone.opens(again);
              await phone.caughtUp();

              expect(
                [
                  for (final chat in [atlas, harbor])
                    phone.answerFor(chat.chatId).kind,
                  phone.chats[harbor.chatId]!.turn.items.last.text,
                ],
                [
                  ChatModelEventKind.held,
                  ChatModelEventKind.model,
                  'Answer 2.',
                ],
              );
            },
          );

          test(
            'when a build that reads forty items a page starts in its place, and it comes back, '
            'then atlas comes whole, its forty items in it.',
            () async {
              final held = phone.chats[atlas.chatId]!.turn.items.length;
              final again = await startsAgain(items: 40);

              phone.opens(again);
              await phone.caughtUp();

              expect(held, lessThan(40));
              expect(
                [
                  phone.answerFor(atlas.chatId).kind,
                  phone.chats[atlas.chatId]!.turn.items.length,
                ],
                [ChatModelEventKind.model, 40],
              );
            },
          );

          test(
            'when the server starts again, and a desktop comes naming the phone\'s marks, '
            'then every chat comes to it whole.',
            () async {
              final again = await startsAgain();
              final desktop = HoldingApp(view: viewOf('desktop', height: 80));

              desktop.opens(again, naming: phone.markOf);
              await desktop.caughtUp();

              expect(
                [
                  for (final chat in [atlas, harbor])
                    [
                      desktop.answerFor(chat.chatId).kind,
                      desktop.asHeldOf(chat.chatId),
                    ],
                ],
                everyElement([ChatModelEventKind.model, <ChatModelPart>{}]),
              );
            },
          );

          test(
            'when it starts again without its marks\' key, as where a backup is put back, and the phone comes back, '
            'then every chat comes whole.',
            () async {
              await File(
                '${before.world.directory}/${MarkMaker.keyFile}',
              ).delete();
              final again = await startsAgain();

              phone.opens(again);
              await phone.caughtUp();

              expect(
                [
                  for (final chat in [atlas, harbor])
                    [
                      phone.answerFor(chat.chatId).kind,
                      phone.asHeldOf(chat.chatId),
                    ],
                ],
                everyElement([ChatModelEventKind.model, <ChatModelPart>{}]),
              );
            },
          );

          group(
            'and started again, atlas\'s pages older than its newest still being read,',
            () {
              late ModelWorld again;
              late Completer<void> older;

              setUp(() async {
                again = await startsAgain();
                older = Completer<void>();
                addTearDown(() {
                  if (!older.isCompleted) older.complete();
                });
                again.chats.transcripts.olderWait = () => older.future;
              });

              test(
                'when it comes back, '
                'then nothing is said of atlas till they\'re read, and then that it\'s as it holds it.',
                () async {
                  phone.opens(again);
                  await phone.until(
                    () => phone.onWayOf(harbor.chatId)?.isEmpty ?? false,
                    what: 'harbor to be in',
                  );
                  final meanwhile = phone.kindsOf(atlas.chatId);
                  older.complete();
                  await phone.caughtUp();

                  expect(
                    [meanwhile, phone.answerFor(atlas.chatId).kind],
                    [<ChatModelEventKind>[], ChatModelEventKind.held],
                  );
                },
              );

              test(
                'when it comes back, and atlas\'s agent replies "Answer 21." before they\'re read, '
                'then atlas comes whole at once, and holds "Answer 21." once.',
                () async {
                  phone.opens(again);
                  await phone.until(
                    () => phone.onWayOf(harbor.chatId)?.isEmpty ?? false,
                    what: 'harbor to be in',
                  );
                  final meanwhile = phone.kindsOf(atlas.chatId);
                  await goesOn(again, atlas, from: 21, to: 21);
                  List<String?> said() => [
                    for (final item in phone.chats[atlas.chatId]!.turn.items)
                      if (item.text == 'Answer 21.') item.text,
                  ];
                  await phone.until(
                    () => said().isNotEmpty,
                    what: 'atlas to hold "Answer 21."',
                  );

                  expect(
                    [
                      meanwhile,
                      older.isCompleted,
                      phone.answerFor(atlas.chatId).kind,
                      said(),
                    ],
                    [
                      <ChatModelEventKind>[],
                      false,
                      ChatModelEventKind.model,
                      ['Answer 21.'],
                    ],
                  );
                },
              );

              test(
                'when atlas\'s agent replied "Answer 21.", and it comes back, '
                'then atlas comes whole at once, with "Answer 21.".',
                () async {
                  await goesOn(again, atlas, from: 21, to: 21);

                  phone.opens(again);
                  await phone.until(
                    () => phone.kindsOf(atlas.chatId).isNotEmpty,
                    what: 'a word of atlas',
                  );

                  final answer = phone.answerFor(atlas.chatId);
                  expect(
                    [
                      older.isCompleted,
                      answer.kind,
                      answer.model?.turn.items.last.text,
                    ],
                    [false, ChatModelEventKind.model, 'Answer 21.'],
                  );
                },
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
