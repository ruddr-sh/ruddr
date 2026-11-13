import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/call.dart';
import '../phone/app_bar.dart';
import '../phone/phone_shell.dart';
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/sizes.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/whole_pixels.dart';
import '../widgets/zoom.dart';
import 'calls.dart';
import 'chat_avatar.dart';
import 'message_text.dart';
import 'open_item.dart';
import 'window_bar.dart';
import 'window_frame.dart';

/// The quiet toast (shell.md, *A quiet toast*; the shell page's Decision
/// lands state, its pin 3): a call while the window is in front, from
/// another chat than the one you're reading. As drawn, at the window's
/// top-right on the desktop, and under its app bar, across, on the phone.
/// It rises in at its place and fades out after its [stays], which run
/// while it isn't hovered, starting again as the pointer leaves it
/// (motion.md, *Toast*); a newer call takes its place.
class CallToastLayer extends HookConsumerWidget {
  const CallToastLayer({super.key});

  /// How long it shows (calls.md, *A42's answers*).
  static const stays = Duration(seconds: 6);

  /// How wide it is on the desktop, as drawn, inside its line.
  static const width = 344.0;

  /// How far it rises as it comes in.
  static const rise = 8.0;

  /// Where it stands on the desktop, as drawn: from the window's top, under
  /// the open chat's header, and from its right.
  static const top = 124.0;
  static const right = 18.0;

  /// Its room from the phone's sides and app bar.
  static const phoneMargin = 12.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final call = ref.watch(callToastProvider);
    final motion = Motion.of(context);
    final hovered = useState(false);
    useEffect(() {
      hovered.value = false;
      return null;
    }, [call?.id]);
    useEffect(() {
      if (call == null || hovered.value) return null;
      final timer = Timer(
        stays,
        () => ref.read(callToastProvider.notifier).hide(call),
      );
      return timer.cancel;
    }, [call?.id, hovered.value]);
    // The toast that shows now rises as it comes in; the one it replaces, or
    // whose time is up, fades out where it stands.
    final showing = switch (call) {
      final call? => ValueKey(call.id),
      null => null,
    };
    final switcher = AnimatedSwitcher(
      duration: motion.medium,
      reverseDuration: motion.short,
      switchInCurve: Motion.curve,
      switchOutCurve: Motion.curve,
      layoutBuilder: (current, previous) => Stack(
        alignment: Alignment.topCenter,
        children: [...previous, ?current],
      ),
      transitionBuilder: (child, animation) {
        final coming = showing != null && child.key == showing;
        return FadeTransition(
          opacity: animation,
          child: coming
              ? AnimatedBuilder(
                  animation: animation,
                  builder: (context, child) => Transform.translate(
                    offset: Offset(0, rise * (1 - animation.value)),
                    child: child,
                  ),
                  child: child,
                )
              : child,
        );
      },
      child: switch (call) {
        final call? => MouseRegion(
          key: showing,
          onEnter: (_) => hovered.value = true,
          onExit: (_) => hovered.value = false,
          child: _Toast(call: call),
        ),
        null => const SizedBox.shrink(),
      },
    );
    // It stands beside the frames, over them, so it takes their text.
    final toast = DefaultTextStyle(
      style: Theme.of(context).textTheme.bodyMedium!,
      child: switcher,
    );
    if (FormFactor.of(context) == FormFactor.phone) {
      // Under the app bar, which a narrow window's title bar is over.
      final bars = ref.watch(windowFrameProvider) != null
          ? WindowButtons.size.height
          : MediaQuery.paddingOf(context).top;
      return Positioned(
        top: bars + (PhoneAppBar.height + phoneMargin) * PhoneShell.zoom,
        left: phoneMargin,
        right: phoneMargin,
        child: Zoom(factor: PhoneShell.zoom, child: toast),
      );
    }
    return Positioned(
      top: top,
      right: right,
      width: width + 2 * _Toast.line,
      child: toast,
    );
  }
}

/// One call's toast (app.css's `.toast`): its chat's avatar, its name and
/// its project, muted; then its kind and its item's title, muted; and Open,
/// which opens its item as its Needs you row does, and the toast goes.
class _Toast extends ConsumerWidget {
  const _Toast({required this.call});

  final Call call;

  /// How thick its line is.
  static const line = 1.0;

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
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 11, 10, 11),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(Radii.float),
        border: PixelBorder.allOf(context, color: palette.line, width: line),
        boxShadow: Shadows.float(Theme.of(context).brightness),
      ),
      child: Row(
        spacing: 12,
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Row(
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
                // Words its agent wrote as their bubble reads them (A69).
                if (title != null && call.titleWritten)
                  MessageLine(
                    title,
                    lead: '${call.kind} · ',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: sizes.rowText,
                      color: palette.ink3,
                    ),
                  )
                else
                  Text(
                    title == null ? call.kind : '${call.kind} · $title',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: sizes.rowText,
                      color: palette.ink3,
                    ),
                  ),
              ],
            ),
          ),
          Button(
            label: 'Open',
            small: true,
            onPressed: () {
              ref.read(callToastProvider.notifier).hide(call);
              openItem(
                ref,
                call.chat,
                decision: call.item.decision,
                shows: shows,
              );
            },
          ),
        ],
      ),
    );
  }
}
