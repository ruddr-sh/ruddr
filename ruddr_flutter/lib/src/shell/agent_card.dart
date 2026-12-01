import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/agents.dart';
import '../model/chat.dart';
import '../model/machine.dart' show Subscription;
import '../model/role.dart';
import '../theme/form_factor.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/chips.dart';
import '../widgets/fold.dart';
import '../widgets/glide_size.dart';
import '../widgets/glyph.dart';
import '../widgets/popover.dart';
import '../widgets/stair_slider.dart';
import '../widgets/state_fade.dart';
import '../widgets/tip.dart';
import '../widgets/touch_target.dart';
import '../widgets/unselected.dart';
import '../widgets/whole_pixels.dart';
import 'chat_avatar.dart';
import 'kept_asks.dart';
import 'machine_state.dart' show machineProvider;
import 'new_chat.dart';
import 'role_menu.dart';
import 'roles_view.dart' show rolesViewProvider;
import 'time.dart' show clockProvider, tryLabel;

// The agent's card (picker.md; design page 28): what it runs on lives with
// it, out of sight until you rest on its avatar or open its card.

/// What you picked for each chat's agent to run on, kept from your pick
/// until the server answers ([KeptAsks]): the card's rows mark it at once.
final keptPicksProvider = NotifierProvider<KeptPicks, Map<ChatId, RunsOn>>(
  KeptPicks.new,
);

class KeptPicks extends KeptAsks<RunsOn> {
  /// Has [chat]'s agent run on [runsOn] ([Backend.pick]).
  void pick(ChatId chat, RunsOn runsOn) => ask(
    chat,
    runsOn,
    () => ref.read(backendProvider).pick(chat, runsOn),
    doing: "while picking what a chat's agent runs on",
  );
}

/// The role you gave each chat, kept from your pick until the server
/// answers ([KeptAsks]): the card's role row marks it at once (L215).
final keptRolesProvider = NotifierProvider<KeptRoles, Map<ChatId, TakenRole>>(
  KeptRoles.new,
);

class KeptRoles extends KeptAsks<TakenRole> {
  /// Gives [chat] [role], a role's name or null for none
  /// ([Backend.setRole]): its agent takes it at its next idle moment, or as
  /// it resumes; its own role again calls off one waiting.
  void give(ChatId chat, String? role) => ask(
    chat,
    TakenRole(role),
    () => ref.read(backendProvider).setRole(chat, role),
    doing: 'while giving a chat a role',
  );
}

/// The subscription you picked for each chat's agent to move to, by its
/// name, kept from your pick until the server answers ([KeptAsks]): its
/// card's Subscription row marks it at once (S221; A166).
final keptSubscriptionsProvider =
    NotifierProvider<KeptSubscriptions, Map<ChatId, String>>(
      KeptSubscriptions.new,
    );

class KeptSubscriptions extends KeptAsks<String> {
  /// Has [chat]'s agent move to [subscription] at its next rest
  /// ([Backend.pickSubscription]).
  void pick(ChatId chat, Subscription subscription) => ask(
    chat,
    subscription.name,
    () => ref.read(backendProvider).pickSubscription(chat, subscription),
    doing: "while moving a chat's agent to another subscription",
  );
}

/// Whether you pinned each chat to its subscription, or unpinned it, kept
/// from your click until the server answers ([KeptAsks]): its card's pin
/// shows it at once (S221; A166).
final keptPinsProvider = NotifierProvider<KeptPins, Map<ChatId, bool>>(
  KeptPins.new,
);

class KeptPins extends KeptAsks<bool> {
  /// Pins [chat] to the subscription its agent runs on, or, not [pinned],
  /// unpins it ([Backend.pinSubscription]).
  void pin(ChatId chat, {required bool pinned}) => ask(
    chat,
    pinned,
    () => ref.read(backendProvider).pinSubscription(chat, pinned: pinned),
    doing: 'while pinning a chat to its subscription',
  );
}

/// What resting on [chat]'s avatar says (design page 12): its role, its
/// agent, [agent], by its descriptor's name (A147), and what it runs on,
/// `coordinator · Claude · Opus · max`; while a
/// pick waits, what comes and when, then what runs until then, `Opus · high
/// from its next turn · Opus · max until then`, or from its resume, paused.
/// A role that waits says itself the same way, before what it runs on when
/// both wait (L215): `reviewer · Opus · high from its next turn ·
/// coordinator · Opus · max until then`, no role as `no role`.
String agentTip(Chat chat, AgentDescriptor agent) {
  final runsOn = chat.runsOn;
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

/// Each ask to open a chat's agent's card, by its chat, a new chat's by
/// [NewChat.id] (A175; shortcuts.md, *The box's four lists*): /model and
/// /effort typed whole in its box open the card, which does what they do.
/// Each ask opens it once.
final agentCardAsksProvider = NotifierProvider<AgentCardAsks, Map<ChatId, int>>(
  AgentCardAsks.new,
);

class AgentCardAsks extends Notifier<Map<ChatId, int>> {
  @override
  Map<ChatId, int> build() => const {};

  /// Opens [chat]'s agent's card, where its door shows.
  void ask(ChatId chat) => state = {...state, chat: (state[chat] ?? 0) + 1};
}

/// The subscriptions the machine lists, compared by what an agent's card
/// shows of them alone, each one's name, its id and its week's end, so
/// that a reading of their usage, their chats or when they were read
/// rebuilds no card.
@immutable
class _Subscriptions {
  const _Subscriptions(this.all);

  final List<Subscription> all;

  static Object _shown(Subscription subscription) =>
      (subscription.name, subscription.id, subscription.weekOutUntil);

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
/// whose week is out, until when at [now], its five hours apart, "Main has
/// no week left until Mon 11:00", on the phone as on the desktop. Null
/// where it runs, unpinned with no pick waiting, with no week out: the
/// model's words stay.
String? subscriptionFoot({
  required String runsOn,
  required String? movesTo,
  required bool pinned,
  required bool paused,
  required List<Subscription> subscriptions,
  required DateTime now,
}) {
  final out = [
    for (final subscription in subscriptions)
      if (subscription.weekOutUntil case final until?)
        '${subscription.name} has no week left until ${tryLabel(until, now)}.',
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

/// [chat]'s agent's avatar in its header, the door to its card (picker.md,
/// *It lives with the agent*; design page 28): resting on it names what it
/// runs on, on the desktop; a click opens the card under it, a tap on the
/// phone as a sheet, and so does an ask from its box
/// ([agentCardAsksProvider]). A ring on it says a pick waits. Its card
/// opens while the server lists none of its agent's models, or its row says
/// nothing of what it runs on, too: its Agent and Role rows alone then
/// ([AgentCard]).
class AgentAvatar extends ConsumerWidget {
  const AgentAvatar({
    super.key,
    required this.chat,
    required this.ring,
    this.size = 24,
  });

  final Chat chat;

  /// The ground it sits on.
  final Color ring;

  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final avatar = ChatAvatar(
      chat: chat,
      size: size,
      dot: false,
      waits: true,
      ring: ring,
    );
    // The roles, the models and the efforts its card offers, read while
    // its avatar shows, so that its card opens with them whole (L215).
    ref.watch(rolesToTakeProvider(chat.projectId));
    _listsOf(ref, chat.kind);
    final tip = agentTip(chat, ref.watch(agentProvider(chat.kind)));
    Widget tipped(Widget child) => FormFactor.of(context) == FormFactor.phone
        ? child
        : Tooltip(message: tip, child: child);
    return CardDoor(
      label: tip,
      tipped: tipped,
      openOn: ref.watch(agentCardAsksProvider.select((asks) => asks[chat.id])),
      card: (context) => AgentCard(chat: chat.id),
      child: avatar,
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
    required this.tipped,
    required this.card,
    required this.child,
    this.openOn,
  });

  /// What a screen reader names it.
  final String label;

  /// Wraps it in its tip, as its place has it.
  final Widget Function(Widget child) tipped;

  final WidgetBuilder card;
  final Widget child;

  /// Opens its card each time it changes, as an ask from its chat's box
  /// does ([agentCardAsksProvider]).
  final Object? openOn;

  @override
  Widget build(BuildContext context) => Popover(
    gap: 10,
    outdent: 6,
    openOn: openOn,
    anchor: (context, toggle) => tipped(
      AvatarButton(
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
    ),
    panel: (context, close) => card(context),
  );
}

/// [chat]'s agent's card ([RunsOnCard]): who it is, in its project, then
/// its agent, locked with its version, its role, its models and its
/// efforts, and with two subscriptions or more its subscription; the ones
/// it runs on marked, or the pick that waits. A click on any picks it, and
/// the card stays open for the others (picker.md). Its foot says when a
/// pick counts.
class AgentCard extends ConsumerWidget {
  const AgentCard({super.key, required this.chat});

  final ChatId chat;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final row = ref.watch(
      chatsProvider.select(
        (chats) => chats.value?.where((each) => each.id == chat).firstOrNull,
      ),
    );
    final lists = row == null ? null : _listsOf(ref, row.kind);
    final kept = ref.watch(keptPicksProvider.select((kept) => kept[chat]));
    final shown = kept ?? row?.pick ?? row?.runsOn;
    // The roles it can be given, and the one marked: what you picked, or
    // what waits, else its own (L215).
    final roles = row == null
        ? null
        : ref.watch(rolesToTakeProvider(row.projectId)).value;
    final keptRole = ref.watch(keptRolesProvider.select((kept) => kept[chat]));
    final role = switch (keptRole ?? row?.takesRole) {
      final taken? => taken.role,
      null => row?.role,
    };
    // When a pick counts (picker.md, When a pick applies).
    final when = (row?.paused ?? false) ? 'its resume' : 'its next turn';
    final sheet = Popover.inSheet(context);
    // The subscription it runs on, among those it can move to, shown only
    // with two or more, for an agent that takes one (the limits page's
    // `#pin`, pin 1): the one you picked marked while it waits, and its
    // pin, as you clicked them until the server answers.
    final subscriptions = ref
        .watch(
          machineProvider.select(
            (machine) =>
                _Subscriptions(machine.value?.subscriptions ?? const []),
          ),
        )
        .all;
    final runsOnSubscription = row?.subscription;
    final keptSubscription = ref.watch(
      keptSubscriptionsProvider.select((kept) => kept[chat]),
    );
    final keptPin = ref.watch(keptPinsProvider.select((kept) => kept[chat]));
    final movesTo = switch (keptSubscription ?? row?.subscriptionPick) {
      final to? when to != runsOnSubscription => to,
      _ => null,
    };
    final pinned = keptPin ?? row?.pinned ?? false;
    final subscriptionRow =
        row != null && runsOnSubscription != null && subscriptions.length > 1;
    final subscriptionWords = subscriptionRow
        ? subscriptionFoot(
            runsOn: runsOnSubscription,
            movesTo: movesTo,
            pinned: pinned,
            paused: row.paused,
            subscriptions: subscriptions,
            now: ref.watch(clockProvider).now(),
          )
        : null;
    return RunsOnCard(
      kind: row?.kind ?? AgentKind.unknown,
      // A running chat keeps its agent (other-agents.md, *The contract*).
      version: row?.agentVersion?.runs,
      title: row == null ? null : (name: row.role ?? row.name, chat: row),
      role: row == null || roles == null
          ? null
          : RoleChoice(
              roles: roles,
              chosen: role,
              onChosen: (picked) =>
                  ref.read(keptRolesProvider.notifier).give(chat, picked),
              // At the chat's project, whose roles these are.
              onRolesAndTeams: () =>
                  ref.read(rolesViewProvider.notifier).openFor(row),
            ),
      // Its models and efforts while it runs on one the server names.
      lists: shown == null ? null : lists,
      model: shown?.model,
      effort: shown?.effort,
      onModel: (model) => ref
          .read(keptPicksProvider.notifier)
          .pick(chat, RunsOn(model, shown!.effort)),
      onEffort: (effort) => ref
          .read(keptPicksProvider.notifier)
          .pick(chat, RunsOn(shown!.model, effort)),
      // It opens in place as a second subscription comes, and folds as it
      // goes (motion.md, fold in place).
      subscription: subscriptionRow
          ? SubscriptionRow(
              subscriptions: subscriptions,
              chosen: movesTo ?? runsOnSubscription,
              runsOn: runsOnSubscription,
              pinned: pinned,
              now: ref.watch(clockProvider).now(),
              onChosen: (picked) => ref
                  .read(keptSubscriptionsProvider.notifier)
                  .pick(chat, picked),
              onPin: (pin) =>
                  ref.read(keptPinsProvider.notifier).pin(chat, pinned: pin),
            )
          : null,
      foot: TextSpan(
        text:
            subscriptionWords ??
            (sheet
                ? 'A tap picks from $when. Other chats keep theirs.'
                : 'From $when. Other chats keep theirs.'),
      ),
    );
  }
}

/// What a card's Role row offers ([RunsOnCard]): [roles], as the server
/// listed those its chat can take, null while it hasn't; [chosen] marked,
/// by its name, null for none; a pick tells [onChosen] the role's name, or
/// null for No role; and Roles and teams…, [onRolesAndTeams], which opens
/// it at the project whose roles they are.
@immutable
class RoleChoice {
  const RoleChoice({
    required this.roles,
    required this.chosen,
    required this.onChosen,
    required this.onRolesAndTeams,
  });

  final List<Role>? roles;
  final String? chosen;
  final ValueChanged<String?> onChosen;
  final VoidCallback onRolesAndTeams;
}

/// The one card for what an agent runs on (picker.md, *The card has four
/// rows*; design page 28's `.ag3`; other-agents/p6 A, p7 A): a running
/// chat's, a new chat's, a new team's member's and a role's file's (A90).
///
/// Its [title] stands clear of its rows: who it is, its role or its chat's
/// name, in its project; on the phone's sheet, under the chat's avatar.
/// Then its rows, each named at its start, with room between them (n22:
/// "The app has a calm and comfortable UI"):
/// - **Agent:** [kind], by its mark and its name; locked with its
///   [version] when known while [onKind] is null, as a running chat's;
///   else a dropdown of the agents installed, and choosing one redraws the
///   rows with its models and efforts.
/// - **Role,** with [role]: the role's name, which opens the roles as a
///   dropdown; with no role, Add a role.
/// - **Model:** tabs for [lists]' models, [model] marked.
/// - **Effort:** a slider with a stop for each of [lists]' efforts, its
///   thumb on [effort], stepping from light gray to dark between its stops.
/// - **Subscription,** with [subscription]: its row, opening in place as it
///   comes ([SubscriptionRow]).
///
/// A click on any value picks it, and the card stays open for the others.
/// [foot] says when a pick counts, under a line.
class RunsOnCard extends ConsumerWidget {
  const RunsOnCard({
    super.key,
    required this.kind,
    this.onKind,
    this.version,
    this.title,
    this.role,
    required this.lists,
    required this.model,
    required this.effort,
    required this.onModel,
    required this.onEffort,
    this.subscription,
    required this.foot,
  });

  final AgentKind kind;

  /// Takes another agent, chosen from its dropdown; null for one locked, as
  /// a running chat keeps its own.
  final ValueChanged<AgentKind>? onKind;

  /// The version its locked agent runs, as `2.1.330`; none while unknown.
  final String? version;

  /// Who it is, by [name], and the chat whose project it is in and whose
  /// avatar heads the phone's sheet; none for a card that isn't a chat's,
  /// as a new team's member's.
  final ({String name, Chat chat})? title;

  final RoleChoice? role;

  /// [kind]'s models and efforts, while the server lists them.
  final AgentModels? lists;

  /// The model and the effort marked: what it runs on or what waits, or
  /// what it starts on; either null where none is known, as an agent's own
  /// the server doesn't name, which marks none in its row.
  final String? model;
  final String? effort;

  final ValueChanged<String> onModel;
  final ValueChanged<String> onEffort;

  final Widget? subscription;
  final InlineSpan foot;

  /// How wide it is (`.ag3`).
  static const width = 376.0;

  /// The least room its rows' labels take (`.pk3`'s first column).
  static const labels = 52.0;

  /// The room between a row's label and its value, and between its rows.
  static const _beside = 12.0;
  static const _between = 16.0;

  /// How tall a row's line is, on which its label stands: as a value is
  /// on the desktop, and in the phone's sheet as a thumb's tabs in their
  /// well.
  static double lineOf(BuildContext context) =>
      Popover.inSheet(context) ? Tabs.inWell(SheetSizes.tabs) : 30;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final sheet = Popover.inSheet(context);
    final lists = this.lists;
    final agent = ref.watch(agentProvider(kind));
    final role = this.role;
    final title = this.title;
    final inset = sheet ? MenuPanel.wordsInset(context) : 14.0;
    final labelStyle = TextStyle(
      fontSize: sheet ? SheetSizes.words : FontSizes.s,
      height: 1,
      color: palette.ink3,
    );
    // The labels' column is as wide as its widest label, at least the
    // page's, as Subscription needs more (the limits page's `.pk3`).
    // A row with nothing to offer stands out, as an agent's list a role's
    // model alone makes, with no efforts (model_lists.dart).
    final models = lists?.models ?? const <String>[];
    final efforts = lists?.efforts ?? const <String>[];
    final names = [
      'Agent',
      if (role != null) 'Role',
      if (models.isNotEmpty) 'Model',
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
    Widget row(String label, Widget value, {bool words = false}) => Padding(
      padding: const EdgeInsets.only(top: _between),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: labelWidth,
            height: line,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(label, maxLines: 1, style: labelStyle),
            ),
          ),
          SizedBox(width: words ? _beside - _CardValue.inset : _beside),
          // A value that's words is as wide as they are, so that it takes
          // the pointer where it's drawn alone.
          if (words) Flexible(child: value) else Expanded(child: value),
        ],
      ),
    );
    return MenuPanel(
      width: width - 2,
      sheetTitle: title == null
          ? null
          : SheetTitle(
              title: Row(
                spacing: 10,
                children: [
                  ChatAvatar(
                    chat: title.chat,
                    size: 28,
                    dot: false,
                    ring: palette.surface,
                  ),
                  Flexible(
                    child: _WhoIn(
                      name: title.name,
                      where: 'in ${title.chat.project}',
                      whereStyle: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w400,
                        color: palette.ink3,
                      ),
                      gap: 10,
                    ),
                  ),
                ],
              ),
            ),
      children: [
        // Who it is (`.ag-who`), clear of the rows: its role or its name,
        // then its project, muted.
        if (title != null && !sheet)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
            child: DefaultTextStyle.merge(
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: FontSizes.m, color: palette.ink3),
              child: _WhoIn(
                name: title.name,
                nameStyle: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: palette.ink,
                ),
                where: 'in ${title.chat.project}',
                gap: 7,
              ),
            ),
          ),
        // Another agent's rows and foot can take another height, to which
        // the card glides (motion.md, change of size).
        GlideSize(
          alignment: Alignment.topLeft,
          child: Padding(
            padding: EdgeInsets.fromLTRB(inset, 2, inset, _between),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                row(
                  'Agent',
                  AgentValue(agent: agent, version: version, onKind: onKind),
                  words: true,
                ),
                // Its roles open in once they're read (L215).
                Fold(
                  child: role == null
                      ? null
                      : row('Role', RoleValue(role: role), words: true),
                ),
                if (models.isNotEmpty)
                  row(
                    'Model',
                    SizedBox(
                      height: line,
                      child: Center(
                        child: Tabs<String?>(
                          values: models,
                          chosen: model,
                          labelOf: (model) => model!,
                          onChosen: (picked) {
                            if (picked != null && picked != model) {
                              onModel(picked);
                            }
                          },
                          fill: true,
                          height: sheet ? SheetSizes.tabs : 24,
                        ),
                      ),
                    ),
                  ),
                if (efforts.isNotEmpty)
                  row(
                    'Effort',
                    StairSlider(
                      values: efforts,
                      chosen: effort,
                      label: 'Effort',
                      large: sheet,
                      onChosen: onEffort,
                    ),
                  ),
                Fold(
                  child: switch (subscription) {
                    final subscription? => row('Subscription', subscription),
                    null => null,
                  },
                ),
              ],
            ),
          ),
        ),
        GlideSize(alignment: Alignment.topLeft, child: RunsOnFoot(foot)),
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

/// A card's title's words in one line (`.ag-who`): [name], then [where]
/// [gap] after it, in their styles over the type around them. Where both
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
  });

  final String name;
  final TextStyle? nameStyle;
  final String where;
  final TextStyle? whereStyle;
  final double gap;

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
      children: [part(name, nameStyle), part(where, whereStyle)],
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
    final sheet = Popover.inSheet(context);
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
          borderRadius: BorderRadius.circular(Radii.control),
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
/// its name, locked with its [version] while [onKind] is null, as a
/// running chat keeps its own; else a dropdown of the agents installed,
/// each by its mark, the one chosen checked, a pick of another telling
/// [onKind] and closing the dropdown.
class AgentValue extends ConsumerStatefulWidget {
  const AgentValue({
    super.key,
    required this.agent,
    required this.version,
    required this.onKind,
  });

  final AgentDescriptor agent;
  final String? version;
  final ValueChanged<AgentKind>? onKind;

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
    return Popover(
      gap: 2,
      outdent: -12,
      onOpen: (open) => setState(() => _open = open),
      anchor: (context, toggle) => _CardValue(
        label: agent.name,
        lead: agentMarkOf(agent),
        trailing: Glyphs.chevronDown,
        open: _open,
        onTap: toggle,
      ),
      panel: (context, close) => MenuPanel(
        children: [
          for (final kind in agents.kinds)
            MenuItem(
              label: agents.of(kind).name,
              lead: (size) => Glyph(
                agentMarkOf(agents.of(kind)),
                size: size,
                color: Palette.of(context).ink2,
              ),
              chosen: kind == agent.kind,
              onTap: () {
                close();
                if (kind != agent.kind) onKind(kind);
              },
            ),
        ],
      ),
    );
  }
}

/// A card's Role row (`.val`, page 28's pin 3): the role's name, or Add a
/// role with none, which opens the roles as a dropdown ([RoleMenuPanel]):
/// No role, then the project's roles and yours, then Roles and teams…,
/// which the phone leaves out until it has Roles and teams. A pick closes
/// the dropdown, and the card stays open.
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
          chosen: chosen,
          onChosen: (picked) {
            close();
            if (picked != chosen) role.onChosen(picked);
          },
          // The phone has no Roles and teams yet, so its dropdown leaves
          // it out (shell.md, *Only what the app can do*).
          onRolesAndTeams: FormFactor.of(context) == FormFactor.phone
              ? null
              : () {
                  close();
                  role.onRolesAndTeams();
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
/// ([onChosen]). One whose week is out is grayed and takes no pick, its
/// five hours apart, and resting on it says when it resets, at [now]. After
/// them, the pin, on while [pinned], holds it on [runsOn] through every
/// limit; a click turns it on or off ([onPin]).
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
  final ValueChanged<bool> onPin;

  @override
  Widget build(BuildContext context) {
    final sheet = Popover.inSheet(context);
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
              tipOf: (name) => switch (byName[name]?.weekOutUntil) {
                final until? => 'No week left · resets ${tryLabel(until, now)}',
                null => null,
              },
              onChosen: (picked) {
                if (byName[picked] case final subscription?
                    when picked != chosen) {
                  onChosen(subscription);
                }
              },
              fill: true,
              height: sheet ? SheetSizes.tabs : 24,
            ),
          ),
          Tip(
            tip: pin,
            excludeFromSemantics: true,
            child: IconButtonGhost(
              glyph: Glyphs.pinTo,
              label: pin,
              small: false,
              on: pinned,
              onPressed: () => onPin(!pinned),
            ),
          ),
        ],
      ),
    );
  }
}

/// An agent card's foot (`.pk-f`): when a pick counts, under a line,
/// [text]'s bold in ink.
class RunsOnFoot extends StatelessWidget {
  const RunsOnFoot(this.text, {super.key});

  final InlineSpan text;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final sheet = Popover.inSheet(context);
    return Container(
      margin: const EdgeInsets.only(top: 2),
      padding: sheet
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
      child: Text.rich(
        text,
        style: TextStyle(
          fontSize: sheet ? FontSizes.m : FontSizes.xs,
          height: 1.4,
          color: palette.ink3,
        ),
      ),
    );
  }
}

/// The agent [draft] stands on ([agentOn]): the one chosen, else the
/// registry's default; while the registry is read, none, which its card
/// draws as an agent it doesn't describe.
AgentKind _standsOn(WidgetRef ref, NewChat draft) =>
    agentOn(draft.kind, ref.watch(agentsProvider).value) ?? AgentKind.unknown;

/// What resting on a new chat's avatar says, before its first message: its
/// role, its agent and what it will run on where that's known, as a
/// running chat's does ([agentTip]): `coordinator · Claude · Opus · max`,
/// `Claude · high`, or `Claude` alone.
String newChatTip(WidgetRef ref, NewChat draft) {
  final kind = _standsOn(ref, draft);
  final lists = _listsOf(ref, kind);
  return [
    ?draft.role,
    runsOnLine(
      ref.watch(agentProvider(kind)),
      draft.modelOf(lists),
      draft.effortOf(lists),
    ),
  ].join(' · ');
}

/// A new chat's card ([RunsOnCard]; picker.md, *A new chat*), opened from
/// its avatar: New chat, in its project, then its agent's dropdown, which
/// choosing another agent redraws the rows with its models and efforts,
/// its role, its models and its efforts; its foot says whose they are, the
/// role's or the agent's own, and that they count from your first message.
/// It reads what it shows itself, and keeps it while it goes with the chat
/// that started.
class NewChatCard extends ConsumerStatefulWidget {
  const NewChatCard({super.key});

  @override
  ConsumerState<NewChatCard> createState() => _NewChatCardState();
}

class _NewChatCardState extends ConsumerState<NewChatCard> {
  NewChat? _draft;

  @override
  Widget build(BuildContext context) {
    final draft = _draft = ref.watch(newChatProvider) ?? _draft;
    if (draft == null) return const MenuPanel(width: 298, children: []);
    final notifier = ref.read(newChatProvider.notifier);
    final kind = _standsOn(ref, draft);
    final lists = _listsOf(ref, kind);
    final chat = draft.chat;
    return RunsOnCard(
      kind: kind,
      onKind: notifier.runOn,
      title: (name: chat.name, chat: chat),
      role: RoleChoice(
        roles: draft.roles,
        chosen: draft.role,
        onChosen: notifier.chooseRole,
        // At the project its chip chose, whose roles these are.
        onRolesAndTeams: () =>
            ref.read(rolesViewProvider.notifier).openAt(draft.project),
      ),
      lists: lists,
      model: draft.modelOf(lists),
      effort: draft.effortOf(lists),
      onModel: notifier.pickModel,
      onEffort: notifier.pickEffort,
      foot: _whose(draft, ref.watch(agentProvider(kind)), Palette.of(context)),
    );
  }

  /// Whose model and effort the rows start on, the role's or the agent's
  /// own, [agent], and from when they count.
  static InlineSpan _whose(
    NewChat draft,
    AgentDescriptor agent,
    Palette palette,
  ) {
    const first = 'From your first message.';
    final name = agent.name;
    if (draft.roleFile case final role?
        when role.model != null || role.effort != null) {
      return TextSpan(
        children: [
          const TextSpan(text: "The role's: "),
          TextSpan(
            text: _labelOf(agent, role.model, role.effort),
            style: TextStyle(fontWeight: FontWeight.w600, color: palette.ink),
          ),
          const TextSpan(text: '. $first'),
        ],
      );
    }
    if (draft.role != null) {
      return TextSpan(
        text: draft.picked
            ? 'The role names no $name model. $first'
            : 'The role names no $name model, so it starts on '
                  "$name's own. Each model at its latest only. $first",
      );
    }
    return TextSpan(
      text: draft.picked ? first : "No role: $name's own. $first",
    );
  }
}

/// What an agent runs on, as a role or a team's member names it, in one
/// line, as resting on an agent's avatar shows it (design page 17, Roles
/// and teams, A team): its agent by its name, then its model and its
/// effort where they're named, `Codex · astra · xhigh`.
String runsOnLine(AgentDescriptor agent, String? model, String? effort) =>
    [agent.name, ?model, ?effort].join(' · ');

/// The agents' models and efforts the server lists for [agent], if any,
/// for a card that reads them.
AgentModels? listsFor(WidgetRef ref, AgentKind agent) => _listsOf(ref, agent);
