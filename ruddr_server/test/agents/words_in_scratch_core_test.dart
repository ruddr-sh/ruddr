@Tags(['hc'])
library;

import 'dart:convert';

import 'package:ruddr_server/src/agents/words_in.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart' show hcHolds, until;
import 'support/scratch_terminals.dart';

/// Words typed into an agent at work on a real hc core of the test's own
/// (S661). hc takes them as what a terminal answers by itself, so the day it
/// lets less through that way, this says so: it runs on the hc Ruddr is
/// tested with (config/hc.txt).
void main() {
  late ScratchTerminals hc;

  setUpAll(() async {
    hc = await ScratchTerminals.start();
  });

  tearDownAll(() => hc.stop());

  /// "Fix it." as a bracketed paste, which the agents here ask for.
  const pasted = '\x1b[200~Fix it.\x1b[201~';

  /// The bytes of [text], as `od` prints them.
  String hex(String text) => [
    for (final byte in utf8.encode(text))
      byte.toRadixString(16).padLeft(2, '0'),
  ].join(' ');

  /// An agent at work that asks for bracketed paste and reads a paste of
  /// "Fix it.", which its screen shows as bytes, runs [then], reads one byte
  /// more, and shows that one after "next:". Returns its terminal.
  Future<String> agentAtWork({String then = ':'}) async {
    final agent = await hc.run(
      "stty raw -echo; printf '\\033[?2004h\\033]7501;app=codex:state=working\\a'ready; "
      'head -c ${pasted.length} | od -An -v -tx1 -w${pasted.length}; $then; '
      'printf next:; head -c 1 | od -An -v -tx1; exec sleep 600',
      ready: 'ready',
    );
    await hcHolds(
      hc.gateway,
      address: agent,
      shows: (terminal) => terminal.status?.state == 'working',
      what: 'hc to hear it works',
    );
    return agent;
  }

  test(
    'Given an agent at work, '
    'when it\'s typed "Fix it.", '
    'then it reads the words as one paste, then Enter.',
    () async {
      final agent = await agentAtWork();

      await WordsIn(
        hc.gateway,
        asksOn: (_, _) => false,
      ).send(agent, 'Fix it.');
      final screen = await hc.screenShows(agent, RegExp('next: [0-9a-f]{2}'));

      expect(
        screen,
        allOf(contains(hex(pasted)), contains('next: ${hex('\r')}')),
      );
    },
  );

  test(
    'Given an agent at rest that asks for bracketed paste, '
    'when it\'s typed "/goal Fix it.", "/goal " apart, '
    'then it reads "/goal " as one paste, the words as another, then Enter.',
    () async {
      const pastes = '\x1b[200~/goal \x1b[201~$pasted';
      final agent = await hc.run(
        "stty raw -echo; printf '\\033[?2004h\\033]7501;app=codex:state=idle\\a'ready; "
        'head -c ${pastes.length} | od -An -v -tx1 -w${pastes.length}; '
        'printf next:; head -c 1 | od -An -v -tx1; exec sleep 600',
        ready: 'ready',
      );
      await hcHolds(
        hc.gateway,
        address: agent,
        shows: (terminal) => terminal.status?.state == 'idle',
        what: 'hc to hear it rests',
      );

      await WordsIn(
        hc.gateway,
        asksOn: (_, _) => false,
      ).send(agent, '/goal Fix it.', command: '/goal ');
      final screen = await hc.screenShows(agent, RegExp('next: [0-9a-f]{2}'));

      expect(
        screen,
        allOf(contains(hex(pastes)), contains('next: ${hex('\r')}')),
      );
    },
  );

  test(
    'Given an agent at work that asks for a permission as soon as it reads the paste, '
    'when it\'s typed "Fix it.", and "y" answers its permission, '
    'then what it reads next is "y", never the message\'s Enter.',
    () async {
      final agent = await agentAtWork(
        then: r"printf '\033]7501;app=codex:state=blocked:kind=permission\a'",
      );
      var waits = false;

      WordsIn(
        hc.gateway,
        asksOn: (_, _) => false,
      ).send(agent, 'Fix it.', inBox: () async => waits = true).ignore();
      await until(() => waits, what: 'the words to wait in its box');
      await hc.gateway.keys(agent, const ['y']);
      final screen = await hc.screenShows(agent, RegExp('next: [0-9a-f]{2}'));

      expect(screen, contains('next: ${hex('y')}'));
    },
  );
}
