// The call of the Windows package's look (A406; windows/package_look.sh):
// the app on the demo's made-up chats, run from its package, so that a call
// comes with no agent behind it. It makes one as its window starts, on the
// demo's last chat, and once that chat opens it writes its name to
// look-opened.txt in the package's own folder. Once look-open.txt is there,
// it opens that chat itself, as its row does. Started by a click on that
// notification, as from the notification centre, it makes no call.
//
// windows/package.sh builds it, for a GitHub runner alone, with
// RUDDR_PACKAGE_TARGET=integration_test/package_call.dart.
import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ruddr_flutter/src/app.dart';
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/demo/demo_backend.dart';
import 'package:ruddr_flutter/src/demo/demo_world.dart';
import 'package:ruddr_flutter/src/model/call.dart';
import 'package:ruddr_flutter/src/shell/open_chat.dart';
import 'package:ruddr_flutter/src/shell/side_widths.dart';
import 'package:ruddr_flutter/src/shell/system_notifications.dart';
import 'package:ruddr_flutter/src/shell/window_frame.dart';
import 'package:ruddr_flutter/src/shell/window_place.dart';
import 'package:ruddr_flutter/src/shell/windows_package.dart';

/// What the manifest's COM server starts the app with, as a click on a
/// notification does once the app has gone (windows/package/AppxManifest.xml).
const _clicked = '-ToastActivated';

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  final package = WindowsPackage.here;
  final keeps = windowsKeepsIn(Platform.environment['LOCALAPPDATA'], package);
  if (package == null || keeps == null) {
    stderr.writeln('package_call.dart: it runs from its package alone');
    exit(64);
  }
  final frame = await DesktopFrame.start(
    places: PlaceFile.here(),
    widths: SideWidthsFile.here(),
  );
  final notifications = await WindowsNotifications.start(
    icon: [
      File(Platform.resolvedExecutable).parent.path,
      'app_icon.ico',
    ].join(Platform.pathSeparator),
    package: package,
  );
  final backend = DemoBackend();
  final chat = DemoWorld.at(DateTime.now()).chats.last;
  final container = ProviderContainer(
    overrides: [
      backendProvider.overrideWithValue(backend),
      windowFrameProvider.overrideWithValue(frame),
      systemNotificationsProvider.overrideWithValue(notifications),
    ],
  );
  container.listen(openChatIdProvider, (_, open) {
    if (open != chat.id) return;
    File(
      [keeps, 'look-opened.txt'].join(Platform.pathSeparator),
    ).writeAsStringSync(chat.name);
  });
  runApp(
    UncontrolledProviderScope(container: container, child: const RuddrApp()),
  );
  await WidgetsBinding.instance.waitUntilFirstFrameRasterized;
  await frame.show();
  final ask = File([keeps, 'look-open.txt'].join(Platform.pathSeparator));
  Timer.periodic(const Duration(milliseconds: 500), (asked) {
    if (!ask.existsSync()) return;
    asked.cancel();
    container.read(openChatIdProvider.notifier).open(chat.id, fromRail: true);
  });
  if (args.contains(_clicked)) return;
  backend.call(
    Call(
      id: 406,
      item: CallItem(CallType.finished, chat.id),
      at: DateTime.now(),
      showAs: CallShow.notification,
      chatName: chat.name,
      avatarSeed: chat.seed ?? '',
      project: chat.project,
      title: chat.latest,
    ),
  );
}
