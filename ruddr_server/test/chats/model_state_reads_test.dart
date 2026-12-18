import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart' show untilDone;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../state/support/held_folders.dart';
import '../team/support/team_support.dart' show Teammate;
import 'support/compaction_world.dart' show claudePrompt, claudeReply;
import 'support/model_world.dart';

/// A chat's model reads its state in its own time after a start (S349):
/// never behind a write of the state or another chat's read, and holding
/// the changes told before it and none after, which come after it; and
/// beside the model's other parts, none of them waiting for it (S352),
/// nor its model, which its state follows (chat-open/p1 A).
void main() {
  /// Your message [prompt] at 09:[minute] and its reply [reply] a minute
  /// later.
  List<String> turnOf(String prompt, String reply, int minute) => [
    claudePrompt('p$minute', prompt, DateTime.utc(2026, 12, 6, 9, minute)),
    claudeReply(
      'r$minute',
      reply,
      DateTime.utc(2026, 12, 6, 9, minute + 1),
      tokens: 1000,
    ),
  ];

  withServerpod(
    'A chat\'s state read in its own time',
    (sessionBuilder, _) {
      group(
        'Given the chats "ada", "ben" and "cy", each with its plan at "Planned", '
        'and a write of ada\'s plan "Designed" waiting at its read of its folder once its version is written, '
        'and a server whose reads of ben\'s state wait while a gate is shut, '
        'and whose reads of ada\'s and cy\'s records wait till ben\'s state does,',
        () {
          late ModelWorld world;
          late Teammate ada;
          late Teammate ben;
          late Teammate cy;
          late HeldFolders write;
          late HeldFolders bens;
          late Future<String> writing;
          var holding = false;

          /// [chat]'s state folder.
          String folderOf(Teammate chat) =>
              '${world.world.directory}/state/'
              '${world.chats.agents.chat(chat.chatId)!.projectId}/${chat.chatId}';

          setUpAll(() async {
            world = await ModelWorld.start(
              sessionBuilder,
              recordedLinesWait: (chatId) async {
                if (holding && chatId != ben.chatId) await bens.reached;
              },
            );
            cy = await world.chatWith(
              'cy',
              turnOf('Plan the docs.', 'Drafted.', 0),
              last: 'Drafted.',
            );
            ben = await world.chatWith(
              'ben',
              turnOf('Plan the parser.', 'Planned.', 2),
              last: 'Planned.',
            );
            ada = await world.chatWith(
              'ada',
              turnOf('Plan the tests.', 'Tested.', 4),
              last: 'Tested.',
            );
            for (final chat in [ada, ben, cy]) {
              await world.state.set(
                chat.token,
                'plan',
                title: 'Plan',
                markdown: 'Planned',
              );
            }
            final adas = '${folderOf(ada)}/plan';
            write = HeldFolders(
              (path) => path == adas && File('$adas/v2.md').existsSync(),
            );
            bens = HeldFolders((path) => path.startsWith('${folderOf(ben)}/'));
            writing = write.run(
              () => world.state.set(ada.token, 'plan', markdown: 'Designed'),
            );
            await write.reached;
            holding = true;
          });

          group(
            'when a device opens its stream, '
            'and the write and ben\'s read go on once ada\'s and cy\'s models came, and ben\'s was sent,',
            () {
              late List<ChatModelEvent> whileHeld;
              late List<ChatModelEvent> told;
              late ChatModel adaModel;
              late ChatModel benModel;

              setUpAll(() async {
                final stream = bens.run(world.watch);
                adaModel = await stream.modelOf(ada.chatId);
                await stream.modelOf(cy.chatId);
                await stream.modelSentOf(ben.chatId);
                whileHeld = [...stream.events];
                write.open();
                bens.open();
                await writing;
                benModel = await stream.modelOf(ben.chatId);
                await stream.until(
                  (events) => events.any(
                    (event) =>
                        event.chatId == ada.chatId &&
                        event.stateChange?.block?.lines.firstOrNull?.text ==
                            'Designed',
                  ),
                  what: 'ada\'s plan at "Designed"',
                );
                told = [...stream.events];
              });

              test(
                'then it told ada\'s and cy\'s models whole while the write and ben\'s read waited.',
                () {
                  final three = {ada.chatId, ben.chatId, cy.chatId};

                  expect(
                    {
                      for (final event in whileHeld)
                        if (event.chatId case final chatId?
                            when three.contains(chatId) &&
                                event.follows?.isEmpty == true)
                          chatId,
                      for (final event in whileHeld)
                        if (event.model case final model?
                            when three.contains(model.chatId) &&
                                model.follows!.isEmpty)
                          model.chatId,
                    },
                    {ada.chatId, cy.chatId},
                  );
                },
              );

              test(
                'then ben\'s model came while its read waited, with no state, its state on its way (chat-open/p1 A).',
                () {
                  final model = whileHeld
                      .lastWhere((event) => event.model?.chatId == ben.chatId)
                      .model!;

                  expect(
                    [
                      model.state.blocks,
                      model.follows!.contains(ChatModelPart.state),
                    ],
                    [isEmpty, true],
                  );
                },
              );

              test(
                'then ada\'s model holds its plan at "Planned", without the waiting "Designed".',
                () {
                  expect(
                    [
                      for (final block in adaModel.state.blocks)
                        for (final line in block.lines) line.text,
                    ],
                    ['Planned'],
                  );
                },
              );

              test(
                'then it told ada\'s "Designed" once, after ada\'s model.',
                () {
                  expect(
                    [
                      for (final event in told)
                        if (event.chatId == ada.chatId &&
                            (event.model != null ||
                                event
                                        .stateChange
                                        ?.block
                                        ?.lines
                                        .firstOrNull
                                        ?.text ==
                                    'Designed'))
                          event.kind,
                    ],
                    [ChatModelEventKind.model, ChatModelEventKind.state],
                  );
                },
              );

              test(
                'then ben\'s model holds its plan at "Planned".',
                () {
                  expect(
                    [
                      for (final block in benModel.state.blocks)
                        for (final line in block.lines) line.text,
                    ],
                    ['Planned'],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given the chat "app", its plan at "Planned", '
        'and a server whose reads of app\'s state wait while a gate is shut,',
        () {
          late ModelWorld world;
          late Teammate app;
          late HeldFolders state;

          setUpAll(() async {
            world = await ModelWorld.start(sessionBuilder);
            app = await world.chatWith(
              'app',
              turnOf('Find the parser.', 'Found two.', 0),
              last: 'Found two.',
            );
            await world.state.set(
              app.token,
              'plan',
              title: 'Plan',
              markdown: 'Planned',
            );
            final folder =
                '${world.world.directory}/state/'
                '${world.chats.agents.chat(app.chatId)!.projectId}/${app.chatId}/';
            state = HeldFolders((path) => path.startsWith(folder));
            addTearDown(state.open);
          });

          group(
            'when a device opens its stream, '
            'and app\'s agent opens the thread "Parser is slow" while app\'s state read waits, '
            'and the gate opens once app\'s model came,',
            () {
              late List<ChatModelEvent> whileHeld;
              late ChatModel model;
              late List<ChatModelEvent> after;

              setUpAll(() async {
                final stream = state.run(world.watch);
                await untilDone(state.reached, 'app\'s state read held');
                await world.threads.open(
                  app.token,
                  'Parser is slow',
                  'It takes a minute a file.',
                );
                await stream.modelSentOf(app.chatId);
                whileHeld = [...stream.events];
                state.open();
                model = await stream.modelOf(app.chatId);
                await stream.until(
                  (_) =>
                      model.threads.isNotEmpty ||
                      stream
                          .after(app.chatId)
                          .any(
                            (event) => event.kind == ChatModelEventKind.threads,
                          ),
                  what: 'app\'s thread told in its model or after it',
                );
                after = stream.after(app.chatId);
              });

              test(
                'then app\'s model came while its state read waited, with no state, its state on its way (chat-open/p1 A).',
                () {
                  final model = whileHeld
                      .lastWhere((event) => event.model?.chatId == app.chatId)
                      .model!;

                  expect(
                    [
                      model.state.blocks,
                      model.follows!.contains(ChatModelPart.state),
                    ],
                    [isEmpty, true],
                  );
                },
              );

              test(
                'then app\'s model holds its plan at "Planned" and no thread, its threads read before its state was.',
                () {
                  expect(
                    [
                      [
                        for (final block in model.state.blocks)
                          for (final line in block.lines) line.text,
                      ],
                      [for (final thread in model.threads) thread.topic],
                    ],
                    [
                      ['Planned'],
                      <String>[],
                    ],
                  );
                },
              );

              test(
                'then the stream tells app\'s thread "Parser is slow" after its model.',
                () {
                  expect(
                    [
                      for (final event in after)
                        if (event.kind == ChatModelEventKind.threads)
                          [for (final thread in event.threads!) thread.topic],
                    ],
                    [
                      ['Parser is slow'],
                    ],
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
