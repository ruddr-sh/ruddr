import 'package:flutter/material.dart';

import 'phone/phone_shell.dart';
import 'shell.dart';
import 'theme/form_factor.dart';
import 'theme/motion.dart';
import 'theme/sizes.dart';
import 'theme/theme.dart';
import 'widgets/system_bars.dart';
import 'widgets/touch_target.dart';

/// The app's name, in its title bar and its runners.
const appName = 'Command';

/// The app. Its theme follows the system's, and every colour cross-fades when
/// the system's turns.
class CommandApp extends StatelessWidget {
  const CommandApp({super.key});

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
/// gets too. Android's bars over either take the theme's contrast.
class _Frame extends StatelessWidget {
  const _Frame();

  @override
  Widget build(BuildContext context) => SystemBars(
    child: switch (FormFactor.of(context)) {
      FormFactor.phone => const PhoneShell(),
      FormFactor.desktop => const Shell(),
    },
  );
}

/// What the app holds over its frames: the form factor, from the window's
/// width, so that a narrow desktop window gets the phone's too; the touch
/// the phone's controls take; and the theme, which cross-fades as the
/// system's turns, and whose type is a little larger on the phone.
class AppRoot extends StatelessWidget {
  const AppRoot({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final formFactor = FormFactor.ofWidth(MediaQuery.sizeOf(context).width);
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
          child: child,
        ),
      ),
    );
  }
}
