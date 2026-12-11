import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart' show until;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show Teammate;
import '../transcripts/support/fixtures.dart' show appendLines;
import 'support/compaction_world.dart' show claudePrompt, claudeReply;
import 'support/model_world.dart';

/// A device's stream tells each chat's model once it's built, whatever
/// another chat's build costs (S347): each chat's steps are its own, its
/// model first, then what came for it as it was built, in the order it
/// came.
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

  withServerpod('Each chat\'s own steps', (sessionBuilder, _) {
    group(
      'Given the chats "ada", "ben" and "cy", the most recently active first, '
      'and ben\'s agent blocked on a question, '
      'and a server whose reads of ben\'s screen wait while a gate is shut,',
      () {
        late ModelWorld world;
        late Teammate ada;
        late Teammate ben;
        late Teammate cy;
        Completer<void>? gate;
        final reached = Completer<void>();

        setUpAll(() async {
          // Long enough that a model's read of a screen waits for the gate.
          world = await ModelWorld.start(
            sessionBuilder,
            screenWait: const Duration(minutes: 1),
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
          world.chats.terminals.answeringRead = (terminal) {
            final shut = gate;
            if (shut == null || shut.isCompleted || terminal != ben.agent.id) {
              return null;
            }
            if (!reached.isCompleted) reached.complete();
            return shut.future;
          };
          world.chats.terminals.status(
            ben.agent.id,
            'blocked',
            kind: 'question',
          );
          // hc's word reaches the server on its own time: ben is blocked
          // once the server holds it so (S427).
          await until(
            () =>
                world.chats.agents.agents[ben.agent.id]?.status?.state ==
                AgentState.blocked,
            what: 'the server to hold ben\'s agent blocked',
          );
        });

        group(
          'when a device opens its stream with the gate shut, '
          'and ada\'s draft is set to "Later." once ada\'s model came, '
          'and ben\'s agent writes "Revised." while ben\'s build waits at the gate, '
          'and the gate opens once cy\'s model and ada\'s draft came and the server read "Revised.", '
          'and ben\'s model and "Revised." come,',
          () {
            late List<ChatModelEvent> whileHeld;
            late List<ChatModelEvent> told;
            late ChatModel model;

            setUpAll(() async {
              gate = Completer();
              final stream = world.watch();
              await reached.future;
              await stream.modelOf(ada.chatId);
              await world.chats.agents.setDraft(ada.chatId, 'Later.');
              final path = (await world.chats.transcripts.transcriptsOf(
                ben.chatId,
              )).last.path;
              await appendLines(path, [
                claudeReply(
                  'r9',
                  'Revised.',
                  DateTime.utc(2026, 12, 6, 9, 9),
                  tokens: 1000,
                ),
              ]);
              await until(
                () =>
                    world.chats.list.rowOf(ben.chatId)?.latestMessage ==
                    'Revised.',
                what: 'the rail to read "Revised."',
              );
              await stream.until(
                (events) =>
                    events.any((event) => event.model?.chatId == cy.chatId) &&
                    events.any(
                      (event) =>
                          event.chatId == ada.chatId &&
                          event.draft?.text == 'Later.',
                    ),
                what: 'cy\'s model and ada\'s draft "Later."',
              );
              whileHeld = [...stream.events];
              gate!.complete();
              model = await stream.modelOf(ben.chatId);
              await stream.until(
                (events) => events.any(
                  (event) =>
                      event.chatId == ben.chatId &&
                      (event.items ?? const <ChatItem>[]).any(
                        (item) => item.text == 'Revised.',
                      ),
                ),
                what: 'ben\'s "Revised."',
              );
              told = [...stream.events];
            });

            test(
              'then the stream told the listed chats ada, ben and cy, in that order.',
              () {
                expect(
                  whileHeld
                      .firstWhere(
                        (event) => event.kind == ChatModelEventKind.listed,
                      )
                      .chatIds,
                  containsAllInOrder([ada.chatId, ben.chatId, cy.chatId]),
                );
              },
            );

            test(
              'then it told ada\'s and cy\'s models while ben\'s build waited.',
              () {
                final three = {ada.chatId, ben.chatId, cy.chatId};

                expect(
                  {
                    for (final event in whileHeld)
                      if (event.model case final model?
                          when three.contains(model.chatId))
                        model.chatId,
                  },
                  {ada.chatId, cy.chatId},
                );
              },
            );

            test(
              'then it told ada\'s draft "Later." after ada\'s model, while ben\'s build waited.',
              () {
                expect(
                  [
                    for (final event in whileHeld)
                      if (event.chatId == ada.chatId &&
                          (event.model != null || event.draft != null))
                        event.kind,
                  ],
                  [ChatModelEventKind.model, ChatModelEventKind.draft],
                );
              },
            );

            test(
              'then it told nothing of ben while ben\'s build waited.',
              () {
                expect([
                  for (final event in whileHeld)
                    if (event.chatId == ben.chatId) event.kind,
                ], isEmpty);
              },
            );

            test(
              'then ben\'s model holds "Plan the parser." and "Planned.", without "Revised.".',
              () {
                expect(
                  [for (final item in model.turn.items) item.text],
                  [
                    'Plan the parser.',
                    'Planned.',
                  ],
                );
              },
            );

            test(
              'then it told ben\'s model first, and "Revised." after it.',
              () {
                expect(
                  [
                    for (final event in told)
                      if (event.chatId == ben.chatId &&
                          (event.model != null ||
                              (event.items ?? const <ChatItem>[]).any(
                                (item) => item.text == 'Revised.',
                              )))
                        event.kind,
                  ],
                  [ChatModelEventKind.model, ChatModelEventKind.items],
                );
              },
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
