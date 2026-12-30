import 'package:test/test.dart';

import 'support/model_files.dart';

/// The chats' list knows a changed row by the row (S923): two are equal when
/// they hold the same, in every field and in those of all they hold, and a
/// row is sent only when it isn't equal to the one before. Its fields are its
/// file's, so that one added later is held to it too.
void main() {
  group(
    'Given a chat\'s row and each model it holds, down to the last, with every field its file names set,',
    () {
      final models = ModelFiles.heldBy('ChatListRow');

      test(
        'when each is read twice of the same JSON, '
        'then the two are equal, whichever model it is.',
        () {
          final apart = [
            for (final model in models)
              if (ModelFiles.read(model, ModelFiles.jsonOf(model)) !=
                  ModelFiles.read(model, ModelFiles.jsonOf(model)))
                model,
          ];

          expect(models, containsAll(['ChatListRow', 'ChatItem', 'RunsOn']));
          expect(apart, isEmpty);
        },
      );

      test(
        'when one field of one of them holds something else, '
        'then the two aren\'t equal, whichever field it is.',
        () {
          final passedOver = [
            for (final model in models)
              for (final MapEntry(key: field, value: type)
                  in ModelFiles.fieldsOf(model).entries)
                for (final (before, after) in ModelFiles.changesOf(type))
                  if (ModelFiles.read(model, {
                        ...ModelFiles.jsonOf(model),
                        field: before,
                      }) ==
                      ModelFiles.read(model, {
                        ...ModelFiles.jsonOf(model),
                        field: after,
                      }))
                    '$model.$field',
          ];

          expect(passedOver, isEmpty);
        },
      );
    },
  );
}
