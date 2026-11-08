import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../theme/palette.dart';
import '../theme/sizes.dart';
import '../theme/tokens.dart';
import '../widgets/glide_column.dart';
import '../widgets/line_box.dart';
import '../widgets/state_fade.dart';
import '../widgets/touch_target.dart';
import 'attention.dart';
import 'chat_avatar.dart';
import 'chat_list.dart';
import 'open_chat.dart';
import 'team.dart';
import 'time.dart';

/// What blocks an agent until you answer: its stop, or one of its Allow?s.
@immutable
class Need {
  const Need(this.chat, [this.approval]);

  final Chat chat;

  /// The Allow? it is, or null for the agent's stop.
  final Approval? approval;

  /// What it is known by while it lasts, which its row keeps.
  String get id => switch (approval) {
    final approval? => 'ask:${approval.id}',
    null => 'stop:${chat.id.value}',
  };

  /// Since when it has waited on you, when that is known.
  DateTime? get since => approval?.requestedAt ?? chat.since;
}

/// What Needs you lists: each stopped agent, then each Allow?, oldest first
/// (shell.md, *Needs you is what blocks*). Claude's own dialog is an Allow?,
/// which stands for the stop it caused.
List<Need> needsOf(List<Chat> chats) {
  int oldestFirst(Need a, Need b) => switch ((a.since, b.since)) {
    (final a?, final b?) => a.compareTo(b),
    (null, null) => 0,
    (null, _) => 1,
    (_, null) => -1,
  };
  return [
    ...[
      for (final chat in chats)
        if (chat.stopNeedsYou) Need(chat),
    ]..sort(oldestFirst),
    ...[
      for (final chat in chats)
        for (final approval in chat.approvals) Need(chat, approval),
    ]..sort(oldestFirst),
  ];
}

/// Needs you: what blocks an agent until you answer, set off from the chats
/// below by a line. A row that goes folds away while the rows below glide
/// up, and one that comes opens in at its place (motion.md). Its rows
/// scroll under its heading when they take more room than it has.
class NeedsYou extends StatelessWidget {
  const NeedsYou({super.key, required this.needs});

  final List<Need> needs;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final sizes = Sizes.of(context);
    // The room between the list's parts (app.css's `.rail`).
    final gap = SizedBox(height: sizes.rowsGap);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: sizes.section,
          child: Text(
            'Needs you'.toUpperCase(),
            style: TextStyle(
              fontSize: FontSizes.xs,
              fontWeight: FontWeight.w600,
              height: 1.3,
              letterSpacing: .08 * FontSizes.xs,
              color: palette.ink3,
            ),
          ),
        ),
        gap,
        Flexible(
          // The page draws no scrollbar, for calm.
          child: ScrollConfiguration(
            behavior: ScrollConfiguration.of(
              context,
            ).copyWith(scrollbars: false),
            child: SingleChildScrollView(
              child: GlideColumn(
                gap: sizes.rowsGap,
                children: [
                  for (final need in needs)
                    NeedRow(key: ValueKey(need.id), need: need),
                ],
              ),
            ),
          ),
        ),
        gap,
        Container(height: 1, margin: sizes.divider, color: palette.line),
        gap,
      ],
    );
  }
}

/// A row of Needs you (app.css's `.lrow`): the asking agent's avatar, what it
/// asks to run or why it stopped, how long it has waited, and what it is in
/// which chat: a member's, its coordinator's, which the list shows. Tapping
/// it opens the agent's chat, a member's in place, where its card answers
/// it.
class NeedRow extends HookConsumerWidget {
  const NeedRow({super.key, required this.need});

  final Need need;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final sizes = Sizes.of(context);
    final ground = rowGround(context);
    final hovered = useState(false);
    final chat = need.chat;
    final listed = ref.watch(
      chatsProvider.select(
        (chats) => listedChatOf(chat, chats.value ?? const []).name,
      ),
    );
    final since = need.since;
    final now = useTime(
      ref.watch(clockProvider),
      (now) => since == null ? null : waitLabelChanges(since, now),
    );
    final approval = need.approval;
    final (what, kind) = switch (approval) {
      null => (stopReason(chat.stop ?? AgentStop.error, chat.kind), 'Stopped'),
      Approval(kind: ApprovalKind.dialog, :final summary) => (
        summary,
        "Allow?, at Claude's dialog",
      ),
      Approval(:final summary) => (summary, 'Allow?'),
    };
    final muted = TextStyle(color: palette.ink3);
    // What an Allow? asks to run is code, a size down on the phone too
    // (app.css's `.ln.mono`).
    final whatSize = approval == null ? sizes.rowName : FontSizes.s;
    return TouchTarget(
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => hovered.value = true,
        onExit: (_) => hovered.value = false,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => ref.read(openChatIdProvider.notifier).open(chat.id),
          child: StateFade(
            on: hovered.value,
            builder: (context, t, row) => Container(
              padding: sizes.rowPadding,
              decoration: BoxDecoration(
                color: ground.withValues(alpha: ground.a * t),
                borderRadius: BorderRadius.circular(sizes.rowRadius),
              ),
              child: row,
            ),
            child: Row(
              children: [
                ChatAvatar(
                  chat: chat,
                  size: sizes.avatar,
                  dot: false,
                  ring: rowRing(context, ground: hovered.value),
                ),
                SizedBox(width: sizes.rowSpacing),
                Expanded(
                  child: Table(
                    columnWidths: const {
                      0: FlexColumnWidth(),
                      1: IntrinsicColumnWidth(),
                    },
                    defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                    children: [
                      TableRow(
                        children: [
                          LineBox(
                            fontSize: whatSize,
                            child: Text(
                              what,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: approval == null
                                    ? null
                                    : Fonts.mono,
                                fontSize: whatSize,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          Padding(
                            padding: EdgeInsets.only(left: sizes.rowSpacing),
                            child: Text(
                              since == null ? '' : waitLabel(since, now),
                              maxLines: 1,
                              softWrap: false,
                              style: muted.copyWith(
                                fontSize: FontSizes.xs,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      TableRow(
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 1),
                            child: LineBox(
                              fontSize: sizes.rowText,
                              child: Text(
                                '$kind · $listed',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: muted.copyWith(fontSize: sizes.rowText),
                              ),
                            ),
                          ),
                          const SizedBox.shrink(),
                        ],
                      ),
                    ],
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
