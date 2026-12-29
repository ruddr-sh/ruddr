import 'package:ruddr_server/src/antigravity/antigravity_dialog.dart';
import 'package:test/test.dart';

import '../agents/support/agent_boxes.dart';
import '../contract/support/kit.dart';

/// Antigravity's input box as hc reads its screen (S752's probe of 1.6.4): what
/// a command it doesn't know leaves in it, and what's no box of its.
void main() {
  test(
    'Given Antigravity\'s screen with nothing in its box, '
    'when its box is read, '
    'then the box is empty.',
    () {
      expect(antigravityBox(antigravityScreen('')), '');
    },
  );

  test(
    'Given Antigravity\'s screen with "/foo" kept in its box, which reads "Unknown command: /foo", '
    'when its box is read, '
    'then the box holds "/foo".',
    () {
      expect(
        antigravityBox(antigravityScreen('Unknown command: /foo')),
        '/foo',
      );
    },
  );

  test(
    'Given Antigravity\'s screen with "/ti" in its box, and the commands it completes to listed under it, '
    'when its box is read, '
    'then the box holds "/ti".',
    () {
      final screen = [
        antigravityScreen('/ti'),
        '> /tide               Says tide.',
        '  /title              Toggle custom terminal window title',
        '',
        '  ↑/↓ Navigate · enter Select · tab Complete',
      ].join('\n');

      expect(antigravityBox(screen), '/ti');
    },
  );

  test(
    'Given Antigravity\'s screen with its context panel under its empty box, "esc Close" the last of its keys, '
    'when its box is read, '
    'then there is none.',
    () {
      expect(antigravityBox(antigravityPanel), isNull);
    },
  );

  test(
    'Given Antigravity\'s screen with its tasks under its empty box, their keys "Keyboard: ↑/↓ Navigate  k Kill Task", '
    'when its box is read, '
    'then there is none.',
    () {
      final screen = [
        antigravityScreen(''),
        'Tasks',
        '  No background tasks.',
        '',
        'Keyboard: ↑/↓ Navigate  k Kill Task',
      ].join('\n');

      expect(antigravityBox(screen), isNull);
    },
  );

  test(
    'Given Antigravity\'s recorded dialog asking to run `touch notes.txt`, your message above it between two rules, as its box is, '
    'when its box is read, '
    'then there is none.',
    () {
      final screen =
          Kit.named('antigravity').json('screens/permission.json')['text']!
              as String;

      expect(antigravityBox(screen), isNull);
    },
  );
}
