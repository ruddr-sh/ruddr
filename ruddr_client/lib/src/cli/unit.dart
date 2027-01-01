import 'dart:io';

import 'arguments.dart';
import 'command.dart';

/// `ruddr unit` (S79): a coordinator's units, their files and their
/// handing on.
final class UnitCommand extends RuddrFamily {
  /// How long a call waits where the server may make a patch's generated
  /// code and its migration again: one of a large package can take four
  /// minutes on a busy machine, and a unit built over others waits for one
  /// each, and for any other's in its repository.
  static const _remakes = Duration(minutes: 30);

  UnitCommand(super.context) {
    action(
      'add',
      const ArgumentShape(
        positional: ['member'],
        options: {
          'review': CliOption.value,
          'after': CliOption.value,
          'over': CliOption.value,
          'after-land': CliOption.value,
          'hold': CliOption.flag,
          'item': CliOption.value,
          'fix': CliOption.flag,
        },
        text: true,
      ),
      (client, token, args) async => client.units.add(
        token,
        args[0],
        args.value('review'),
        args.value('after'),
        args.value('over'),
        args.value('after-land'),
        args.flag('hold'),
        args.value('item'),
        await context.textOf(args),
        fix: args.flag('fix'),
      ),
    );
    action(
      'move',
      ArgumentShape(
        positional: const ['unit'],
        options: const {
          'after': CliOption.value,
          'first': CliOption.flag,
          'to': CliOption.value,
          'out': CliOption.flag,
          'review': CliOption.value,
          'over': CliOption.value,
        },
        validate: (raw, args) => requireArguments(
          [
                args.value('after') != null,
                args.flag('first'),
                args.value('to') != null,
                args.flag('out'),
                args.value('review') != null,
                args.value('over') != null,
              ].where((given) => given).length ==
              1,
        ),
      ),
      (client, token, args) => client.units.move(
        token,
        args[0],
        args.value('after'),
        args.flag('first'),
        args.value('to'),
        out: args.flag('out'),
        review: args.value('review'),
        over: args.value('over'),
      ),
    );
    action(
      'drop',
      ArgumentShape(
        positional: const ['unit'],
        options: const {'to': CliOption.value, 'unbuilt': CliOption.flag},
        // What was left to it is taken over, or never built (S721).
        validate: (raw, args) => requireArguments(
          args.value('to') == null || !args.flag('unbuilt'),
        ),
      ),
      (client, token, args) => client.units.drop(
        token,
        args[0],
        to: args.value('to'),
        unbuilt: args.flag('unbuilt'),
      ),
    );
    action(
      'hold',
      // --until-land before or after the units (S428).
      const ArgumentShape(
        rest: 'unit',
        minimumRest: 1,
        intermixed: true,
        options: {'until-land': CliOption.value},
      ),
      (client, token, args) => client.units.hold(
        token,
        args.tail(0),
        untilLand: args.value('until-land'),
      ),
    );
    action(
      'release',
      // --flag and --decision before or after the units; a parked one's
      // ruling, if any (L205).
      const ArgumentShape(
        rest: 'unit',
        minimumRest: 1,
        intermixed: true,
        options: {'flag': CliOption.flag, 'decision': CliOption.value},
        text: true,
      ),
      (client, token, args) async => client.units.release(
        token,
        args.tail(0),
        args.flag('flag'),
        ruling: await context.textIfAnyOf(args),
        decision: args.value('decision'),
      ),
    );
    action(
      'answer',
      const ArgumentShape(positional: ['unit'], text: true),
      (client, token, args) async =>
          client.units.answer(token, args[0], await context.textOf(args)),
    );
    action(
      'show',
      const ArgumentShape(
        positional: ['unit'],
        options: {'notes': CliOption.flag},
      ),
      (client, token, args) => client.units.show(
        token,
        args[0],
        notes: args.flag('notes'),
      ),
    );
    action(
      'next',
      const ArgumentShape(),
      (client, token, args) => client.units.next(token),
      // A review's worktree is made and its patches applied first, and what
      // a generator writes of them made again.
      timeout: (_) => _remakes,
    );
    action(
      'done',
      ArgumentShape(
        positional: const ['unit'],
        options: const {'patch': CliOption.value, 'report': CliOption.value},
        text: true,
        // Its patch, its report (S794), or both.
        validate: (raw, args) => requireArguments(
          args.value('patch') != null || args.value('report') != null,
        ),
      ),
      (client, token, args) async => client.units.done(
        token,
        args[0],
        _fileOf(args.value('patch')),
        await context.textOf(args),
        report: _fileOf(args.value('report')),
      ),
      // Its patch is tried on the coordinator's HEAD first, where what a
      // generator writes of it may be made again.
      timeout: (_) => _remakes,
    );
    action(
      'try',
      ArgumentShape(
        rest: 'path',
        intermixed: true,
        options: const {'drop': CliOption.value, 'first': CliOption.value},
        // Tests to run, a try to take back (L595) or to move, or none of
        // them, which lists a team's (S722).
        validate: (raw, args) => requireArguments(
          [
                args.tail(0).isNotEmpty,
                args.value('drop') != null,
                args.value('first') != null,
              ].where((given) => given).length <=
              1,
        ),
      ),
      (client, token, args) => switch ((
        args.value('drop'),
        args.value('first'),
      )) {
        (final number?, _) => client.units.dropTry(token, number),
        (_, final number?) => client.units.moveTry(token, number),
        _ when args.tail(0).isEmpty => client.units.listTries(token),
        _ => client.units.tryTests(
          token,
          // Each path as the caller names it, from its own folder.
          Directory.current.path,
          args.tail(0),
        ),
      },
      // Its change is checked and pushed first; its run goes on without it.
      timeout: (_) => const Duration(minutes: 2),
    );
    action(
      'ask',
      const ArgumentShape(
        positional: ['unit'],
        options: {'block': CliOption.flag},
        text: true,
      ),
      (client, token, args) async => client.units.ask(
        token,
        args[0],
        args.flag('block'),
        await context.textOf(args),
      ),
    );
    action(
      'findings',
      const ArgumentShape(
        positional: ['unit'],
        options: {'repeats': CliOption.flag},
        text: true,
      ),
      (client, token, args) async => client.units.findings(
        token,
        args[0],
        args.flag('repeats'),
        await context.textOf(args),
      ),
    );
    action(
      'pass',
      // Its nits and flags, if any (S310): none from a terminal; and its
      // reviewer's tests patch, if any (S513). Or, with --in and --read, the
      // units that go in with others, read by mail (S1031).
      ArgumentShape(
        rest: 'unit',
        minimumRest: 1,
        intermixed: true,
        options: const {
          'tests': CliOption.value,
          'in': CliOption.value,
          'read': CliOption.value,
        },
        text: true,
        validate: (raw, args) => requireArguments(
          args.value('in') == null
              ? args.tail(0).length == 1 && args.value('read') == null
              : args.value('read') != null && args.value('tests') == null,
        ),
      ),
      (client, token, args) async => switch ((
        args.value('in'),
        args.value('read'),
      )) {
        (final goesInWith?, final reader?) => client.units.passIn(
          token,
          args.tail(0),
          goesInWith,
          reader,
          note: await context.textIfAnyOf(args),
        ),
        _ => client.units.pass(
          token,
          args[0],
          note: await context.textIfAnyOf(args),
          tests: _fileOf(args.value('tests')),
        ),
      },
      // Its tests patch is tried on the coordinator's HEAD first.
      timeout: (args) =>
          args.value('tests') == null ? null : const Duration(minutes: 2),
    );
    action(
      'land',
      // The units, --first, --alone and --pr (S425); flags are retired
      // (S367). Or a line of them, by its commit, with --read and --dry
      // (S806). Or, with --stop, what a unit's land runs now (S905).
      ArgumentShape(
        rest: 'unit',
        intermixed: true,
        options: const {
          'first': CliOption.flag,
          'alone': CliOption.flag,
          'pr': CliOption.flag,
          'line': CliOption.value,
          'read': CliOption.value,
          'dry': CliOption.flag,
          'stop': CliOption.value,
        },
        text: true,
        validate: (raw, args) => requireArguments(
          args.value('stop') != null
              ? args.tail(0).isEmpty &&
                    args.value('line') == null &&
                    args.value('read') == null &&
                    !args.flag('dry') &&
                    !args.flag('first') &&
                    !args.flag('alone') &&
                    !args.flag('pr')
              : args.value('line') == null
              ? args.tail(0).isNotEmpty &&
                    args.value('read') == null &&
                    !args.flag('dry')
              : args.tail(0).isEmpty &&
                    !args.flag('first') &&
                    !args.flag('alone') &&
                    !args.flag('pr'),
        ),
      ),
      (client, token, args) async => switch ((
        args.value('stop'),
        args.value('line'),
      )) {
        (final stopped?, _) => client.units.stopLand(token, stopped),
        (_, final line?) => client.units.landLine(
          token,
          Directory.current.path,
          line,
          args.flag('dry')
              ? await context.textIfAnyOf(args)
              : await context.textOf(args),
          reads: switch (args.value('read')) {
            final reads? => await context.textIn(reads),
            null => null,
          },
          dry: args.flag('dry'),
        ),
        _ => client.units.land(
          token,
          args.tail(0),
          await context.textOf(args),
          first: args.flag('first'),
          alone: args.flag('alone'),
          pr: args.flag('pr'),
        ),
      },
      // The patches are tried on the branch's tip first; the queue runs on.
      // A line's are each read against its unit's.
      timeout: (args) => Duration(minutes: args.value('line') == null ? 2 : 10),
    );
    action(
      'commit',
      const ArgumentShape(options: {'pr': CliOption.flag}, text: true),
      (client, token, args) async => client.units.commit(
        token,
        await context.textOf(args),
        pr: args.flag('pr'),
      ),
      // What's staged is tried on the branch's tip first; the queue runs on.
      timeout: (_) => const Duration(minutes: 2),
    );
  }

  /// The whole path of the file [named] as its caller names it, from its own
  /// folder; null for none.
  static String? _fileOf(String? named) =>
      named == null ? null : File(named).absolute.path;

  @override
  String get name => 'unit';
}
