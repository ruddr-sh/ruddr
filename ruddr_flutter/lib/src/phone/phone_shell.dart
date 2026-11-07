import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../shell/thread_state.dart';
import '../shell/title_bar.dart';
import '../shell/window_frame.dart';
import '../theme/palette.dart';
import 'home.dart';

/// The window's content on the phone: Home, between Android's status and
/// navigation bars, on the page's ground, which runs under the bars, whose
/// icons take the theme's contrast. A desktop window as narrow as a phone
/// keeps its title bar above Home.
class PhoneShell extends ConsumerWidget {
  const PhoneShell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final frame = ref.watch(windowFrameProvider);
    // Each chat's Allow?s and stops are kept from the start, whether or not
    // its chat is open as they come and go.
    ref.listen(attentionsProvider, (_, _) {});
    final palette = Palette.of(context);
    final icons = switch (Theme.of(context).brightness) {
      Brightness.light => Brightness.dark,
      Brightness.dark => Brightness.light,
    };
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: const Color(0x00000000),
        statusBarIconBrightness: icons,
        systemNavigationBarColor: palette.page,
        systemNavigationBarIconBrightness: icons,
      ),
      child: ColoredBox(
        color: palette.page,
        child: DefaultTextStyle(
          style: Theme.of(context).textTheme.bodyMedium!,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (frame != null) TitleBar(frame: frame),
              const Expanded(child: SafeArea(child: Home())),
            ],
          ),
        ),
      ),
    );
  }
}
