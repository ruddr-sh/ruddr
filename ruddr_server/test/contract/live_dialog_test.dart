import 'dart:convert';

import 'package:ruddr_server/src/agents/agent_programs.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../../tool/live/session.dart' show dialogAnswerOn;
import 'support/kit.dart';

/// A live run answers an agent's own Allow? dialog as the server reads it
/// off its screen (S505): hc tells it blocked as it starts drawing the
/// dialog, so the run reads its screen until the dialog shows the answer,
/// never once at the block, which found Grok 2.0.21's screen undrawn.
void main() {
  final grok = programOf(AgentKind.grok)!;

  /// A screen read that gives [first] until it's been read [times], then
  /// [then]: hc's screen of an agent still drawing its dialog, then drawn
  /// (mechanics only).
  Future<String> Function() drawn(
    String first,
    String then, {
    required int times,
  }) {
    var reads = 0;
    return () async => reads++ < times ? first : then;
  }

  group(
    'Given Grok blocked on its Allow? dialog, its screen read twice as it was before it asked, the prompt and no option on it, then as Grok\'s kit recorded the dialog that asks to run its command,',
    () {
      late Future<String> Function() screen;

      setUp(() {
        screen = drawn(
          '\n  /work                                 0 / 256k\n\n'
          '     ❯ Run `printf probe > notes.txt` with your shell tool, then reply done.\n',
          Kit.named('grok').json('screens/permission.json')['text']! as String,
          times: 2,
        );
      });

      test(
        'when the live run reads the keys that allow it, '
        'then they are the keys Grok\'s kit recorded allowing it, read off the dialog once drawn.',
        () async {
          final answer = await dialogAnswerOn(grok, screen, allow: true);

          expect(
            [answer.keys, answer.words],
            [
              jsonDecode(
                utf8.decode(Kit.named('grok').bytes('keys/permission.json')),
              ),
              null,
            ],
          );
        },
      );
    },
  );

  group(
    'Given Grok blocked on its Allow? dialog, its screen read twice as it was before it asked, the prompt and no option on it, then as Grok\'s kit recorded the dialog you deny,',
    () {
      late Future<String> Function() screen;

      setUp(() {
        screen = drawn(
          '\n  /work                                 0 / 256k\n\n'
          '     ❯ Run `printf probe > denied.txt` with your shell tool, then reply done.\n',
          Kit.named('grok').json('screens/deny.json')['text']! as String,
          times: 2,
        );
      });

      test(
        'when the live run reads the keys that deny it, with the words "Leave that file alone.", '
        'then they are the keys and words Grok\'s kit recorded denying it, read off the dialog once drawn.',
        () async {
          final answer = await dialogAnswerOn(
            grok,
            screen,
            allow: false,
            reason: deniedWith,
          );
          final recorded = Kit.named('grok').json('keys/deny.json');

          expect(
            [answer.keys, answer.words],
            [recorded['keys'], recorded['words']],
          );
        },
      );
    },
  );
}
