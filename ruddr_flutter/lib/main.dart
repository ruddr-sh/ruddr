import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'src/app.dart';
import 'src/backend/backend.dart';
import 'src/backend/server_address.dart';
import 'src/backend/server_backend.dart';
import 'src/shell/open_chat.dart';
import 'src/shell/reopen.dart';
import 'src/shell/window_frame.dart';
import 'src/shell/window_place.dart';

/// The server the build names with `--dart-define=RUDDR_SERVER=<url>`, or
/// none.
const definedServer = String.fromEnvironment('RUDDR_SERVER');

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  // A build whose server the app may not talk to stops here.
  final server = serverAddress(
    defined: definedServer,
    platform: defaultTargetPlatform,
    debug: kDebugMode,
  );
  final desktop = switch (defaultTargetPlatform) {
    TargetPlatform.windows ||
    TargetPlatform.linux ||
    TargetPlatform.macOS => true,
    _ => false,
  };
  final frame = desktop
      ? await DesktopFrame.start(places: PlaceFile.here())
      : null;
  runApp(
    ProviderScope(
      overrides: [
        backendProvider.overrideWithValue(ServerBackend.at(server)),
        windowFrameProvider.overrideWithValue(frame),
        // The executable as the app starts: an install renames it aside
        // and puts the new one in its place.
        installProvider.overrideWithValue(
          desktop ? InstalledApp(Platform.resolvedExecutable) : null,
        ),
        startChatProvider.overrideWithValue(startChatOf(args)),
      ],
      child: const RuddrApp(),
    ),
  );
  // The runner leaves the window hidden for the app to show, where it
  // opens, once its first frame is drawn.
  if (frame != null) {
    await WidgetsBinding.instance.waitUntilFirstFrameRasterized;
    await frame.show();
  }
}
