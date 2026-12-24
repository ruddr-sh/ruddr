import 'package:ruddr_server/src/antigravity/antigravity_dialog.dart';
import 'package:test/test.dart';

import '../agents/support/agent_boxes.dart';
import '../contract/support/kit.dart';

/// Which numbered list on Antigravity's screen is its dialog's
/// ([AntigravityDialog]): the one that takes its input box's place, never
/// one above the box, in its reply, nor one in it, yours (S661).
void main() {
  test(
    'Given Antigravity\'s recorded dialog asking to run `touch notes.txt`, your message above it between two rules, as its box is, '
    'when its Allow is read off the screen, '
    'then it\'s its option 1, "Yes, run command".',
    () {
      final screen =
          Kit.named('antigravity').json('screens/permission.json')['text']!
              as String;

      expect(const AntigravityDialog().keyOn(screen, allow: true), '1');
    },
  );

  test(
    'Given Antigravity\'s reply listing "1. Yes, keep it" over "2. No, drop it", its input box empty under it, '
    'when its Allow is read off the screen, '
    'then there is none.',
    () {
      final screen =
          '● Two ways:\n  1. Yes, keep it\n  2. No, drop it\n\n'
          '${antigravityScreen('')}';

      expect(const AntigravityDialog().keyOn(screen, allow: true), isNull);
    },
  );
}
