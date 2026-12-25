import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart' show backendProvider;
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/state.dart';
import 'package:ruddr_flutter/src/shell/chat_models.dart'
    show chatModelsProvider;
import 'package:ruddr_flutter/src/shell/state_strip.dart'
    show stateBlockProvider;

import '../support/fake_api.dart';
import 'server_backend_test.dart' show backendOver;

// A question on a block of a chat's state, and its answer, come to the
// window while the block's history is open (quiet.md, *Questions on a
// block*). A chat's model holds each block's newest line and no thread
// (S154), so the server tells of either as the block changed, its words as
// they were, and the window reads the block whole again each time it's told
// of it.

/// The block [id] as the server tells it, its one line [line], written at
/// 20:02, with [thread] where it's read whole.
wire.StateBlockView blockOf(
  String id, {
  required String line,
  List<wire.StateEntry> thread = const [],
}) => wire.StateBlockView(
  block: id,
  title: id.toUpperCase(),
  members: [],
  lines: [
    wire.StateLine(
      version: 1,
      text: line,
      at: DateTime.utc(2026, 11, 6, 20, 2),
    ),
  ],
  changedAt: DateTime.utc(2026, 11, 6, 20, 2),
  thread: thread,
  version: 1,
);

/// Your question q1 as the server keeps it, sent under send-1.
final whyRound3 = wire.StateEntry(
  id: 'q1',
  kind: wire.StateEntryKind.question,
  text: 'Why round 3?',
  at: DateTime.utc(2026, 11, 6, 20, 5),
  sendId: 'send-1',
);

/// Its agent's answer to it.
final oneBlocker = wire.StateEntry(
  id: 'q2',
  kind: wire.StateEntryKind.answer,
  question: 'q1',
  text: 'One blocker left.',
  at: DateTime.utc(2026, 11, 6, 20, 6),
);

/// The chats' models' stream listing chat 80 alone.
final chat80Listed = wire.ChatModelEvent(
  kind: wire.ChatModelEventKind.listed,
  chatIds: [80],
);

/// Opens the models' stream with chat 80 alone, its state [blocks].
void openModels(FakeApi api, List<wire.StateBlockView> blocks) {
  api.modelStreams.last
    ..add(chat80Listed)
    ..add(
      wire.ChatModelEvent(
        kind: wire.ChatModelEventKind.model,
        chatId: 80,
        model: wireModelOf(80, turn: wire.ChatTurn(items: [])).copyWith(
          state: wire.ChatState(blocks: blocks, units: []),
        ),
      ),
    );
}

/// Tells that chat 80's [block] changed.
void tellChanged(FakeApi api, wire.StateBlockView block) =>
    api.modelStreams.last.add(
      wire.ChatModelEvent(
        kind: wire.ChatModelEventKind.state,
        chatId: 80,
        stateChange: wire.StateEvent(
          kind: wire.StateEventKind.changed,
          block: block,
        ),
      ),
    );

void main() {
  group(
    "Given S24's history open in a chat's state from the server, with no question on it,",
    () {
      late FakeApi api;
      late ProviderSubscription<AsyncValue<StateBlock>> open;

      /// What S24's thread holds, each entry's words and the id it was sent
      /// with.
      List<(String, String?)> thread() => [
        for (final entry in open.read().value?.thread ?? const <StateEntry>[])
          (entry.text, entry.sendId),
      ];

      setUp(() async {
        api = FakeApi();
        api.wholeBlocks[(80, 's24')] = blockOf('s24', line: 'In review');
        final app = ProviderContainer.test(
          overrides: [backendProvider.overrideWithValue(backendOver(api))],
        );
        app.listen(chatModelsProvider, (_, _) {});
        await pumpEventQueue();
        openModels(api, [
          blockOf('s24', line: 'In review'),
          blockOf('s25', line: 'Up next'),
        ]);
        await pumpEventQueue();
        open = app.listen(
          stateBlockProvider((const ChatId(80), 's24')),
          (_, _) {},
        );
        await pumpEventQueue();
      });

      test(
        'when the server takes your question on it and tells that S24 changed, its words as they were, '
        "then S24's thread holds the question, with the id it was sent with.",
        () async {
          api.wholeBlocks[(80, 's24')] = blockOf(
            's24',
            line: 'In review',
            thread: [whyRound3],
          );
          tellChanged(api, blockOf('s24', line: 'In review'));
          await pumpEventQueue();

          expect(thread(), [('Why round 3?', 'send-1')]);
        },
      );

      test(
        'when the server takes your question and then its answer, telling each time that S24 changed, its words as they were, '
        "then S24's thread holds the question and its answer.",
        () async {
          api.wholeBlocks[(80, 's24')] = blockOf(
            's24',
            line: 'In review',
            thread: [whyRound3],
          );
          tellChanged(api, blockOf('s24', line: 'In review'));
          await pumpEventQueue();

          api.wholeBlocks[(80, 's24')] = blockOf(
            's24',
            line: 'In review',
            thread: [whyRound3, oneBlocker],
          );
          tellChanged(api, blockOf('s24', line: 'In review'));
          await pumpEventQueue();

          expect(thread(), [
            ('Why round 3?', 'send-1'),
            ('One blocker left.', null),
          ]);
        },
      );

      test(
        'when the connection drops, a question is asked on it meanwhile, and the server says that the chat stands as held, '
        "then S24's thread holds the question.",
        () async {
          await api.modelStreams.last.close();
          await pumpEventQueue();
          api.wholeBlocks[(80, 's24')] = blockOf(
            's24',
            line: 'In review',
            thread: [whyRound3],
          );

          api.modelStreams.last
            ..add(chat80Listed)
            ..add(
              wire.ChatModelEvent(
                kind: wire.ChatModelEventKind.held,
                chatId: 80,
                draft: wire.ChatDraft(
                  text: '',
                  at: DateTime.utc(2026, 12, 24),
                  version: 0,
                ),
                answeredThreads: [],
                caughtUp: true,
                follows: [],
                asHeld: [wire.ChatModelPart.state],
              ),
            );
          await pumpEventQueue();

          expect(thread(), [('Why round 3?', 'send-1')]);
        },
      );

      test(
        "when the connection drops, a question is asked on it meanwhile, and the chat's model comes again with its state as held, "
        "then S24's thread holds the question.",
        () async {
          await api.modelStreams.last.close();
          await pumpEventQueue();
          api.wholeBlocks[(80, 's24')] = blockOf(
            's24',
            line: 'In review',
            thread: [whyRound3],
          );

          api.modelStreams.last
            ..add(chat80Listed)
            ..add(
              wire.ChatModelEvent(
                kind: wire.ChatModelEventKind.model,
                chatId: 80,
                model: wireModelOf(80, turn: wire.ChatTurn(items: [])),
                asHeld: [wire.ChatModelPart.state],
              ),
            );
          await pumpEventQueue();

          expect(thread(), [('Why round 3?', 'send-1')]);
        },
      );

      test('when the server tells that S25 changed, its line new, '
          'then S24 is read no more than as its history opened.', () async {
        tellChanged(api, blockOf('s25', line: 'Started'));
        await pumpEventQueue();

        expect(
          [
            for (final call in api.calls)
              if (call.first == 'stateBlock') call,
          ],
          [
            ['stateBlock', 80, 's24'],
          ],
        );
      });
    },
  );
}
