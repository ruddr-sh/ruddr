import 'package:ruddr_server/src/agents/agent_programs.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../contract/support/kit.dart';

/// Grok's Allow? is its own dialog's card (S317; other-agents.md, Grok's
/// column), answered by the keys its program reads off the options its
/// screen shows: Allow its "Yes, proceed", by its number, Reject its "No,
/// reject", and a reject with your words its own box, opened on that
/// option, the words typed into it after.
void main() {
  group(
    'Given Grok\'s recorded dialog asking to run `printf probe > notes.txt`, "2 (●) Yes, proceed" to "4 (○) Never allow: printf",',
    () {
      late String screen;

      setUpAll(() {
        screen =
            Kit.named('grok').json('screens/permission.json')['text']!
                as String;
      });

      test(
        'when you allow its card, '
        'then it is answered by "2", with no words.',
        () {
          final answer = programOf(AgentKind.grok)!.dialogAnswer(
            allow: true,
            screen: screen,
          );

          expect(
            [answer?.keys, answer?.words],
            [
              ['2'],
              null,
            ],
          );
        },
      );

      test(
        'when you reject its card with no words, '
        'then it is answered by "3", with no words.',
        () {
          final answer = programOf(AgentKind.grok)!.dialogAnswer(
            allow: false,
            screen: screen,
          );

          expect(
            [answer?.keys, answer?.words],
            [
              ['3'],
              null,
            ],
          );
        },
      );

      test(
        'when you reject its card with the words "Leave that file alone.", '
        'then its mark moves down to "No, reject", a key and a backspace open its box empty, and your words go in it.',
        () {
          final answer = programOf(AgentKind.grok)!.dialogAnswer(
            allow: false,
            screen: screen,
            reason: 'Leave that file alone.',
          );

          expect(
            [answer?.keys, answer?.words],
            [
              ['down', 'a', 'backspace'],
              'Leave that file alone.',
            ],
          );
        },
      );
    },
  );

  test(
    'Given a Grok screen that shows no option of its dialog, '
    'when you allow its card, '
    'then no key answers it.',
    () {
      expect(
        programOf(AgentKind.grok)!.dialogAnswer(
          allow: true,
          screen: '  ┃\n  ┃  ›  Run `ls` with your shell tool.\n  ┃\n',
        ),
        isNull,
      );
    },
  );

  group('Given Grok blocked on its dialog,', () {
    test(
      'when it reports the words "Allow Edit to /work/notes.md?", as it asks to change a file, '
      'then its card asks for Edit on /work/notes.md.',
      () {
        expect(
          programOf(
            AgentKind.grok,
          )!.dialogAskIn('Allow Edit to /work/notes.md?'),
          (tool: 'Edit', summary: '/work/notes.md'),
        );
      },
    );

    test(
      'when it reports the words "Write requested probe file", its own for a command, '
      'then its card names no tool of them.',
      () {
        expect(
          programOf(AgentKind.grok)!.dialogAskIn('Write requested probe file'),
          isNull,
        );
      },
    );
  });
}
