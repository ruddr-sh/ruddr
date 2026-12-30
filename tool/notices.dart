/// Writes the `NOTICES` of the server's bundle: the copyright and licence of
/// everything it holds (S584). ruddr_server/tool/build_bundle.sh runs it, from
/// the root of the repository, with the Dart SDK alone, once `dart pub get`
/// has run in `ruddr_server` and in `ruddr_client`:
///
/// ```sh
/// dart run tool/notices.dart server --out <file>
/// ```
///
/// It reads what's on this machine and fetches nothing: the LICENSE of each
/// package the server and the agents' CLI are compiled from, where their
/// locks put it, and what tool/gather_notices.dart wrote into the repository
/// for the rest. A package with no LICENSE fails it.
///
/// The file is written as Flutter writes an app's own `NOTICES`
/// (ruddr_client/lib/notices.dart), so the desktop app that carries the
/// server lists it as it lists its own.
library;

import 'dart:convert';
import 'dart:io';

// The form the app reads too, by its path: a build runs this before the
// tools' packages are fetched.
// ignore: avoid_relative_lib_imports
import '../ruddr_client/lib/notices.dart';

// ignore: avoid_relative_lib_imports
export '../ruddr_client/lib/notices.dart';

void main(List<String> arguments) {
  if (arguments case ['server', '--out', final out]) {
    File(out).writeAsStringSync(written(serverNotices()));
    return;
  }
  stderr.writeln('usage: dart run tool/notices.dart server --out <file>');
  exitCode = 64;
}

/// What iroh's library holds, for the server's bundle and the app alike.
const irohNotices = 'ruddr_flutter/assets/licenses/iroh.txt';

/// What the bundle holds besides iroh and the packages: its other libraries,
/// Dart's own runtime, and what the server's code copies.
const serverHolds = 'ruddr_server/tool/notices.txt';

/// The letters the bundle's pictures of a page are drawn in (A633), by their
/// folder under the app's `assets/fonts/`.
const serverLetters = {
  'geist': 'Geist',
  'geist_mono': 'Geist Mono',
  'jetbrains_mono': 'JetBrains Mono',
  'literata': 'Literata',
};

/// Everything the server's bundle holds, each text once: its packages',
/// iroh's crates', the other libraries' and its letters'.
List<Notice> serverNotices() => merged([
  for (final package in {
    for (final app in ['ruddr_server', 'ruddr_client'])
      for (final package in packagesOf(app)) package.root: package,
  }.values) ...[
    ...package.licence,
    for (final (:name, :version, :text) in package.carried)
      Notice.of(name, version, text),
  ],
  ...read(File(irohNotices).readAsStringSync()),
  ...read(File(serverHolds).readAsStringSync()),
  for (final MapEntry(key: folder, value: family) in serverLetters.entries)
    Notice([
      family,
    ], File('ruddr_flutter/assets/fonts/$folder/OFL.txt').readAsStringSync()),
]);

/// A package, where a lock puts it.
class LockedPackage {
  LockedPackage(this.name, this.version, this.root);

  final String name;

  final String version;

  /// Its folder.
  final String root;

  /// What its LICENSE says, as Flutter reads one for an app's `NOTICES`: one
  /// text, or several, each headed by the names it covers.
  List<Notice> get licence {
    final file = [
      File('$root/NOTICES'),
      File('$root/LICENSE'),
    ].where((file) => file.existsSync()).firstOrNull;
    if (file == null) throw StateError('$name $version has no LICENSE');
    final text = file.readAsStringSync();
    final parts = read(text);
    if (text.contains(separator)) return parts;
    return [
      Notice([
        name,
      ], source == null ? text : '$name $version is $source\n\n$text'),
    ];
  }

  /// The licences that have whoever hands out a build say where its source
  /// is, each by how its text starts: Flutter's own LICENSE only holds one
  /// among the many it gathers. The EPL-2.0 is another, which elk's
  /// LICENSE only points at: the app says elk's
  /// (ruddr_flutter/lib/src/licences.dart).
  static const _askForSource = {
    'Server Side Public License': 'Server Side Public License, version 1',
    'Mozilla Public License Version 2.0': 'Mozilla Public License, version 2.0',
  };

  /// What it's under and where its source is, at its version, where its
  /// licence has whoever hands out a build of it say so; null where not.
  String? get source {
    final text = _textOf(File('$root/LICENSE')).trimLeft();
    final under = [
      for (final MapEntry(key: line, value: called) in _askForSource.entries)
        if (text.startsWith(line)) called,
    ].firstOrNull;
    if (under == null) return null;
    final repository = RegExp(
      r'^repository: *(\S+)',
      multiLine: true,
    ).firstMatch(File('$root/pubspec.yaml').readAsStringSync())?[1];
    return 'under the $under. Its source, at the version carried here, is at '
        'https://pub.dev/api/archives/$name-$version.tar.gz'
        '${repository == null ? '' : ' and $repository/tree/$version'}.';
  }

  /// The licences and notices it holds besides its LICENSE, of what it
  /// carries from others: a font's by the fonts its pubspec has the app ship,
  /// any other's by the name of its folder, or by the package's where that
  /// says nothing.
  List<({String name, String version, String text})> get carried {
    final own = tidied(_textOf(File('$root/LICENSE')));
    return [
      for (final path in noticesIn(root))
        if (tidied(_textOf(File('$root/$path'))) case final text
            when text != own)
          for (final part in _namesOf(path))
            (
              name: part ?? name,
              version: part == null ? version : 'in $name $version',
              text: text,
            ),
    ];
  }

  /// What the notice at [path] is of; null for the package itself.
  List<String?> _namesOf(String path) {
    final folders = path.split('/');
    if (_font.hasMatch(folders.removeLast())) {
      final families = [
        for (final family in RegExp(
          r'^ *- family: *(.+?) *$',
          multiLine: true,
        ).allMatches(File('$root/pubspec.yaml').readAsStringSync()))
          family[1],
      ];
      return families.isEmpty ? const [null] : families;
    }
    return [
      switch (folders.lastOrNull) {
        null || 'licenses' => null,
        final folder => folder.replaceAll('_', ' '),
      },
    ];
  }
}

/// The versions of Simple Icons whose marks the server and the app in
/// [repository] draw, as the comment over each mark says it.
Set<String> simpleIconsDrawn(String repository) => {
  for (final app in ['ruddr_server', 'ruddr_flutter'])
    for (final file in Directory(
      '$repository/$app/lib',
    ).listSync(recursive: true))
      if (file is File && file.path.endsWith('.dart'))
        for (final drawn in RegExp(
          r'Simple Icons[\s/]+(\d[\d.]*\d)',
        ).allMatches(file.readAsStringSync()))
          drawn[1]!,
};

final _notice = RegExp(
  r'^[^.]*(licen[sc]e|notice|copying|copyright|third.?party)[^.]*'
  r'(.*\.(txt|md|rst|html))?$',
  caseSensitive: false,
);

/// The SIL Open Font License's file, as fonts have it beside them.
final _font = RegExp(r'^OFL.*\.txt$', caseSensitive: false);

const _unbuilt = {
  'example',
  'pigeons',
  'test',
  'testing',
  'tool',
  'build',
  'benchmark',
};

/// Whether [file] is named as a licence or a notice is.
bool isNotice(String file) => _notice.hasMatch(file) || _font.hasMatch(file);

/// The paths in [root] of the files named as licences or notices, those of
/// its examples, tests and tools left out, as nothing of theirs is built.
List<String> noticesIn(String root) {
  final found = <String>[];
  void look(Directory folder, String path) {
    for (final entry in folder.listSync(followLinks: false)) {
      final name = entry.uri.pathSegments.lastWhere((s) => s.isNotEmpty);
      switch (entry) {
        case Directory() when !name.startsWith('.') && !_unbuilt.contains(name):
          look(entry, '$path$name/');
        case File() when isNotice(name):
          found.add('$path$name');
      }
    }
  }

  look(Directory(root), '');
  return found..sort();
}

/// What [file] says, an HTML page's words alone.
String _textOf(File file) {
  if (!file.existsSync()) return '';
  final text = file.readAsStringSync();
  return file.path.endsWith('.html') ? wordsOf(text) : text;
}

/// The words of [html].
String wordsOf(String html) => html
    .replaceAll(RegExp('<[^>]*>'), '')
    .replaceAllMapped(
      RegExp('&#(\\d+);'),
      (code) => String.fromCharCode(int.parse(code[1]!)),
    )
    .replaceAll('&quot;', '"')
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&amp;', '&');

/// The packages [app], one of this repository's, is compiled from, itself
/// among them, as its lock has them: none that only its development needs.
List<LockedPackage> packagesOf(String app) {
  Object? inTools(String name) =>
      jsonDecode(File('$app/.dart_tool/$name').readAsStringSync());
  final config = inTools('package_config.json')! as Map;
  final graph = inTools('package_graph.json')! as Map;
  final roots = {
    for (final package in (config['packages'] as List).cast<Map>())
      package['name'] as String: Directory('$app/.dart_tool/').absolute.uri
          .resolve('${package['rootUri']}/')
          .toFilePath()
          .replaceFirst(RegExp(r'[/\\]$'), ''),
  };
  final packages = {
    for (final package in (graph['packages'] as List).cast<Map>())
      package['name'] as String: package,
  };
  final taken = <String>{};
  void take(String name) {
    if (!taken.add(name)) return;
    (packages[name]!['dependencies'] as List).cast<String>().forEach(take);
  }

  take(app.split('/').last);
  return [
    for (final name in taken.toList()..sort())
      LockedPackage(name, packages[name]!['version'] as String, roots[name]!),
  ];
}

/// The libraries of an Android app's release, each with its version, and what
/// Gradle resolved them from ([androidInputs]).
typedef AndroidRelease = ({Set<String> from, Map<String, String> libraries});

/// [app]'s Android release, as tool/gather_notices.dart last wrote it: Gradle
/// alone resolves one, which takes a build's minutes.
AndroidRelease androidRelease(String app) {
  final from = <String>{};
  final libraries = <String, String>{};
  for (final line in File(androidReleaseIn(app)).readAsLinesSync()) {
    if (line.startsWith('from ')) {
      from.add(line.substring('from '.length));
    } else if (line.split(' ') case [final name, final version]) {
      libraries[name] = version;
    }
  }
  return (from: from, libraries: libraries);
}

/// Where [androidRelease] is kept.
String androidReleaseIn(String app) => '$app/android/release_libraries.txt';

/// What Gradle resolves [app]'s Android release from, as its lock and its
/// files have it now: Flutter; each package with an Android half, whose
/// version settles what it asks for, as firebase_core's settles Firebase's
/// BoM; and each plugin and library that our own Gradle files name, the
/// app's and those of the packages kept in the repository.
Set<String> androidInputs(String app) {
  final packages = packagesOf(app);
  final flutter = packages.singleWhere((package) => package.name == 'flutter');
  final sdk =
      jsonDecode(
            File(
              '${flutter.root}/../../bin/cache/flutter.version.json',
            ).readAsStringSync(),
          )
          as Map;
  final repository = Directory(
    app,
  ).absolute.parent.uri.normalizePath().toFilePath();
  final ours = [
    File('$app/android/settings.gradle.kts'),
    File('$app/android/app/build.gradle.kts'),
  ];
  final from = {'Flutter ${sdk['frameworkVersion']}'};
  for (final package in packages) {
    final files = [
      for (final name in ['build.gradle', 'build.gradle.kts'])
        if (File('${package.root}/android/$name') case final file
            when file.existsSync())
          file,
    ];
    // The app itself is what's built.
    if (files.isEmpty || package.name == app.split('/').last) continue;
    from.add('${package.name} ${package.version}');
    if (package.root.startsWith(repository)) ours.addAll(files);
  }
  for (final file in ours) {
    final text = file.readAsStringSync();
    from.addAll([
      for (final plugin in RegExp(
        r'id\("([\w.-]+)"\) version "([^"]+)"',
      ).allMatches(text))
        '${plugin[1]} ${plugin[2]}',
      for (final library in RegExp(
        r'''["']([\w.-]+:[\w.-]+):(\d[\w.-]*)["']''',
      ).allMatches(text))
        '${library[1]} ${library[2]}',
    ]);
  }
  return from;
}

/// Android's web view, which the app keeps a copy of its own of.
const androidsWebView = 'flutter_inappwebview_android';

/// The copyright that Flutter's own files are headed with.
const fluttersCopyright =
    'Copyright 2013 The Flutter Authors. All rights reserved.';

/// The sources of Android's web view, in [root], that are Flutter's
/// webview_flutter_android's, by the copyright each is headed with.
List<String> fluttersInAndroidsWebView(String root) => [
  for (final file in Directory('$root/android/src').listSync(recursive: true))
    if (file is File && file.path.endsWith('.java'))
      if (file.readAsStringSync().startsWith('// $fluttersCopyright'))
        file.path,
]..sort();

/// What an Apple platform's lock holds: its repository on GitHub, and the
/// revision taken.
typedef ApplePin = ({
  String name,
  String version,
  String repository,
  String revision,
});

/// The Swift packages and pods that the locks in [folder], iOS's or macOS's,
/// hold.
List<ApplePin> applePins(String folder) {
  final resolved = File(
    '$folder/Runner.xcworkspace/xcshareddata/swiftpm/Package.resolved',
  ).readAsStringSync();
  final pods = File('$folder/Podfile.lock').readAsStringSync();
  final fetched = RegExp(
    r'^SPEC REPOS:\n  trunk:\n((?:    - .+\n)+)',
    multiLine: true,
  ).firstMatch(pods)?[1];
  return [
    for (final pin
        in ((jsonDecode(resolved) as Map)['pins'] as List).cast<Map>())
      if (pin['state'] case final Map state)
        (
          name: pin['identity'] as String,
          version: state['version'] as String,
          repository: RegExp(
            r'github\.com/([\w.-]+/[\w.-]+?)(\.git)?$',
          ).firstMatch(pin['location'] as String)![1]!,
          revision: state['revision'] as String,
        ),
    for (final line in (fetched ?? '').split('\n'))
      if (line.replaceFirst('    - ', '') case final pod when pod.isNotEmpty)
        if (RegExp(
              '^  - $pod \\((.+?)\\)',
              multiLine: true,
            ).firstMatch(pods)?[1]
            case final version?)
          (
            name: pod,
            version: version,
            repository: _pods[pod] ?? '$pod/$pod',
            revision: 'v$version',
          ),
  ];
}

/// Where each pod's repository is, which its lock doesn't say.
const _pods = {'OrderedSet': 'Weebly/OrderedSet'};
