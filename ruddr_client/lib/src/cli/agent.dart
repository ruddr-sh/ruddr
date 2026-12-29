import 'package:ruddr_client/agent_names.dart';
import 'package:ruddr_client/ruddr_client.dart';

import 'arguments.dart';
import 'command.dart';

final class AgentCommand extends RuddrFamily {
  AgentCommand(super.context) {
    action(
      'start',
      ArgumentShape(
        positional: const ['role'],
        options: const {
          'name': CliOption.value,
          'worktree': CliOption.value,
          'model': CliOption.value,
          'effort': CliOption.value,
          'session': CliOption.value,
          'agent': CliOption.value,
          'codex': CliOption.flag,
          'stop': CliOption.flag,
        },
        text: true,
        validate: (raw, args) {
          // The old start grammar chooses bring-in when --session occurs
          // anywhere after the role, including as an option's value.
          if (raw.skip(1).contains('--session')) {
            requireArguments(
              args.value('name') != null &&
                  args.value('session') != null &&
                  args.value('worktree') == null &&
                  // A session comes in on its own model and effort.
                  args.value('model') == null &&
                  args.value('effort') == null &&
                  // Nor with a first message.
                  args.value('file') == null &&
                  !(args.flag('codex') && args.value('agent') != null),
            );
          } else {
            requireArguments(
              !args.flag('codex') &&
                  !args.flag('stop') &&
                  args.value('agent') == null,
            );
          }
        },
      ),
      (client, token, args) async {
        if (args.value('session') case final session?) {
          // Its agent by its name (S180): Claude's by default, and --codex
          // is --agent codex.
          final named = args.flag('codex')
              ? 'codex'
              : args.value('agent') ?? 'claude';
          final kind =
              agentKindNamed(named) ??
              (throw AgentException(
                kind: AgentErrorKind.invalid,
                message: noAgentNamed(named),
              ));
          return client.team.bringIn(
            token,
            args[0],
            args.value('name')!,
            session,
            kind,
            args.flag('stop'),
          );
        }
        return client.team.start(
          token,
          args[0],
          args.value('name'),
          args.value('worktree'),
          await context.textOf(args),
          model: args.value('model'),
          effort: args.value('effort'),
        );
      },
      timeout: (args) => args.value('session') == null
          ? null
          : args.flag('stop')
          ? const Duration(hours: 24)
          : const Duration(minutes: 2),
    );
    // found and bring are your project's Bring in, on your ask (S565).
    action(
      'found',
      const ArgumentShape(),
      (client, token, args) => client.team.found(token),
    );
    action(
      'bring',
      const ArgumentShape(
        positional: ['session'],
        options: {'name': CliOption.value},
      ),
      (client, token, args) =>
          client.team.bring(token, args[0], args.value('name')),
    );
    action(
      'send',
      const ArgumentShape(positional: ['name'], text: true),
      (client, token, args) async => client.team.send(
        token,
        args[0],
        await context.textOf(args),
      ),
      sending: true,
    );
    action(
      'deny',
      const ArgumentShape(positional: ['name', 'approval'], text: true),
      (client, token, args) async => client.team.deny(
        token,
        args[0],
        args[1],
        await context.textOf(args),
      ),
    );
    action(
      'forward',
      const ArgumentShape(positional: ['name', 'item'], text: true),
      (client, token, args) async => client.team.forward(
        token,
        args[0],
        args[1],
        await context.textOf(args),
      ),
    );
    action('ls', const ArgumentShape(), (client, token, args) async {
      final team = await client.team.list(token);
      if (team.isEmpty) return 'no members';
      return team
          .map(
            (member) => [
              member.name,
              // Its role, and the file it reads it from (agents-cli/p1 2).
              switch ((member.role, member.roleFile)) {
                (final role?, final file?) => '$role ($file)',
                (final role?, null) => role,
                (null, _) => '-',
              },
              member.agentKind.name,
              member.state,
              // Its unit in hand, its queue after it and its context (S79).
              if (member.unit case final unit?) 'unit:$unit',
              if (member.queue case final queue? when queue.isNotEmpty)
                'queue:${queue.join(',')}',
              if (member.contextTokens case final tokens?)
                'context:${(tokens / 1000).round()}k',
              // What it runs on, where it moves at its next rest, and its
              // pin, by whom, where its agent has more than one (S777).
              if (member.subscription case final subscription?)
                'subscription:$subscription',
              if (member.subscriptionPick case final next?) 'moves:$next',
              if (member.pinnedAt != null)
                'pinned:${member.pinnedBy ?? 'owner'}',
              if (member.message case final message? when message.isNotEmpty)
                message.replaceAll(RegExp(r'\s+'), ' ').trim(),
            ].join(' '),
          )
          .join('\n');
    });
    action(
      'peek',
      const ArgumentShape(positional: ['name']),
      (client, token, args) => client.team.peek(token, args[0]),
    );
    action(
      'stop',
      const ArgumentShape(positional: ['name']),
      (client, token, args) async => await client.team.stop(token, args[0])
          ? 'stopped ${args[0]}'
          : '${args[0]} had ended',
    );
    action(
      'detach',
      const ArgumentShape(positional: ['name']),
      (client, token, args) => client.team.detach(token, args[0]),
    );
    action(
      'fresh',
      const ArgumentShape(positional: ['name']),
      (client, token, args) => client.team.fresh(token, args[0]),
    );
    action(
      'role',
      const ArgumentShape(positional: ['name', 'role']),
      (client, token, args) => client.team.role(token, args[0], args[1]),
    );
    // pick takes a model and its effort, a subscription alone (S221), with
    // or without a pin there, or no pin alone (S777), or another agent,
    // with a model and an effort if you name them (S650), one at a time.
    action(
      'pick',
      ArgumentShape(
        positional: const ['name'],
        rest: 'model',
        intermixed: true,
        options: const {
          'subscription': CliOption.value,
          'agent': CliOption.value,
          'model': CliOption.value,
          'effort': CliOption.value,
          'pin': CliOption.flag,
          'no-pin': CliOption.flag,
        },
        validate: (raw, args) {
          final rest = args.tail(1).length;
          final named =
              args.value('model') != null || args.value('effort') != null;
          final subscription = args.value('subscription');
          requireArguments(!args.flag('pin') || subscription != null);
          if (args.flag('no-pin')) {
            requireArguments(
              rest == 0 &&
                  !named &&
                  subscription == null &&
                  args.value('agent') == null,
            );
            return;
          }
          requireArguments(switch ((args.value('agent'), subscription)) {
            (_?, _?) => false,
            (_?, null) => rest == 0,
            (null, _?) => rest == 0 && !named,
            (null, null) => (rest == 1 || rest == 2) && !named,
          });
        },
      ),
      (client, token, args) => switch ((
        args.value('agent'),
        args.value('subscription'),
      )) {
        _ when args.flag('no-pin') => client.team.unpinSubscription(
          token,
          args[0],
        ),
        (null, final subscription?) when args.flag('pin') =>
          client.team.pinSubscription(token, args[0], subscription),
        (final agent?, _) => client.team.pickAgent(
          token,
          args[0],
          agent,
          args.value('model'),
          args.value('effort'),
        ),
        (null, final subscription?) => client.team.pickSubscription(
          token,
          args[0],
          subscription,
        ),
        (null, null) => client.team.pick(
          token,
          args[0],
          args[1],
          args.tail(2).firstOrNull,
        ),
      },
    );
    // compact names the member it compacts, and takes its focus, if any
    // (S165). A call naming none still goes to the server, which says why
    // it refuses it to that caller, member or coordinator: no agent
    // compacts itself (S175).
    action(
      'compact',
      ArgumentShape(
        rest: 'name',
        intermixed: true,
        text: true,
        validate: (raw, args) => requireArguments(args.tail(0).length <= 1),
      ),
      (client, token, args) async => client.team.compact(
        token,
        args.tail(0).firstOrNull,
        await context.textIfAnyOf(args),
      ),
    );
  }

  @override
  String get name => 'agent';
}
