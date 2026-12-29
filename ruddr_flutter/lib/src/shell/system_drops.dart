import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'wsl.dart';

// What you drag from another app and drop on a chat, or on a box, goes in
// that box (A541): a picture as a pasted one does, any other file by its
// path, as one you pick there. The system's own part tells of the drag
// (third_party/desktop_drop), and Flutter's hit test finds what's under it.

/// What's dragged from another app over the window, told as it goes.
sealed class SystemDrag {
  const SystemDrag();
}

/// It's over the window, [at], in the view's own pixels.
final class DragOver extends SystemDrag {
  const DragOver(this.at);

  final Offset at;
}

/// It left the window, or was let go of elsewhere.
final class DragGone extends SystemDrag {
  const DragGone();
}

/// It was dropped [at]: [what], each a file's path or an address
/// ([isAddress]), as the app it came from gave them.
final class Dropped extends SystemDrag {
  const Dropped(this.at, this.what);

  final Offset at;
  final List<String> what;
}

/// What tells of a drag from another app.
abstract interface class SystemDrops {
  Stream<SystemDrag> get drags;
}

/// This desktop's drags, which `main` sets; none on a phone.
final systemDropsProvider = Provider<SystemDrops?>((ref) => null);

/// The drags as the fork's native parts tell them on its channel.
final class ChannelDrops implements SystemDrops {
  ChannelDrops() {
    channel.setMethodCallHandler(_heard);
  }

  static const channel = MethodChannel('desktop_drop');

  final _drags = StreamController<SystemDrag>.broadcast();

  @override
  Stream<SystemDrag> get drags => _drags.stream;

  /// Where the drag was last, which a drop on Windows and on a Mac, told by
  /// what it brings alone, was at.
  var _last = Offset.zero;

  Future<void> _heard(MethodCall call) async {
    switch ((call.method, call.arguments)) {
      case ('entered' || 'updated', final List<Object?> at):
        _drags.add(DragOver(_last = _pixelsAt(at)));
      case ('exited', _):
        _drags.add(const DragGone());
      case ('performOperation', final List<Object?> paths):
        _drags.add(Dropped(_last, paths.cast()));
      case ('performOperation_macos', final List<Object?> files):
        _drags.add(
          Dropped(_last, [
            for (final file in files.cast<Map<Object?, Object?>>())
              file['path']! as String,
          ]),
        );
      case (
        'performOperation_linux',
        [final String list, final List<Object?> at],
      ):
        _drags.add(Dropped(_pixelsAt(at), urisIn(list)));
    }
  }

  /// [at] in the view's own pixels, as Windows tells it; the others tell it
  /// in points.
  static Offset _pixelsAt(List<Object?> at) {
    final told = Offset(at[0]! as double, at[1]! as double);
    if (defaultTargetPlatform == TargetPlatform.windows) return told;
    final view = WidgetsBinding.instance.platformDispatcher.implicitView;
    return told * (view?.devicePixelRatio ?? 1);
  }

  /// What [list], a `text/uri-list`, names: a file's path for its address,
  /// any other address as it is; the lines that begin with # say nothing.
  static List<String> urisIn(String list) => [
    for (final line in const LineSplitter().convert(list))
      if (line.trim() case final uri when uri.isNotEmpty && uri[0] != '#')
        _pathIn(uri) ?? uri,
  ];

  /// The path [uri] names on this computer; null where it names none, as
  /// another computer's file, or one whose name isn't UTF-8, which no words
  /// can hold.
  static String? _pathIn(String uri) {
    final file = Uri.tryParse(uri);
    if (file == null || !file.isScheme('file')) return null;
    if (file.hasQuery || file.hasFragment) return null;
    // The files app may name this computer itself.
    final here = ['', 'localhost', Platform.localHostname.toLowerCase()];
    if (!here.contains(file.host)) return null;
    try {
      return Uri.decodeComponent(file.path);
    } on Object {
      return null;
    }
  }
}

/// A place that takes what's dropped on it: the box in it that [takes] it,
/// none while it has none, and whether a drag is [over] it now.
class DropPlace {
  final over = ValueNotifier(false);

  void Function(List<String> what)? takes;
}

/// Its [child] takes what's dropped anywhere on it, for the box in it that
/// asks to ([boxOf]), as a chat does.
class DropArea extends StatefulWidget {
  const DropArea({super.key, this.place, required this.child});

  /// The place it is, a box's own; null for one a box in it takes.
  final DropPlace? place;

  final Widget child;

  /// The place the box at [context] takes the drops of; null in none.
  static DropPlace? boxOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_InDropArea>()?.place;

  @override
  State<DropArea> createState() => _DropAreaState();
}

class _DropAreaState extends State<DropArea> {
  late final _own = DropPlace();

  @override
  Widget build(BuildContext context) {
    final place = widget.place ?? _own;
    return _InDropArea(
      place: place,
      child: MetaData(
        metaData: place,
        behavior: HitTestBehavior.translucent,
        child: widget.child,
      ),
    );
  }
}

class _InDropArea extends InheritedWidget {
  const _InDropArea({required this.place, required super.child});

  final DropPlace place;

  @override
  bool updateShouldNotify(_InDropArea old) => place != old.place;
}

/// Hears the drags over the window for the places in [child]: the innermost
/// one under the pointer takes it, so that a dialog over a chat keeps it
/// from the chat.
class DropsHeard extends ConsumerStatefulWidget {
  const DropsHeard({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<DropsHeard> createState() => _DropsHeardState();
}

class _DropsHeardState extends ConsumerState<DropsHeard> {
  StreamSubscription<SystemDrag>? _drags;
  DropPlace? _over;

  @override
  void initState() {
    super.initState();
    _drags = ref.read(systemDropsProvider)?.drags.listen(_heard);
  }

  @override
  void dispose() {
    _drags?.cancel();
    super.dispose();
  }

  void _heard(SystemDrag drag) {
    switch (drag) {
      case DragOver(:final at):
        _goOver(_placeAt(at));
      case DragGone():
        _goOver(null);
      case Dropped(:final at, :final what):
        _goOver(null);
        final takes = _placeAt(at)?.takes;
        if (what.isEmpty) return;
        if (takes != null) return takes(what);
        for (final each in what) {
          unawaited(forgetDropped(each));
        }
    }
  }

  void _goOver(DropPlace? place) {
    if (place == _over) return;
    _over?.over.value = false;
    _over = place;
    place?.over.value = true;
  }

  /// The innermost place under [pixels] that a box takes the drops of.
  DropPlace? _placeAt(Offset pixels) {
    final view = View.of(context);
    final hit = HitTestResult();
    RendererBinding.instance.hitTestInView(
      hit,
      pixels / view.devicePixelRatio,
      view.viewId,
    );
    for (final entry in hit.path) {
      if (entry.target case RenderMetaData(
        metaData: final DropPlace place,
      ) when place.takes != null) {
        return place;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// How long WSL may take to name a path its own way.
const _turnWithin = Duration(seconds: 5);

/// [path], a file's on this computer, as your agents reach it: on Windows as
/// its [wsl] mounts it, in [distro] or its default, and as it is where WSL
/// can't say.
Future<String> pathForAgents(String path, {Wsl? wsl, String? distro}) async {
  if (wsl == null) return path;
  try {
    final turned = await wsl.exec(distro, [
      'wslpath',
      '-u',
      path,
    ], within: _turnWithin);
    final its = turned?.out.trim() ?? '';
    return turned?.code == 0 && its.startsWith('/') ? its : path;
  } on WslFailed {
    return path;
  }
}

/// Whether [dropped] is an address, of the web, of a picture held in it or of
/// a file elsewhere, and not a path here: a scheme of one letter is a disk's.
bool isAddress(String dropped) => _scheme.hasMatch(dropped);

final _scheme = RegExp('^[A-Za-z][A-Za-z0-9+.-]+:');

/// Where this desktop's drops write what comes with no path, as a picture
/// from a browser, a folder a drop, each [named] so (third_party/desktop_drop):
/// in one of theirs in the system's temporary folder, or on Linux, whose
/// `/tmp` everyone on the computer shares, right in it.
({Directory within, String named}) get _dropFolders {
  final temporary = Directory.systemTemp;
  return defaultTargetPlatform == TargetPlatform.linux
      ? (within: temporary, named: 'ruddr-drop-')
      : (within: Directory('${temporary.path}/ruddr-drops'), named: '');
}

/// Takes what was [dropped] away where its drop itself wrote it, and its
/// drop's folder with the last in it (L681). A file of your own stays.
Future<void> forgetDropped(String dropped) async {
  if (isAddress(dropped)) return;
  final file = File(dropped);
  final folder = file.parent;
  final drops = _dropFolders;
  try {
    if (!_nameOf(folder).startsWith(drops.named) ||
        !await FileSystemEntity.identical(
          folder.parent.path,
          drops.within.path,
        )) {
      return;
    }
    await file.delete();
    await folder.delete();
  } on FileSystemException {
    // Another of its drop's is still in the folder, or a program holds the
    // file: [clearOldDrops] takes what's left.
  }
}

/// How long what a drop wrote stays for your agents, whose words hold its
/// path where it's no picture, and may be a draft's still.
const _dropsKept = Duration(days: 7);

/// Takes away what drops wrote and left, [_dropsKept] before [now] or
/// earlier (L681): a file that went in a box by its path, or one the app
/// ended before reading.
Future<void> clearOldDrops(DateTime now) async {
  final drops = _dropFolders;
  try {
    await for (final folder in drops.within.list(followLinks: false)) {
      if (folder is! Directory || !_nameOf(folder).startsWith(drops.named)) {
        continue;
      }
      try {
        final written = (await folder.stat()).modified;
        if (now.difference(written) < _dropsKept) continue;
        await folder.delete(recursive: true);
      } on FileSystemException {
        // Another account's, or a program holds a file of it.
      }
    }
  } on FileSystemException {
    // No drop has written here.
  }
}

/// What [folder] is called.
String _nameOf(Directory folder) => folder.uri.pathSegments.lastWhere(
  (part) => part.isNotEmpty,
  orElse: () => '',
);

/// The most a picture's web address may give, and how long it may take.
const _mostFetched = 32 * 1024 * 1024;
const _fetchWithin = Duration(seconds: 15);

/// The bytes at [address], which a browser on Linux drags a picture by; null
/// where they don't come, are too many for a picture, or are said to be
/// something else, as a link's page is, which isn't read then.
Future<Uint8List?> fetched(Uri address) async {
  final client = HttpClient()..connectionTimeout = _fetchWithin;
  try {
    return await () async {
      final answer = await (await client.getUrl(address)).close();
      if (answer.statusCode != HttpStatus.ok) return null;
      final kind = answer.headers.contentType;
      if (kind != null &&
          kind.primaryType != 'image' &&
          kind.mimeType != 'application/octet-stream') {
        return null;
      }
      final bytes = BytesBuilder(copy: false);
      await for (final part in answer) {
        bytes.add(part);
        if (bytes.length > _mostFetched) return null;
      }
      return bytes.takeBytes();
    }().timeout(_fetchWithin);
  } on IOException {
    return null;
  } on TimeoutException {
    return null;
  } finally {
    client.close(force: true);
  }
}
