import 'dart:io';

import 'package:ruddr_server/src/agents/agent_programs.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/installers.dart';
import 'package:ruddr_server/src/machine/machine_adds.dart';
import 'package:ruddr_server/src/machine/this_machine.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../support/executables.dart';
import 'support/stand_in_installs.dart';

/// The server looks again for the agents' own programs while it runs (S864;
/// startup.md, The first minutes): one you install or remove yourself is
/// found, or found gone, with no restart, and goes the way of one Ruddr adds.
/// Each program here is a stand-in, on a machine of its own whose login shell
/// finds nothing of this one's ([InstallWorld]).
void main() {
  /// Puts a stand-in of [name], an agent's own program, in [folder], as you
  /// install it in a terminal of your own (mechanics only).
  void install(String name, {required String folder}) =>
      writeExecutable('$folder/$name', '#!/bin/sh\nexit 0\n');

  /// What [adds] tells from now on, each program added with where, and each
  /// gone (mechanics only).
  List<String> toldBy(MachineAdds adds) {
    final told = <String>[];
    adds
      ..onAdded = ((tool, path) async => told.add('${tool.name} at $path'))
      ..onGone = ((tool) async => told.add('${tool.name} gone'));
    return told;
  }

  /// The names [adds] says are missing.
  Iterable<String> missingOf(MachineAdds adds) =>
      adds.missing.map((gap) => gap.what);

  group('Given a server that started on a machine with no agent,', () {
    late InstallWorld world;
    late MachineAdds adds;
    late Map<AgentKind, String> commands;
    late List<String> told;

    setUp(() async {
      world = await InstallWorld.make();
      adds = world.adds(await world.machine(), list: await world.list({}));
      commands = adds.byAgent((program, command) => command);
      told = toldBy(adds);
    });

    test(
      'when you install Claude in ~/.local/bin, and it looks again, '
      'then it runs that claude, and what follows an add follows it.',
      () async {
        install('claude', folder: '${world.home}/.local/bin');

        await adds.look();
        await until(() => told.isNotEmpty, what: 'what follows');

        expect(
          (command: commands[AgentKind.claude], told: told.join(', ')),
          (
            command: '${world.home}/.local/bin/claude',
            told: 'claude at ${world.home}/.local/bin/claude',
          ),
        );
      },
    );

    test(
      'when you install Codex in ~/.local/bin, and it looks again, '
      'then it runs that codex, and what follows an add follows it.',
      () async {
        install('codex', folder: '${world.home}/.local/bin');

        await adds.look();
        await until(() => told.isNotEmpty, what: 'what follows');

        expect(
          (command: commands[AgentKind.codex], told: told.join(', ')),
          (
            command: '${world.home}/.local/bin/codex',
            told: 'codex at ${world.home}/.local/bin/codex',
          ),
        );
      },
    );

    test('when you install Antigravity in ~/.local/bin, and it looks again, '
        'then it runs that agy, and what follows an add follows it.', () async {
      install('agy', folder: '${world.home}/.local/bin');

      await adds.look();
      await until(() => told.isNotEmpty, what: 'what follows');

      expect(
        (command: commands[AgentKind.antigravity], told: told.join(', ')),
        (
          command: '${world.home}/.local/bin/agy',
          told: 'agy at ${world.home}/.local/bin/agy',
        ),
      );
    });

    test(
      'when you install Grok in ~/.grok/bin, which its installer puts on PATH in ~/.profile, and it looks again, '
      'then it runs that grok, and what follows an add follows it.',
      () async {
        install('grok', folder: '${world.home}/.grok/bin');
        await File(
          '${world.home}/.profile',
        ).writeAsString('PATH="\$HOME/.grok/bin:\$PATH"\n');

        await adds.look();
        await until(() => told.isNotEmpty, what: 'what follows');

        expect(
          (command: commands[AgentKind.grok], told: told.join(', ')),
          (
            command: '${world.home}/.grok/bin/grok',
            told: 'grok at ${world.home}/.grok/bin/grok',
          ),
        );
      },
    );

    test(
      'when your login shell can start no more, you install Claude in ~/.local/bin, and it looks again, '
      'then it finds that claude, with no program started.',
      () async {
        await File(world.shell).delete();
        install('claude', folder: '${world.home}/.local/bin');

        await adds.look();

        expect(
          commands[AgentKind.claude],
          '${world.home}/.local/bin/claude',
        );
      },
    );

    test(
      'when a file that your profile reads puts ~/tools on PATH, you install Codex there, and it looks before its read of the versions, '
      'then it finds that codex.',
      () async {
        await File(
          '${world.home}/.profile',
        ).writeAsString('[ -r "\$HOME/paths" ] && . "\$HOME/paths"\n');
        await adds.look();
        await File(
          '${world.home}/paths',
        ).writeAsString('PATH="\$HOME/tools:\$PATH"\n');
        install('codex', folder: '${world.home}/tools');

        await adds.look(anew: true);

        expect(commands[AgentKind.codex], '${world.home}/tools/codex');
      },
    );

    test('when it looks again with nothing installed since, '
        'then nothing is told.', () async {
      var changes = 0;
      adds.onChange = () => changes++;

      await adds.look();

      expect((changes: changes, told: told.length), (changes: 0, told: 0));
    });
  });

  test('Given a server that started in WSL with no agent, '
      'when you install Claude in ~/.local/bin, and it looks again, '
      'then missing names claude no more.', () async {
    final world = await InstallWorld.make();
    await world.inWsl();
    final adds = world.adds(
      await world.machine(),
      list: await world.list({}),
    );
    install('claude', folder: '${world.home}/.local/bin');

    await adds.look();

    expect(missingOf(adds), isNot(contains('claude')));
  });

  test("Given a server that started on a Mac with no agent, "
      "when you install Codex in Homebrew's folder, and it looks again, "
      'then missing names codex no more.', () async {
    final world = await InstallWorld.make();
    final adds = world.adds(
      await world.machine(os: MachineOs.macOS),
      list: await world.list({}),
    );
    install('codex', folder: '${world.system}/opt/homebrew/bin');

    await adds.look();

    expect(missingOf(adds), isNot(contains('codex')));
  });

  group(
    'Given a server that started on a machine with Claude, Codex, Antigravity and Grok in ~/.local/bin,',
    () {
      late InstallWorld world;
      late MachineAdds adds;
      late Map<AgentKind, String> commands;
      late List<String> told;

      setUp(() async {
        world = await InstallWorld.make();
        final folder = '${world.home}/.local/bin';
        install('claude', folder: folder);
        install('codex', folder: folder);
        install('agy', folder: folder);
        install('grok', folder: folder);
        adds = world.adds(await world.machine(), list: await world.list({}));
        commands = adds.byAgent((program, command) => command);
        told = toldBy(adds);
      });

      /// What it says of the program [name] of [kind] now (mechanics only).
      ({bool here, bool missing, String told}) says(
        String name,
        AgentKind kind,
      ) => (
        here: commands.containsKey(kind),
        missing: missingOf(adds).contains(name),
        told: told.join(', '),
      );

      test('when you remove Claude, and it looks again, '
          'then claude is missing, and its going is followed.', () async {
        await File('${world.home}/.local/bin/claude').delete();

        await adds.look();
        await until(() => told.isNotEmpty, what: 'what follows');

        expect(
          says('claude', AgentKind.claude),
          (here: false, missing: true, told: 'claude gone'),
        );
      });

      test('when you remove Codex, and it looks again, '
          'then codex is missing, and its going is followed.', () async {
        await File('${world.home}/.local/bin/codex').delete();

        await adds.look();
        await until(() => told.isNotEmpty, what: 'what follows');

        expect(
          says('codex', AgentKind.codex),
          (here: false, missing: true, told: 'codex gone'),
        );
      });

      test('when you remove Antigravity, and it looks again, '
          'then agy is missing, and its going is followed.', () async {
        await File('${world.home}/.local/bin/agy').delete();

        await adds.look();
        await until(() => told.isNotEmpty, what: 'what follows');

        expect(
          says('agy', AgentKind.antigravity),
          (here: false, missing: true, told: 'agy gone'),
        );
      });

      test('when you remove Grok, and it looks again, '
          'then grok is missing, and its going is followed.', () async {
        await File('${world.home}/.local/bin/grok').delete();

        await adds.look();
        await until(() => told.isNotEmpty, what: 'what follows');

        expect(
          says('grok', AgentKind.grok),
          (here: false, missing: true, told: 'grok gone'),
        );
      });

      test(
        'when you remove Codex, it looks again, and you install it once more, '
        'then its next look finds it, and what follows an add follows it.',
        () async {
          final codex = '${world.home}/.local/bin/codex';
          await File(codex).delete();
          await adds.look();
          install('codex', folder: '${world.home}/.local/bin');

          await adds.look();
          await until(() => told.length == 2, what: 'what follows both');

          expect(
            says('codex', AgentKind.codex),
            (here: true, missing: false, told: 'codex gone, codex at $codex'),
          );
        },
      );
    },
  );

  test(
    'Given a server whose looks look once more a moment after they find a program gone, on a machine with Codex, '
    'when it looks as an update has taken codex away, and the update puts it back, '
    'then it finds codex again by itself.',
    () async {
      final world = await InstallWorld.make();
      final folder = '${world.home}/.local/bin';
      install('codex', folder: folder);
      final adds = MachineAdds(
        machine: await world.machine(),
        installers: Installers(await world.list({})),
        environment: world.environment,
        root: world.system,
        lookAfter: const Duration(milliseconds: 100),
      );
      addTearDown(adds.close);
      await File('$folder/codex').delete();
      await adds.look();
      final during = missingOf(adds).contains('codex');

      install('codex', folder: folder);
      await until(
        () => !missingOf(adds).contains('codex'),
        what: 'codex found again',
      );

      expect(
        (during: during, after: adds[Tool.named('codex')]),
        (
          during: true,
          after: '$folder/codex',
        ),
      );
    },
  );

  test(
    "Given a machine with no Codex, whose list names a stand-in of Codex's installer that failed as Ruddr ran it, "
    'when you install Codex yourself, and the server looks again, '
    'then the add that failed stands no more.',
    () async {
      final world = await InstallWorld.make();
      final adds = world.adds(
        await world.machine(),
        list: await world.list({
          'codex': world.installer(
            'codex.sh',
            'echo "no network" >&2\nexit 1\n',
          ),
        }),
      );
      await adds.add('codex');
      await until(() => adds.adding?.failed != null, what: 'its failure');
      install('codex', folder: '${world.home}/.local/bin');

      await adds.look();

      expect(
        (adding: adds.adding, here: adds[Tool.named('codex')] != null),
        (adding: null, here: true),
      );
    },
  );

  test(
    'Given a server that started on a machine with no agent, and your profile, changed since, waiting for a key, '
    'when you install Claude in ~/.local/bin, and it looks again, '
    'then it lets your login shell go, and finds that claude.',
    () async {
      final world = await InstallWorld.make();
      final adds = MachineAdds(
        machine: await world.machine(),
        installers: Installers(await world.list({})),
        environment: world.environment,
        root: world.system,
        lookWait: const Duration(milliseconds: 300),
      );
      addTearDown(adds.close);
      await File('${world.home}/.profile').writeAsString('sleep 600\n');
      install('claude', folder: '${world.home}/.local/bin');

      await adds.look();

      expect(
        adds[Tool.named('claude')],
        '${world.home}/.local/bin/claude',
      );
    },
  );

  group(
    "Given a machine whose login shell's PATH couldn't be read, and no Codex found on it,",
    () {
      late InstallWorld world;
      late MachineAdds adds;

      setUp(() async {
        world = await InstallWorld.make();
        final shell = await File(world.shell).readAsString();
        writeExecutable(world.shell, '#!/bin/sh\nexit 1\n');
        adds = world.adds(await world.machine(), list: await world.list({}));
        await File(world.shell).writeAsString(shell);
      });

      test(
        'when your login shell fails still, and a chat on Codex asks whether it is gone, '
        "then it isn't said gone, as that PATH may hold it.",
        () async {
          writeExecutable(world.shell, '#!/bin/sh\nexit 1\n');

          final gone = await adds.gone(programOf(AgentKind.codex)!);

          expect(gone, isFalse);
        },
      );

      test(
        'when your login shell answers again, and a chat on Codex asks whether it is gone, '
        'then it is.',
        () async {
          final gone = await adds.gone(programOf(AgentKind.codex)!);

          expect(gone, isTrue);
        },
      );
    },
  );
}
