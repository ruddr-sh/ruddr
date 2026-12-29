import 'dart:async';

import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/agent_panels.dart';
import 'package:ruddr_server/src/agents/server_hc.dart';
import 'package:ruddr_server/src/agents/words_in.dart';
import 'package:test/test.dart';

import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart' show hcHolds, untilDone;
import 'support/fake_terminals.dart';
import 'support/timer_gate.dart';

/// The one way words go into an agent's terminal (S661; WordsIn), against a
/// core of the test's own: what its look sees before the Enter, and what it
/// does on an hc that takes no typist. in_box_test.dart has what your chat
/// shows of it, words_in_scratch_core_test.dart the real hc.
void main() {
  late FakeHcCore core;
  late FakeTerminals terminals;
  late HcGateway gateway;

  setUp(() async {
    core = await FakeHcCore.start();
    addTearDown(core.stop);
    terminals = FakeTerminals(core);
    gateway = ServerGateway.follow(
      core.socketPath,
      backoff: (
        min: const Duration(milliseconds: 10),
        max: const Duration(milliseconds: 40),
      ),
    ).gateway;
    addTearDown(gateway.stop);
    gateway.start();
    await gateway.firstTry;
  });

  /// An agent in [state], as hc reports it, by its terminal.
  Future<String> agentIn(String state) async {
    final agent = await gateway.run(
      argv: ['codex'],
      labels: const {'app': 'ruddr'},
    );
    terminals.status(agent.address, state);
    await hcHolds(
      gateway,
      address: agent.address,
      shows: (terminal) => terminal.status?.state == state,
      what: 'its $state',
    );
    return agent.address;
  }

  /// The server's way in, which knows an agent's dialog on its screen as
  /// [asksOn] does, or none, stopped with its test.
  WordsIn wordsIn({bool Function(String screen)? asksOn}) {
    final words = WordsIn(
      gateway,
      asksOn: (_, screen) => asksOn?.call(screen) ?? false,
    );
    addTearDown(words.close);
    return words;
  }

  /// How many times hc was asked for a terminal's state.
  int looks() => core.calls.where((call) => call.$1 == 'terminal.get').length;

  test(
    'Given an agent at rest, '
    'when it\'s typed "ls", '
    'then hc\'s own send takes it, whatever the agent\'s state, in one call.',
    () async {
      final agent = await agentIn('idle');

      await wordsIn().send(agent, 'ls');

      expect(
        [
          for (final (method, params) in core.calls)
            if (method == 'terminal.send') params,
        ],
        [
          {'terminal': agent, 'text': 'ls'},
        ],
      );
    },
  );

  test(
    'Given an agent at rest whose screen hc hasn\'t shown yet, as it\'s looked at for a panel, '
    'when it\'s typed "ls", '
    'then it\'s refused, and hc is asked to type nothing.',
    () async {
      final agent = await agentIn('idle');
      final words = WordsIn(
        gateway,
        asksOn: (_, _) => false,
        atPanel: (_) async => PanelLook.unseen,
      );
      addTearDown(words.close);

      await expectLater(
        words.send(agent, 'ls'),
        throwsA(same(WordsIn.unseen)),
      );

      expect(
        core.calls.where((call) => call.$1 == 'terminal.send'),
        isEmpty,
      );
    },
  );

  test(
    'Given an agent at rest, '
    'when it\'s typed "/goal Keep it green", "/goal " apart, '
    'then "/goal " goes in as a paste of its own, then the words, then Enter.',
    () async {
      final agent = await agentIn('idle');

      await wordsIn().send(agent, '/goal Keep it green', command: '/goal ');

      expect(terminals.typed, [
        '$agent paste /goal ',
        '$agent paste Keep it green',
        '$agent enter',
      ]);
    },
  );

  test(
    'Given an agent at rest whose "/goal Keep it green" is in its box, its Enter to come, '
    'when it\'s typed "ls", '
    'then "ls" goes in once that Enter did.',
    () async {
      final agent = await agentIn('idle');
      final words = wordsIn();
      final inBox = Completer<void>();
      terminals.onPaste = (_, pasted) {
        if (pasted == 'Keep it green') inBox.complete();
      };
      List<String>? typedBefore;
      terminals.answeringSend = (_, text) {
        if (text == 'ls') typedBefore = [...terminals.typed];
      };
      final goal = words.send(agent, '/goal Keep it green', command: '/goal ');
      await untilDone(inBox.future, 'the goal in its box');

      await words.send(agent, 'ls');
      await goal;

      expect(typedBefore?.last, '$agent enter');
    },
  );

  test(
    'Given an agent at rest that asks for a permission as its look at the "/goal Keep it green" in its box comes, '
    'when it\'s typed that, "/goal " apart, '
    'then its words wait, and no Enter goes.',
    () async {
      final agent = await agentIn('idle');
      terminals.onRead = (terminal) =>
          terminals.status(terminal, 'blocked', kind: 'permission');
      final asked = Completer<void>();

      wordsIn()
          .send(
            agent,
            '/goal Keep it green',
            command: '/goal ',
            inBox: () async => asked.complete(),
          )
          .ignore();
      await untilDone(asked.future, 'the words to wait in its box');

      expect(terminals.typed, [
        '$agent paste /goal ',
        '$agent paste Keep it green',
      ]);
    },
  );

  test(
    'Given an agent at work whose screen shows a dialog once "ls" is in its box, before hc hears of it, '
    'when it\'s typed "ls", and its dialog goes, '
    'then its Enter goes only after that.',
    () async {
      final agent = await agentIn('working');
      terminals.onPaste = (terminal, _) =>
          terminals.screens[terminal] = 'Run it? 1. Yes';
      final asked = Completer<void>();

      final sent = wordsIn(
        asksOn: (screen) => screen.contains('1. Yes'),
      ).send(agent, 'ls', inBox: () async => asked.complete());
      await untilDone(asked.future, 'the words to wait in its box');
      final early = [...terminals.typed];
      terminals.screens[agent] = 'Running…';
      await sent;

      expect(
        [early, terminals.typed],
        [
          ['$agent paste ls'],
          ['$agent paste ls', '$agent enter'],
        ],
      );
    },
  );

  test(
    'Given an agent at work that asks for a permission once "ls" is in its box, which hc says when asked, its event still to come, '
    'when it\'s typed "ls", '
    'then its words wait, and no Enter goes.',
    () async {
      final agent = await agentIn('working');
      terminals.onPaste = (terminal, _) =>
          terminals.records[terminal]!['status'] = {
            'state': 'blocked',
            'kind': 'permission',
          };
      final asked = Completer<void>();

      wordsIn().send(agent, 'ls', inBox: () async => asked.complete()).ignore();
      await untilDone(asked.future, 'the words to wait in its box');

      expect(terminals.typed, ['$agent paste ls']);
    },
  );

  test(
    'Given an agent at work whose first look comes back later than a look may be old, '
    'and which asks for a permission as the next one reads its screen, '
    'when it\'s typed "ls", '
    'then the server looks again, and presses no Enter.',
    () async {
      final agent = await agentIn('working');
      final asked = Completer<void>();
      var reads = 0;
      terminals
        ..answeringRead = (_) {
          if (++reads > 1) return null;
          // Longer than a look may be old, however slow the machine.
          final late = Stopwatch()..start();
          while (late.elapsedMilliseconds <= 20) {}
          return null;
        }
        ..onRead = (terminal) {
          if (reads == 1) {
            terminals.status(terminal, 'blocked', kind: 'permission');
          }
        };

      wordsIn().send(agent, 'ls', inBox: () async => asked.complete()).ignore();
      await untilDone(asked.future, 'the words to wait in its box');

      expect(
        [looks(), terminals.typed],
        [
          2,
          ['$agent paste ls'],
        ],
      );
    },
  );

  test(
    'Given an agent at work that asks for a permission as the server\'s typist attaches, '
    'when it\'s typed "ls", '
    'then it\'s refused as blocked, with no word in its dialog.',
    () async {
      final agent = await agentIn('working');
      terminals.onTypist = (terminal) =>
          terminals.status(terminal, 'blocked', kind: 'permission');

      final sent = wordsIn().send(agent, 'ls');

      await expectLater(
        sent,
        throwsA(
          isA<HcException>().having((error) => error.kind, 'kind', 'blocked'),
        ),
      );
      expect(terminals.typed, isEmpty);
    },
  );

  group(
    'Given an agent at work that asks for a permission once "ls" is in its box,',
    () {
      late String agent;
      late WordsIn words;
      late Future<void> asked;

      setUp(() async {
        agent = await agentIn('working');
        words = wordsIn();
        terminals.onPaste = (terminal, words) {
          if (words == 'ls') {
            terminals.status(terminal, 'blocked', kind: 'permission');
          }
        };
      });

      /// "ls" typed, its Enter waiting once [asked] completes.
      Future<HcSendResult> typesLs() {
        final waits = Completer<void>();
        asked = waits.future;
        return words.send(agent, 'ls', inBox: () async => waits.complete());
      }

      test(
        'when it\'s typed "ls", and "pwd" as that goes in, '
        'then "pwd" is refused, untyped, once "ls" waits.',
        () async {
          typesLs().ignore();
          final behind = words.send(agent, 'pwd');

          await expectLater(behind, throwsA(same(WordsIn.behind)));
          expect(terminals.typed, ['$agent paste ls']);
        },
      );

      test(
        'when it\'s typed "ls", and "pwd" once that waits, '
        'then "pwd" is refused, untyped.',
        () async {
          typesLs().ignore();
          await untilDone(asked, 'the words to wait in its box');
          final behind = words.send(agent, 'pwd');

          await expectLater(behind, throwsA(same(WordsIn.behind)));
          expect(terminals.typed, ['$agent paste ls']);
        },
      );

      test(
        'when it\'s typed "ls", "no" to stay behind it, and the permission is denied, '
        'then "ls" gets its Enter, then "no" goes in.',
        () async {
          final first = typesLs();
          await untilDone(asked, 'the words to wait in its box');
          final reason = words.send(agent, 'no', staysBehind: true);
          terminals.status(agent, 'working');
          await untilDone(Future.wait([first, reason]), 'both to go in');

          expect(terminals.typed, [
            '$agent paste ls',
            '$agent enter',
            '$agent paste no',
            '$agent enter',
          ]);
        },
      );
    },
  );

  test(
    'Given an agent at work whose core refuses the look at its screen, but the next, '
    'when it\'s typed "ls", '
    'then its Enter goes once a look is answered, and "ls" is typed once.',
    () async {
      final agent = await agentIn('working');
      final answers = core.onCall;
      var refused = false;
      core.onCall = (method, params) {
        if (method == 'terminal.read' && !refused) {
          refused = true;
          throw FakeHcError('internal', 'no screen');
        }
        return answers(method, params);
      };
      var waited = false;

      await wordsIn().send(agent, 'ls', inBox: () async => waited = true);

      expect(
        [waited, terminals.typed],
        [
          true,
          ['$agent paste ls', '$agent enter'],
        ],
      );
    },
  );

  test(
    'Given an agent at work whose core drops its connection as "ls" is in its box, '
    'when it\'s typed "ls", '
    'then its call fails as one that may have reached hc, never as one that typed nothing.',
    () async {
      final agent = await agentIn('working');
      final client = core.subscribers.last;
      terminals.onPaste = (_, _) => client.drop();

      final sent = wordsIn().send(agent, 'ls');

      await expectLater(
        sent,
        throwsA(
          isA<HcUnavailableException>().having(
            (error) => error.sent,
            'sent',
            isTrue,
          ),
        ),
      );
    },
  );

  test(
    'Given an agent at work, and an hc that takes no typist, '
    'when it\'s typed "ls", '
    'then hc\'s own send takes it, as before.',
    () async {
      final agent = await agentIn('working');
      terminals.takesTypists = false;

      await wordsIn().send(agent, 'ls');

      expect(
        [
          for (final (method, params) in core.calls)
            if (method == 'terminal.send') params['if'],
        ],
        ['idle', null],
      );
    },
  );

  test(
    'Given an agent at work whose terminal ends as "ls" is in its box, its permission unanswered, hc keeping that terminal, '
    'when it\'s typed "ls", '
    'then its call fails as finished, with no Enter pressed.',
    () async {
      final agent = await agentIn('working');
      terminals.onPaste = (terminal, _) =>
          terminals.status(terminal, 'blocked', kind: 'permission');
      final asked = Completer<void>();
      // A wait for its permission's answer alone would never end.
      final minute = TimerGate(const Duration(minutes: 1));

      final sent = minute.run(
        () => wordsIn().send(
          agent,
          'ls',
          inBox: () async => asked.complete(),
        ),
      );
      final failed = expectLater(
        sent,
        throwsA(
          isA<HcException>().having((error) => error.kind, 'kind', 'finished'),
        ),
      );
      await untilDone(asked.future, 'the words to wait in its box');
      await gateway.kill(agent);
      await failed;

      expect(terminals.typed, ['$agent paste ls']);
    },
  );
}
