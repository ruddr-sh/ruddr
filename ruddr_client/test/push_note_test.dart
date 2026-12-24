import 'dart:convert';

import 'package:ruddr_client/push_note.dart';
import 'package:test/test.dart';

/// The sealed note a push carries through the relay (L402; SPEC §24): the
/// server seals a push's fields to its phone's public key, and only that
/// phone's pair opens them.
void main() {
  group('Given a phone\'s note key pair,', () {
    late NoteKeyPair phone;

    setUpAll(() {
      phone = NoteKeyPair.generate();
    });

    test(
      'when a decision\'s note is sealed to its public key and opened with it, '
      'then it opens to the same fields.',
      () {
        const fields = {'type': 'decision', 'chatId': '12', 'decisionId': '7'};

        final opened = PushNote.open(
          PushNote.seal(fields, phone.publicKey),
          phone,
        );

        expect(opened, fields);
      },
    );

    test(
      'when a finished turn\'s note is sealed to its key and opened with it, '
      'then it opens to the same fields.',
      () {
        const fields = {'type': 'finished', 'chatId': '12'};

        final opened = PushNote.open(
          PushNote.seal(fields, phone.publicKey),
          phone,
        );

        expect(opened, fields);
      },
    );

    test(
      'when an Allow?\'s note is sealed to its public key and opened with it, '
      'then it opens to the same fields.',
      () {
        const fields = {
          'type': 'approval',
          'chatId': '12',
          'approvalId': 'ask-1765612800-3',
        };

        final opened = PushNote.open(
          PushNote.seal(fields, phone.publicKey),
          phone,
        );

        expect(opened, fields);
      },
    );

    test(
      'when a stop\'s note is sealed to its public key and opened with it, '
      'then it opens to the same fields.',
      () {
        const fields = {'type': 'stopped', 'chatId': '12'};

        final opened = PushNote.open(
          PushNote.seal(fields, phone.publicKey),
          phone,
        );

        expect(opened, fields);
      },
    );

    test(
      'when a reply\'s note is sealed to its public key and opened with it, '
      'then it opens to the same fields.',
      () {
        const fields = {'type': 'reply', 'chatId': '12', 'decisionId': '7'};

        final opened = PushNote.open(
          PushNote.seal(fields, phone.publicKey),
          phone,
        );

        expect(opened, fields);
      },
    );

    test(
      'when a review\'s note is sealed to its public key and opened with it, '
      'then it opens to the same fields.',
      () {
        const fields = {'type': 'review', 'chatId': '12'};

        final opened = PushNote.open(
          PushNote.seal(fields, phone.publicKey),
          phone,
        );

        expect(opened, fields);
      },
    );

    test(
      'when GitHub\'s note is sealed to its public key and opened with it, '
      'then it opens to the same fields.',
      () {
        const fields = {'type': 'github', 'chatId': '12'};

        final opened = PushNote.open(
          PushNote.seal(fields, phone.publicKey),
          phone,
        );

        expect(opened, fields);
      },
    );

    test(
      'when a decision\'s gone is sealed to its key and opened with it, '
      'then it opens to the same fields.',
      () {
        const fields = {
          'type': 'decision',
          'chatId': '12',
          'decisionId': '7',
          'gone': '1',
        };

        final opened = PushNote.open(
          PushNote.seal(fields, phone.publicKey),
          phone,
        );

        expect(opened, fields);
      },
    );

    test(
      'when the same fields are sealed to its public key twice, '
      'then the two notes differ.',
      () {
        const fields = {'type': 'finished', 'chatId': '12'};

        final first = PushNote.seal(fields, phone.publicKey);
        final second = PushNote.seal(fields, phone.publicKey);

        expect(first, isNot(second));
      },
    );

    test(
      'when a note sealed to another phone\'s key is opened with it, '
      'then it opens to nothing.',
      () {
        final other = NoteKeyPair.generate();
        final note = PushNote.seal(const {
          'type': 'finished',
          'chatId': '12',
        }, other.publicKey);

        final opened = PushNote.open(note, phone);

        expect(opened, isNull);
      },
    );

    test(
      'when a note sealed to it is opened with its last byte changed, '
      'then it opens to nothing.',
      () {
        final note = PushNote.seal(const {
          'type': 'finished',
          'chatId': '12',
        }, phone.publicKey);
        final bytes = base64Url.decode(base64Url.normalize(note));
        bytes[bytes.length - 1] ^= 0x01;
        final changed = base64Url.encode(bytes).replaceAll('=', '');

        final opened = PushNote.open(changed, phone);

        expect(opened, isNull);
      },
    );

    test(
      'when text that isn\'t a note, "finished:12", is opened with it, '
      'then it opens to nothing.',
      () {
        final opened = PushNote.open('finished:12', phone);

        expect(opened, isNull);
      },
    );

    test(
      "when a finished turn's gone, a decision's note with its words, Observações's, and an Allow?'s are sealed to its key, "
      'then each note is as long as PushNote.lengthOf says of its fields, 124, 207 and 146 characters (S557).',
      () {
        // Sealed, they are 93, 155 and 109 bytes, which three divides with
        // no remainder, two and one, as base64url writes each.
        final notes = [
          {'type': 'finished', 'chatId': '123', 'gone': '1'},
          {
            'type': 'decision',
            'chatId': '12',
            'decisionId': '7',
            'heading': 'Observações · Decision',
            'title': 'Ship it?',
          },
          {'type': 'approval', 'chatId': '12', 'approvalId': 'ask-17656128'},
        ];

        final sealed = [
          for (final fields in notes)
            PushNote.seal(fields, phone.publicKey).length,
        ];
        final said = [for (final fields in notes) PushNote.lengthOf(fields)];

        expect(sealed, [124, 207, 146]);
        expect(said, [124, 207, 146]);
      },
    );

    test(
      'when the pair is kept as text and read back, '
      'then the pair read has its public key.',
      () {
        final kept = NoteKeyPair.fromText(phone.text);

        expect(kept?.publicKey, phone.publicKey);
      },
    );
  });

  test(
    'Given text that isn\'t a kept pair, "not-a-key", '
    'when it is read as one, '
    'then it reads as none.',
    () {
      expect(NoteKeyPair.fromText('not-a-key'), isNull);
    },
  );

  test(
    'Given the largest gone, an Allow?\'s with 6-digit ids and a 40-character approvalId, '
    'when it is sealed, '
    'then it is under 300 characters, against FCM\'s 4,096.',
    () {
      final fields = {
        'type': 'approval',
        'callId': '123456',
        'chatId': '123456',
        'decisionId': '123456',
        'approvalId': 'a' * 40,
        'gone': '1',
      };

      final note = PushNote.seal(fields, NoteKeyPair.generate().publicKey);

      expect(note.length, lessThan(300));
    },
  );
}
