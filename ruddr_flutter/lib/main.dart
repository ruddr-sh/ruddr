import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'src/app.dart';
import 'src/backend/backend.dart';
import 'src/backend/server_backend.dart';
import 'src/shell/window_frame.dart';

/// The server the app talks to: `--dart-define=COMMAND_SERVER=<url>`, else
/// the one on this machine, which Windows reaches through WSL's localhost
/// (SPEC §14).
const serverUrl = String.fromEnvironment(
  'COMMAND_SERVER',
  defaultValue: 'http://localhost:8740/',
);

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
        backendProvider.overrideWithValue(
          ServerBackend.at(Uri.parse(serverUrl)),
        ),
        windowFrameProvider.overrideWithValue(frame),
      ],
      child: const CommandApp(),
    ),
  );
}
