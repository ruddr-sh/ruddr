import 'dart:async';
import 'dart:io';

/// The events of [watch], a file's or a folder's `watch()`, with one that
/// can't start told as one that fails later is: by its error, then its end
/// (S601). Every watch the server starts goes through it, so its `onError`
/// is the one place that says a watch failed and has the file read at
/// intervals from then on.
///
/// Dart starts a watch as it's listened to, and hands an error of that
/// start to the zone, never to the listener, nor to a `catch` around the
/// `listen`. Uncaught there, it ends the server: "OS Error: Too many open
/// files", once your programs took the 128 file watchers Linux allows them
/// together. So the listen runs in a zone of its own, which gives the
/// start's error to the listener, and any error after it to the zone it
/// would have reached.
Stream<FileSystemEvent> watched(Stream<FileSystemEvent> Function() watch) =>
    Stream.multi((events) {
      final outside = Zone.current;
      StreamSubscription<FileSystemEvent>? watching;
      var starting = true;
      runZonedGuarded(
        () {
          watching = watch().listen(
            events.addSync,
            onError: events.addErrorSync,
            onDone: events.closeSync,
          );
        },
        (error, stack) {
          if (!starting) return outside.handleUncaughtError(error, stack);
          events
            ..addError(error, stack)
            ..close();
        },
      );
      starting = false;
      events.onCancel = () => watching?.cancel();
    });

/// What tells a change to the file at [path] when no watch does: its size
/// and modification time, or that it isn't there.
Future<String> fileMark(String path) async => switch (await FileStat.stat(
  path,
)) {
  FileStat(type: FileSystemEntityType.notFound) => '-',
  final FileStat stat => '${stat.size} ${stat.modified.microsecondsSinceEpoch}',
};

/// Whether a watch of [folder] hears every write there, whoever makes it
/// (S808): not one on a drive another system writes, as Windows' beside
/// WSL's Linux, or another computer's, whose writes Linux isn't told of.
/// What's mounted where is read from [mounts], Linux's own list; without
/// one, as on a Mac, every folder's are heard.
Future<bool> tellsWrites(
  String folder, {
  String mounts = '/proc/self/mounts',
}) async {
  final String mounted;
  try {
    mounted = await File(mounts).readAsString();
  } on FileSystemException {
    return true;
  }
  var type = '';
  var longest = 0;
  for (final line in mounted.split('\n')) {
    if (line.split(' ') case [_, final at, final its, ...]) {
      final path = at.replaceAll(r'\040', ' ');
      if (path.length >= longest &&
          (path == '/' || path == folder || folder.startsWith('$path/'))) {
        longest = path.length;
        type = its;
      }
    }
  }
  return !_writtenElsewhere.contains(type);
}

/// The file systems whose files another system writes too.
const _writtenElsewhere = {
  '9p',
  'drvfs',
  'virtiofs',
  'nfs',
  'nfs4',
  'cifs',
  'smb3',
  'fuse.sshfs',
};
