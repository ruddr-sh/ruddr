import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/machine_service.dart';
import 'package:ruddr_server/src/machine/process_reads.dart';
import 'package:ruddr_server/src/machine/status_lines.dart';
import 'package:ruddr_server/src/machine/subscriptions.dart';
import 'package:test/test.dart';

import '../../chats/support/chat_world.dart';
import '../../chats/support/compaction_world.dart';
import '../../hc/support/waits.dart' show until;
import '../../integration/test_tools/serverpod_test_tools.dart';
import 'processes.dart';
import 'subscriptions.dart';

/// A server whose agents are Claude's, on Main unless said: its chats, their
/// status lines taken as `run` takes them, and the machine whose figures Providers
/// shows, on a fake hc core. Its clock reads [now], which each line's draw
/// sets. Every transcript is made up.
final class FiguresWorld {
  FiguresWorld._(this.now);

  /// Starts one at [now], on the hc and the chats that [after], closed,
  /// left when given: a server started again. Its start reads the chats'
  /// transcripts once [startPace] says, when given. With [besideMain], a
  /// second subscription of that name is on it too.
  static Future<FiguresWorld> start(
    TestSessionBuilder sessionBuilder, {
    required DateTime now,
    FiguresWorld? after,
    String? besideMain,
    Future<void> Function()? startPace,
  }) async {
    final world = FiguresWorld._(now);
    world.chats = await ChatWorld.start(
      sessionBuilder,
      core: after?.chats.core,
      terminals: after?.chats.terminals,
      startPace: startPace,
    );
    final gateway = world.chats.agents.gateway;
    world._lines = StatusLines(
      labelsOf: (terminal) => gateway.terminals[terminal]?.labels,
      label: gateway.label,
      answeredAt: world.chats.list.lastAnswerOn,
      readsBefore: world.chats.list.readsBeforeAnswerOn,
      now: () => world.now,
    );
    Subscriptions? subscriptions;
    if (besideMain != null) {
      subscriptions = await keptSubscriptions(
        sessionBuilder,
        now: () => world.now,
      );
      final added = await subscriptions.add(besideMain, 'second-token');
      world._besideMain[besideMain] = added.id!;
    }
    final folder = await Directory.systemTemp.createTemp('figures.');
    addTearDown(() => folder.delete(recursive: true));
    final processes = IsolateReads(
      procReads('${folder.path}/proc', '${folder.path}/meminfo'),
    );
    addTearDown(processes.close);
    world._machine = MachineService(
      gateway: gateway,
      loop: null,
      df: ['${folder.path}/no-df'],
      mainDisk: () async => null,
      subscriptions: subscriptions,
      processes: processes,
      now: () => world.now,
    );
    await world._machine.start();
    addTearDown(world.close);
    return world;
  }

  /// The server's clock.
  DateTime now;

  late final ChatWorld chats;
  late final StatusLines _lines;
  late final MachineService _machine;
  final _besideMain = <String, int>{};
  static var _sessions = 0;
  var _closed = false;

  /// Stops this server; hc and its agents run on.
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    await _machine.close();
    await chats.close();
  }

  /// An agent whose session holds Claude's answers of [answered], and
  /// nothing after the last of them, on the subscription [on], Main without
  /// one.
  Future<AgentView> agent({
    required List<DateTime> answered,
    String? on,
  }) async {
    final agent = await chats.launch();
    if (on != null) {
      await chats.agents.gateway.label(agent.id, {
        LaunchRecipe.subscriptionLabel: '${_besideMain[on]!}',
      });
    }
    final session = 'figures-${_sessions++}';
    await chats.recordFor(agent, [
      claudePrompt('$session-asked', 'Read the tides.', answered.first),
      for (final (n, at) in answered.indexed)
        claudeReply('$session-$n', 'High water at dawn.', at, tokens: 20000),
    ], session: session);
    await chats.list.summarized;
    return agent;
  }

  /// Writes [lines] to the end of [agent]'s transcript.
  Future<void> writes(AgentView agent, List<String> lines) =>
      File(transcriptOf(agent)).writeAsString(
        lines.map((line) => '$line\n').join(),
        mode: FileMode.append,
      );

  /// Where [agent]'s session is written.
  String transcriptOf(AgentView agent) =>
      (chats.terminals.records[agent.id]!['labels']!
              as Map)['ruddr.transcript']!
          as String;

  /// The server takes the line [agent]'s Claude draws at [at]: its five
  /// hours [fiveHours]% used, ending at [fiveHoursEnd], none for null, as
  /// Claude leaves out a window that ended, and its week [week]%, ending at
  /// [weekEnd]. Its model is [model].
  Future<void> draws(
    AgentView agent, {
    required DateTime at,
    required int? fiveHours,
    required DateTime fiveHoursEnd,
    required int week,
    required DateTime weekEnd,
    String model = 'claude-haiku-5-5',
  }) {
    now = at;
    return _lines.take(
      agent.id,
      jsonEncode({
        'session_id': transcriptOf(agent).split('/').last.split('.').first,
        'transcript_path': transcriptOf(agent),
        'model': {'id': model},
        'rate_limits': {
          if (fiveHours != null)
            'five_hour': {
              'used_percentage': fiveHours,
              'resets_at': fiveHoursEnd.millisecondsSinceEpoch ~/ 1000,
            },
          'seven_day': {
            'used_percentage': week,
            'resets_at': weekEnd.millisecondsSinceEpoch ~/ 1000,
          },
        },
      }),
    );
  }

  /// [agent]'s labels, as the server has them of hc now.
  Map<String, String> labelsOf(AgentView agent) =>
      chats.agents.gateway.terminals[agent.id]!.labels;

  /// Waits until the server has of hc [fiveHours]% used of [agent]'s five
  /// hours, as Providers reads them.
  Future<void> untilLabelled(AgentView agent, {required int fiveHours}) =>
      until(
        () => switch (labelsOf(agent)['ruddr.limits']) {
          final String limits =>
            (jsonDecode(limits) as Map)['five_hour']?['used_percentage'] ==
                fiveHours,
          _ => false,
        },
        what: '$fiveHours% on ${agent.id}',
      );

  /// Main's window of [kind] as Providers shows it now, every line taken so
  /// far counted.
  Future<UsageWindow> shown(UsageWindowKind kind) async {
    await _machine.readProviders();
    return _machine.machine.remaining!.singleWhere(
      (window) => window.vendor == AgentKind.claude && window.kind == kind,
    );
  }

  /// Each of Claude's subscriptions' window of [kind] as Providers shows it
  /// now, by the subscription's name: how much is used, read when.
  Future<Map<String?, (double?, DateTime?)>> shownOnEach(
    UsageWindowKind kind,
  ) async {
    await _machine.readProviders();
    final claude = _machine.machine.providers!.singleWhere(
      (provider) => provider.vendor == AgentKind.claude,
    );
    return {
      for (final subscription in claude.subscriptions!)
        subscription.name: switch (subscription.windows!.singleWhere(
          (window) => window.kind == kind,
        )) {
          UsageWindow(:final usedPercent, :final readAt) => (
            usedPercent,
            readAt,
          ),
        },
    };
  }
}
