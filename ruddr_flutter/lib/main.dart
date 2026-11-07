import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'src/app.dart';
import 'src/backend/backend.dart';
import 'src/backend/fake_backend.dart';
import 'src/shell/window_frame.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final frame = switch (defaultTargetPlatform) {
    TargetPlatform.windows ||
    TargetPlatform.linux ||
    TargetPlatform.macOS => await DesktopFrame.start(),
    _ => null,
  };
  runApp(
    ProviderScope(
      overrides: [
        // No server client yet: the window shows no chats.
        backendProvider.overrideWithValue(FakeBackend()),
        windowFrameProvider.overrideWithValue(frame),
      ],
      child: const CommandApp(),
    ),
  );
}
