import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:ruddr_client/page_files.dart';
import 'package:ruddr_client/page_kit.dart';

import '../generated/protocol.dart' show PageFilePart;
import '../machine/disk_writes.dart';
import '../machine/system_reader.dart';
import '../reads_aside.dart';
import '../whole_file.dart';
import 'headless_chromium.dart';
import 'page_shot.dart';
import 'shared_chromium.dart';

/// The part [range] asks of [file], as the app is sent it (L557).
Future<PageFilePart> pageFilePartOf(File file, ByteRange range) async {
  final (:bytes, :size, :mark) = await partOfFile(file, range);
  return PageFilePart(
    bytes: ByteData.sublistView(bytes),
    size: size,
    mark: mark,
  );
}

/// A page's pictures (S93; pages.md, A page's picture): each version
/// pictured twice, light and dark, the page's top at 1,280 by 800 as WebP,
/// kept in the version's folder as `picture-light.webp` and
/// `picture-dark.webp`, beside its `files/`, and never changed.
///
/// Chromium takes them, WebView2's engine, so a picture is what the app
/// shows: the one browser every picture and shot shares, up to three made
/// in it at once, which stops once none came for a while ([SharedChromium];
/// S810). The version's kept files are served to it on 127.0.0.1
/// at a free port, as the app serves them, under a folder of their own
/// (`/files/`), and the kit at its own address ([kitAddress]), so a file of
/// the page's own never meets it (S208), with the app's letters beside it
/// ([kitFonts]; A633); an artifact's version is its
/// file's, its own folder served at the root, as before the kit, an
/// address from `/` reaching its files (S113). 127.0.0.1 is every account's
/// of the computer, so what's served is given only at the address made for
/// that picture, whose name nobody else knows (S956). Each version's two are made
/// in one tab, within [deadline]; a state's shot takes its turn among them
/// ([shot]), and a version the app asks for goes ahead of both ([of]).
///
/// A version that can't be pictured, as on a machine with no Chromium or
/// for a page that doesn't load within [deadline], has none, logged, and
/// isn't tried again while the server runs. One whose browser ended, which
/// another's page may have done, is tried once more at once.
final class PagePictures {
  PagePictures({
    required this.chromium,
    required this.home,
    this.kit = kitStyle,
    required this.letters,
    this.deadline = const Duration(seconds: 30),
    SystemReader? system,
    this._timer,
    this.readAside = readOnLoop,
    void Function(String message)? log,
  }) : system = system ?? SystemReader.here(),
       _log = log ?? ((_) {});

  /// Chromium's program, by the full path the server found it at (S137;
  /// ThisMachine); null on a machine with none, where no picture is
  /// taken.
  final String? chromium;

  /// The folder each browser's profile goes in, a folder of its own: the
  /// home folder.
  final String home;

  /// The system's reader, which tells whose profiles were left (S271):
  /// this machine's when none is given.
  final SystemReader system;

  /// What reads a picture's file off the server's loop (S808;
  /// `ReadsAside.run`); on it, without one.
  final ReadAside readAside;

  /// The kit a page's live link loads ([kitAddress]): Ruddr's own.
  final String kit;

  /// The folder of the app's letters, which a page is drawn in (A633;
  /// [kitLetters]). One with none has it drawn in the system's.
  final String letters;

  /// The [letters] of a server that runs in [folder]: those its bundle
  /// carries, else the app's own beside it, as from the checkout.
  static String lettersBeside(String folder) {
    final carried = '$folder/config/fonts';
    return Directory(carried).existsSync()
        ? carried
        : '$folder/../ruddr_flutter/assets/fonts';
  }

  /// The most a version's pictures, or a shot, may take from their turn
  /// on, Chromium's start included.
  final Duration deadline;

  final void Function(String message) _log;
  final Timer Function(Duration after, void Function() then)? _timer;

  /// What draws them; null on a machine with no Chromium.
  late final SharedChromium? _browser = switch (chromium) {
    final program? => SharedChromium(
      program: program,
      home: home,
      system: system,
      deadline: deadline,
      timer: _timer,
      log: _log,
    ),
    null => null,
  };

  /// The WebP quality pictures are kept at.
  static const quality = 85;

  /// The pictures being taken or waiting to be, by version folder.
  final _taking = <String, Future<void>>{};

  /// The kept pictures being read, by path, each once for all that ask
  /// meanwhile.
  final _reading = <String, Future<Uint8List?>>{};

  /// The version folders that couldn't be pictured.
  final _failed = <String>{};

  /// The version folders the app waits for ([of]).
  final _asked = <String>{};

  var _closed = false;
  var _toldNone = false;

  /// The file [folder]'s picture in its [dark] or light theme is kept in.
  static String fileOf(String folder, {required bool dark}) =>
      '$folder/picture-${dark ? 'dark' : 'light'}.webp';

  /// Pictures the version in [folder], whose page is `files/[page]`, in its
  /// turn, unless it has its pictures: its open or publish doesn't wait for
  /// it.
  void take(String folder, String page) => unawaited(_taken(folder, page));

  /// [folder]'s picture in its [dark] or light theme, its page at
  /// `files/[page]`, or at [page] under [root] when it's given, as an
  /// artifact's file is pictured from its own folder (S113): the one kept,
  /// else taken now, ahead of what waits and nobody looks at (S810); null
  /// for a version that can't be pictured. Where the page is drawn as it's
  /// asked for, [drawn] draws it, and the file kept at [page] isn't read
  /// (S962).
  Future<Uint8List?> of(
    String folder,
    String page, {
    required bool dark,
    String? root,
    Future<List<int>> Function()? drawn,
  }) async {
    final before = await kept(folder, dark: dark);
    if (before != null) return before;
    _asked.add(folder);
    try {
      await _taken(folder, page, root: root, drawn: drawn);
    } finally {
      _asked.remove(folder);
    }
    // Never a read begun before it was taken.
    return readAside(_readOf(fileOf(folder, dark: dark)));
  }

  /// [folder]'s picture in its [dark] or light theme, as kept, read in one
  /// go; null for one not taken yet.
  Future<Uint8List?> kept(String folder, {required bool dark}) {
    final path = fileOf(folder, dark: dark);
    return _reading[path] ??= readAside(_readOf(path)).whenComplete(() {
      _reading.remove(path);
    });
  }

  /// What reads the picture at [path]: made here, where it holds the path
  /// alone, as what goes to another isolate must.
  static Uint8List? Function() _readOf(String path) => () {
    try {
      return File(path).readAsBytesSync();
    } on PathNotFoundException {
      return null;
    }
  };

  /// The state at [address] of the page at [page], its path from [root],
  /// its drawing alone at [size], as PNG ([shootState]; L305): the files
  /// under [root] served as an artifact's are, the kit at its own address,
  /// in its turn and within [deadline].
  ///
  /// Throws [ShotFault] for a page that can't show it, on a machine with no
  /// Chromium, or when the browser that drew it ended; [TimeoutException]
  /// for a page that doesn't draw in time.
  Future<Uint8List> shot(
    String root,
    String page, {
    required String address,
    required ShotSize size,
    String? on,
  }) async {
    final browser = _browser;
    if (browser == null) {
      throw const ShotFault('no Chromium on this machine, to draw it in');
    }
    try {
      return await _drawnIn(
        browser,
        () => _serve(root, kit: kit, letters: letters),
        (tab, served) => shootState(
          tab,
          served.replace(pathSegments: page.split('/')),
          address: address,
          size: size,
          on: on,
        ),
      );
    } on ChromiumEnded catch (ended) {
      throw ShotFault('$ended before it was drawn: shoot it again');
    }
  }

  /// Takes no picture from now on, waits for those being taken, and stops
  /// the browser.
  Future<void> close() async {
    _closed = true;
    await _browser?.close();
  }

  /// What [draw] makes in a tab of [browser]'s in its turn, given the address
  /// of the server [serve] starts for it, which ends with it.
  Future<T> _drawnIn<T>(
    SharedChromium browser,
    Future<({HttpServer server, Uri address})> Function() serve,
    Future<T> Function(ChromiumTab tab, Uri address) draw, {
    bool Function()? ahead,
  }) {
    HttpServer? server;
    return browser
        .draw((tab) async {
          final served = await serve();
          server = served.server;
          return draw(tab, served.address);
        }, ahead: ahead)
        .whenComplete(() => server?.close(force: true));
  }

  Future<void> _taken(
    String folder,
    String page, {
    String? root,
    Future<List<int>> Function()? drawn,
  }) {
    if (_has(folder) || _failed.contains(folder) || _closed) {
      return Future.value();
    }
    return _taking[folder] ??= _picture(
      folder,
      page,
      root,
      drawn,
    ).whenComplete(() => _taking.removeWhere((taken, _) => taken == folder));
  }

  bool _has(String folder) =>
      File(fileOf(folder, dark: false)).existsSync() &&
      File(fileOf(folder, dark: true)).existsSync();

  /// Pictures [page] into [folder]: a version's, served from its kept
  /// files, or with [root], an artifact's, served from that folder; what
  /// [drawn] draws in its place, where it's given.
  Future<void> _picture(
    String folder,
    String page,
    String? root,
    Future<List<int>> Function()? drawn,
  ) async {
    final browser = _browser;
    if (browser == null) {
      _failed.add(folder);
      if (!_toldNone) {
        _toldNone = true;
        _log('no Chromium on this machine: pages have no pictures');
      }
      return;
    }
    Future<void> draw() => _drawnIn(
      browser,
      () => root == null
          ? _serve(
              '$folder/files',
              under: 'files',
              kit: kit,
              letters: letters,
              drawn: drawn == null ? null : (page: page, draw: drawn),
            )
          : _serve(root, letters: letters),
      (tab, served) => _pictureIn(
        tab,
        folder,
        served.replace(
          pathSegments: [if (root == null) 'files', ...page.split('/')],
        ),
      ),
      ahead: () => _asked.contains(folder),
    );
    try {
      try {
        await draw();
      } on ChromiumEnded {
        if (_closed) return;
        await draw();
      }
    } on Object catch (error) {
      if (_closed && error is ChromiumEnded) return;
      _failed.add(folder);
      DiskWrites.heard(error);
      _log('could not picture $folder (${error.runtimeType}): $error');
    }
  }

  /// Pictures the page at [url] in [tab] into [folder], light then dark.
  Future<void> _pictureIn(ChromiumTab tab, String folder, Uri url) async {
    final picturing = Stopwatch()..start();
    for (final dark in [false, true]) {
      await tab.open(url, dark: dark);
      final bytes = await tab.picture(quality: quality);
      await writeBytesWhole(
        fileOf(folder, dark: dark),
        bytes,
        makesFolder: false,
      );
    }
    _log('pictured $folder in ${picturing.elapsedMilliseconds} ms');
  }

  /// Serves the files under [root] on 127.0.0.1 at a free port, each at
  /// its path from it, under the folder [under] when given, as the app
  /// serves a version's, with [kit] at [kitAddress] when given (S208), and
  /// the app's letters in the folder [letters] ([answerKit]); anything else
  /// is 404, and so is all of it for one who asks it by another name than the
  /// address given, a key of this server's alone (S956): under `localhost`,
  /// which Ruddr's Chromium takes to 127.0.0.1 whatever stands before it, so
  /// that an address from `/` carries it too. A page [drawn] as it's asked for
  /// is what that draws.
  static Future<({HttpServer server, Uri address})> _serve(
    String root, {
    String? under,
    String? kit,
    required String letters,
    ({String page, Future<List<int>> Function() draw})? drawn,
  }) async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final address = Uri(
      scheme: 'http',
      host: '${_newKey()}.localhost',
      port: server.port,
    );
    server.listen((request) async {
      final response = request.response;
      try {
        if (request.headers.value(HttpHeaders.hostHeader) !=
            address.authority) {
          response.statusCode = HttpStatus.notFound;
          return;
        }
        final path = request.uri.pathSegments;
        final inside = under == null || path.firstOrNull == under;
        // The file's path from [root].
        final segments = under == null ? path : path.skip(1).toList();
        final file = File('$root/${segments.join('/')}');
        if (await answerKit(
          request,
          kit: kit == null ? null : () => kit,
          letters: (file) => File('$letters/$file').readAsBytes(),
        )) {
          return;
        }
        if (request.method != 'GET' ||
            !inside ||
            segments.isEmpty ||
            segments.any((part) => part == '..' || part.isEmpty) ||
            !await file.exists()) {
          response.statusCode = HttpStatus.notFound;
        } else {
          final draw = segments.join('/') == drawn?.page ? drawn?.draw : null;
          // As the app serves it.
          await answerPageFile(
            request,
            segments.last,
            whole: () async =>
                draw == null ? file.openRead() : Stream.value(await draw()),
            part: (range) async =>
                draw == null ? partOfFile(file, range) : null,
          );
        }
      } on Object {
        response.statusCode = HttpStatus.internalServerError;
      } finally {
        await response.close();
      }
    });
    return (server: server, address: address);
  }

  /// 16 bytes of the system's own randomness, in letters a host may hold.
  static String _newKey() {
    final random = Random.secure();
    return [
      for (var at = 0; at < 16; at++)
        random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ].join();
  }
}
