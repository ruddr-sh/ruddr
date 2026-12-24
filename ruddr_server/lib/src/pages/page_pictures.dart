import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ruddr_client/content_types.dart';
import 'package:ruddr_client/page_files.dart';
import 'package:ruddr_client/page_kit.dart';

import '../generated/protocol.dart' show PageFilePart;
import '../machine/system_reader.dart';
import 'headless_chromium.dart';
import 'page_shot.dart';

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
/// A [HeadlessChromium] takes them, WebView2's engine, so a picture is what
/// the app shows: one browser for both of a version's pictures, started
/// for them and stopped once they're taken, so nothing stays running
/// between them. The version's kept files are served to it on 127.0.0.1
/// at a free port, as the app serves them, under a folder of their own
/// (`/files/`), and the kit at its own address ([kitAddress]), so a file of
/// the page's own never meets it (S208); an artifact's version is its
/// file's, its own folder served at the root, as before the kit, an
/// address from `/` reaching its files (S113). One version is pictured at a
/// time, the rest waiting in turn, and each within [deadline]; a state's
/// shot takes its turn among them ([shot]).
///
/// A version that can't be pictured, as on a machine with no Chromium or
/// for a page that doesn't load within [deadline], has none, logged, and
/// isn't tried again while the server runs.
final class PagePictures {
  PagePictures({
    required this.chromium,
    required this.home,
    this.kit = kitStyle,
    this.deadline = const Duration(seconds: 30),
    SystemReader? system,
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

  /// The kit a page's live link loads ([kitAddress]): Ruddr's own.
  final String kit;

  /// The most a version's pictures may take, from Chromium's start.
  final Duration deadline;

  final void Function(String message) _log;

  /// The WebP quality pictures are kept at.
  static const quality = 85;

  /// The pictures being taken or waiting to be, by version folder.
  final _taking = <String, Future<void>>{};

  /// The version folders that couldn't be pictured.
  final _failed = <String>{};

  /// The latest picture taken or waiting: each waits for the one before.
  Future<void> _last = Future.value();

  /// The profiles left under [home] by servers that ended mid-picture,
  /// removed before the first picture ([HeadlessChromium.sweep]).
  Future<void>? _swept;

  var _closed = false;
  var _toldNone = false;

  /// The file [folder]'s picture in its [dark] or light theme is kept in.
  static String fileOf(String folder, {required bool dark}) =>
      '$folder/picture-${dark ? 'dark' : 'light'}.webp';

  /// Pictures the version in [folder], whose page is `files/[page]`, once
  /// the versions before it are, unless it has its pictures: its open or
  /// publish doesn't wait for it.
  void take(String folder, String page) => unawaited(_taken(folder, page));

  /// [folder]'s picture in its [dark] or light theme, its page at
  /// `files/[page]`, or at [page] under [root] when it's given, as an
  /// artifact's file is pictured from its own folder (S113): the one kept,
  /// else taken now, in its turn; null for a version that can't be
  /// pictured.
  Future<Uint8List?> of(
    String folder,
    String page, {
    required bool dark,
    String? root,
  }) async {
    final file = File(fileOf(folder, dark: dark));
    if (!await file.exists()) await _taken(folder, page, root: root);
    return await file.exists() ? file.readAsBytes() : null;
  }

  /// The state at [address] of the page at [page], its path from [root],
  /// its drawing alone at [size], as PNG ([shootState]; L305): the files
  /// under [root] served as an artifact's are, the kit at its own address,
  /// in a Chromium of its own, once the pictures before it are taken and
  /// within [deadline].
  ///
  /// Throws [ShotFault] for a page that can't show it, or on a machine with
  /// no Chromium; [TimeoutException] for a page that doesn't draw in time.
  Future<Uint8List> shot(
    String root,
    String page, {
    required String address,
    required ShotSize size,
    String? on,
  }) {
    final shot = _last.then((_) async {
      final program = chromium;
      if (program == null) {
        throw const ShotFault('no Chromium on this machine, to draw it in');
      }
      await (_swept ??= HeadlessChromium.sweep(
        home,
        system: system,
        log: _log,
      ));
      final server = await _serve(root, kit: kit);
      HeadlessChromium? browser;
      try {
        final launched = browser = await HeadlessChromium.launch(
          program,
          home: home,
        );
        return await shootState(
          launched,
          Uri(
            scheme: 'http',
            host: '127.0.0.1',
            port: server.port,
            pathSegments: page.split('/'),
          ),
          address: address,
          size: size,
          on: on,
        ).timeout(deadline);
      } finally {
        await browser?.stop();
        await server.close(force: true);
      }
    });
    _last = shot.then((_) {}, onError: (Object _) {});
    return shot;
  }

  /// Takes no picture from now on, and waits for the one being taken.
  Future<void> close() async {
    _closed = true;
    await _last;
  }

  Future<void> _taken(String folder, String page, {String? root}) {
    if (_has(folder) || _failed.contains(folder) || _closed) {
      return Future.value();
    }
    if (_taking[folder] case final taking?) return taking;
    final taking = _last.then((_) async {
      try {
        if (!_has(folder) && !_closed) {
          await _picture(folder, page, root);
        }
      } finally {
        _taking.removeWhere((taken, _) => taken == folder);
      }
    });
    _last = taking;
    return _taking[folder] = taking;
  }

  bool _has(String folder) =>
      File(fileOf(folder, dark: false)).existsSync() &&
      File(fileOf(folder, dark: true)).existsSync();

  /// Pictures [page] into [folder]: a version's, served from its kept
  /// files, or with [root], an artifact's, served from that folder.
  Future<void> _picture(String folder, String page, String? root) async {
    final program = chromium;
    if (program == null) {
      _failed.add(folder);
      if (!_toldNone) {
        _toldNone = true;
        _log('no Chromium on this machine: pages have no pictures');
      }
      return;
    }
    await (_swept ??= HeadlessChromium.sweep(
      home,
      system: system,
      log: _log,
    ));
    final started = DateTime.now();
    HttpServer? server;
    HeadlessChromium? browser;
    try {
      server = root == null
          ? await _serve('$folder/files', under: 'files', kit: kit)
          : await _serve(root);
      final url = Uri(
        scheme: 'http',
        host: '127.0.0.1',
        port: server.port,
        pathSegments: [if (root == null) 'files', ...page.split('/')],
      );
      final launched = browser = await HeadlessChromium.launch(
        program,
        home: home,
      );
      await () async {
        for (final dark in [false, true]) {
          await launched.open(url, dark: dark);
          final bytes = await launched.picture(quality: quality);
          final part = File('${fileOf(folder, dark: dark)}.part');
          await part.writeAsBytes(bytes, flush: true);
          await part.rename(fileOf(folder, dark: dark));
        }
      }().timeout(deadline);
      _log(
        'pictured $folder in '
        '${DateTime.now().difference(started).inMilliseconds} ms',
      );
    } on Object catch (error) {
      _failed.add(folder);
      _log('could not picture $folder (${error.runtimeType}): $error');
    } finally {
      await browser?.stop();
      await server?.close(force: true);
    }
  }

  /// Serves the files under [root] on 127.0.0.1 at a free port, each at
  /// its path from it, under the folder [under] when given, as the app
  /// serves a version's, and [kit] at [kitAddress] when given (S208);
  /// anything else is 404.
  static Future<HttpServer> _serve(
    String root, {
    String? under,
    String? kit,
  }) async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      final response = request.response;
      try {
        final path = request.uri.pathSegments;
        final inside = under == null || path.firstOrNull == under;
        // The file's path from [root].
        final segments = under == null ? path : path.skip(1).toList();
        final file = File('$root/${segments.join('/')}');
        if (request.method == 'GET' &&
            kit != null &&
            request.uri.path == kitAddress) {
          response.headers.contentType = contentTypeOf(kitAddress);
          response.add(utf8.encode(kit));
        } else if (request.method != 'GET' ||
            !inside ||
            segments.isEmpty ||
            segments.any((part) => part == '..' || part.isEmpty) ||
            !await file.exists()) {
          response.statusCode = HttpStatus.notFound;
        } else {
          // As the app serves it.
          await answerPageFile(
            request,
            segments.last,
            whole: () async => file.openRead(),
            part: (range) => partOfFile(file, range),
          );
        }
      } on Object {
        response.statusCode = HttpStatus.internalServerError;
      } finally {
        await response.close();
      }
    });
    return server;
  }
}
