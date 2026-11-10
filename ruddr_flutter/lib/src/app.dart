import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'phone/phone_shell.dart';
import 'shell.dart';
import 'shell/calls.dart';
import 'shell/window_frame.dart';
import 'theme/form_factor.dart';
import 'theme/motion.dart';
import 'theme/sizes.dart';
import 'theme/theme.dart';
import 'widgets/system_bars.dart';
import 'widgets/touch_target.dart';
import 'widgets/zoom.dart';

/// The app's name, in its title bar and its runners.
const appName = 'Ruddr';

/// The app. Its theme follows the system's, and every colour cross-fades when
/// the system's turns.
class RuddrApp extends StatelessWidget {
  const RuddrApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      // MaterialApp's own cross-fade is set above the MediaQuery that says
      // whether to animate; the root's reads it, so it carries the turn.
      themeAnimationDuration: Duration.zero,
      builder: (context, child) => AppRoot(child: child!),
      home: const _Frame(),
    );
  }
}

/// The frame of the window's form factor: the phone's, with Home, under the
/// phone's width, and the desktop's from it, which a phone turned sideways
/// gets too, with the calls over either. Android's bars over either take
/// the theme's contrast.
class _Frame extends StatelessWidget {
  const _Frame();

  @override
  Widget build(BuildContext context) => SystemBars(
    child: Calls(
      child: switch (FormFactor.of(context)) {
        FormFactor.phone => const PhoneShell(),
        FormFactor.desktop => const Shell(),
      },
    ),
  );
}

/// What the app holds over its frames: the form factor, from the window's
/// width, so that a narrow desktop window gets the phone's too; the touch
/// the phone's controls take; the theme, which cross-fades as the system's
/// turns, and whose type is a little larger on the phone; and the desktop
/// window's zoom, [Shell.zoom], over everything it draws, its menus and tips
/// included. A phone turned sideways, which has the desktop's frame but no
/// window of a desktop's, keeps its sizes.
class AppRoot extends ConsumerWidget {
  const AppRoot({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final formFactor = FormFactor.ofWidth(MediaQuery.sizeOf(context).width);
    final window = ref.watch(windowFrameProvider) != null;
    final theme = Theme.of(context);
    return FormFactorScope(
      formFactor: formFactor,
      child: TouchTargets(
        enabled: formFactor == FormFactor.phone,
        child: AnimatedTheme(
          data: switch (formFactor) {
            FormFactor.desktop => theme,
            // What sets no size of its own takes the phone's.
            FormFactor.phone => theme.copyWith(
              textTheme: theme.textTheme.copyWith(
                bodyMedium: theme.textTheme.bodyMedium!.copyWith(
                  fontSize: Sizes.phone.base,
                ),
              ),
            ),
          },
          duration: Motion.of(context).short,
          curve: Motion.curve,
          // The phone zooms its screens itself, under its title bar.
          child: Zoom(
            factor: formFactor == FormFactor.desktop && window ? Shell.zoom : 1,
            child: child,
          ),
        ),
      ),
    );
  }
}
