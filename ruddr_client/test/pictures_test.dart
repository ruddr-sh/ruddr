import 'package:ruddr_client/pictures.dart';
import 'package:test/test.dart';

/// What a picture is known by (S795): its bytes' key, which its id says, in
/// every chat, page, note and box.
void main() {
  const id = '20261226T150000.000Z-k0b4a9e27c1d35f688a02-pasted-1432.png';
  const before = '20261111T150000.000Z-pasted-1432.png';

  test(
    'Given the bytes "gauge", '
    'when they\'re asked for their key, '
    'then it\'s the first 20 digits of their SHA-256.',
    () {
      final key = pictureKey('gauge'.codeUnits);

      expect(key, 'a90fd9a9a1e66597ae12');
    },
  );

  test(
    'Given a picture\'s id, '
    'when it\'s read, '
    'then it says its key and the name you pasted it by.',
    () {
      expect(
        (pictureKeyOf(id), pictureNameOf(id)),
        ('0b4a9e27c1d35f688a02', 'pasted-1432.png'),
      );
    },
  );

  test(
    'Given the id of a picture kept before S795, '
    'when it\'s read, '
    'then it says its name, and no key.',
    () {
      expect(
        (pictureKeyOf(before), pictureNameOf(before)),
        (null, 'pasted-1432.png'),
      );
    },
  );

  test(
    'Given a refusal for a picture the server keeps no more, '
    'when the app reads it, '
    'then it names that picture.',
    () {
      expect(pictureGoneIn(pictureGone(id)), id);
    },
  );

  test(
    'Given a refusal for a chat that\'s gone, '
    'when the app reads it, '
    'then it names no picture.',
    () {
      expect(pictureGoneIn('no chat 17'), isNull);
    },
  );
}
