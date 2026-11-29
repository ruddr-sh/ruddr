import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/agents.dart';
import '../model/chat.dart';
import '../model/machine.dart' show Subscription;
import '../theme/form_factor.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/chips.dart';
import '../widgets/fold.dart';
import '../widgets/glide_size.dart';
import '../widgets/glyph.dart';
import '../widgets/popover.dart';
import '../widgets/section_label.dart';
import '../widgets/state_fade.dart';
import '../widgets/tip.dart';
import '../widgets/touch_target.dart';
import '../widgets/whole_pixels.dart';
import 'chat_avatar.dart';
import 'kept_asks.dart';
import 'machine_state.dart' show machineProvider;
import 'new_chat.dart';
import 'role_menu.dart';
import 'time.dart' show clockProvider, tryLabel;

// The agent's card (picker.md; design page 12): what it runs on lives with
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

/// What a new chat runs on as its third chip and its card's foot write it:
/// [model] · [effort], or either alone where the other isn't known, [agent]
/// by its name standing for a model none names.
String _labelOf(AgentDescriptor agent, String? model, String? effort) =>
    switch ((model, effort)) {
      (final model?, final effort?) => RunsOn(model, effort).label,
      (final model?, null) => model,
      (null, final effort?) => '${agent.name} · $effort',
      (null, null) => agent.name,
    };

/// [chat]'s agent's avatar in its header, the door to its card (design page
/// 12): resting on it names what it runs on, on the desktop; a click opens
/// the card under it, a tap on the phone as a sheet. A ring on it says a
/// pick waits. While the server lists none of its agent's models, or its
/// row says nothing of what it runs on, it opens nothing (until S85).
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
    // The roles its card offers, read while its avatar shows, so that its
    // card opens with them whole (L215).
    ref.watch(rolesToTakeProvider(chat.projectId));
    final tip = agentTip(chat, ref.watch(agentProvider(chat.kind)));
    Widget tipped(Widget child) => FormFactor.of(context) == FormFactor.phone
        ? child
        : Tooltip(message: tip, child: child);
    if (_listsOf(ref, chat.kind) == null || chat.runsOn == null) {
      return tipped(Semantics(label: tip, child: avatar));
    }
    return Popover(
      gap: 10,
      outdent: 6,
      anchor: (context, toggle) =>
          tipped(_AvatarButton(label: tip, onTap: toggle, child: avatar)),
      panel: (context, close) => AgentCard(chat: chat.id),
    );
  }
}

/// The avatar as a button: a ring of the line 4 px around it while you rest
/// on it (`.agw.open`).
class _AvatarButton extends StatefulWidget {
  const _AvatarButton({
    required this.label,
    required this.onTap,
    required this.child,
  });

  final String label;
  final VoidCallback onTap;
  final Widget child;

  @override
  State<_AvatarButton> createState() => _AvatarButtonState();
}

class _AvatarButtonState extends State<_AvatarButton> {
  var _hovered = false;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return TouchTarget(
      child: Semantics(
        button: true,
        label: widget.label,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onTap,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                widget.child,
                Positioned(
                  left: -4,
                  top: -4,
                  right: -4,
                  bottom: -4,
                  child: IgnorePointer(
                    child: StateFade(
                      on: _hovered,
                      builder: (context, t, _) => DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: palette.line2.withValues(
                              alpha: palette.line2.a * t,
                            ),
                            width: 1.5,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// [chat]'s agent's card (design page 12, `.ag`): who it is, then its
/// roles, its models and its efforts as three rows (L215), the ones it runs
/// on marked, or the pick that waits; a click on any picks it, and the card
/// stays open for the others (picker.md). Its foot says when a pick counts.
/// On the phone, in its sheet, its rows are as tall as a thumb wants.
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
    // Its agent as its descriptor names it (A147).
    final agent = row == null ? null : ref.watch(agentProvider(row.kind));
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
    final palette = Palette.of(context);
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
    return MenuPanel(
      width: 298,
      // On the phone's sheet, who it is titles it, its avatar first, the
      // role at a sheet's title's size (design page 21, The picker; L128).
      sheetTitle: row == null
          ? null
          : SheetTitle(
              title: Row(
                spacing: 10,
                children: [
                  ChatAvatar(
                    chat: row,
                    size: 28,
                    dot: false,
                    ring: palette.surface,
                  ),
                  Flexible(child: Text(row.role ?? agent!.name)),
                  if (row.role != null)
                    Text(
                      agent!.name,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w400,
                        color: palette.ink3,
                      ),
                    ),
                ],
              ),
            ),
      children: [
        if (row != null && !sheet)
          // Who it is (`.ag-who`): its role, then its agent, muted.
          Padding(
            padding: const EdgeInsets.all(8),
            child: DefaultTextStyle.merge(
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: FontSizes.s, color: palette.ink3),
              child: Row(
                spacing: 8,
                children: [
                  Flexible(
                    child: Text(
                      row.role ?? agent!.name,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: palette.ink,
                      ),
                    ),
                  ),
                  if (row.role != null) Text(agent!.name),
                ],
              ),
            ),
          ),
        // Its roles open in once they're read (L215).
        Fold(
          child: roles == null
              ? null
              : RoleRow(
                  roles: rolesToGive(roles),
                  chosen: role,
                  onChosen: (picked) =>
                      ref.read(keptRolesProvider.notifier).give(chat, picked),
                ),
        ),
        if (lists != null && shown != null)
          RunsOnRows(
            lists: lists,
            model: shown.model,
            effort: shown.effort,
            onModel: (model) => ref
                .read(keptPicksProvider.notifier)
                .pick(chat, RunsOn(model, shown.effort)),
            onEffort: (effort) => ref
                .read(keptPicksProvider.notifier)
                .pick(chat, RunsOn(shown.model, effort)),
          ),
        // It opens in place as a second subscription comes, and folds as
        // it goes (motion.md, fold in place).
        Fold(
          child: subscriptionRow
              ? SubscriptionRow(
                  subscriptions: subscriptions,
                  chosen: movesTo ?? runsOnSubscription,
                  runsOn: runsOnSubscription,
                  pinned: pinned,
                  now: ref.watch(clockProvider).now(),
                  onChosen: (picked) => ref
                      .read(keptSubscriptionsProvider.notifier)
                      .pick(chat, picked),
                  onPin: (pin) => ref
                      .read(keptPinsProvider.notifier)
                      .pin(chat, pinned: pin),
                )
              : null,
        ),
        // Another state's words can take another height, to which the card
        // glides (motion.md, change of size).
        GlideSize(
          alignment: Alignment.topLeft,
          child: RunsOnFoot(
            TextSpan(
              text:
                  subscriptionWords ??
                  (Popover.inSheet(context)
                      ? 'A tap picks from $when. Other chats keep theirs.'
                      : 'From $when. Other chats keep theirs.'),
            ),
          ),
        ),
      ],
    );
  }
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

/// An agent card's Subscription row (the limits page's `#pin`; S221, A166),
/// beside its models and its efforts, as they're drawn ([RunsOnRows]): the
/// [subscriptions] it can run on, [chosen] marked, where it runs or the one
/// picked for it; a click on another moves it there at its next rest
/// ([onChosen]). One whose week is out is grayed and takes no pick, its
/// five hours apart, and resting on it says when it resets, at [now]. After them, the pin, on
/// while [pinned], holds it on [runsOn] through every limit; a click turns
/// it on or off ([onPin]).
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
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionLabel('Subscription', padding: RunsOnRows.labelPadding(context)),
        Padding(
          padding: RunsOnRows.tabsPadding(context),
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
                    final until? =>
                      'No week left · resets ${tryLabel(until, now)}',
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
        ),
      ],
    );
  }
}

/// An agent card's first row (picker.md, *The card has three rows*; L215):
/// the [roles] its chat can be given ([rolesToGive]), each by its label,
/// No role for null, [chosen] marked: its role, or the one that waits. It
/// draws as the models' row does ([RunsOnRows]), wrapping when they don't
/// fit, and a click on another gives it ([onChosen]).
class RoleRow extends StatelessWidget {
  const RoleRow({
    super.key,
    required this.roles,
    required this.chosen,
    required this.onChosen,
  });

  final List<String?> roles;

  /// The role marked, by its name; null for No role.
  final String? chosen;

  final ValueChanged<String?> onChosen;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SectionLabel('Role', padding: RunsOnRows.labelPadding(context)),
      Padding(
        padding: RunsOnRows.tabsPadding(context),
        child: Tabs<String?>(
          values: roles,
          chosen: chosen,
          labelOf: roleLabelOf,
          onChosen: (picked) {
            if (picked != chosen) onChosen(picked);
          },
          fill: true,
          wraps: true,
          height: Popover.inSheet(context) ? SheetSizes.tabs : 24,
        ),
      ),
    ],
  );
}

/// An agent card's rows (design page 12, `.pk-l` and `.pk-e`): [lists]'
/// models, then its efforts, each filling its row, [model] and [effort]
/// marked. A click on either picks it, the other kept, unless it is marked
/// already ([onModel], [onEffort]). In the phone's sheet, they stand as tall
/// as a thumb wants.
class RunsOnRows extends StatelessWidget {
  const RunsOnRows({
    super.key,
    required this.lists,
    required this.model,
    required this.effort,
    required this.onModel,
    required this.onEffort,
  });

  final AgentModels lists;

  /// The model and the effort marked: what it runs on or what waits, or
  /// what a new chat starts on; either null where none is known, as an
  /// agent's own the server doesn't name, which marks none in its row.
  final String? model;
  final String? effort;

  final ValueChanged<String> onModel;
  final ValueChanged<String> onEffort;

  /// Around a row's label (`.pk-l`), in [context]'s card or sheet.
  /// In the phone's sheet, its words and tabs stand at the sheet's sides
  /// (design page 21, The picker; L128).
  static EdgeInsets labelPadding(BuildContext context) =>
      Popover.inSheet(context)
      ? EdgeInsets.fromLTRB(
          MenuPanel.wordsInset(context),
          10,
          MenuPanel.wordsInset(context),
          8,
        )
      : const EdgeInsets.fromLTRB(8, 8, 8, 4);

  /// Around a row's tabs (`.pk-e`), in [context]'s card or sheet.
  static EdgeInsets tabsPadding(BuildContext context) =>
      Popover.inSheet(context)
      ? EdgeInsets.fromLTRB(
          MenuPanel.wordsInset(context),
          0,
          MenuPanel.wordsInset(context),
          4,
        )
      : const EdgeInsets.fromLTRB(4, 2, 4, 6);

  @override
  Widget build(BuildContext context) {
    final sheet = Popover.inSheet(context);
    final label = labelPadding(context);
    final tabs = tabsPadding(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionLabel('Model', padding: label),
        Padding(
          padding: tabs,
          child: Tabs<String?>(
            values: lists.models,
            chosen: model,
            labelOf: (model) => model!,
            onChosen: (picked) {
              if (picked != null && picked != model) onModel(picked);
            },
            fill: true,
            height: sheet ? SheetSizes.tabs : 24,
          ),
        ),
        SectionLabel('Effort', padding: label),
        Padding(
          padding: tabs,
          child: Tabs<String?>(
            values: lists.efforts,
            chosen: effort,
            labelOf: (effort) => effort!,
            onChosen: (picked) {
              if (picked != null && picked != effort) onEffort(picked);
            },
            fill: true,
            height: sheet ? SheetSizes.tabs : 24,
          ),
        ),
      ],
    );
  }
}

/// An agent card's foot (design page 12, `.pk-f`): when a pick counts, under
/// a line, [text]'s bold in ink.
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

/// A new chat's third chip (design page 12, new): what it will run on, its
/// role's model and effort, else its agent's own, or what you picked; the
/// agent alone while the server lists no models, and in place of a model
/// none names, as while the server knows no agent's own (S98). It opens the
/// new chat's card under it, a sheet on the phone.
class RunsOnChip extends ConsumerWidget {
  const RunsOnChip({super.key, required this.draft, this.large = false});

  final NewChat draft;

  /// Whether it is at the phone's size ([HeaderChip.large]).
  final bool large;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final kind = _standsOn(ref, draft);
    final lists = _listsOf(ref, kind);
    final label = _labelOf(
      ref.watch(agentProvider(kind)),
      draft.modelOf(lists),
      draft.effortOf(lists),
    );
    return Popover(
      gap: 10,
      anchor: (context, toggle) =>
          HeaderChip(label: label, large: large, onTap: toggle),
      panel: (context, close) => const NewChatCard(),
    );
  }
}

/// The agent [draft] stands on ([agentOn]): the one chosen, else the
/// registry's default; while the registry is read, none, which its chip and
/// card draw as an agent it doesn't describe.
AgentKind _standsOn(WidgetRef ref, NewChat draft) =>
    agentOn(draft.kind, ref.watch(agentsProvider).value) ?? AgentKind.unknown;

/// A new chat's card (design page 12, newopen and newcodex): Runs on, Claude
/// or Codex, above the agent's rows, which choosing the other agent redraws
/// with its models and efforts; its foot says whose they are, the role's or
/// the agent's own, and that they count from your first message. It reads
/// what it shows itself, and keeps it while it goes with the chat that
/// started.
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
    return RunsOnCard(
      kind: kind,
      lists: lists,
      model: draft.modelOf(lists),
      effort: draft.effortOf(lists),
      onKind: notifier.runOn,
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

/// The card of what an agent to be runs on (design page 12, newopen and
/// newcodex): Runs on, each agent the registry lists by its name, as Claude
/// or Codex (A147), above the agent's rows, which choosing another agent
/// redraws with its models and efforts, and [foot] under them; a new
/// chat's, a new team's member's and a role's (A90). [model] and [effort]
/// are marked.
class RunsOnCard extends ConsumerWidget {
  const RunsOnCard({
    super.key,
    required this.kind,
    required this.lists,
    required this.model,
    required this.effort,
    required this.onKind,
    required this.onModel,
    required this.onEffort,
    required this.foot,
  });

  final AgentKind kind;

  /// [kind]'s models and efforts, while the server lists them.
  final AgentModels? lists;
  final String? model;
  final String? effort;
  final ValueChanged<AgentKind> onKind;
  final ValueChanged<String> onModel;
  final ValueChanged<String> onEffort;
  final InlineSpan foot;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lists = this.lists;
    final agents = ref.watch(agentsProvider).value ?? Agents.none;
    return MenuPanel(
      width: 298,
      children: [
        // Runs on (`.pk-run`): its words in line with the rows' labels, the
        // agents' tabs at its end, in line with the rows' tabs. A menu's
        // item would hold a check's room before its words.
        SizedBox(
          height: Popover.inSheet(context) ? SheetSizes.row : 36,
          child: Padding(
            padding: EdgeInsets.only(
              left: RunsOnRows.labelPadding(context).left,
              right: RunsOnRows.tabsPadding(context).right,
            ),
            child: Row(
              spacing: 8,
              children: [
                Expanded(
                  child: Text(
                    'Runs on',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: Palette.of(context).ink2),
                  ),
                ),
                Tabs<AgentKind>(
                  values: agents.kinds,
                  chosen: kind,
                  labelOf: (kind) => agents.of(kind).name,
                  onChosen: onKind,
                  height: Popover.inSheet(context) ? SheetSizes.tabs : 24,
                ),
              ],
            ),
          ),
        ),
        const MenuDivider(),
        // Another agent's rows and foot can take another height, to which
        // the card glides (motion.md, change of size).
        GlideSize(
          alignment: Alignment.topLeft,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (lists != null) ...[
                RunsOnRows(
                  lists: lists,
                  model: model,
                  effort: effort,
                  onModel: onModel,
                  onEffort: onEffort,
                ),
                RunsOnFoot(foot),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
