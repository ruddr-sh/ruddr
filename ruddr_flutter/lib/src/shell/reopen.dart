import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../model/chat.dart';
import '../widgets/buttons.dart';
import 'open_chat.dart';
import 'window_frame.dart';

/// The build the app was built from: the commit the build names with
/// `--dart-define=RUDDR_BUILD=<commit>`, as its install names it in
/// `ruddr.build`. Empty for a build of your own.
final ownBuildProvider = Provider<String>(
  (ref) => const String.fromEnvironment('RUDDR_BUILD'),
);

/// Where the app is installed: what was installed there last, and the app
/// to start there.
abstract interface class Install {
  /// The build installed there, as its `ruddr.build` names it, then each
  /// one installed after it; null while none is named.
  Stream<String?> get build;

  /// Starts the app installed there with [args], in a window of its own.
  Future<void> start(List<String> args);
}

/// The install the app runs from, which `main` sets on a desktop. A phone
/// has none, and neither does a build of your own.
final installProvider = Provider<Install?>((ref) => null);

/// The build installed, as it changes; null while none is named.
final installedBuildProvider = StreamProvider<String?>(
  (ref) => ref.watch(installProvider)?.build ?? const Stream.empty(),
);

/// Whether another build than the app's own is installed, for Reopen to
/// open. Never without a `ruddr.build`.
final newBuildProvider = Provider<bool>((ref) {
  final installed = ref.watch(installedBuildProvider).value;
  return installed != null && installed != ref.watch(ownBuildProvider);
});

/// The app installed beside [executable], the one running, as the install
/// puts it there: it renames each file it replaces aside, puts the new one
/// in its place, and writes the build's commit in `ruddr.build` last.
class InstalledApp implements Install {
  InstalledApp(this.executable);

  /// The running app's executable, as it was when the app started: the
  /// install puts the new one in its place.
  final String executable;

  /// The file beside the executable that names the build installed.
  static const buildFile = 'ruddr.build';

  @override
  Stream<String?> get build {
    final folder = File(executable).parent;
    final file = File('${folder.path}${Platform.pathSeparator}$buildFile');
    StreamSubscription<FileSystemEvent>? changes;
    // Each read waits for the last, so the builds come in the order the
    // install wrote them.
    var reading = Future<void>.value();
    late final StreamController<String?> builds;
    void read() => reading = reading.then((_) async {
      final build = await _buildIn(file);
      if (!builds.isClosed) builds.add(build);
    });
    builds = StreamController(
      onListen: () {
        try {
          changes = folder
              .watch()
              .where(_touchesBuildFile)
              .listen((_) => read(), onError: (Object _) {});
        } on FileSystemException {
          // A folder that can't be watched keeps the build first read.
        }
        read();
      },
      onCancel: () => changes?.cancel(),
    );
    return builds.stream.distinct();
  }

  static bool _touchesBuildFile(FileSystemEvent event) =>
      _isBuildFile(event.path) ||
      event is FileSystemMoveEvent &&
          event.destination != null &&
          _isBuildFile(event.destination!);

  static bool _isBuildFile(String path) =>
      path.split(RegExp(r'[/\\]')).last == buildFile;

  /// The build [file] names, or null without one.
  static Future<String?> _buildIn(File file) async {
    try {
      final build = (await file.readAsString()).trim();
      return build.isEmpty ? null : build;
    } on FileSystemException {
      return null;
    }
  }

  @override
  Future<void> start(List<String> args) =>
      Process.start(executable, args, mode: ProcessStartMode.detached);
}

/// What Reopen starts the installed app with: the open [chat], for its
/// window to open again.
List<String> reopenArgs(ChatId? chat) => [
  if (chat != null) '--chat=${chat.value}',
];

/// The chat a window started with [args] opens: the one Reopen gave it
/// ([reopenArgs]), or none.
ChatId? startChatOf(List<String> args) {
  for (final arg in args) {
    if (arg.startsWith('--chat=')) {
      if (int.tryParse(arg.substring('--chat='.length)) case final id?) {
        return ChatId(id);
      }
    }
  }
  return null;
}

/// Reopen: it starts the installed app with the open chat, then closes this
/// window, so that the new one opens where this one was (DesktopFrame).
/// Once it has started it, it asks no more, as the window closes.
final reopenProvider = NotifierProvider<Reopener, bool>(Reopener.new);

class Reopener extends Notifier<bool> {
  /// Whether it has started the installed app.
  @override
  bool build() => false;

  Future<void> reopen() async {
    final install = ref.read(installProvider);
    final frame = ref.read(windowFrameProvider);
    if (state || install == null || frame == null) return;
    state = true;
    try {
      await install.start(reopenArgs(ref.read(openChatProvider)?.id));
    } catch (error, stack) {
      // The window stays, for Reopen to try again.
      state = false;
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'ruddr',
          context: ErrorDescription('while starting the installed app'),
        ),
      );
      return;
    }
    frame.close();
  }
}

/// Reopen in the window's bar, once another build is installed: golden, as
/// a primary button is (shell.md, Reopen is golden).
class ReopenButton extends ConsumerWidget {
  const ReopenButton({super.key});

  static const label = 'Reopen';

  /// How wide it is drawn under [context].
  static double widthOf(BuildContext context) =>
      Button.widthOf(context, label, small: true);

  @override
  Widget build(BuildContext context, WidgetRef ref) => Button(
    label: label,
    look: ButtonLook.primary,
    small: true,
    onPressed: () => unawaited(ref.read(reopenProvider.notifier).reopen()),
  );
}
