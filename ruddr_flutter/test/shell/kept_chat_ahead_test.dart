import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/as_told.dart';
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/phone_copy.dart';
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/backend/token_keep.dart';
import 'package:ruddr_flutter/src/model/chat_model.dart' show ModelPart;
import 'package:ruddr_flutter/src/model/page.dart' show PageId;
import 'package:ruddr_flutter/src/shell/chat_models.dart';

import '../backend/pages_test.dart' show shellPageRow;
import '../backend/project_kept_wire_test.dart' show shellPageHeld;
import '../support/fake_api.dart';
import '../support/messages_first.dart';
import '../support/phone_copy.dart' show toldModels;
import 'chat_ahead_test.dart'
    show broughtBy, modelWith, open, readsOf, reply, saidIn;
import 'chat_models_test.dart' show listed, tell;
import 'chats_held_test.dart' show comesBack, marked, modelIn, stands;

// A chat you open on your phone as it was kept there (A619), when others'
// models come ahead of its own: what came to it since is read by itself, as a
// chat that hasn't come yet is (A455), and takes the place of the one kept.

/// A phone's window over [api], which starts on [chats] as the phone kept
/// them.
Future<ProviderContainer> _phoneOver(
  FakeApi api,
  List<wire.ChatModelEvent> chats,
) async {
  final told = AsTold();
  toldModels(chats).forEach(told.heard);
  final folder = Directory.systemTemp.createTempSync('chats');
  addTearDown(() => folder.deleteSync(recursive: true));
  final window = ProviderContainer.test(
    overrides: [
      backendProvider.overrideWithValue(
        ServerBackend(
          api,
          wait: (_) => Duration.zero,
          copy: PhoneCopy(
            folder: folder,
            build: 'build-1',
            keep: MemoryTokens(),
          ),
          kept: KeptCopy(
            told.lists,
            past: () async => const [],
            chats: ({opens}) => Stream.fromIterable(told.chats.values),
          ),
        ),
      ),
    ],
  )..listen(chatModelsProvider, (_, _) {});
  await pumpEventQueue();
  return window;
}

void main() {
  group(
    'Given a phone that kept chat 1 and chat 2, whose agent had said "Drawn." and opened the shell page, chat 2 open on it as kept,',
    () {
      late FakeApi api;
      late ProviderContainer window;

      setUp(() async {
        api = FakeApi();
        window = await _phoneOver(api, [
          marked(
            broughtBy(modelWith(1, [reply('In chat 1.', minute: 1)])),
            'one',
          ),
          marked(
            broughtBy(
              modelWith(2, [reply('Drawn.', minute: 1)]).copyWith(
                pages: [
                  shellPageHeld().copyWith(
                    page: shellPageRow().copyWith(chatId: 2),
                  ),
                ],
              ),
            ),
            'two',
          ),
        ]);
        await open(window, 2);
      });

      test(
        'when the server lists both, chat 1 first, and answers for chat 2 with a new reply, '
        'then the reply stands in its thread with chat 1 still to come.',
        () async {
          api.wholeModels[2] = messagesFirst(
            modelWith(2, [
              reply('Drawn.', minute: 1),
              reply('Captured.', minute: 2),
            ]),
            key: 'first',
          );

          await tell(api, [
            listed([1, 2]),
          ]);

          expect(saidIn(window, 2), ['Drawn.', 'Captured.']);
        },
      );

      test(
        'when chat 2 gets its new reply ahead of an older stream saying that the saved chat stands, which then tells the reply, '
        'then chat 2 holds the new reply and the shell page.',
        () async {
          api.wholeModels[2] = messagesFirst(
            modelWith(2, [
              reply('Drawn.', minute: 1),
              reply('Captured.', minute: 2),
            ]),
            key: 'first',
          );
          await tell(api, [
            listed([1, 2]),
          ]);

          await tell(api, [
            stands(1),
            marked(stands(2), 'two'),
            wire.ChatModelEvent(
              kind: wire.ChatModelEventKind.items,
              chatId: 2,
              items: [reply('Captured.', minute: 2)],
            ),
            caughtUpWith(2, key: 'first'),
          ]);

          expect(
            [saidIn(window, 2), modelIn(window, 2).pages.keys],
            [
              ['Drawn.', 'Captured.'],
              [const PageId(2)],
            ],
          );
        },
      );

      test('when the server lists both, chat 2 first, '
          'then chat 2 is not read by itself.', () async {
        await tell(api, [
          listed([2, 1]),
        ]);

        expect(readsOf(api), isEmpty);
      });

      test(
        'when chat 2 gets its new reply ahead of an older stream saying that the saved chat stands, '
        'then the new reply stays in view until the stream has it.',
        () async {
          api.wholeModels[2] = messagesFirst(
            modelWith(2, [
              reply('Drawn.', minute: 1),
              reply('Captured.', minute: 2),
            ]),
            key: 'first',
          );
          await tell(api, [
            listed([1, 2]),
          ]);
          final before = saidIn(window, 2);

          await tell(api, [stands(1), marked(stands(2), 'two')]);
          final after = saidIn(window, 2);

          expect(
            [before, after],
            [
              ['Drawn.', 'Captured.'],
              ['Drawn.', 'Captured.'],
            ],
          );
        },
      );

      group(
        'when the server lists both, chat 1 first, answers for chat 2 with what was kept, and then says that chat 2 stands,',
        () {
          setUp(() async {
            api.wholeModels[2] = messagesFirst(
              modelWith(2, [reply('Drawn.', minute: 1)]),
              key: 'first',
            );
            await tell(api, [
              listed([1, 2]),
            ]);
            await tell(api, [
              stands(1),
              marked(stands(2), 'two'),
              caughtUpWith(2, key: 'first'),
            ]);
          });

          test('then chat 2 holds the shell page still.', () {
            expect(modelIn(window, 2).pages.keys, [const PageId(2)]);
          });

          test('then nothing of chat 2 is on its way.', () {
            expect(modelIn(window, 2).follows, <ModelPart>{});
          });
        },
      );

      test(
        'when the server lists both, chat 1 first, answers for chat 2, and the connection drops, '
        'then it comes back naming chat 1 alone.',
        () async {
          api.wholeModels[2] = messagesFirst(
            modelWith(2, [reply('Drawn.', minute: 1)]),
            key: 'first',
          );
          await tell(api, [
            listed([1, 2]),
          ]);

          await comesBack(api);

          expect(api.modelsHolds.last, {1: 'one'});
        },
      );
    },
  );
}
