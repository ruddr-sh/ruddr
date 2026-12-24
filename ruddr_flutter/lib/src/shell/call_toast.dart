import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/call.dart';
import '../phone/app_bar.dart';
import '../phone/phone_shell.dart';
import '../theme/form_factor.dart';
import '../theme/palette.dart';
import '../theme/sizes.dart';
import '../widgets/toast.dart';
import '../widgets/zoom.dart';
import 'calls.dart';
import 'chat_avatar.dart';
import 'mentions.dart' show chatNamesProvider;
import 'message_text.dart';
import 'open_item.dart';
import 'plan.dart' show PlanToastStay, planToastProvider;
import 'title_bar.dart';
import 'window_frame.dart';

/// The quiet toast (shell.md, *A quiet toast*; the shell page's Decision
/// lands state, its pin 3): a call while the window is in front, from
/// another chat than the one you're reading. As drawn, at the window's
/// top-right on the desktop, and under its app bar, across, on the phone.
/// It rises in at its place and fades out after its [stays], which run
/// while it isn't hovered, starting again as the pointer leaves it
/// (motion.md, *Toast*); a newer call takes its place.
///
/// Your plan's toast stands in the same place, on the desktop, as the
/// payments page draws it (#paying, rule 4): a call comes first, as it
/// waits on you, and your plan's shows once no call's does, with its whole
/// time, still once ([PlanToastStay]; the coordinator on A286, round 1).
class CallToastLayer extends ConsumerWidget {
  const CallToastLayer({super.key});

  /// How long it shows (calls.md, *A42's answers*), as every notification.
  static const stays = toastStays;

  /// How wide it is on the desktop, as drawn, inside its line.
  static const width = ToastFrame.width;

  /// How far it rises as it comes in.
  static const rise = ToastSwitcher.rise;

  /// Where it stands on the desktop, as drawn: from the window's top, under
  /// the open chat's header, and from its right.
  static const top = 124.0;
  static const right = 18.0;

  /// Its room from the phone's sides and app bar.
  static const phoneMargin = 12.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final call = ref.watch(callToastProvider);
    final plan = ref.watch(planToastProvider);
    final Widget? shows = switch ((call, plan)) {
      (final call?, _) => ToastStay(
        key: ValueKey(call.id),
        shown: call.id,
        onGone: () => ref.read(callToastProvider.notifier).hide(call),
        child: _Toast(call: call),
      ),
      (null, final plan?) => PlanToastStay(
        key: PlanToastStay.keyOf(plan),
        shown: plan,
      ),
      (null, null) => null,
    };
    final toast = ToastSwitcher(
      showing: shows?.key,
      child: shows ?? const SizedBox.shrink(),
    );
    if (FormFactor.of(context) == FormFactor.phone) {
      return Positioned(
        top: phoneToastTop(context, ref),
        left: phoneMargin,
        right: phoneMargin,
        child: Zoom(factor: PhoneShell.zoom, child: toast),
      );
    }
    return Positioned(
      top: top,
      right: right,
      width: width + 2 * ToastFrame.line,
      child: toast,
    );
  }
}

/// Where a toast stands on the phone: under the app bar, which a narrow
/// window's title bar is over, [CallToastLayer.phoneMargin] under it.
double phoneToastTop(BuildContext context, WidgetRef ref) {
  final bars = switch (ref.watch(windowFrameProvider)) {
    final frame? => TitleBar.heightIn(frame),
    null => MediaQuery.paddingOf(context).top,
  };
  return bars +
      (PhoneAppBar.heightOf(context) + CallToastLayer.phoneMargin) *
          PhoneShell.zoom;
}

/// One call's toast (app.css's `.toast`): its chat's avatar, its name and
/// its project, muted; then its kind and its item's title, muted; and Open,
/// which opens its item as its Needs you row does, and the toast goes.
class _Toast extends ConsumerWidget {
  const _Toast({required this.call});

  final Call call;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    // The type of a list row's, as the phone sizes it larger.
    final sizes = Sizes.of(context);
    final chat = ref
        .watch(chatsProvider)
        .value
        ?.where((each) => each.id == call.chat)
        .firstOrNull;
    final title = call.title;
    final shows = DecisionShows.of(context, ref);
    return ToastFrame(
      child: ToastBody(
        head: Row(
          spacing: 8,
          children: [
            if (chat != null)
              ChatAvatar(
                chat: chat,
                size: 16,
                dot: false,
                ring: palette.surface,
              ),
            Flexible(
              child: Text.rich(
                TextSpan(
                  text: call.chatName ?? '',
                  children: [
                    if (call.project case final project?)
                      TextSpan(
                        text: ' · $project',
                        style: TextStyle(
                          fontWeight: FontWeight.w400,
                          color: palette.ink3,
                        ),
                      ),
                  ],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: sizes.rowName,
                  fontWeight: FontWeight.w600,
                  color: palette.ink,
                ),
              ),
            ),
          ],
        ),
        // Words its agent wrote as their bubble reads them (A69), a chat
        // by its number as @name (L181).
        line: title != null && call.titleWritten
            ? MessageLine(
                title,
                lead: '${call.kind} · ',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: sizes.rowText, color: palette.ink3),
                chats: ref.watch(chatNamesProvider),
              )
            : Text(
                title == null ? call.kind : '${call.kind} · $title',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: sizes.rowText, color: palette.ink3),
              ),
        onOpen: () {
          ref.read(callToastProvider.notifier).hide(call);
          openItem(ref, call.chat, decision: call.item.decision, shows: shows);
        },
      ),
    );
  }
}
