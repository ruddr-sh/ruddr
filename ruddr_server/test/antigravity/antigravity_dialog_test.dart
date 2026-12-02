import 'package:ruddr_server/src/antigravity/antigravity_program.dart';
import 'package:test/test.dart';

import '../contract/support/kit.dart';

/// Antigravity's Allow? is its own dialog's card (S259; other-agents/p12
/// A), answered by the keys its program reads off the options its screen
/// shows, each by its number.
void main() {
  group(
    'Given Antigravity\'s recorded dialog asking to run `touch notes.txt`, "1. Yes, run command" to "4. No, cancel",',
    () {
      late String screen;

      setUpAll(() {
        screen =
            Kit.named('antigravity').json('screens/permission.json')['text']!
                as String;
      });

      test(
        'when you deny its card with the words "Use a scratch file.", '
        'then it is answered by "4", then your words.',
        () {
          final answer = const AntigravityProgram().dialogAnswer(
            allow: false,
            screen: screen,
            reason: 'Use a scratch file.',
          );

          expect(
            [answer?.keys, answer?.words],
            [
              ['4'],
              'Use a scratch file.',
            ],
          );
        },
      );

      test(
        'when you deny its card with no words, '
        'then it is answered by "4", then an empty line.',
        () {
          final answer = const AntigravityProgram().dialogAnswer(
            allow: false,
            screen: screen,
          );

          expect(
            [answer?.keys, answer?.words],
            [
              ['4'],
              '',
            ],
          );
        },
      );
    },
  );

  test(
    'Given a screen that shows no numbered option, '
    'when you allow its card, '
    'then no key answers it.',
    () {
      expect(
        const AntigravityProgram().dialogAnswer(
          allow: true,
          screen: 'Antigravity CLI 1.5.15\n> Run `ls`\n',
        ),
        isNull,
      );
    },
  );
}
