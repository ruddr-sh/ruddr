/* AUTOMATICALLY GENERATED CODE DO NOT MODIFY */
/*   To generate run: "serverpod generate"    */

// ignore_for_file: implementation_imports
// ignore_for_file: library_private_types_in_public_api
// ignore_for_file: non_constant_identifier_names
// ignore_for_file: public_member_api_docs
// ignore_for_file: type_literal_in_constant_pattern
// ignore_for_file: use_super_parameters
// ignore_for_file: invalid_use_of_internal_member

// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'package:serverpod_client/serverpod_client.dart' as _isc;

/// What an agent may lack, as its descriptor says it can do it (S180;
/// other-agents.md, The contract: "What an agent lacks is a capability it
/// says it lacks, once"). What every agent offers isn't named here.
enum AgentCan implements _isc.SerializableModel {
  /// Allow? from its permission hook, which holds the agent until you
  /// answer; without it, its screen is forwarded.
  allowHook,

  /// Asks through Allow? from its permission hook while it works, before
  /// any screen of its own (S189, S385): Claude's and Codex's. What its
  /// hook doesn't ask still shows as [allowHook] says.
  permissionHook,

  /// A question it asks as a decision, from its ask tool's hook.
  questions,

  /// Its usage limit asks a question, which Ruddr answers to wait and go
  /// on; without it, Ruddr tries it again at the reset.
  limitQuestion,

  /// Its subscriptions are tokens you paste, a credential per process, so
  /// a chat goes on with another (subscriptions.md): Claude's, from
  /// `claude setup-token`, each on a plan (S222). Providers adds one by its
  /// token and weighs them by plan in one bar. An app from before S383
  /// reads every subscription it's sent as this agent's.
  subscriptions,

  /// Resets its account holds, which you can spend on a window.
  resets,

  /// Its cache, warm for a while after its latest request.
  warmCache,

  /// It deletes its own transcripts after a while, as its settings say.
  historyExpiry,

  /// Up takes back what its queue holds, to edit.
  queuePull,

  /// It lists its skills and commands when asked, for the box's $ and /
  /// (S230; shortcuts.md, Each agent lists its own).
  lists,

  /// It starts without the skills a role's `skills-off:` names (S121,
  /// S124; LeftOut), each turned off through its own switch: Claude's and
  /// Codex's. Grok and Antigravity have none per chat (S386).
  skillsOff,

  /// It starts without the tools a role's `tools-off:` names, through its
  /// own switch (S121, S386): Claude's denied, Grok's removed, and
  /// Antigravity's taken as its own deny rules.
  toolsOff,

  /// It starts without its account's connectors when a role says
  /// `connectors: off` (S121, S124, S386): Claude's claude.ai connectors,
  /// Codex's apps and Grok's grok.com connectors.
  connectorsOff,

  /// It starts without the features a role's `features-off:` names
  /// (S124): Codex's alone.
  featuresOff,

  /// Its subscriptions are login files its own login writes, a credential
  /// per process, each read on its own (S319, S351): Grok's. Providers
  /// shows each apart, with its own bars, and adds none by a token; a
  /// chat's card moves it between them (S383). Apart from [subscriptions],
  /// which an app from before S383 reads as Claude's.
  loginSubscriptions,

  /// A switch of its model or effort in its session, as a running chat's
  /// pick is typed ([AgentProgram.pickSteps]), saves the pick as your
  /// default for its every new session, in Ruddr or not (other-agents/p9
  /// C; other-agents.md, *A chat's model becomes your default*; L446):
  /// Claude's `/model` and `/effort`, Codex's `/model`, Grok's.
  switchSavesDefault,

  /// A launch on a model or an effort, as a paused chat's resume or a new
  /// chat's start goes in on its pick, saves it as your default too
  /// (L446): Grok's `-m` and `--effort`. Claude's and Codex's launch
  /// flags save nothing.
  launchSavesDefault,

  /// It keeps a goal it works toward until it's met (S531; goals.md),
  /// set from the box's ◎ as its `/goal`: Claude's and Grok's, and Codex's
  /// where none of its account's models has its persistent mode, which
  /// takes a goal's place there (S534). What its goal takes as it stands is
  /// the goal's own (ChatGoal.actions).
  goals,

  /// It keeps a loop that runs a prompt again, on an interval or at its
  /// own pace, until it's stopped (S531; goals.md), set as its `/loop`:
  /// Claude's and Grok's. Every loop takes Stop.
  loops,

  /// Its sign-in asks in its terminal how you sign in before it prints its
  /// link (AgentProgram.signInAsksHow; A449): Grok's, Cursor or Grok
  /// (S411's probe of 2.0.21). Providers' Add says to pick there first;
  /// without it, the link and its code come at once, as Codex's do.
  signInMenu,

  /// It takes a chat over from another agent with your next message, and
  /// gives one up (S650; other-agents.md, *A chat moves to another
  /// agent*): a running chat's card offers the agents that can. A server
  /// from before it names it for none.
  takesOver,
  unknown;

  static AgentCan fromJson(String name) {
    switch (name) {
      case 'allowHook':
        return AgentCan.allowHook;
      case 'permissionHook':
        return AgentCan.permissionHook;
      case 'questions':
        return AgentCan.questions;
      case 'limitQuestion':
        return AgentCan.limitQuestion;
      case 'subscriptions':
        return AgentCan.subscriptions;
      case 'resets':
        return AgentCan.resets;
      case 'warmCache':
        return AgentCan.warmCache;
      case 'historyExpiry':
        return AgentCan.historyExpiry;
      case 'queuePull':
        return AgentCan.queuePull;
      case 'lists':
        return AgentCan.lists;
      case 'skillsOff':
        return AgentCan.skillsOff;
      case 'toolsOff':
        return AgentCan.toolsOff;
      case 'connectorsOff':
        return AgentCan.connectorsOff;
      case 'featuresOff':
        return AgentCan.featuresOff;
      case 'loginSubscriptions':
        return AgentCan.loginSubscriptions;
      case 'switchSavesDefault':
        return AgentCan.switchSavesDefault;
      case 'launchSavesDefault':
        return AgentCan.launchSavesDefault;
      case 'goals':
        return AgentCan.goals;
      case 'loops':
        return AgentCan.loops;
      case 'signInMenu':
        return AgentCan.signInMenu;
      case 'takesOver':
        return AgentCan.takesOver;
      case 'unknown':
        return AgentCan.unknown;
      default:
        return AgentCan.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
