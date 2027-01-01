import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/agents.dart';
import '../model/chat.dart';
import '../model/machine.dart' show Subscription;
import '../model/project.dart' show ProjectId;
import '../model/role.dart';
import '../theme/form_factor.dart';
import '../theme/palette.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/chips.dart';
import '../widgets/cross_fade.dart';
import '../widgets/floating.dart' show RouteTitle;
import '../widgets/fold.dart';
import '../widgets/glide_column.dart';
import '../widgets/glide_size.dart';
import '../widgets/glyph.dart';
import '../widgets/popover.dart';
import '../widgets/section_label.dart';
import '../widgets/stair_slider.dart';
import '../widgets/state_fade.dart';
import '../widgets/tip.dart';
import '../widgets/touch_target.dart';
import '../widgets/unselected.dart';
import '../widgets/whole_pixels.dart';
import 'chat_avatar.dart';
import 'chat_draws.dart';
import 'chat_name.dart' show NameInPlace;
import 'find_field.dart';
import 'chat_menu.dart' show chatActionsProvider;
import 'machine_state.dart' show machineProvider;
import 'new_chat.dart';
import 'new_team.dart' show NewTeamPopover, newTeamProvider;
import 'pair_phone.dart' show thisPcProvider;
import 'role_menu.dart';
import 'roles_view.dart' show rolesViewProvider;
import 'time.dart' show Hours, clockProvider, tryLabel;

// The agent's card (picker.md; design page 28): what it runs on lives with
// it, out of sight until you rest on its avatar or open its card.

/// What resting on [chat]'s avatar says (design page 12): its role, its
/// agent, [agent], by its descriptor's name (A147), and what it runs on,
/// `coordinator · Claude · Opus · max`; while a
/// pick waits, what comes and when, then what runs until then, `Opus · high
/// from its next turn · Opus · max until then`, or from its resume, paused.
/// A role that waits says itself the same way, before what it runs on when
/// both wait (L215): `reviewer · Opus · high from its next turn ·
/// coordinator · Opus · max until then`, no role as `no role`. While
/// another agent, [next], waits to take it over (A458; design page 112),
/// that agent and what it runs on, then when, its role first where it runs
/// in another: `Codex · sol, high with your next message`.
String agentTip(Chat chat, AgentDescriptor agent, {AgentDescriptor? next}) {
  final runsOn = chat.runsOn;
  if ((chat.nextAgent, next) case (final waits?, final next?)) {
    final comes = [
      if (waits.role != chat.role) waits.role ?? 'no role',
      next.name,
      ?waits.runsOn?.words,
    ];
    return '${comes.join(' · ')} with your next message';
  }
  if (chat.pickWaits) {
    final from = chat.paused ? 'from its resume' : 'from its next turn';
    final taken = chat.takesRole;
    final pick = chat.pick;
    final comes = [
      if (taken != null) taken.role ?? 'no role',
      if (pick != null) pick.label,
    ].join(' · ');
    final until = [
      if (taken != null) chat.role ?? 'no role',
      if (pick != null && runsOn != null) runsOn.label,
    ];
    return [
      '$comes $from',
      if (until.isNotEmpty) '${until.join(' · ')} until then',
    ].join(' · ');
  }
  return [?chat.role, agent.name, if (runsOn != null) runsOn.label].join(' · ');
}

/// Why the server refused the last pick on a chat's card, in its words, for
/// the card's foot to say (A526): until your next pick there, or until the
/// card closes, as nothing else reads it.
final pickRefusalProvider = NotifierProvider.autoDispose
    .family<PickRefusal, String?, ChatId>(PickRefusal.new);

class PickRefusal extends Notifier<String?> {
  PickRefusal(this.chat);

  final ChatId chat;

  /// Your last pick there, which alone says why it was refused.
  Object? _last;

  @override
  String? build() => null;

  /// Your next pick, which takes what the one before it said away: what
  /// [refused] knows it by.
  Object picked() {
    state = null;
    return _last = Object();
  }

  /// Says that [pick] was refused for [reason], unless another came after
  /// it, or the card closed meanwhile.
  void refused(Object pick, String reason) {
    if (identical(pick, _last)) state = reason;
  }
}

/// What a running chat's card's foot says while [next] waits to take it
/// over from [own] (A458; design page 112's `#chat-picked`), on the phone
/// as on the desktop.
String takesOverFoot(AgentDescriptor next, AgentDescriptor own) =>
    '${next.name} takes this chat over with your next message. '
    "${own.name}'s session stays, for when you go back.";

/// What a chat's agent's avatar draws of it, as the door to its card
/// ([AgentAvatar]): its [face], how it stands, and what its [tip] says; and
/// what its card offers, by its [project] and its [kind].
typedef AgentAvatarDraws = ({
  ChatFaceDraws face,
  String tip,
  ProjectId? project,
  AgentKind kind,
});

/// What chat [id]'s agent's avatar draws, told only as that changes; null
/// while the window has no such chat.
final agentAvatarProvider = Provider.autoDispose
    .family<AgentAvatarDraws?, ChatId>((ref, id) {
      final chat = ref.watch(drawnChatOf(id)).chats.firstOrNull;
      if (chat == null) return null;
      return (
        face: chatFaceOf(chat),
        tip: agentTip(
          chat,
          ref.watch(agentProvider(chat.kind)),
          next: switch (chat.nextAgent) {
            final next? => ref.watch(agentProvider(next.kind)),
            null => null,
          },
        ),
        project: chat.projectId,
        kind: chat.kind,
      );
    });

/// The agent's models and efforts the server lists for [chat]'s agent, if
/// any.
AgentModels? _listsOf(WidgetRef ref, AgentKind agent) => ref.watch(
  agentModelsProvider.select(
    (lists) => lists.value?.where((each) => each.agent == agent).firstOrNull,
  ),
);

/// What a new chat runs on as its avatar's tip and its card's foot write it:
/// [model] · [effort], or either alone where the other isn't known, [agent]
/// by its name standing for a model none names.
String _labelOf(AgentDescriptor agent, String? model, String? effort) =>
    switch ((model, effort)) {
      (final model?, final effort?) => RunsOn(model, effort).label,
      (final model?, null) => model,
      (null, final effort?) => '${agent.name} · $effort',
      (null, null) => agent.name,
    };

/// Each ask to open a chat's agent's card, by its chat (A175; shortcuts.md,
/// *The box's four lists*): /model and /effort typed whole in its box open
/// the card, which does what they do. Each ask opens it once. A new chat's
/// stands open in its chat area already (A262).
final agentCardAsksProvider = NotifierProvider<AgentCardAsks, Map<ChatId, int>>(
  AgentCardAsks.new,
);

class AgentCardAsks extends Notifier<Map<ChatId, int>> {
  @override
  Map<ChatId, int> build() => const {};

  /// Opens [chat]'s agent's card, where its door shows.
  void ask(ChatId chat) => state = {...state, chat: (state[chat] ?? 0) + 1};
}

/// An agent's subscriptions the machine lists, compared by what its card
/// shows of them alone, each one's name, its id, its week's end and the
/// window it names (S421), so that a reading of their usage, their chats or
/// when they were read rebuilds no card.
@immutable
class _Subscriptions {
  const _Subscriptions(this.all);

  final List<Subscription> all;

  static Object _shown(Subscription subscription) => (
    subscription.name,
    subscription.id,
    subscription.weekOutUntil,
    subscription.weekOutWindow,
  );

  @override
  bool operator ==(Object other) =>
      other is _Subscriptions &&
      listEquals(other.all.map(_shown).toList(), all.map(_shown).toList());

  @override
  int get hashCode => Object.hashAll(all.map(_shown));
}

/// What an agent card's foot says of its chat's subscription (the limits
/// page's `#pin`; A166), in place of when a model's pick counts: with a
/// pick waiting, where it moves and when, and what that costs, "It moves to
/// Main at its next rest, and its first turn there rereads its context
/// once"; [pinned], what the pin holds, "Pinned to Second: each of
/// Second's limits waits for its reset"; else where it runs, [runsOn],
/// "It runs on Second". Whichever it says, then each of [subscriptions]
/// out of the window the server names, its week or Grok's month, as a pick
/// to it is refused naming it (S421; [Subscription.weekOutWindow]), until
/// when at [now], its five hours apart, "Main has no week left until Mon
/// 11:00", on the phone as on the desktop. Null where it runs, unpinned
/// with no pick waiting, with none out: the model's words stay.
String? subscriptionFoot({
  required String runsOn,
  required String? movesTo,
  required bool pinned,
  required bool paused,
  required List<Subscription> subscriptions,
  required DateTime now,
  required Hours hours,
}) {
  final out = [
    for (final subscription in subscriptions)
      if (subscription.weekOutUntil case final until?)
        '${subscription.name} has no ${subscription.weekOutWindow.word} '
            'left until ${tryLabel(until, now, hours)}.',
  ];
  final says = switch ((movesTo, pinned)) {
    (final to?, _) =>
      'It moves to $to at ${paused ? 'its resume' : 'its next rest'}, and '
          'its first turn there rereads its context once.',
    (null, true) =>
      "Pinned to $runsOn: each of $runsOn's limits waits for its reset.",
    (null, false) when out.isNotEmpty => 'It runs on $runsOn.',
    (null, false) => null,
  };
  return says == null ? null : [says, ...out].join(' ');
}

/// The sentence of a card's foot that says from when a pick counts,
/// [from], as `From its next turn`, then, for [agent] where the way the
/// pick goes in saves it as your default for its every new session,
/// in Ruddr or not, that it becomes yours (other-agents/p9 C: "The picker
/// says so"; other-agents.md, *A chat's model becomes your default*;
/// L446): a [launch], a paused chat's resume or a new chat's start, or a
/// switch in its session, a running chat's. `From its next turn, and
/// becomes your Claude default.`
String pickFoot(
  AgentDescriptor agent, {
  required String from,
  required bool launch,
}) {
  final saves = agent.can.contains(
    launch ? AgentCan.launchSavesDefault : AgentCan.switchSavesDefault,
  );
  return saves ? '$from, and becomes your ${agent.name} default.' : '$from.';
}

/// [chat]'s agent's avatar in its header, the door to its card (picker.md,
/// *It lives with the agent*; design page 28): resting on it names what it
/// runs on, on the desktop; a click opens the card under it, a tap on the
/// phone as a sheet, and so does an ask from its box
/// ([agentCardAsksProvider]). A ring on it says a pick waits. Its card
/// opens while the server lists none of its agent's models, or its row says
/// nothing of what it runs on, too: its Agent and Role rows alone then
/// ([AgentCard]).
class AgentAvatar extends HookConsumerWidget {
  const AgentAvatar({
    super.key,
    required this.chat,
    required this.ring,
    this.size = 24,
  });

  final ChatId chat;

  /// The ground it sits on.
  final Color ring;

  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final draws = useDrawn(ref, agentAvatarProvider(chat));
    if (draws == null) return SizedBox.square(dimension: size);
    // The roles, the models and the efforts its card offers, read while
    // its avatar shows, so that its card opens with them whole (L215).
    ref.watch(rolesToTakeProvider(draws.project));
    _listsOf(ref, draws.kind);
    return CardDoor(
      label: draws.tip,
      openOn: ref.watch(agentCardAsksProvider.select((asks) => asks[chat])),
      // Its models read again as it opens, as its agent's list may have
      // moved a tab on to a newer model since (L428), what it showed
      // standing until they come.
      onOpen: (open) {
        if (open) ref.invalidate(agentModelsProvider);
      },
      card: (context, close) => AgentCard(chat: chat, close: close),
      child: ChatFace(
        draws.face,
        size: size,
        quiet: ref.watch(chatQuietProvider(chat)),
        waits: true,
        ring: ring,
      ),
    );
  }
}

/// An agent's avatar as the door to its card ([RunsOnCard]): a click opens
/// the card under it, 10 px below and standing 6 px out from it, a tap on
/// the phone as a sheet, and a ring of the line 4 px around it while the
/// pointer rests on it (`.agw.open`). A running chat's and a new chat's
/// alike (picker.md, *It lives with the agent*).
class CardDoor extends StatelessWidget {
  const CardDoor({
    super.key,
    required this.label,
    required this.card,
    required this.child,
    this.openOn,
    this.onOpen,
  });

  /// What a screen reader names it, and its tip ([AvatarButton]).
  final String label;

  /// Told as its card opens, and as it closes.
  final ValueChanged<bool>? onOpen;

  /// Its card, given what closes it, as Roles and teams… does as it
  /// opens the view the card would stand over (L374).
  final Widget Function(BuildContext context, VoidCallback close) card;
  final Widget child;

  /// Opens its card each time it changes, as an ask from its chat's box
  /// does ([agentCardAsksProvider]).
  final Object? openOn;

  @override
  Widget build(BuildContext context) => Popover(
    gap: 10,
    outdent: 6,
    openOn: openOn,
    onOpen: onOpen,
    anchor: (context, toggle) => AvatarButton(
      label: label,
      onTap: toggle,
      outset: 4,
      over: (context, t) {
        final line = Palette.of(context).line2;
        return DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: line.withValues(alpha: line.a * t),
              width: 1.5,
            ),
          ),
        );
      },
      child: child,
    ),
    panel: (context, close) => card(context, close),
  );
}

/// What [row] ran on as its plan refused its model, before its session
/// named what it runs on, as after a launch on its agent's own (S506,
/// A348): the model its interruption names, at the agent's own effort
/// where that model takes it, else none ([AgentModels.effortAt]), so that
/// its card's Model row offers another; null for any other row.
RunsOn? _refusedOn(Chat? row, AgentModels? lists) => switch (row?.interrupted) {
  Interruption(cause: InterruptionCause.notInPlan, model: final model?) =>
    RunsOn(model, lists?.effortAt(model, lists.own?.effort) ?? ''),
  _ => null,
};

/// [chat]'s agent's card ([RunsOnCard]): who it is, in its project, then
/// its role, its agent with its version, its models and its efforts, and
/// with two subscriptions or more its subscription; the ones it runs on
/// marked, or the pick that waits. A click on any picks it, and the card
/// stays open for the others (picker.md). Its foot says when a pick
/// counts. Roles and teams… leaves it: it [close]s, then the view opens
/// (L374).
///
/// Its Agent row offers the agents installed that take a chat over while
/// its own does (A458; other-agents.md, *A chat moves to another agent*;
/// design page 112): another picked turns its rows to that agent's at the
/// press, marked as the server names what it runs on, what it kept where
/// the chat had it before, else what a new chat of it starts on in its
/// role, each yours to change, and its foot says it takes the chat over
/// with your next message; its own again puts them back. A role whose
/// file names another such agent picks that agent with it, and one that
/// isn't on the PC leaves the chat its own (A652). On a server
/// that can't move it, its agent stays locked, as before S650.
class AgentCard extends ConsumerWidget {
  const AgentCard({super.key, required this.chat, required this.close});

  final ChatId chat;

  /// Closes it, folding back into its avatar.
  final VoidCallback close;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final row = ref.watch(
      chatsProvider.select(
        (chats) => chats.value?.where((each) => each.id == chat).firstOrNull,
      ),
    );
    final agents = ref.watch(agentsProvider).value ?? Agents.none;
    // The agent that takes it over with your next message (A458), as its
    // row carries it, your pick from the frame you pick it
    // ([pickingAgent]; A426); none for its own, which takes one waiting
    // back.
    final waiting = row?.nextAgent;
    final next = waiting != null && waiting.kind != row?.kind ? waiting : null;
    final own = row?.kind ?? AgentKind.unknown;
    final kind = next?.kind ?? own;
    // Whether its server can move it (S650): its own agent takes a chat
    // over and gives one up, and so does each agent its row offers.
    bool takesOver(AgentDescriptor agent) =>
        agent.can.contains(AgentCan.takesOver);
    final moves = row != null && takesOver(agents.of(own));
    final lists = row == null ? null : _listsOf(ref, kind);
    final actions = ref.read(chatActionsProvider);
    // What it runs on, or the model its plan left out, before its session
    // named what it runs on (A348): your pick on its way waits on its row
    // from the frame you pick it ([picking]; A426); what the next agent
    // starts on.
    final StartsOn? shown = next != null
        ? next.runsOn
        : row?.pick ?? row?.runsOn ?? _refusedOn(row, lists);
    // Why the server refused your last pick here, in its words (A526).
    final refused = ref.watch(pickRefusalProvider(chat));
    // The roles it can be given, null while they're read, and the one
    // marked: what you picked, or what waits, else its own (L215); the one
    // the next agent runs in.
    final roles = row == null
        ? null
        : ref.watch(rolesToTakeProvider(row.projectId)).value;
    final role = next != null
        ? next.role
        : switch (row?.takesRole) {
            final taken? => taken.role,
            null => row?.role,
          };
    // [to] picked to take it over in [inRole], that agent alone: the
    // server fills in its model, its effort and its subscription, what it
    // kept where the chat had it before, else what a new chat of it starts
    // on (S650), and the rows say them once it answers, never a guess. Its
    // own takes the waiting one back.
    void pickAgent(AgentKind to, String? inRole) =>
        actions.pickAgent(chat, NextAgent(to, runsOn: null, role: inRole));

    // A role picked: one whose file names another agent that takes a chat
    // over picks that agent in it, as a new chat's role brings its agent
    // (A458); else the chat's own agent takes it, as before, one waiting
    // taken back first.
    void pickRole(String? picked) {
      final file = roles?.where((each) => each.name == picked).firstOrNull;
      final to = file?.agent;
      if (moves &&
          to != null &&
          to != own &&
          agents.of(to).here &&
          takesOver(agents.of(to))) {
        pickAgent(to, picked);
        return;
      }
      if (next != null) {
        if (picked == null) {
          actions.pickAgent(
            chat,
            NextAgent(
              next.kind,
              runsOn: next.runsOn,
              role: null,
              subscription: next.subscription,
            ),
          );
          return;
        }
        pickAgent(own, row?.role);
      }
      actions.giveRole(chat, picked);
    }

    // When a pick counts (picker.md, When a pick applies), and whether it
    // becomes your default as it goes in: a paused chat's at its resume's
    // launch, a running one's by a switch (L446). One at rest with no
    // process takes it at the launch its next turn starts ([Chat.asleep]).
    final paused = row?.paused ?? false;
    final when = paused ? 'its resume' : 'its next turn';
    final sheet = Popover.inSheet(context);
    final picked = pickFoot(
      ref.watch(agentProvider(own)),
      from: sheet ? 'A tap picks from $when' : 'From $when',
      launch: row?.toResume ?? false,
    );
    // The subscription it runs on, among its agent's it can move to, shown
    // only with two or more, for an agent that takes one, Claude or Grok
    // (the limits page's `#pin`, pin 1; S383): the one you picked marked
    // while it waits, and its pin, as you clicked them until the server
    // answers. One out of the window the server names, its week or Grok's
    // month, says so (S421). The next agent's, where it starts, with no
    // pin, as no session of it runs yet (A458).
    final subscriptions = ref
        .watch(
          machineProvider.select(
            (machine) => _Subscriptions(
              row == null
                  ? const []
                  : machine.value?.subscriptionsOf(kind) ?? const [],
            ),
          ),
        )
        .all;
    final runsOnSubscription = next != null
        ? next.subscription
        : row?.subscription;
    final movesTo = switch (row?.subscriptionPick) {
      final to? when next == null && to != runsOnSubscription => to,
      _ => null,
    };
    final pinned = row?.pinned ?? false;
    final subscriptionRow =
        row != null && runsOnSubscription != null && subscriptions.length > 1;
    final subscriptionWords = subscriptionRow && next == null
        ? subscriptionFoot(
            runsOn: runsOnSubscription,
            movesTo: movesTo,
            pinned: pinned,
            paused: row.toResume,
            subscriptions: subscriptions,
            now: ref.watch(clockProvider).now(),
            hours: Hours.of(context),
          )
        : null;
    return RunsOnCard(
      kind: kind,
      // Its agent's version, the one that runs, none for the next.
      version: next == null ? row?.agentVersion?.runs : null,
      onKind: moves ? (to) => pickAgent(to, role) : null,
      offersKind: takesOver,
      title: row == null ? null : CardTitle.ofChat(row.role ?? row.name, row),
      // Its Role row stands while its roles are read, its dropdown showing
      // still bars where they will be (A345).
      role: row == null
          ? null
          : RoleChoice(
              roles: roles,
              chosen: role,
              onChosen: pickRole,
              // At the chat's project, whose roles these are, the card
              // folding away as the view comes (L374); on the phone a new
              // chat's Role alone offers it (agents.md, *On the phone*).
              onRolesAndTeams: FormFactor.of(context) == FormFactor.phone
                  ? null
                  : () {
                      close();
                      ref.read(rolesViewProvider.notifier).openFor(row);
                    },
            ),
      // Its models and efforts while it runs on one the server names, the
      // one marked by its id (L428); the next agent's from the press, none
      // marked until the server names them (A458).
      lists: shown == null && next == null ? null : lists,
      model: shown == null ? null : lists?.nameOf(shown) ?? shown.model,
      effort: shown?.effort,
      // A model that takes no effort is picked with none (S324). A pick
      // carries the id its tab showed (L428); the next agent's goes with
      // it (A458), alone where the card marks nothing beside it, for the
      // server to fill in or its agent to start on by itself (A526).
      onModel: (model, effort) {
        final id = lists?.idOf(model);
        if (next != null) {
          actions.pickAgent(
            chat,
            next.on(StartsOn(model: model, effort: effort, id: id)),
          );
        } else {
          actions.pick(chat, RunsOn(model, effort ?? '', id: id));
        }
      },
      onEffort: (effort) {
        if (next != null) {
          actions.pickAgent(
            chat,
            next.on(
              StartsOn(model: shown?.model, effort: effort, id: shown?.id),
            ),
          );
        } else if (shown?.model case final model?) {
          actions.pick(chat, RunsOn(model, effort, id: shown?.id));
        }
      },
      // It opens in place as a second subscription comes, and folds as it
      // goes (motion.md, fold in place).
      subscription: subscriptionRow
          ? SubscriptionRow(
              subscriptions: subscriptions,
              chosen: movesTo ?? runsOnSubscription,
              runsOn: runsOnSubscription,
              pinned: pinned,
              now: ref.watch(clockProvider).now(),
              onChosen: (picked) => next != null
                  ? actions.pickAgent(chat, next.onSubscription(picked.name))
                  : actions.moveTo(chat, picked),
              onPin: next != null
                  ? null
                  : (pin) => actions.pin(chat, pinned: pin),
            )
          : null,
      foot: TextSpan(
        text:
            refused ??
            (next != null
                ? takesOverFoot(agents.of(next.kind), agents.of(own))
                : subscriptionWords ?? '$picked Other chats keep theirs.'),
      ),
    );
  }
}

/// What a card's Role row offers ([RunsOnCard]): [roles], as the server
/// listed those its chat can take, null while it hasn't, after No role
/// unless it offers [none], and while they're read, [ahead], then still
/// bars where the rest will be; [chosen] marked, by its name, null for none; a
/// pick tells [onChosen] the role's name, or null for No role; a new
/// chat's [teams] under them, then Empty, a pick telling [onTeam] the
/// template, null for Empty; and Roles and teams…, [onRolesAndTeams],
/// which opens it at the project whose roles they are, none without it,
/// as a team's member's.
@immutable
class RoleChoice {
  const RoleChoice({
    required this.roles,
    required this.chosen,
    required this.onChosen,
    this.none = true,
    this.ahead,
    this.unread = false,
    this.teams,
    this.onTeam,
    required this.onRolesAndTeams,
  });

  final List<Role>? roles;
  final String? chosen;
  final ValueChanged<String?> onChosen;

  /// Whether No role heads them: a chat's and a team's coordinator's, not
  /// a member's, as each member runs in a role (agents.md, *Templates*).
  final bool none;

  /// The role it offers while [roles] are read, as a new chat's offers
  /// Coordinator ([rolesToGive]), still bars under it where the rest will
  /// be; none for a running chat's, whose dropdown shows the bars alone
  /// (A345).
  final String? ahead;

  /// Whether [roles] couldn't be read, as while the server can't be
  /// reached: nothing more comes, so no still bars stand for them (A345).
  final bool unread;

  final List<TeamTemplate>? teams;
  final ValueChanged<TeamTemplate?>? onTeam;
  final VoidCallback? onRolesAndTeams;
}

/// Who an agent's card is for, as its title says it ([RunsOnCard.title]):
/// [name], with its [face] at the size given, on a ring of the colour
/// given, and [where] it is, muted; its name editing in place, as a new
/// chat's does, when it takes another ([onRename]).
@immutable
class CardTitle {
  const CardTitle({
    required this.name,
    required this.face,
    this.where,
    this.onRename,
    this.refuses,
  });

  /// [chat]'s, by [name], its role's or its own: its avatar, in its
  /// project, or nowhere for a chat in no project.
  CardTitle.ofChat(String name, Chat chat)
    : this(
        name: name,
        face: (size, ring) =>
            ChatAvatar(chat: chat, size: size, dot: false, ring: ring),
        where: _WhoIn.whereOf(chat),
      );

  final String name;
  final Widget Function(double size, Color ring) face;
  final String? where;
  final ValueChanged<String>? onRename;

  /// Why a name you typed can't be its, said under its field
  /// ([NameInPlace.refuses]).
  final String? Function(String typed)? refuses;
}

/// The one card for what an agent runs on (picker.md, *The card has four
/// rows*; design page 28's `.ag3`; other-agents/p6 A, p7 A): a running
/// chat's, a new chat's, a new team's member's and a role's file's (A90).
///
/// Its [title] stands clear of its rows: who it is, its role or its chat's
/// name, in its project; on the phone's sheet, under the chat's avatar.
/// Then its rows, each named at its start, [apart] from line to line (the
/// owner, 2026-12-07: "The avatar model/effort/role selection dialog was
/// supposed to be a bit smaller. Seems there is too much space in-between
/// each option"; picker.md):
/// - **Role,** with [role], first, as a role can change the agent and its
///   model, which stay yours to change after it (the owner, 2026-12-16;
///   A345): the role's name, which opens the roles as a dropdown; with no
///   role, Add a role. It stands from the start, its roles read or not, so
///   that nothing under it moves as they come. None on a role's file's
///   card, which is the role, nor on a member's from New team's row on the
///   desktop, where its role is the row's own chip, before Runs on
///   (agents.md, *Templates*). Under it, or where it would stand, [notHere]
///   says that the agent it names isn't on the PC, opening in place.
/// - **Agent:** [kind], by its mark and its name, with its [version] when
///   known; locked while [onKind] is null, as a running chat's on a server
///   that can't move it; else a dropdown of the agents on the PC that
///   [offersKind] keeps, and choosing one redraws the rows with its models
///   and efforts (A458). A file's ([ofFile]) holds every agent, as it can be
///   meant for another computer, and one that isn't on this PC says so
///   (A652).
/// - **Model:** tabs for [lists]' models, [model] marked, among them where
///   none is it, and ⋯ for the rest, which turns them into a search
///   ([_ModelRow]).
/// - **Effort:** a slider with a stop for each effort [model] takes
///   ([AgentModels.effortsOf]), its thumb on [effort], stepping from light
///   gray to dark between its stops; none for a model that takes none.
/// - **Subscription,** with [subscription]: its row, opening in place as it
///   comes ([SubscriptionRow]).
///
/// A click on any value picks it, and the card stays open for the others.
/// [foot] says when a pick counts, under a line.
///
/// One [standing] in a new chat's area stands there on its line alone, and
/// on the phone spans that area at its sheet's sizes ([SheetSized]); else
/// it floats from its avatar.
class RunsOnCard extends ConsumerWidget {
  const RunsOnCard({
    super.key,
    required this.kind,
    this.standing = false,
    this.onKind,
    this.offersKind,
    this.ofFile = false,
    this.version,
    this.title,
    this.role,
    this.notHere,
    required this.lists,
    required this.model,
    required this.effort,
    required this.onModel,
    required this.onEffort,
    this.subscription,
    required this.foot,
    this.action,
    this.outlined = true,
  });

  final AgentKind kind;

  /// Whether it stands in a new chat's area from the start (picker.md, *A
  /// new chat*; design page 70's `.ncard.inl`; A262), rather than floating
  /// from its avatar.
  final bool standing;

  /// Takes another agent, chosen from its dropdown; null for one locked, as
  /// a running chat keeps its own on a server that can't move it (A458).
  final ValueChanged<AgentKind>? onKind;

  /// Whether its dropdown offers an agent, all those on the PC for none
  /// ([AgentValue.offers]).
  final bool Function(AgentDescriptor agent)? offersKind;

  /// Whether what it picks is written to a file, a role's or a template's,
  /// rather than started here ([AgentValue.ofFile]).
  final bool ofFile;

  /// The version its agent runs, as `2.1.330`; none while unknown, and
  /// for one that runs nowhere yet.
  final String? version;

  /// Who it is, as its title says it: a chat's, by its name, in its
  /// project, its avatar heading the phone's sheet; a new team's member's,
  /// on the phone, by its face and its name, which edits in place; none
  /// for a card that says no one's, as a member's on the desktop, which
  /// its row names.
  final CardTitle? title;

  final RoleChoice? role;

  /// That the agent its role, or its team's template, names isn't on the PC,
  /// so that it starts on [kind] ([notHereLine]; A652); null while it is.
  final String? notHere;

  /// [kind]'s models and efforts, while the server lists them.
  final AgentModels? lists;

  /// The model and the effort marked: what it runs on or what waits, or
  /// what it starts on; either null where none is known, as an agent's own
  /// the server doesn't name, which marks none in its row.
  final String? model;
  final String? effort;

  /// Takes the model picked, with the effort that goes with it
  /// ([AgentModels.effortWith]): [effort] where it takes it, else the
  /// highest it takes below it, else its lowest; `''`, none, where it
  /// takes none; null where [effort] is null.
  final void Function(String model, String? effort) onModel;
  final ValueChanged<String> onEffort;

  final Widget? subscription;
  final InlineSpan foot;

  /// What its foot holds at its end, as an ask's sheet's Start (A392); none
  /// for none.
  final Widget? action;

  /// Whether it stands outlined on its own ground ([MenuPanel.outlined]).
  final bool outlined;

  /// How wide it is (`.ag3`).
  static const width = 376.0;

  /// The least room its rows' labels take (`.pk3`'s first column).
  static const labels = 52.0;

  /// How far apart its rows stand on the desktop, from line to line
  /// (design page 70; A262).
  static const apart = 36.0;

  /// How tall a row's line is on the desktop, as a value is.
  static const _line = 30.0;

  /// The room between a row's label and its value; between its rows, so
  /// that they stand [apart] on the desktop, and as near at the phone's
  /// sizes; and under its title, clear of its rows as before they drew
  /// nearer (n22: "The app has a calm and comfortable UI").
  static const _beside = 12.0;
  static const _between = apart - _line;
  static const _underTitle = 16.0;

  /// How tall a row's line is, on which its label stands: as a value is
  /// on the desktop, and at the phone's sheets' sizes as a thumb's tabs in
  /// their well.
  static double lineOf(BuildContext context) =>
      Popover.sheetSized(context) ? Tabs.inWell(SheetSizes.tabs) : _line;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    // At the phone's sizes in its sheet, or standing in its chat area.
    final sheet = Popover.sheetSized(context);
    final inSheet = Popover.inSheet(context);
    final lists = this.lists;
    final agent = ref.watch(agentProvider(kind));
    final role = this.role;
    final title = this.title;
    final titled = title != null && !inSheet;
    final inset = inSheet ? MenuPanel.wordsInset(context) : 14.0;
    final labelStyle = TextStyle(
      fontSize: sheet ? SheetSizes.words : FontSizes.s,
      height: 1,
      color: palette.ink3,
    );
    // The labels' column is as wide as its widest label, at least the
    // page's, as Subscription needs more (the limits page's `.pk3`).
    // A row with nothing to offer stands out, as an agent's list a role's
    // model alone makes, with no efforts (model_lists.dart). Its models
    // offer something while it lists any, its tabs all retired too.
    final models = lists?.models ?? const <String>[];
    final offersModels =
        models.isNotEmpty || (lists?.listed?.isNotEmpty ?? false);
    final efforts = lists?.effortsOf(model) ?? const <String>[];
    final names = [
      if (role != null) 'Role',
      'Agent',
      if (offersModels) 'Model',
      if (efforts.isNotEmpty) 'Effort',
      if (subscription != null) 'Subscription',
    ];
    final labelWidth = math.max(
      labels,
      names.map((name) => _widthOf(context, name, labelStyle)).reduce(math.max),
    );
    final line = lineOf(context);
    // A row: its label at its start, on its line, then its value; a value
    // that's words starts its ground 8 px out, its words in line with the
    // others' (`.val`'s margin).
    Widget row(
      String label,
      Widget value, {
      bool words = false,
      bool under = false,
    }) {
      final named = SizedBox(
        width: labelWidth,
        height: line,
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text(label, maxLines: 1, style: labelStyle),
        ),
      );
      // Tabs and a slider, which take the row's width, stand [under] their
      // label where it leaves them too little beside it. The value stays the
      // one it was as its row turns, as its search folding away does.
      return Padding(
        padding: const EdgeInsets.only(top: _between),
        child: Flex(
          direction: under ? Axis.vertical : Axis.horizontal,
          mainAxisSize: under ? MainAxisSize.min : MainAxisSize.max,
          crossAxisAlignment: under
              ? CrossAxisAlignment.stretch
              : CrossAxisAlignment.start,
          children: [
            named,
            SizedBox(width: words ? _beside - _CardValue.inset : _beside),
            // A value that's words is as wide as they are, so that it takes
            // the pointer where it's drawn alone.
            Flexible(
              flex: under ? 0 : 1,
              fit: words ? FlexFit.loose : FlexFit.tight,
              child: value,
            ),
          ],
        ),
      );
    }

    final modelRow = lists != null && offersModels
        ? _ModelRow(
            agent: agent.name,
            lists: lists,
            chosen: model,
            line: line,
            tabs: sheet ? SheetSizes.tabs : 24,
            // What it carries is the current model's own effort,
            // none where that model doesn't take the one shown,
            // whatever it came from (the owner's ruling, A191).
            onChosen: (picked) {
              if (picked != model) {
                onModel(
                  picked,
                  lists.effortWith(
                    picked,
                    effort == null ? null : lists.effortAt(model, effort),
                  ),
                );
              }
            },
          )
        : null;
    // Its rows, [room] wide. On the phone, its tabs and its slider stand
    // under their labels where the text is larger, which leaves them too
    // little beside those (A496), and where a model's name would be cut
    // there, as on a narrow phone (L657).
    Widget rows(BuildContext context, double room) {
      final under =
          TextSize.larger(context) ||
          sheet &&
              modelRow != null &&
              modelRow.leastWidthIn(context) > room - labelWidth - _beside;
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // First, as a role can change the agent and its model
          // (A345), and there from the start, so that nothing under
          // it moves as its roles are read.
          if (role != null) row('Role', RoleValue(role: role), words: true),
          Fold(
            child: switch (notHere) {
              final words? => Padding(
                padding: EdgeInsets.only(
                  left: labelWidth + _beside,
                  bottom: _between,
                ),
                child: Text(
                  words,
                  style: TextStyle(
                    fontSize: sheet ? FontSizes.m : FontSizes.xs,
                    height: 1.4,
                    color: palette.ink3,
                  ),
                ),
              ),
              null => null,
            },
          ),
          row(
            'Agent',
            AgentValue(
              agent: agent,
              version: version,
              onKind: onKind,
              offers: offersKind,
              ofFile: ofFile,
            ),
            words: true,
          ),
          if (modelRow != null) row('Model', modelRow, under: under),
          // A model that takes no effort has no slider, which folds
          // away as it's picked, and opens in as another is.
          Fold(
            child: efforts.isEmpty
                ? null
                : row(
                    'Effort',
                    StairSlider(
                      values: efforts,
                      chosen: effort,
                      label: 'Effort',
                      large: sheet,
                      onChosen: onEffort,
                    ),
                    under: under,
                  ),
          ),
          Fold(
            child: switch (subscription) {
              final subscription? => row(
                'Subscription',
                subscription,
                under: under,
              ),
              null => null,
            },
          ),
        ],
      );
    }

    return MenuPanel(
      // Standing in the phone's chat area, as wide as that area gives it.
      width: standing && FormFactor.of(context) == FormFactor.phone
          ? double.infinity
          : width - 2,
      raised: !standing,
      outlined: outlined,
      sheetTitle: title == null
          ? null
          : SheetTitle(
              title: Row(
                spacing: 10,
                children: [
                  title.face(28, palette.surface),
                  Flexible(
                    child: _WhoIn(
                      name: title.name,
                      where: title.where,
                      whereStyle: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w400,
                        color: palette.ink3,
                      ),
                      gap: 10,
                      onRename: title.onRename,
                      refuses: title.refuses,
                    ),
                  ),
                ],
              ),
            ),
      children: [
        // Who it is (`.ag-who`), clear of the rows: its role or its name,
        // then its project, muted.
        if (titled)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
            child: DefaultTextStyle.merge(
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: FontSizes.m, color: palette.ink3),
              child: RouteTitle(
                child: _WhoIn(
                  name: title.name,
                  nameStyle: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: palette.ink,
                  ),
                  where: title.where,
                  gap: 7,
                  onRename: title.onRename,
                  refuses: title.refuses,
                ),
              ),
            ),
          ),
        // Another agent's rows and foot can take another height, to which
        // the card glides (motion.md, change of size).
        GlideSize(
          alignment: Alignment.topLeft,
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              inset,
              2 + (titled ? _underTitle - _between : 0),
              inset,
              _between,
            ),
            child: sheet
                ? LayoutBuilder(
                    builder: (context, room) => rows(context, room.maxWidth),
                  )
                : rows(context, double.infinity),
          ),
        ),
        GlideSize(
          alignment: Alignment.topLeft,
          child: RunsOnFoot(foot, action: action),
        ),
      ],
    );
  }

  /// How wide [label] is in [style], at the text's scale.
  static double _widthOf(BuildContext context, String label, TextStyle style) {
    final painter = TextPainter(
      text: TextSpan(
        text: label,
        style: DefaultTextStyle.of(context).style.merge(style),
      ),
      maxLines: 1,
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final width = painter.width.ceilToDouble();
    painter.dispose();
    return width;
  }
}

/// A card's Model row (picker.md, *Model*; page 28's `#pmodel`): tabs
/// for [lists]' models, [chosen] after them where none of them is it, as a
/// model picked from the rest shows among them, and ⋯ at their end while
/// the agent lists any ([AgentModels.listed]). ⋯ turns the row into a
/// search in place, as tall as the tabs' row, [line], the cursor in it
/// ([FindField.inPlace]), the agent's models dropping down under it, over
/// the card: Latest, the tabs' models, then Others, the rest in the
/// agent's order, what you type narrowing them, [chosen] checked. A pick
/// tells [onChosen], and the tabs come back, as Escape, × or a click
/// outside it brings them.
class _ModelRow extends StatefulWidget {
  const _ModelRow({
    required this.agent,
    required this.lists,
    required this.chosen,
    required this.line,
    required this.tabs,
    required this.onChosen,
  });

  /// The agent's name, as its search names its models.
  final String agent;

  final AgentModels lists;
  final String? chosen;

  /// How tall the row is, and its tabs.
  final double line;
  final double tabs;

  final ValueChanged<String> onChosen;

  /// Its tabs, ⋯ after them opening the rest ([onMore]).
  Tabs<String?> tabsIn(BuildContext context, {VoidCallback? onMore}) =>
      Tabs<String?>(
        values: [
          ...lists.models,
          if (chosen case final chosen? when !lists.models.contains(chosen))
            chosen,
        ],
        chosen: chosen,
        labelOf: (model) => model!,
        onChosen: (picked) {
          if (picked != null) onChosen(picked);
        },
        fill: true,
        keepsChosen: true,
        wraps: Popover.sheetSized(context),
        height: tabs,
        // ⋯, More models, as the card's other icons are (`.tabs .mo`).
        end: lists.listed?.isEmpty ?? true
            ? null
            : Center(
                child: IconButtonGhost(
                  glyph: Glyphs.moreAcross,
                  label: 'More models',
                  onPressed: onMore,
                ),
              ),
      );

  /// How wide its tabs stand at the least with every name whole.
  double leastWidthIn(BuildContext context) =>
      tabsIn(context).leastWidthIn(context);

  @override
  State<_ModelRow> createState() => _ModelRowState();
}

class _ModelRowState extends State<_ModelRow> {
  /// Whether the row is its search.
  var _searching = false;

  /// What you typed in it.
  var _typed = '';

  /// Whether its models are dropped down under it.
  var _dropped = false;

  /// Asks its models to drop down, once the search shows.
  final _drop = PopoverAsks();

  @override
  void dispose() {
    _drop.dispose();
    super.dispose();
  }

  /// ⋯: the row turns into its search, its models dropping down once it
  /// shows.
  void _search() {
    setState(() {
      _searching = true;
      _typed = '';
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _searching) _drop.ask();
    });
  }

  /// The tabs come back.
  void _leave() {
    if (_searching) setState(() => _searching = false);
  }

  /// Those of [models] whose name holds [typed], as a Find reads it
  /// ([findsIn]).
  static List<String> _named(Iterable<String> models, String typed) => [
    for (final model in models)
      if (findsIn(typed, [model])) model,
  ];

  @override
  Widget build(BuildContext context) {
    final lists = widget.lists;
    final chosen = widget.chosen;
    final listed = lists.listed ?? const <ListedModel>[];
    final Widget shown;
    if (_searching) {
      shown = LayoutBuilder(
        key: const ValueKey('search'),
        builder: (context, room) => Popover(
          asks: _drop,
          floats: true,
          gap: 4,
          // On the phone, short of room under the search, as in the sheet
          // over the keyboard, they drop over it instead, where there is
          // more (picker.md, *Model*); on the desktop, under it always.
          orAbove: FormFactor.of(context) == FormFactor.phone,
          onOpen: (open) {
            _dropped = open;
            if (!open) _leave();
          },
          anchor: (context, toggle) => FindField.inPlace(
            hint: "Search ${widget.agent}'s models",
            text: _typed,
            onChanged: (typed) => setState(() => _typed = typed),
            // Its models fold back up as the tabs come back.
            onLeave: () => _dropped ? toggle() : _leave(),
            leaveLabel: 'Back to the tabs',
            height: widget.line,
          ),
          panel: (context, close) => ModelMenuPanel(
            width: room.maxWidth - 2,
            latest: _named(lists.models, _typed),
            others: _named([
              for (final model in listed)
                if (!lists.models.contains(model.name)) model.name,
            ], _typed),
            chosen: chosen,
            onChosen: (model) {
              close();
              widget.onChosen(model);
            },
          ),
        ),
      );
    } else {
      shown = Center(
        key: const ValueKey('tabs'),
        child: widget.tabsIn(context, onMore: _search),
      );
    }
    return ConstrainedBox(
      constraints: BoxConstraints(
        minHeight: widget.line,
        // Its tabs take a second line where the phone leaves them no room on
        // one.
        maxHeight: Popover.sheetSized(context) ? double.infinity : widget.line,
      ),
      // The tab row turns into its search in place, and back (picker.md,
      // *Motion*).
      child: CrossFade(alignment: Alignment.centerLeft, child: shown),
    );
  }
}

/// The models that drop down under a card's search (picker.md, *Model*;
/// page 28's `.mres`), [width] wide: Latest, the tabs' models, [latest],
/// then Others, the rest in the agent's order, [others], each under its
/// head while any shows, [chosen] checked; Nothing found while none does.
/// A pick tells [onChosen].
class ModelMenuPanel extends StatelessWidget {
  const ModelMenuPanel({
    super.key,
    required this.width,
    required this.latest,
    required this.others,
    required this.chosen,
    required this.onChosen,
  });

  final double width;
  final List<String> latest;
  final List<String> others;
  final String? chosen;
  final ValueChanged<String> onChosen;

  /// The room around a head (page 28's `.ddg`).
  static const _head = EdgeInsets.fromLTRB(8, 6, 8, 2);

  @override
  Widget build(BuildContext context) {
    MenuItem item(String model) => MenuItem(
      label: model,
      chosen: model == chosen,
      onTap: () => onChosen(model),
    );
    // What you type folds away the rows it no longer names, and opens in
    // those it names again, the rest gliding to their places (motion.md).
    return MenuPanel(
      width: width,
      least: 0,
      children: [
        GlideColumn(
          children: [
            if (latest.isNotEmpty) ...[
              const SectionLabel(
                'Latest',
                key: ValueKey(('head', 'Latest')),
                padding: _head,
              ),
              for (final model in latest)
                KeyedSubtree(
                  key: ValueKey(('model', model)),
                  child: item(model),
                ),
            ],
            if (others.isNotEmpty) ...[
              const SectionLabel(
                'Others',
                key: ValueKey(('head', 'Others')),
                padding: _head,
              ),
              for (final model in others)
                KeyedSubtree(
                  key: ValueKey(('model', model)),
                  child: item(model),
                ),
            ],
            if (latest.isEmpty && others.isEmpty)
              const MenuItem.line(
                key: ValueKey(('none',)),
                label: 'No results',
              ),
          ],
        ),
      ],
    );
  }
}

/// A card's title's words in one line (`.ag-who`): [name], then [where]
/// [gap] after it, in their styles over the type around them, or [name]
/// alone for a chat in no project, which is in none ([whereOf]). Where both
/// can't stand whole, each gives up room as long as it is, its end cut, as
/// the page's flex row shrinks its parts, so that a long project's name
/// keeps within the card as a long role's does.
class _WhoIn extends StatelessWidget {
  const _WhoIn({
    required this.name,
    this.nameStyle,
    required this.where,
    this.whereStyle,
    required this.gap,
    this.onRename,
    this.refuses,
  });

  final String name;
  final TextStyle? nameStyle;
  final String? where;
  final TextStyle? whereStyle;
  final double gap;

  /// Takes the name typed in its place, which a tap on it opens
  /// ([NameInPlace]); none for a name that stays.
  final ValueChanged<String>? onRename;

  /// Why a name you typed can't be its, said under its field
  /// ([NameInPlace.refuses]).
  final String? Function(String typed)? refuses;

  /// Where [chat] is, as its card's title says it after its name: in its
  /// project, or nowhere for a chat in no project, which names none.
  static String? whereOf(Chat chat) =>
      chat.project.isEmpty ? null : 'in ${chat.project}';

  @override
  Widget build(BuildContext context) {
    Widget part(String words, TextStyle? style) => Flexible(
      // Shares the room as long as its words are: whole where both fit.
      flex: math.max(
        1,
        RunsOnCard._widthOf(context, words, style ?? const TextStyle()).ceil(),
      ),
      child: Text(
        words,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        style: style,
      ),
    );
    return Row(
      spacing: gap,
      children: [
        switch (onRename) {
          final rename? => Flexible(
            flex: math.max(
              1,
              RunsOnCard._widthOf(
                context,
                name,
                nameStyle ?? const TextStyle(),
              ).ceil(),
            ),
            child: NameInPlace(
              name: name,
              opening: name,
              style: DefaultTextStyle.of(context).style.merge(nameStyle),
              onKeep: rename,
              refuses: refuses,
            ),
          ),
          null => part(name, nameStyle),
        },
        if (where case final where?) part(where, whereStyle),
      ],
    );
  }
}

/// A card's value that's words (`.val`): [lead] before them, [label], then
/// [detail] muted, and [trailing] after; on the raised hover's ground while
/// the pointer rests on it or its dropdown is [open]. [add], it offers
/// what isn't there yet, muted, a + before it (`.val.add`); with no
/// [onTap], it's locked, in the second ink, its [tip] saying why
/// (`.val.lk`).
class _CardValue extends StatefulWidget {
  const _CardValue({
    required this.label,
    this.lead,
    this.detail,
    this.trailing,
    this.onTap,
    this.open = false,
    this.add = false,
    this.tip,
  });

  final String label;
  final GlyphData? lead;
  final String? detail;
  final GlyphData? trailing;
  final VoidCallback? onTap;
  final bool open;
  final bool add;
  final String? tip;

  /// How far its ground stands out before its words.
  static const inset = 8.0;

  @override
  State<_CardValue> createState() => _CardValueState();
}

class _CardValueState extends State<_CardValue> {
  var _hovered = false;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final sheet = Popover.sheetSized(context);
    final words = sheet ? SheetSizes.words : FontSizes.s;
    final glyph = sheet ? 16.0 : 13.0;
    final locked = widget.onTap == null;
    final ink = widget.add
        ? palette.ink3
        : locked
        ? palette.ink2
        : palette.ink;
    Widget value = StateFade(
      on: !locked && (_hovered || widget.open),
      builder: (context, t, row) => Container(
        height: RunsOnCard.lineOf(context),
        padding: const EdgeInsets.symmetric(horizontal: _CardValue.inset),
        decoration: BoxDecoration(
          color: palette.hoverRaised.withValues(
            alpha: palette.hoverRaised.a * t,
          ),
          borderRadius: BorderRadius.circular(
            Radii.control(RunsOnCard.lineOf(context)),
          ),
        ),
        child: row,
      ),
      // Another value's width glides from the last one's (motion.md,
      // change of size), as a header chip's does.
      child: GlideSize(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 7,
          children: [
            if (widget.add)
              Glyph(Glyphs.plus, size: glyph - 1, color: palette.ink3)
            else if (widget.lead case final lead?)
              Glyph(lead, size: glyph, color: palette.ink2),
            Flexible(
              child: Text(
                widget.label,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: words,
                  fontWeight: widget.add ? FontWeight.w400 : FontWeight.w500,
                  height: 1,
                  color: ink,
                ),
              ),
            ),
            if (widget.detail case final detail?)
              Text(
                detail,
                maxLines: 1,
                softWrap: false,
                style: TextStyle(
                  fontSize: words,
                  height: 1,
                  color: palette.ink3,
                ),
              ),
            if (widget.trailing case final trailing?)
              Glyph(trailing, size: glyph, color: palette.ink3),
          ],
        ),
      ),
    );
    if (widget.onTap case final onTap?) {
      value = TouchTarget(
        child: Semantics(
          button: true,
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            onEnter: (_) => setState(() => _hovered = true),
            onExit: (_) => setState(() => _hovered = false),
            child: Unselected(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onTap,
                child: value,
              ),
            ),
          ),
        ),
      );
    }
    if (widget.tip case final tip?) value = Tip(tip: tip, child: value);
    return value;
  }
}

/// A card's Agent row (`.val`, page 28's pin 2): [agent] by its mark and
/// its name, with its [version] where known; locked while [onKind] is null,
/// as a running chat keeps its own on a server that can't move it (A458);
/// else a dropdown of the agents on the PC (A652), those [offers] keeps, each
/// by its mark, the one chosen checked, a pick of another telling [onKind]
/// and closing the dropdown. With one alone to offer, the one it is, there's
/// nothing to open, and no chevron. A file's ([ofFile]) offers every agent,
/// one that isn't on the PC saying so there and in the row.
class AgentValue extends ConsumerStatefulWidget {
  const AgentValue({
    super.key,
    required this.agent,
    required this.version,
    required this.onKind,
    this.offers,
    this.ofFile = false,
  });

  final AgentDescriptor agent;
  final String? version;
  final ValueChanged<AgentKind>? onKind;

  /// Whether its dropdown offers an agent, all those on the PC for none,
  /// as a new chat's: a running chat's, those that take a chat over (A458).
  final bool Function(AgentDescriptor agent)? offers;

  /// Whether it's a file's, a role's or a template's, which can be meant for
  /// another computer: it offers every agent the registry lists.
  final bool ofFile;

  @override
  ConsumerState<AgentValue> createState() => _AgentValueState();
}

class _AgentValueState extends ConsumerState<AgentValue> {
  var _open = false;

  @override
  Widget build(BuildContext context) {
    final agent = widget.agent;
    final onKind = widget.onKind;
    if (onKind == null) {
      return _CardValue(
        label: agent.name,
        lead: agentMarkOf(agent),
        detail: widget.version,
        trailing: Glyphs.lock,
        tip: 'A running chat keeps its agent',
      );
    }
    final agents = ref.watch(agentsProvider).value ?? Agents.none;
    final offers = widget.offers;
    final offered = [
      for (final each in widget.ofFile ? agents.all : agents.here)
        if (offers == null || offers(each)) each,
    ];
    // Only a file's holds one that isn't there.
    final pc = ref.watch(thisPcProvider);
    String? away(AgentDescriptor agent) =>
        widget.ofFile && !agent.here ? 'Not on $pc' : null;
    final detail = widget.version ?? away(agent);
    if (offered.every((each) => each.kind == agent.kind)) {
      return _CardValue(
        label: agent.name,
        lead: agentMarkOf(agent),
        detail: detail,
      );
    }
    return Popover(
      gap: 2,
      outdent: -12,
      onOpen: (open) => setState(() => _open = open),
      anchor: (context, toggle) => _CardValue(
        label: agent.name,
        lead: agentMarkOf(agent),
        detail: detail,
        trailing: Glyphs.chevronDown,
        open: _open,
        onTap: toggle,
      ),
      panel: (context, close) => MenuPanel(
        children: [
          for (final each in offered)
            MenuItem(
              label: each.name,
              detail: away(each),
              lead: (size) => Glyph(
                agentMarkOf(each),
                size: size,
                color: Palette.of(context).ink2,
              ),
              chosen: each.kind == agent.kind,
              onTap: () {
                close();
                if (each.kind != agent.kind) onKind(each.kind);
              },
            ),
        ],
      ),
    );
  }
}

/// A card's Role row (`.val`, page 28's pin 3): the role's name, or Add a
/// role with none, which opens the roles as a dropdown ([RoleMenuPanel]),
/// as a sheet over the card on the phone: No role, then the project's
/// roles and yours, then a new chat's team templates, then Roles and
/// teams…, which the phone leaves out until it has Roles and teams' screen
/// (A248). A pick closes the dropdown, and the card stays open.
class RoleValue extends ConsumerStatefulWidget {
  const RoleValue({super.key, required this.role});

  final RoleChoice role;

  @override
  ConsumerState<RoleValue> createState() => _RoleValueState();
}

class _RoleValueState extends ConsumerState<RoleValue> {
  var _open = false;

  @override
  Widget build(BuildContext context) {
    final role = widget.role;
    final chosen = role.chosen;
    return LayoutBuilder(
      builder: (context, room) => Popover(
        gap: 2,
        outdent: -12,
        onOpen: (open) => setState(() => _open = open),
        anchor: (context, toggle) => _CardValue(
          label: chosen == null ? 'Add a role' : Role.labelOf(chosen),
          add: chosen == null,
          trailing: chosen == null ? null : Glyphs.chevronDown,
          open: _open,
          onTap: toggle,
        ),
        panel: (context, close) => RoleMenuPanel(
          width: math.max(RoleMenuPanel.least, room.maxWidth - 16),
          roles: role.roles,
          none: role.none,
          ahead: role.ahead,
          unread: role.unread,
          chosen: chosen,
          onChosen: (picked) {
            close();
            if (picked != chosen) role.onChosen(picked);
          },
          teams: role.teams,
          onTeam: (team) {
            close();
            role.onTeam?.call(team);
          },
          // A team's member's role offers none.
          onRolesAndTeams: switch (role.onRolesAndTeams) {
            final open? => () {
              close();
              open();
            },
            null => null,
          },
        ),
      ),
    );
  }
}

/// An agent card's Subscription row (the limits page's `#pin`; S221,
/// A166), named at its start as the card's other rows are ([RunsOnCard]):
/// the [subscriptions] it can run on, [chosen] marked, where it runs or the
/// one picked for it; a click on another moves it there at its next rest
/// ([onChosen]). One out of the window the server names, its week or
/// Grok's month (S421; [Subscription.weekOutWindow]), is grayed and takes
/// no pick, its five hours apart, and resting on it says which and when it
/// resets, at [now]. After them, the pin, on while [pinned], holds it on
/// [runsOn] through every limit; a click turns it on or off ([onPin]).
class SubscriptionRow extends StatelessWidget {
  const SubscriptionRow({
    super.key,
    required this.subscriptions,
    required this.chosen,
    required this.runsOn,
    required this.pinned,
    required this.now,
    required this.onChosen,
    required this.onPin,
  });

  final List<Subscription> subscriptions;

  /// The subscription marked, by its name.
  final String chosen;

  /// The subscription its agent runs on, by its name, which the pin holds.
  final String runsOn;

  final bool pinned;
  final DateTime now;
  final ValueChanged<Subscription> onChosen;

  /// Pins or unpins it; null for no pin, as the next agent's row has, no
  /// session of it running yet (A458).
  final ValueChanged<bool>? onPin;

  @override
  Widget build(BuildContext context) {
    final hours = Hours.of(context);
    final sheet = Popover.sheetSized(context);
    final byName = {
      for (final subscription in subscriptions) subscription.name: subscription,
    };
    final pin = pinned
        ? 'Pinned to $runsOn: unpin'
        : 'Pin to this subscription';
    return SizedBox(
      height: RunsOnCard.lineOf(context),
      child: Row(
        spacing: 6,
        children: [
          Expanded(
            child: Tabs<String?>(
              values: [
                for (final subscription in subscriptions) subscription.name,
              ],
              chosen: chosen,
              labelOf: (name) => name!,
              takes: (name) => byName[name]?.weekOutUntil == null,
              tipOf: (name) => switch (byName[name]) {
                Subscription(
                  weekOutUntil: final until?,
                  :final weekOutWindow,
                ) =>
                  'No ${weekOutWindow.word} left · resets '
                      '${tryLabel(until, now, hours)}',
                _ => null,
              },
              onChosen: (picked) {
                if (byName[picked] case final subscription?
                    when picked != chosen) {
                  onChosen(subscription);
                }
              },
              fill: true,
              wraps: TextSize.larger(context),
              height: sheet ? SheetSizes.tabs : 24,
            ),
          ),
          if (onPin case final onPin?)
            IconButtonGhost(
              glyph: Glyphs.pinTo,
              label: pin,
              small: false,
              on: pinned,
              onPressed: () => onPin(!pinned),
            ),
        ],
      ),
    );
  }
}

/// An agent card's foot (`.pk-f`): when a pick counts, under a line,
/// [text]'s bold in ink.
class RunsOnFoot extends StatelessWidget {
  const RunsOnFoot(this.text, {super.key, this.action});

  final InlineSpan text;

  /// What stands at its end, beside its words (A392), in half its room at the
  /// most; none for none.
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final sheet = Popover.sheetSized(context);
    return Container(
      margin: const EdgeInsets.only(top: 2),
      padding: Popover.inSheet(context)
          ? EdgeInsets.fromLTRB(
              MenuPanel.wordsInset(context),
              14,
              MenuPanel.wordsInset(context),
              0,
            )
          : const EdgeInsets.fromLTRB(8, 8, 8, 6),
      decoration: BoxDecoration(
        border: PixelBorder.of(context, top: BorderSide(color: palette.line)),
      ),
      child: switch ((
        Text.rich(
          text,
          style: TextStyle(
            fontSize: sheet ? FontSizes.m : FontSizes.xs,
            height: 1.4,
            color: palette.ink3,
          ),
        ),
        action,
      )) {
        (final words, final action?) => LayoutBuilder(
          builder: (context, room) => Row(
            spacing: 8,
            children: [
              Expanded(child: words),
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: room.maxWidth / 2),
                child: action,
              ),
            ],
          ),
        ),
        (final words, null) => words,
      },
    );
  }
}

/// That [agent], which [whose] names, its role or its team, isn't on the PC
/// ([RunsOnCard.notHere]; A652): "Codex, which this role names, isn't on this
/// PC", or on the PC's name, from anywhere else ([thisPcProvider]); null for
/// none.
String? notHereLine(
  WidgetRef ref,
  AgentDescriptor? agent, {
  String whose = 'role',
}) {
  final pc = ref.watch(thisPcProvider);
  return agent == null
      ? null
      : "${agent.name}, which this $whose names, isn't on $pc";
}

/// A new chat's card ([RunsOnCard]; picker.md, *A new chat*; design page
/// 70; A262), standing in its chat area from the start, with no title, as
/// its head names the chat: its role, which brings the agent, the model
/// and the effort its file names, then its agent's dropdown, which choosing
/// another agent redraws the rows with its models and efforts, its models
/// and its efforts, a model or an effort picked after the role overriding
/// it for this chat, the role kept (A345); its foot says whose they are,
/// the role's or the agent's own, and that they count from your first
/// message. On the phone it stands there at its sheet's sizes
/// ([SheetSized]).
/// In a project, its Role offers your team templates under the roles once
/// both are read, then Empty, even with none, and one picked opens New
/// team's sheet on it, in the chat's project, growing from it on the
/// desktop (navigation.md, *One + per page*; the coordinator's ruling on
/// A234), rising over the card on the phone (agents.md, *On the phone*).
/// It reads what it shows itself, and keeps it while it goes with the chat
/// that started. Roles and teams… leaves it standing where it is, under
/// the view that takes the chat area or the screen over it (L374).
class NewChatCard extends ConsumerStatefulWidget {
  const NewChatCard({
    super.key,
    this.draftOf,
    this.picksOf,
    this.teams = true,
    this.action,
    this.whenCounts = true,
    this.outlined = true,
  });

  /// The draft it picks on, and what takes its picks: the new chat's
  /// ([newChatProvider]) unless given, as New chat's in Ask an agent's
  /// sheet (A392).
  final ProviderListenable<NewChat?>? draftOf;
  final ProviderListenable<NewChatPicks>? picksOf;

  /// Whether its Role offers your team templates under the roles, as a new
  /// chat's does; an ask's sheet's starts a chat alone.
  final bool teams;

  /// What its foot holds at its end ([RunsOnCard.action]).
  final Widget? action;

  /// Whether its foot says from when its picks count, as a new chat's
  /// does: from your first message.
  final bool whenCounts;

  /// Whether it stands outlined on its own ground ([MenuPanel.outlined]).
  final bool outlined;

  @override
  ConsumerState<NewChatCard> createState() => _NewChatCardState();
}

class _NewChatCardState extends ConsumerState<NewChatCard> {
  NewChat? _draft;

  /// Asks New team's sheet open, from the team picked in Role.
  final _team = PopoverAsks();

  @override
  void dispose() {
    _team.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final set = _draft = ref.watch(widget.draftOf ?? newChatProvider) ?? _draft;
    if (set == null) return const MenuPanel(width: 298, children: []);
    final notifier = ref.read(widget.picksOf ?? newChatProvider.notifier);
    // On the agent it stands on ([NewChat.on]); while the registry is read,
    // none, drawn as an agent it doesn't describe.
    final agents = ref.watch(agentsProvider).value;
    final draft = set.on(agents);
    final kind = draft.kind ?? AgentKind.unknown;
    final lists = _listsOf(ref, kind);
    final roles = draft.roles;
    final project = draft.project;
    // Your team templates in its project, under the roles once they're
    // read too, on the phone as on the desktop (doors/p2 A); none in no
    // project, as a team runs in a project (agents.md, *Chats with no
    // project*). They're read from the start, as the card stands, so that
    // its Role opens with them whole (L215).
    final teamsRead = project == null
        ? null
        : ref.watch(teamsToStartProvider(project.id)).value;
    final teams = roles == null || !widget.teams ? null : teamsRead;
    final card = RunsOnCard(
      kind: kind,
      standing: true,
      onKind: notifier.runOn,
      notHere: notHereLine(ref, draft.roleNotHere(agents ?? Agents.none)),
      role: RoleChoice(
        roles: roles,
        ahead: Role.coordinator,
        unread: draft.rolesUnread,
        chosen: draft.role,
        onChosen: notifier.chooseRole,
        teams: teams,
        onTeam: (team) {
          if (project == null) return;
          ref
              .read(newTeamProvider.notifier)
              .openOn(team, project: project, folder: draft.folder);
          _team.ask();
        },
        // At the project its chip chose, whose roles these are: the view
        // takes the chat area on the desktop, leaving the new chat, its
        // card standing in it still (L374); on the phone a screen of its
        // own over it, which Back takes off, its Role as it was (agents.md,
        // *On the phone*).
        onRolesAndTeams: FormFactor.of(context) == FormFactor.phone
            ? () => ref.read(rolesViewProvider.notifier).openOver(project)
            : () => ref.read(rolesViewProvider.notifier).openAt(project),
      ),
      lists: lists,
      model: draft.modelOf(lists),
      effort: draft.effortOf(lists),
      // Its effort too, where the model doesn't take the one it shows
      // (picker.md, *Effort*). A pick keeps the id its tab showed (A350).
      onModel: (model, effort) {
        notifier.pickModel(lists?.pickOf(model) ?? model);
        if (effort != null && effort != draft.effortOf(lists)) {
          notifier.pickEffort(effort);
        }
      },
      onEffort: notifier.pickEffort,
      foot: _whose(
        draft,
        ref.watch(agentProvider(kind)),
        Palette.of(context),
        whenCounts: widget.whenCounts,
      ),
      action: widget.action,
      outlined: widget.outlined,
    );
    // New team's sheet stands in the card, so that it closes no more than
    // itself, and takes no room in it.
    final stack = Stack(
      children: [
        card,
        Positioned(left: 0, top: 0, child: NewTeamPopover(asks: _team)),
      ],
    );
    return FormFactor.of(context) == FormFactor.phone
        ? SheetSized(child: stack)
        : stack;
  }

  /// Whose model and effort the rows start on, the role's or the agent's
  /// own, [agent], and from when they count; and, for an agent whose
  /// launch on a model or an effort saves it as your default, that the
  /// one its launch names becomes yours ([pickFoot]; L446).
  static InlineSpan _whose(
    NewChat draft,
    AgentDescriptor agent,
    Palette palette, {
    bool whenCounts = true,
  }) {
    // Without [whenCounts], whose they are alone, as an ask's sheet's foot
    // says it beside its Start (design page 98 v8).
    final first = whenCounts ? ' From your first message.' : '';
    final name = agent.name;
    final named = whenCounts
        ? ' ${pickFoot(agent, from: 'From your first message', launch: true)}'
        : '';
    if (draft.roleFile case final role?
        when role.model != null || role.effort != null) {
      return TextSpan(
        children: [
          const TextSpan(text: "The role's: "),
          TextSpan(
            text: _labelOf(agent, role.model, role.effort),
            style: TextStyle(fontWeight: FontWeight.w600, color: palette.ink),
          ),
          TextSpan(text: '.$named'),
        ],
      );
    }
    if (draft.role != null) {
      return TextSpan(
        text: draft.picked
            ? 'This role sets no $name model.$named'
            : 'This role sets no $name model, so it uses '
                  "$name's default. Only each model's latest version is "
                  'listed.$first',
      );
    }
    return TextSpan(
      text: draft.picked
          ? named.trimLeft()
          : "No role: uses $name's default.$first",
    );
  }
}

/// What an agent runs on, as a role or a team's member names it, in one
/// line, as resting on an agent's avatar shows it (design page 17, Roles
/// and teams, A team): its agent by its name, then its model and its
/// effort where they're named, `Codex · astra · xhigh`; none for `''`, as
/// a model that takes none has, `Claude · Haiku 4.5`.
String runsOnLine(AgentDescriptor agent, String? model, String? effort) => [
  agent.name,
  ?model,
  if (effort != null && effort.isNotEmpty) effort,
].join(' · ');

/// The agents' models and efforts the server lists for [agent], if any,
/// for a card that reads them.
AgentModels? listsFor(WidgetRef ref, AgentKind agent) => _listsOf(ref, agent);
