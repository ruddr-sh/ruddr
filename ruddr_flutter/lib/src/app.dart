import 'package:flutter/material.dart';

import 'shell.dart';
import 'theme/motion.dart';
import 'theme/theme.dart';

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
      // whether to animate; the builder's reads it, so it carries the turn.
      themeAnimationDuration: Duration.zero,
      builder: (context, child) => AnimatedTheme(
        data: Theme.of(context),
        duration: Motion.of(context).short,
        curve: Motion.curve,
        child: child!,
      ),
      home: const Shell(),
    );
  }
}
