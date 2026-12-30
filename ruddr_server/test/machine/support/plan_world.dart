import 'dart:io';

import 'package:ruddr_server/src/decisions/decision_markdown.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/plan_questions.dart';
import 'package:ruddr_server/src/machine/subscriptions.dart';
import 'package:test/test.dart';

import '../../decisions/support/decision_world.dart';
import '../../integration/test_tools/serverpod_test_tools.dart';
import '../../team/support/team_support.dart' show Teammate;
import 'machine_world.dart';
import 'subscriptions.dart';

/// The server's questions of Claude's subscriptions' plans as `run` wires
/// them (S222): the machine, whose chats' status lines read each
/// subscription, the decisions, where a question opens, and the
/// subscriptions kept in the database. A coordinator's chat in a project of
/// its own runs on the subscription the test names. Stopped after the test
/// or group that started it.
final class PlanWorld {
  PlanWorld._(
    this._builder,
    this.decisions,
    this.coordinator,
    this.subscriptions,
    this.machine,
    this.questions,
    this._loginPlan,
  );

  /// Starts it, the server's clock reading [now], none of the
  /// subscriptions kept before it; Main's plan read by [loginPlan] when
  /// given, as its login names it. With [readsShow], each one no chat
  /// runs on is read with no message as it's added (S223), its status
  /// line labelling `ruddr.limits` with what [readsShow] gives it.
  static Future<PlanWorld> start(
    TestSessionBuilder builder, {
    required DateTime Function() now,
    Map<String, Object?>? Function(int subscription)? readsShow,
    Future<SubscriptionPlan?> Function()? loginPlan,
  }) async {
    // Its agents its decisions open in, as `run` wires them.
    final decisions = await DecisionWorld.start(builder, typesNotes: true);
    final coordinator = await decisions.coordinatorOf('plans.');
    final subscriptions = await keptSubscriptions(builder, now: now);
    final (machine, questions) = await _serve(
      decisions,
      subscriptions,
      now: now,
      readsShow: readsShow,
      loginPlan: loginPlan,
    );
    return PlanWorld._(
      builder,
      decisions,
      coordinator,
      subscriptions,
      machine,
      questions,
      loginPlan,
    );
  }

  static Future<(MachineWorld, PlanQuestions)> _serve(
    DecisionWorld decisions,
    Subscriptions subscriptions, {
    required DateTime Function() now,
    Map<String, Object?>? Function(int subscription)? readsShow,
    Future<SubscriptionPlan?> Function()? loginPlan,
    Future<void> Function()? meanwhile,
  }) async {
    final machine = await MachineWorld.start(
      now: now,
      subscriptions: subscriptions,
      readsShow: readsShow,
      loginPlan: loginPlan,
    );
    final questions = PlanQuestions(
      subscriptions: subscriptions,
      decisions: decisions.decisions,
      reads: machine.machine.subscriptionReads,
      askIn: (chatId) =>
          decisions.chats.agents.chat(chatId)?.coordinatorChatId ?? chatId,
    );
    addTearDown(questions.close);
    await meanwhile?.call();
    questions.start();
    return (machine, questions);
  }

  final TestSessionBuilder _builder;
  final Future<SubscriptionPlan?> Function()? _loginPlan;
  final DecisionWorld decisions;

  /// The chat whose terminal runs on the subscription, a coordinator's in
  /// a project of its own, where its questions open.
  final Teammate coordinator;
  Subscriptions subscriptions;
  MachineWorld machine;
  PlanQuestions questions;

  /// Starts the machine, the subscriptions, the decisions and the
  /// questions again on the same rows and data, as a server that starts
  /// again, its clock reading [now]; [meanwhile] runs once the decisions take
  /// your answers, before the questions start.
  Future<void> startAgain({
    required DateTime Function() now,
    Future<void> Function()? meanwhile,
  }) async {
    await questions.close();
    await machine.machine.close();
    await decisions.restart();
    subscriptions = await keptAgain(_builder, now: now);
    final (startedMachine, startedQuestions) = await _serve(
      decisions,
      subscriptions,
      now: now,
      loginPlan: _loginPlan,
      meanwhile: meanwhile,
    );
    machine = startedMachine;
    questions = startedQuestions;
  }

  /// The coordinator's agent's terminal on subscription [id], as the server
  /// launches it.
  Future<String> chatOn(int id) => machine.agent(
    AgentKind.claude,
    chatId: coordinator.chatId,
    subscription: id,
  );

  /// The coordinator's agent's terminal on Main, the stored login, as the
  /// server launches it.
  Future<String> chatOnMain() =>
      machine.agent(AgentKind.claude, chatId: coordinator.chatId);

  /// When the machine last read subscription [id]'s windows, as Providers
  /// shows it; null for none yet.
  DateTime? readAtOf(int id) =>
      _claude?.where((each) => each.id == id).firstOrNull?.readAt;

  /// Main's row as Providers shows it; null for none yet.
  ProviderSubscription? get main =>
      _claude?.where((each) => each.name == Subscriptions.main).firstOrNull;

  /// Claude's subscriptions as Providers shows them; null for none yet.
  List<ProviderSubscription>? get _claude => machine.machine.machine.providers
      ?.where((provider) => provider.vendor == AgentKind.claude)
      .firstOrNull
      ?.subscriptions;

  /// The question [code], as `p1`, of the plan topic in the coordinator's
  /// project; null for none.
  Decision? question(String code) => decisions.decisions.decisionIn(
    decisions.projectOf(coordinator),
    '${PlanQuestions.topic}/$code',
  );

  /// Question [code]'s options as its v1 holds them, each its title and
  /// whether it's recommended.
  List<(String?, bool)> optionsOf(String code) => [
    for (final block in decisionBlocks(
      File(
        '${decisions.folderOf(coordinator, PlanQuestions.topic, code)}/v1.md',
      ).readAsStringSync(),
      DecisionKind.one,
    ).skip(2))
      (block.title, block.recommended),
  ];
}
