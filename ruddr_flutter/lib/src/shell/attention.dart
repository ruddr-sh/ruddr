import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/thread.dart';
import '../theme/palette.dart';
import '../theme/sizes.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/fold.dart';
import '../widgets/glyph.dart';
import '../widgets/whole_pixels.dart';
import 'info_run.dart';
import 'open_chat.dart';
import 'screen_view.dart';
import 'thread_state.dart';
import 'time.dart';

/// Why [kind]'s agent stopped, as its card, its chat's row and Needs you
/// say it (the shell page, failed).
String stopReason(AgentStop stop, AgentKind kind) => switch (stop) {
  AgentStop.ownDialog => "Blocked at ${kind.label}'s own dialog",
  AgentStop.error => 'Stopped on an error',
  AgentStop.exited => 'Its program exited',
  AgentStop.noStatus => 'No status 20 s after launch',
};

/// An option of a dialog on an agent's screen: its number, after the
/// cursor (❯) when it is on it.
final _option = RegExp(r'^\s*(?:❯\s*)?\d+\.\s');

/// The option under the cursor (❯). A cursor on any other line, as on
/// Claude's input, marks none.
final _chosen = RegExp(r'^\s*❯\s*\d+\.\s');

/// What of [screen] the card of Claude's own dialog shows, as the page's
/// failed state draws it: the dialog's question, then its options, each on
/// one line, cut short with … where it goes on. A screen with no option under
/// the cursor (❯) shows its last lines.
String dialogOf(String screen) {
  final lines = screen.split('\n');
  final cursor = lines.lastIndexWhere(_chosen.hasMatch);
  if (cursor < 0) return tailOf(screen);
  final question = lines
      .sublist(0, cursor)
      .lastIndexWhere((line) => line.trimRight().endsWith('?'));
  final shown = [if (question >= 0) lines[question].trimRight()];
  final asked = shown.length;
  var index = question >= 0 ? question + 1 : cursor;
  while (index < cursor && lines[index].trim().isEmpty) {
    index++;
  }
  for (; index < lines.length; index++) {
    final line = lines[index];
    if (_option.hasMatch(line)) {
      shown.add(line.trimRight());
    } else if (line.trim().isEmpty || shown.length == asked) {
      break;
    } else if (!shown.last.endsWith(' …')) {
      // A line that goes on the option above it.
      shown.last = '${shown.last} …';
    }
  }
  return shown.join('\n');
}

/// The last [count] lines of [screen], as a stop's card shows them: Open
/// screen shows the rest.
String tailOf(String screen, {int count = 12}) {
  final lines = screen.trimRight().split('\n');
  return lines.skip(lines.length > count ? lines.length - count : 0).join('\n');
}

/// An Allow? or a stop in the thread: its card while it lasts, which folds
/// into its information line once it went (motion.md, *Cards*). Claude's own
/// dialog keeps its line above its card, as the page's failed state draws
/// it, and its card folds away under it.
class AttentionPiece extends StatelessWidget {
  const AttentionPiece({
    super.key,
    required this.item,
    required this.chat,
    required this.now,
  });

  /// An [Asked] or a [Stopped].
  final ThreadItem item;

  final Chat chat;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    return switch (item) {
      Asked(:final approval, :final went, :final unansweredSince)
          when approval.kind == ApprovalKind.dialog =>
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _dialogLine(approval.requestedAt, unansweredSince),
            Fold(
              child: went
                  ? null
                  : Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: _ScreenCard(
                        title: stopReason(AgentStop.ownDialog, chat.kind),
                        screen: switch (approval.screen) {
                          final screen? => dialogOf(screen),
                          null => null,
                        },
                        chat: chat,
                        approval: approval,
                        at: approval.requestedAt,
                        now: now,
                      ),
                    ),
            ),
          ],
        ),
      Asked(:final approval, :final went) => _CardOrLine(
        card: went ? null : _AskCard(chat: chat, approval: approval, now: now),
        line: went
            ? InfoLineRow(
                glyph: Glyphs.alert,
                warn: true,
                what: 'Allow? sent to you',
                detail: InfoDetail.code(approval.summary),
                when: stampLabel(approval.requestedAt, now),
              )
            : null,
      ),
      Stopped(:final stop, :final screen, :final went, :final at) =>
        _CardOrLine(
          card: went
              ? null
              : _ScreenCard(
                  title: stopReason(stop, chat.kind),
                  screen: switch (screen) {
                    final screen? => tailOf(screen),
                    null => null,
                  },
                  chat: chat,
                  at: at,
                  now: now,
                ),
          line: went
              ? InfoLineRow(
                  glyph: Glyphs.alert,
                  warn: true,
                  what: stopReason(stop, chat.kind),
                  when: stampLabel(at, now),
                )
              : null,
        ),
      _ => const SizedBox.shrink(),
    };
  }

  /// The line Claude's own dialog keeps: how long the hook's Allow? before it
  /// went without an answer, when one did, and when the dialog showed.
  Widget _dialogLine(DateTime at, DateTime? unansweredSince) {
    final when = stampLabel(at, now);
    if (unansweredSince == null) {
      return InfoLineRow(
        glyph: Glyphs.alert,
        warn: true,
        what: 'Claude showed its own dialog',
        when: when,
      );
    }
    return InfoLineRow(
      glyph: Glyphs.alert,
      warn: true,
      what: 'No answer in ${spanLabel(at.difference(unansweredSince))}',
      detail: InfoDetail.plain('Claude showed its own dialog · $when'),
    );
  }
}

/// A card that folds into its line once it went, as the line opens.
class _CardOrLine extends StatelessWidget {
  const _CardOrLine({required this.card, required this.line});

  final Widget? card;
  final Widget? line;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Fold(child: card),
        Fold(child: line),
      ],
    );
  }
}

/// A kind of card, in capitals after its dot (app.css's `.kind`), as an
/// Allow?'s or a decision's card names it.
class KindTag extends StatelessWidget {
  const KindTag({super.key, required this.label, required this.dot});

  final String label;
  final Color dot;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          label.toUpperCase(),
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            height: 1,
            letterSpacing: .06 * 10.5,
            color: Palette.of(context).ink2,
          ),
        ),
      ],
    );
  }
}

/// An Allow? the agent's hook waits on (app.css's `.card`): its kind and
/// tool, what it asks to run, and Allow and Deny.
class _AskCard extends StatelessWidget {
  const _AskCard({
    required this.chat,
    required this.approval,
    required this.now,
  });

  final Chat chat;
  final Approval approval;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Align(
      alignment: Alignment.topLeft,
      child: ConstrainedBox(
        // As wide as the thread on the phone (app.css's `.phone .card`).
        constraints: BoxConstraints(maxWidth: Sizes.of(context).cardWidth),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(Radii.float),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  border: PixelBorder.of(
                    context,
                    bottom: BorderSide(color: palette.line),
                  ),
                ),
                child: Row(
                  children: [
                    KindTag(label: 'Allow?', dot: palette.kind3),
                    if (approval.tool case final tool?) ...[
                      const SizedBox(width: 8),
                      Text(
                        tool,
                        style: TextStyle(
                          fontSize: FontSizes.xs,
                          height: 1,
                          color: palette.ink3,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
                child: Text(
                  approval.summary,
                  style: TextStyle(
                    fontFamily: Fonts.mono,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    height: 1.35,
                    color: palette.ink,
                  ),
                ),
              ),
              _CardFoot(
                chat: chat,
                approval: approval,
                at: approval.requestedAt,
                now: now,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A card for what the agent's screen shows, edged in red (app.css's
/// `.attn`): Claude's own dialog, with Allow and Deny, or a stop. Open screen
/// shows the rest.
class _ScreenCard extends StatelessWidget {
  const _ScreenCard({
    required this.title,
    required this.screen,
    required this.chat,
    required this.at,
    required this.now,
    this.approval,
  });

  final String title;
  final String? screen;
  final Chat chat;

  /// The dialog's Allow?, which Allow and Deny answer.
  final Approval? approval;

  final DateTime at;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final screen = this.screen;
    return Align(
      alignment: Alignment.topLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600),
        child: Container(
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(Radii.float),
            border: PixelBorder.allOf(context, color: palette.negative),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: palette.negativeSoft,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(Radii.float - 1),
                  ),
                ),
                child: Row(
                  children: [
                    Glyph(Glyphs.alert, size: 14, color: palette.negative),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: FontSizes.s,
                          fontWeight: FontWeight.w600,
                          height: 1.35,
                          color: palette.negative,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (screen != null && screen.trim().isNotEmpty)
                Container(
                  margin: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  clipBehavior: Clip.hardEdge,
                  decoration: BoxDecoration(
                    color: palette.screenBg,
                    borderRadius: BorderRadius.circular(Radii.card),
                  ),
                  // Lines never wrap, so the agent's layout holds.
                  child: Text.rich(
                    screenSpan(screen.trimRight(), palette),
                    softWrap: false,
                    overflow: TextOverflow.clip,
                    style: TextStyle(
                      fontFamily: Fonts.mono,
                      fontSize: 11.5,
                      height: 1.45,
                      color: palette.screenInk,
                    ),
                  ),
                ),
              _CardFoot(
                chat: chat,
                approval: approval,
                at: at,
                now: now,
                screen: true,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A card's foot (app.css's `.card-f`): Allow and Deny for an Allow?, Open
/// screen for what the screen shows, and when it came, in Needs you.
class _CardFoot extends ConsumerWidget {
  const _CardFoot({
    required this.chat,
    required this.approval,
    required this.at,
    required this.now,
    this.screen = false,
  });

  final Chat chat;
  final Approval? approval;
  final DateTime at;
  final DateTime now;

  /// Whether it offers Open screen.
  final bool screen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final approval = this.approval;
    // An answer goes once: the card waits for the Allow? to leave.
    final answered =
        approval != null &&
        ref.watch(
          answersProvider.select(
            (answers) => answers.contains((chat.id, approval.id)),
          ),
        );

    Future<void> answer(Approval approval, {required bool allow}) async {
      final answers = ref.read(answersProvider.notifier);
      // One answer, however often Allow and Deny are pressed before the
      // card hears of the first.
      if (!answers.take(chat.id, approval.id)) return;
      try {
        await ref.read(backendProvider).answer(chat.id, approval, allow: allow);
      } catch (error, stack) {
        // Unanswered after all, it can be answered again.
        answers.release(chat.id, approval.id);
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: error,
            stack: stack,
            library: 'ruddr',
            context: ErrorDescription('while answering an Allow?'),
          ),
        );
      }
    }

    final answerable = approval != null && !answered;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      child: Row(
        children: [
          if (approval != null) ...[
            Button(
              label: 'Allow',
              look: ButtonLook.primary,
              small: true,
              onPressed: answerable
                  ? () => answer(approval, allow: true)
                  : null,
            ),
            const SizedBox(width: 8),
            Button(
              label: 'Deny',
              small: true,
              onPressed: answerable
                  ? () => answer(approval, allow: false)
                  : null,
            ),
            const SizedBox(width: 8),
          ],
          if (screen)
            Button(
              label: 'Open screen',
              glyph: Glyphs.terminal,
              look: ButtonLook.ghost,
              small: true,
              onPressed: () =>
                  ref.read(openScreenProvider.notifier).open(chat.id),
            ),
          const Spacer(),
          Text(
            '${stampLabel(at, now)} · in Needs you',
            style: TextStyle(fontSize: 11, height: 1, color: palette.ink3),
          ),
        ],
      ),
    );
  }
}
