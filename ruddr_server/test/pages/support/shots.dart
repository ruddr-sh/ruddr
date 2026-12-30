import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:ruddr_server/src/machine/this_machine.dart' show Tool;
import 'package:ruddr_server/src/pages/page_pictures.dart';
import 'package:test/test.dart';

import '../../support/tools_here.dart';
import 'app_letters.dart';

/// Pages shot and pictured by this machine's Chromium, with no server
/// around them (S810; mechanics only): the pages under [folder], each
/// browser's profile there too, in the home folder, as snap's Chromium
/// writes nowhere else.
final class Shots {
  Shots._(this.folder, this.pictures);

  /// The pages [files], by name, drawn within [deadline], the browser's wait
  /// for another by [timer], the machine's own unless given.
  static Future<Shots> of(
    Map<String, String> files, {
    Duration deadline = const Duration(seconds: 60),
    Timer Function(Duration after, void Function() then)? timer,
  }) async {
    final folder = await Directory(
      Platform.environment['HOME']!,
    ).createTemp('ruddr-shots-test-');
    addTearDown(() => folder.delete(recursive: true));
    final images = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => images.close(force: true));
    for (final MapEntry(key: name, value: text) in files.entries) {
      final file = File('${folder.path}/$name');
      await file.parent.create(recursive: true);
      await file.writeAsString(
        text.replaceAll('held:', 'http://127.0.0.1:${images.port}/'),
      );
    }
    final pictures = PagePictures(
      chromium:
          toolHere(Tool.chromium) ??
          (throw StateError('the shots\' tests need Chromium')),
      home: folder.path,
      letters: appLetters,
      deadline: deadline,
      timer: timer,
    );
    addTearDown(pictures.close);
    final shots = Shots._(folder.path, pictures);
    images.listen((request) async {
      final name = request.uri.pathSegments.last;
      shots.asked.add(name);
      if (request.headers.value(HttpHeaders.refererHeader) case final from?) {
        shots.servedAt[name] = Uri.parse(from);
      }
      await shots._letGo.putIfAbsent(name, Completer<void>.new).future;
      request.response.statusCode = HttpStatus.notFound;
      await request.response.close();
    });
    return shots;
  }

  final String folder;
  final PagePictures pictures;

  /// The images `held:<name>` the pages asked for, in order: each page is
  /// open, and waits for its own until it's let go ([letGo]).
  final asked = <String>[];
  final _letGo = <String, Completer<void>>{};

  /// Where the page that asked for each was served to its browser, by the
  /// image's name.
  final servedAt = <String, Uri>{};

  void letGo(String name) =>
      _letGo.putIfAbsent(name, Completer<void>.new).complete();

  /// The state [address] of [page] shot, its top left 200 by 100 pixels.
  Future<Uint8List> shot(
    String page, {
    String address = 'strip-built',
    bool dark = false,
  }) => pictures.shot(
    folder,
    page,
    address: address,
    size: (width: 200, height: 100, ratio: 1, dark: dark),
  );

  /// The browsers running now, by their pids.
  List<int> get browsers => browsersIn(folder);

  /// The profiles of browsers there.
  List<String> get profiles => [
    for (final entry in Directory(folder).listSync())
      if (entry.path.contains('/ruddr-chromium-')) entry.path,
  ];
}

/// The browsers running now whose profiles are in [folder], by their pids.
List<int> browsersIn(String folder) => [
  for (final line
      in '${Process.runSync('ps', [
            '-eo',
            'pid=,args=',
          ]).stdout}'
          .split('\n'))
    if (line.contains('--user-data-dir=$folder/') && !line.contains('--type='))
      int.parse(line.trim().split(' ').first),
];

/// The ports the process [pid] listens on now, as Linux tells of its open
/// files.
List<int> portsOf(int pid) {
  final open = <String>{};
  for (final file in Directory('/proc/$pid/fd').listSync(followLinks: false)) {
    try {
      open.add((file as Link).targetSync());
    } on FileSystemException {
      // Closed since it was listed, so it listens on none.
    }
  }
  return [
    for (final table in ['tcp', 'tcp6'])
      for (final line in File(
        '/proc/$pid/net/$table',
      ).readAsLinesSync().skip(1))
        // Its address and port, its state, 0A for one that listens, and its
        // open file's number.
        if (line.trim().split(RegExp(r'\s+')) case final row
            when row[3] == '0A' && open.contains('socket:[${row[9]}]'))
          int.parse(row[1].split(':').last, radix: 16),
  ];
}

/// A page whose section strip draws, in its one state, built, [light] in the
/// light and [dark] in the dark, with [rest] of its own.
String strip({
  String light = 'blue',
  String dark = 'yellow',
  String rest = '',
}) =>
    '''<!doctype html>
<title>Strip</title>
<style>
  .box { background: $light; }
  @media (prefers-color-scheme: dark) { .box { background: $dark; } }
</style>
<section class="dp-sec" id="strip" data-states="built">
  <div class="dp-fit"><div class="box"></div></div>
</section>
$rest
''';
