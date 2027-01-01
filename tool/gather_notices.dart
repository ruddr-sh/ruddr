/// Gathers the notices of what a build of ours holds besides its Dart
/// packages' LICENSEs, which a build has already, and writes them into the
/// repository, so that no build and no app fetches one (S584). It's run on
/// your machine, from the root of the repository, once a version moves: the
/// tests that hold the files to the locks then name the one to gather. The
/// app's and the server's packages are fetched first, and most of it takes the
/// network and `unzip`.
///
/// ```sh
/// dart run tool/gather_notices.dart <what>
/// ```
///
/// - `shiki <grammar>…`: Shiki's grammars, those the app holds, named as
///   its test names them, from the locked shiki_flutter's
///   `THIRD_PARTY_NOTICES.md`.
/// - `iroh <about.json>`: iroh's Rust crates and Rust's own library, for
///   every target. cargo-about says which crates and under which licence, run
///   on a copy, `COPY`, of the locked iroh_quic's folder:
///   `cargo-about generate -m COPY/rust/Cargo.toml -c tool/about.toml
///   --locked --fail --format json -o about.json`.
///   It takes what a build links, not the lock whole: the crates each target
///   of tool/about.toml compiles in, and none that only builds, tests or
///   another system need, as nothing of theirs is handed out. For each
///   target, `cargo tree --locked -e normal --target <target>` lists none
///   that it lacks, but the two whose Dart package's LICENSE a build has:
///   iroh_quic's own and flutter_rust_bridge.
/// - `packages`: what the app's packages carry from others, and the drawings
///   the app copies.
/// - `android <classpath.txt>`: the libraries on Android's release classpath,
///   which `./gradlew :app:dependencies --configuration
///   releaseRuntimeClasspath`, in `ruddr_flutter/android`, lists. It writes them, with what they were
///   resolved from, into `ruddr_flutter/android/release_libraries.txt`.
///   What the app's web view takes from Flutter's goes with them.
/// - `apple`: iOS's and macOS's Swift packages and pods, from their locks.
/// - `windows`, `linux`: what each one's plugins hold.
/// - `server`: what the server's bundle holds besides iroh and its packages.
///
/// Each text is kept once, headed by the names and versions it covers.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data' show BytesBuilder;

import 'notices.dart';

Future<void> main(List<String> arguments) async {
  switch (arguments) {
    case ['shiki', ...final grammars] when grammars.isNotEmpty:
      _write('$_assets/shiki.txt', await _shiki(grammars.toSet()));
    case ['iroh', final about]:
      _write(irohNotices, await _iroh(about));
    case ['packages']:
      _write('$_assets/packages.txt', await _packages());
    case ['android', final classpath]:
      _write('$_assets/android.txt', await _android(classpath));
    case ['apple']:
      for (final platform in ['ios', 'macos']) {
        _write('$_assets/$platform.txt', await _apple(platform));
      }
    case ['windows']:
      _write('$_assets/windows.txt', await _windows());
    case ['linux']:
      _write('$_assets/linux.txt', await _linux());
    case ['server']:
      _write(serverHolds, await _server(), and: _dartsRuntime());
    default:
      stderr.writeln('usage: ${_usage.join('\n       ')}');
      exitCode = 64;
  }
  _http.close();
}

const _usage = [
  'dart run tool/gather_notices.dart shiki <grammar>…',
  '… iroh <about.json> | packages | android <classpath.txt> | apple | windows | linux | server',
];

const _assets = 'ruddr_flutter/assets/licenses';

const _shikiPackage = 'shiki_flutter';

/// A thing a build holds: its name; its version, and what carries it, for
/// one that comes in another; and a copyright and licence of its own.
typedef _Held = ({String name, String version, String text});

/// Writes [held] to [path], each text once, and [and] with them.
void _write(String path, Iterable<_Held> held, {List<Notice> and = const []}) {
  final notices = merged([
    for (final (:name, :version, :text) in held) Notice.of(name, version, text),
    ...and,
  ]);
  File(path)
    ..parent.createSync(recursive: true)
    ..writeAsStringSync(written(notices));
  stdout.writeln('$path: ${notices.length} texts');
}

// Shiki's grammars.

Future<List<_Held>> _shiki(Set<String> grammars) async {
  final package = _locked('ruddr_flutter', _shikiPackage);
  final from = 'in $_shikiPackage ${package.version}';
  final sections = File('${package.root}/THIRD_PARTY_NOTICES.md')
      .readAsStringSync()
      .replaceAll('\r\n', '\n')
      .split(RegExp(r'^=+\n', multiLine: true));
  final held = <_Held>[];
  for (final section in sections) {
    final files = RegExp(
      r'^Files: +(.+)$',
      multiLine: true,
    ).firstMatch(section);
    if (files == null) continue;
    final names = {
      for (final file in files[1]!.split(', ')) file.replaceFirst('.json', ''),
    }.intersection(grammars);
    // What stands between the section's head and its licence is a rule.
    final text = section.substring(section.indexOf('\n---') + 1);
    final own = text.substring(text.indexOf('\n') + 1);
    for (final name in names) {
      held.add((name: '$name grammar', version: from, text: own));
    }
  }
  // TextMate's own bundles, which Shiki names no licence for: each says its
  // own in its README, at the revision Shiki takes.
  for (final MapEntry(key: name, value: (repository, revision))
      in _textMates.entries) {
    if (!grammars.contains(name)) continue;
    final readme = await _github(repository, revision, 'README.mdown');
    final licence = RegExp(
      r'^# License\s*$',
      multiLine: true,
    ).firstMatch(readme);
    if (licence == null) throw StateError('$repository names no licence');
    held.add((
      name: '$name grammar',
      version: from,
      text:
          'TextMate\'s bundle, https://github.com/$repository at $revision, '
          'whose README says:\n\n${readme.substring(licence.end)}',
    ));
  }
  final missing = grammars.difference({
    for (final one in held) one.name.replaceFirst(' grammar', ''),
  });
  if (missing.isNotEmpty) throw StateError('no licence for $missing');
  return held;
}

/// The grammars Shiki takes from TextMate's bundles, by its own
/// tm-grammars 1.31.15: each one's repository and the revision taken.
const _textMates = {
  'yaml': (
    'textmate/yaml.tmbundle',
    'e54ceae3b719506dba7e481a77cea4a8b576ae46',
  ),
  'toml': (
    'textmate/toml.tmbundle',
    'e82b64c1e86396220786846201e9aa3f0a2d9ca2',
  ),
};

// iroh's crates.

Future<List<_Held>> _iroh(String about) async {
  final package = _locked('ruddr_server', 'iroh_quic');
  final carrier = 'iroh_quic ${package.version}';
  final output = jsonDecode(File(about).readAsStringSync()) as Map;
  final dart = {
    for (final package in packagesOf('ruddr_server')) package.name: package,
  };
  final chosen = <String, Map<String, String>>{};
  for (final licence in (output['licenses'] as List).cast<Map>()) {
    for (final use in (licence['used_by'] as List).cast<Map>()) {
      final id = (use['crate'] as Map)['id'] as String;
      (chosen[id] ??= {})[licence['id'] as String] = licence['text'] as String;
    }
  }
  final held = <_Held>[];
  for (final crate in [
    for (final one in (output['crates'] as List).cast<Map>())
      one['package'] as Map,
  ]) {
    // The one crate that's iroh_quic's own, under the package's LICENSE.
    if (crate['source'] == null) continue;
    final name = crate['name'] as String;
    final root = File(crate['manifest_path'] as String).parent.path;
    final licences = chosen[crate['id']]!;
    final takes = licences.keys.toSet();
    bool wants(String file) => !_ofAnother(file, crate['license'], takes);
    final files = {
      for (final path in noticesIn(root))
        if (wants(path)) path: File('$root/$path').readAsStringSync(),
    };
    if (!files.keys.any((path) => _isOwn(path, takes))) {
      final said =
          await _inRepository(crate, root, wants) ??
          'By ${(crate['authors'] as List).join(', ')}, as its Cargo.toml says.';
      for (final MapEntry(key: id, value: text) in licences.entries) {
        files[id] = said.contains(_grant) ? said : '$said\n\n$text';
      }
    }
    // A crate and a Dart package of one name and one licence are the two
    // halves of one thing, which a build has already.
    final half = dart[name]?.licence.first.words;
    for (final text in files.values) {
      if (Notice([name], text).words == half) continue;
      held.add((
        name: name,
        version: '${crate['version']}, in $carrier',
        text: text,
      ));
    }
  }
  return held..addAll(await _rust(package, carrier));
}

/// Whether [file] is the text of a licence that [expression] offers, and
/// that isn't the one [taken].
bool _ofAnother(String file, Object? expression, Set<String> taken) {
  final name = file.split('/').last.toLowerCase();
  return {
    for (final id in '$expression'.split(RegExp(r'[\s()/]+'))) id: ?_words[id],
  }.entries.any(
    (offered) =>
        name.contains(offered.value) &&
        !taken.any((id) => _words[id] == offered.value),
  );
}

/// The word a licence's file has in its name.
const _words = {
  'MIT': 'mit',
  'MIT-0': 'mit0',
  'Apache-2.0': 'apache',
  'BSD-2-Clause': 'bsd',
  'BSD-3-Clause': 'bsd',
  'ISC': 'isc',
  'Zlib': 'zlib',
  'BSL-1.0': 'boost',
  'CC0-1.0': 'cc0',
  'Unlicense': 'unlicense',
  'Unicode-3.0': 'unicode',
};

/// Whether [path], in a crate, holds a licence [taken]: its LICENSE, or the
/// one the licence's name says.
bool _isOwn(String path, Set<String> taken) =>
    RegExp(r'^LICEN[SC]E(\.\w+)?$', caseSensitive: false).hasMatch(path) ||
    path == 'LICENSE_A2' ||
    !path.contains('/') &&
        taken.any((id) => path.toLowerCase().contains(_words[id] ?? id));

/// The words by which the MIT licence gives its leave, which a file that only
/// names the licence lacks.
const _grant = 'Permission is hereby granted';

/// The licence of a crate that ships none, from its repository, as it was
/// when the crate was published; null where that has none either.
Future<String?> _inRepository(
  Map crate,
  String root,
  bool Function(String file) wants,
) async {
  final repository = RegExp(
    r'github\.com/([\w.-]+/[\w.-]+?)(\.git)?(/|$)',
  ).firstMatch('${crate['repository']}')?[1];
  // The commit it was published from, which older cargos don't say.
  final published = File('$root/.cargo_vcs_info.json');
  final from = published.existsSync()
      ? jsonDecode(published.readAsStringSync()) as Map
      : const <String, Object?>{};
  final crated = '${crate['name']} ${crate['version']}';
  final revision =
      (from['git'] as Map?)?['sha1'] as String? ?? _publishedFrom[crated];
  if (repository != null && revision == null) {
    throw StateError('say in _publishedFrom which commit $crated is from');
  }
  final within = '${from['path_in_vcs'] ?? ''}';
  if (repository != null) {
    for (final folder in {if (within.isNotEmpty) '$within/', ''}) {
      for (final file in [
        'LICENSE-MIT',
        'LICENSE-MIT.txt',
        'LICENSE',
        'LICENSE.txt',
        'LICENSE.md',
        'license-mit',
      ]) {
        if (!wants(file)) continue;
        final text = await _fetched(
          _raw(repository, revision!, '$folder$file'),
        );
        // A link to the repository's own is read there, next.
        if (text != null && !utf8.decode(text).startsWith('../')) {
          return utf8.decode(text);
        }
      }
    }
  }
  return null;
}

/// The commit of each crate that ships no licence and doesn't say it, by its
/// repository's history.
const _publishedFrom = {
  'cesu8 1.1.0': 'f18962a9de5189f21600b7ff2898845157df4447',
};

/// Rust's own library, which every crate is linked with, and what it takes
/// from others: as Rust says it of the version iroh_quic is built by.
Future<List<_Held>> _rust(LockedPackage package, String carrier) async {
  final channel = RegExp(r'^channel = "(.+)"$', multiLine: true).firstMatch(
    File('${package.root}/rust/rust-toolchain.toml').readAsStringSync(),
  )![1]!;
  final sysroot = _run('rustc', ['+$channel', '--print', 'sysroot']).trim();
  final page = File(
    '$sysroot/share/doc/rust/COPYRIGHT-library.html',
  ).readAsStringSync();
  final [own, ...crates] = page.split('<h3>📦 ');
  final inTree = own.substring(own.indexOf('<h2 id="longer-version">'));
  final mit = await _github('rust-lang/rust', channel, 'LICENSE-MIT');
  return [
    (
      name: 'Rust\'s standard library',
      version: '$channel, in $carrier',
      text:
          '${mit.trim()}\n\n'
          '${wordsOf(inTree).replaceAll(RegExp(r'\n\s*\n+'), '\n\n').replaceAll(RegExp(r'^ +', multiLine: true), '')}',
    ),
    for (final crate in crates)
      if (RegExp(r'^([\w-]+?)-(\d[^<]*)</h3>').firstMatch(crate)
          case final named?)
        for (final notice in RegExp(
          '<summary><code>(.+?)</code></summary>\\s*<pre>(.*?)</pre>',
          dotAll: true,
        ).allMatches(crate))
          if (!_ofAnother(
            notice[1]!,
            RegExp('License:</b>([^<]*)<').firstMatch(crate)?[1],
            crate.contains('MIT') ? const {'MIT'} : const {'Apache-2.0'},
          ))
            (
              name: named[1]!,
              version: '${named[2]}, in Rust $channel',
              text: wordsOf(notice[2]!),
            ),
  ];
}

// The app's packages, and the drawings it copies.

Future<List<_Held>> _packages() async => [
  for (final package in packagesOf('ruddr_flutter'))
    // Shiki's and the web view's have files of their own, and what our own
    // copy is below, or ships beside its notice.
    if (!{_shikiPackage, _webView}.contains(package.name) &&
        !package.name.startsWith('ruddr_')) ...[
      ...package.carried,
      // Its LICENSE a build has already.
      if (package.source case final source?)
        (
          name: package.name,
          version: package.version,
          text: '${source[0].toUpperCase()}${source.substring(1)}',
        ),
    ],
  await _zlibJs('ruddr_flutter'),
  _lobeHub,
  (
    name: 'Boring Avatars',
    version: 'at ${_boringAvatars.substring(0, 7)}',
    text: await _github(
      'boringdesigners/boring-avatars',
      _boringAvatars,
      'LICENSE',
    ),
  ),
  ...await _simpleIcons,
  _materialIcons,
  _dartsRoots,
];

/// The root certificates in Dart's runtime, whose licence, which a build has
/// already, has whoever hands them out say where their source is.
_Held get _dartsRoots {
  final dart = File(
    '${_flutterCache.path}/dart-sdk/version',
  ).readAsStringSync().trim();
  return (
    name: 'fallback_root_certificates',
    version: 'in Dart $dart',
    text:
        'Under the Mozilla Public License, version 2.0. Its source, at the '
        'version carried here, is at https://github.com/dart-lang/sdk/tree/'
        '$dart/third_party/fallback_root_certificates.',
  );
}

/// zlib.js, which archive's inflate is derived from: archive names its
/// licence and who holds its copyright, and leaves out the permission. It
/// doesn't say from which version, so the words are the last one's.
Future<_Held> _zlibJs(String app) async {
  final licence = await _github('imaya/zlib.js', '0.3.1', 'LICENSE');
  return (
    name: 'zlib.js',
    version: 'in archive ${_locked(app, 'archive').version}',
    text: _unmarked(licence).replaceFirst(RegExp(r'^\s*@license\n'), ''),
  );
}

/// Material Icons, which Flutter puts in an app that `uses-material-design`,
/// under the licence it keeps beside the font, which has whoever shares them
/// say whose they are and where they're from.
_Held get _materialIcons => (
  name: 'Material Icons',
  version:
      'in Flutter, by Google, https://github.com/google/material-design-icons',
  text: File(
    '${_flutterCache.path}/artifacts/material_fonts/MaterialIcons_LICENSE.txt',
  ).readAsStringSync(),
);

/// Simple Icons, whose marks the server and the app draw, at each version
/// they draw one of.
Future<List<_Held>> get _simpleIcons async => [
  for (final version in simpleIconsDrawn('.'))
    (
      name: 'Simple Icons',
      version: version,
      text: await _github('simple-icons/simple-icons', version, 'LICENSE.md'),
    ),
];

/// Boring Avatars as the app's beam draws it
/// (ruddr_flutter/lib/src/widgets/beam.dart).
const _boringAvatars = 'd0ff2582a8921b643a89de4a4912be28938a828b';

/// LobeHub Icons, whose marks of Grok and Antigravity the server and the app
/// draw, with the notice at the head of a file that has one.
_Held get _lobeHub {
  const file = 'ruddr_server/lib/src/grok/grok_program.dart';
  final head = File(file)
      .readAsLinesSync()
      .takeWhile((line) => line.startsWith('//'))
      .map((line) => line.replaceFirst(RegExp('^// ?'), ''))
      .join('\n');
  return (
    name: 'LobeHub Icons',
    version: RegExp(r'LobeHub Icons ([\d.]+\d)').firstMatch(head)![1]!,
    text: head.substring(head.indexOf('MIT License')),
  );
}

// Android's libraries.

Future<List<_Held>> _android(String classpath) async {
  final from = androidInputs('ruddr_flutter');
  final libraries = <String, String>{};
  // The library that gives older Androids Java's newer classes, off the
  // classpath: the app's Gradle file names it.
  for (final line in [
    for (final input in from)
      if (input.startsWith('com.android.tools:desugar_jdk_libs '))
        '--- ${input.replaceFirst(' ', ':')}',
    ...File(classpath).readAsLinesSync(),
  ]) {
    final named = RegExp(
      r'--- ([\w.-]+:[\w.-]+)(?::([^\s{]+|\{[^}]*\}))?(?: -> (\S+))?',
    ).firstMatch(line);
    final version = named?[3] ?? named?[2];
    if (version == null || named![1]!.startsWith('io.flutter:')) continue;
    libraries[named[1]!] = version;
  }
  File(androidReleaseIn('ruddr_flutter')).writeAsStringSync(
    [
      '# The libraries of the Android release, as Gradle resolved them, and '
          'what from.',
      '# Written by tool/gather_notices.dart, which says how, never by hand '
          '(S584).',
      for (final input in from.toList()..sort(byName)) 'from $input',
      for (final MapEntry(key: name, value: version)
          in libraries.entries.toList()..sort((a, b) => byName(a.key, b.key)))
        '$name $version',
      '',
    ].join('\n'),
  );
  final scratch = Directory.systemTemp.createTempSync('gather-notices.');
  final held = _flutters();
  try {
    for (final MapEntry(key: name, value: version) in libraries.entries) {
      held.addAll(await _library(name, version, scratch.path));
    }
  } finally {
    scratch.deleteSync(recursive: true);
  }
  return held;
}

/// The files that Android's web view takes from Flutter's own, whose BSD
/// licence stands at the head of each ([fluttersInAndroidsWebView]): the
/// LICENSE of the package that carries them is another.
List<_Held> _flutters() {
  final view = _locked('ruddr_flutter', androidsWebView);
  return [
    for (final path in fluttersInAndroidsWebView(view.root))
      (
        name: 'webview_flutter_android',
        version: 'in ${view.name} ${view.version}',
        text: _head(path, from: '$fluttersCopyright\n\nRedistribution and use'),
      ),
  ];
}

const _mavens = [
  'https://dl.google.com/dl/android/maven2',
  'https://repo1.maven.org/maven2',
  'https://github.com/rustls/rustls-platform-verifier/raw/maven-archive/'
      'android-release-support/maven',
];

/// The licence of [name] at [version], as its POM, or its parent's, names
/// it, and whatever notices its archive holds, those of what it carries
/// among them.
Future<List<_Held>> _library(
  String name,
  String version,
  String scratch,
) async {
  final [group, artifact] = name.split(':');
  Future<List<int>?> file(
    String group,
    String artifact,
    String v,
    String kind,
  ) async {
    for (final maven in _mavens) {
      final path = '${group.replaceAll('.', '/')}/$artifact/$v/$artifact-$v';
      final found = await _fetched('$maven/$path.$kind');
      if (found != null) return found;
    }
    return null;
  }

  String? tag(String pom, String tag) =>
      RegExp('<$tag>\\s*([^<]*?)\\s*</$tag>').firstMatch(pom)?[1];

  var pom = utf8.decode((await file(group, artifact, version, 'pom'))!);
  var licences = _licencesIn(pom);
  for (var up = 0; licences.isEmpty && up < 3; up++) {
    final parent = RegExp('<parent>.*?</parent>', dotAll: true).firstMatch(pom);
    if (parent == null) break;
    final above = await file(
      tag(parent[0]!, 'groupId')!,
      tag(parent[0]!, 'artifactId')!,
      tag(parent[0]!, 'version')!,
      'pom',
    );
    if (above == null) break;
    pom = utf8.decode(above);
    licences = _licencesIn(pom);
  }
  final elsewhere = _elsewhere[name];
  if (elsewhere != null && elsewhere.of != version) {
    throw StateError('say in _elsewhere where $name $version has its licence');
  }
  if (licences.isEmpty && elsewhere == null) {
    throw StateError('$name $version names no licence');
  }
  final by = RegExp(
    '<developer>.*?<name>([^<]*)</name>',
    dotAll: true,
  ).allMatches(pom).map((m) => m[1]!.trim()).toSet();
  final held = <_Held>[
    if (elsewhere case (of: _, :final repository, :final at, :final files)?)
      for (final file in files)
        (
          name: name,
          version: version,
          text: await _github(repository, at, file),
        ),
    for (final (:called, :at) in licences)
      (
        name: name,
        version: version,
        text: [
          if (by.isNotEmpty) 'By ${by.join(', ')}.',
          if (called.contains('Apache'))
            await _apache
          else
            'Under the $called, $at',
        ].join('\n\n'),
      ),
  ];
  for (final kind in ['aar', 'jar']) {
    final archive = await file(group, artifact, version, kind);
    if (archive == null) continue;
    final at = '$scratch/$artifact.$kind';
    File(at).writeAsBytesSync(archive);
    held.addAll(_inArchive(at, name, version));
    break;
  }
  return held;
}

List<({String called, String at})> _licencesIn(String pom) => [
  for (final licence in RegExp(
    '<license>(.*?)</license>',
    dotAll: true,
  ).allMatches(pom))
    (
      called:
          RegExp('<name>([^<]*)<').firstMatch(licence[1]!)?[1]?.trim() ?? '',
      at: RegExp('<url>([^<]*)<').firstMatch(licence[1]!)?[1]?.trim() ?? '',
    ),
];

/// The libraries whose licence, or that of what they carry, stands in a
/// repository: the version this says it of, and the revision that one was
/// built from. Another version is refused until its own is said here.
const _elsewhere = {
  // libyuv, as the branch AndroidX releases its camera from has it
  // (platform/external/libyuv, androidx-camera-release).
  'androidx.camera:camera-core': (
    of: '1.6.1',
    repository: 'lemenkov/libyuv',
    at: 'b7d97d5f3f8f897b88872b6935e4c996b955bc1f',
    files: ['LICENSE'],
  ),
  // protobuf-javalite 4.28.2, which AndroidX's libs.versions.toml names at
  // the commit datastore 1.1.7 is of.
  'androidx.datastore:datastore-preferences-external-protobuf': (
    of: '1.1.7',
    repository: 'protocolbuffers/protobuf',
    at: 'v28.2',
    files: ['LICENSE'],
  ),
  'org.rustls:rustls-platform-verifier': (
    of: '0.2.0',
    repository: 'rustls/rustls-platform-verifier',
    at: '252e25161a91af476cbea620e29d277592d27ec7',
    files: ['LICENSE-MIT'],
  ),
  'com.android.tools:desugar_jdk_libs': (
    of: '2.1.4',
    repository: 'google/desugar_jdk_libs',
    at: '50d9c1fb3e85fa4c00161525a45484f712c1f003',
    files: ['LICENSE', 'ADDITIONAL_LICENSE_INFO', 'ASSEMBLY_EXCEPTION'],
  ),
};

/// The notices the library's archive at [path] holds: its own, and, in
/// Google's `third_party_licenses`, those of what it carries.
List<_Held> _inArchive(String path, String name, String version) {
  String? entry(String inside) {
    final read = Process.runSync('unzip', [
      '-p',
      path,
      inside,
    ], stdoutEncoding: null);
    return read.exitCode == 0
        ? utf8.decode(read.stdout as List<int>, allowMalformed: true)
        : null;
  }

  final carried =
      Process.runSync('unzip', [
            '-p',
            path,
            'third_party_licenses.txt',
          ], stdoutEncoding: null).stdout
          as List<int>;
  final places = entry('third_party_licenses.json');
  return [
    for (final inside in _run('unzip', ['-Z1', path]).split('\n'))
      if (isNotice(inside.split('/').last) &&
          !inside.startsWith('third_party_licenses') &&
          !inside.endsWith('.class'))
        (name: name, version: version, text: entry(inside)!),
    if (places != null)
      for (final MapEntry(key: part, value: place)
          in (jsonDecode(places) as Map).cast<String, Map>().entries)
        (
          name: part,
          version: 'in $name $version',
          text: utf8.decode(
            carried.sublist(
              place['start'] as int,
              (place['start'] as int) + (place['length'] as int),
            ),
            allowMalformed: true,
          ),
        ),
  ];
}

// Apple's packages and pods.

Future<List<_Held>> _apple(String platform) async {
  final held = <_Held>[];
  for (final (:name, :version, :repository, :revision) in applePins(
    'ruddr_flutter/$platform',
  )) {
    final files = {
      for (final file in ['LICENSE', 'LICENSE.txt', ...?_appleToo[name]])
        file: await _fetched(_raw(repository, revision, file)),
    };
    if (files.values.every((text) => text == null)) {
      throw StateError('$name $version has no licence');
    }
    for (final text in files.values.nonNulls) {
      held.add((name: name, version: version, text: utf8.decode(text)));
    }
    // Its root certificates' own licence, which Firebase's notices hold, has
    // whoever hands them out say where their source is.
    if (name == 'grpc-binary') {
      held.add((
        name: name,
        version: version,
        text:
            'Its root certificates, etc/roots.pem, are under the Mozilla '
            'Public License, version 2.0. Their source, at the version '
            'carried here, is at https://github.com/grpc/grpc/blob/v$version/'
            'etc/roots.pem.',
      ));
    }
    if (name == 'swift-sodium') {
      held.add((
        name: 'libsodium',
        version: '$_libsodium, in swift-sodium $version',
        text: await _github('jedisct1/libsodium', _libsodium, 'LICENSE'),
      ));
    }
  }
  return held;
}

/// What an Apple package holds from others, said in a file besides its
/// LICENSE.
const _appleToo = {
  'firebase-ios-sdk': ['CoreOnly/NOTICES'],
  'googleutilities': ['third_party/IsAppEncrypted/LICENSE'],
};

/// The libsodium that swift-sodium 0.9.1 holds, built.
const _libsodium = '1.0.18';

// Windows' and Linux's plugins.

const _webView = 'flutter_inappwebview_windows';

Future<List<_Held>> _windows() async {
  final view = _locked('ruddr_flutter', _webView);
  final native = '${view.root}/windows';
  final carrier = 'in $_webView ${view.version}';
  final built = File('$native/CMakeLists.txt').readAsStringSync();
  final own = '$native/custom_platform_view';
  final webView2 = _set(built, 'WEBVIEW_VERSION');
  final wil = _set(built, 'WIL_VERSION');
  final json = _set(built, 'NLOHMANN_JSON');
  final core = _locked('ruddr_flutter', 'firebase_core');
  final firebase = _set(
    File('${core.root}/windows/CMakeLists.txt').readAsStringSync(),
    'FIREBASE_SDK_VERSION',
  );
  return [
    (
      name: 'Skia',
      version: carrier,
      text: File('$own/util/LICENSE.skia').readAsStringSync(),
    ),
    (
      name: 'flutter-webview-windows',
      version: carrier,
      text: _head('$own/custom_platform_view.cc', from: 'BSD 3-Clause'),
    ),
    (
      name: 'cpuid',
      version: carrier,
      text: File('$own/util/cpuid/LICENSE.rst').readAsStringSync(),
    ),
    (
      name: 'base64.cpp',
      version: carrier,
      text: _head('$native/utils/base64.cpp', from: 'base64.cpp and'),
    ),
    (
      name: 'strconv',
      version: carrier,
      text: _head(
        '$native/utils/strconv.h',
        from: 'Copyright (c)',
        to: '\n---',
      ),
    ),
    for (final file in ['LICENSE.txt', 'NOTICE.txt'])
      (
        name: 'Microsoft WebView2 SDK',
        version: '$webView2, $carrier',
        text: await _nuget('Microsoft.Web.WebView2', webView2, file),
      ),
    for (final file in ['LICENSE', 'ThirdPartyNotices.txt'])
      (
        name: 'Windows Implementation Library',
        version: '$wil, $carrier',
        text: await _nuget(
          'Microsoft.Windows.ImplementationLibrary',
          wil,
          file,
        ),
      ),
    await _nlohmann(json, carrier),
    for (final MapEntry(:key, :value) in _headed(
      await _github(
        'firebase/firebase-cpp-sdk',
        'v$firebase',
        'release_build_files/NOTICES',
      ),
    ).entries)
      (
        name: key,
        version:
            'in Firebase\'s C++ SDK $firebase, in firebase_core ${core.version}',
        text: value,
      ),
  ];
}

Future<List<_Held>> _linux() async {
  final storage = _locked('ruddr_flutter', 'flutter_secure_storage_linux');
  final version = RegExp(r'version (\S+)').firstMatch(
    File('${storage.root}/linux/include/json.hpp').readAsStringSync(),
  )![1]!;
  final web = _locked('ruddr_flutter', 'flutter_inappwebview_linux');
  final webs = _set(
    File('${web.root}/linux/CMakeLists.txt').readAsStringSync(),
    'NLOHMANN_JSON_VERSION',
  );
  return [
    await _nlohmann(version, 'in ${storage.name} ${storage.version}'),
    await _nlohmann(webs, 'in ${web.name} ${web.version}'),
  ];
}

Future<_Held> _nlohmann(String version, String carrier) async => (
  name: 'JSON for Modern C++',
  version: '$version, $carrier',
  text: await _github('nlohmann/json', 'v$version', 'LICENSE.MIT'),
);

/// What [name] is `set` to in [cmake].
String _set(String cmake, String name) =>
    RegExp('set\\($name "([^"]+)"\\)').firstMatch(cmake)![1]!;

/// The comment at the head of [path], its marks gone, [from] these words of
/// it [to] those, or to its end.
String _head(String path, {required String from, String? to}) {
  final lines = File(path).readAsStringSync().replaceAll('\r\n', '\n');
  final code = lines.indexOf(RegExp('\n(#|package )'));
  final said = _unmarked(lines.substring(0, code));
  final start = said.indexOf(from);
  if (start < 0) throw StateError('$path has no "$from" at its head');
  return said.substring(start, to == null ? null : said.indexOf(to, start));
}

/// [comment] without what marks each line of it as one.
String _unmarked(String comment) => comment.replaceAll(
  RegExp(r'^(//|/\*\*?|\*/| \*/?) ?', multiLine: true),
  '',
);

/// The texts of [notices], each under its name set between two rules of `=`.
Map<String, String> _headed(String notices) {
  final heads = RegExp(r'^=+\n(.+)\n=+$', multiLine: true).allMatches(notices);
  final starts = [...heads.map((head) => head.start), notices.length];
  return {
    for (final (index, head) in heads.indexed)
      head[1]!: notices.substring(head.end, starts[index + 1]),
  };
}

// The server's own.

Future<List<_Held>> _server() async {
  final relic = _locked('ruddr_server', 'relic_native');
  final zig = File('${relic.root}/build.zig.zon').readAsStringSync();
  final inRelic = 'in relic_native ${relic.version}';
  final pool = _locked('ruddr_server', 'sqlite3_connection_pool');
  final pooled = File('${pool.root}/Cargo.lock').readAsStringSync();
  final sqlite = _locked('ruddr_server', 'sqlite3');
  // As the library says it: its package's changelog doesn't name each one it
  // takes. What building it says comes before, on the same line.
  final said = _run(Platform.resolvedExecutable, [
    'run',
    'tool/sqlite_version.dart',
  ], from: 'ruddr_server');
  final inSqlite = RegExp(r'(\d+(?:\.\d+)+)\s*$').firstMatch(said)![1]!;
  return [
    for (final [name!, repository!, revision!] in RegExp(
      r'\.(\w+) = \.\{\s*\.url = "git\+https://github\.com/([^#"]+)#(\w+)"',
    ).allMatches(zig).map((m) => m.groups([1, 2, 3])))
      (
        name: name == 'tls' ? 'tls.zig' : name,
        version: 'at ${revision.substring(0, 7)}, $inRelic',
        text: await _github(repository, revision, 'LICENSE'),
      ),
    if (RegExp(r'minimum_zig_version = "(.+?)"').firstMatch(zig)?[1]
        case final version?)
      (
        name: 'Zig\'s standard library',
        version: '$version, $inRelic',
        text: utf8.decode(
          (await _fetched(
            'https://codeberg.org/ziglang/zig/raw/tag/$version/LICENSE',
          ))!,
        ),
      ),
    if (RegExp(r'name = "lru"\nversion = "(.+)"').firstMatch(pooled)?[1]
        case final version?)
      (
        name: 'lru',
        version: '$version, in ${pool.name} ${pool.version}',
        text: await _github('jeromefroe/lru-rs', version, 'LICENSE'),
      ),
    (
      name: 'SQLite',
      version: '$inSqlite, in ${sqlite.name} ${sqlite.version}',
      text: await _github('sqlite/sqlite', 'version-$inSqlite', 'LICENSE.md'),
    ),
    await _zlibJs('ruddr_server'),
    _lobeHub,
    ...await _simpleIcons,
    _dartsRoots,
  ];
}

/// What Dart's runtime, which the server's programs and the agents' CLI
/// carry, holds: as Flutter says it of the same version, under the same
/// names, for a desktop app to list it once.
List<Notice> _dartsRuntime() {
  final engine = File('${_flutterCache.path}/pkg/sky_engine/LICENSE');
  return [
    for (final notice in read(engine.readAsStringSync()))
      if (notice.names.intersection(_ofTheRuntime) case final names
          when names.isNotEmpty)
        Notice(names, notice.text),
  ];
}

const _ofTheRuntime = {
  'boringssl',
  'dart',
  'double-conversion',
  'fallback_root_certificates',
  'fiat',
  'icu',
  'zlib',
};

// How each is reached.

/// What the Flutter that this runs on, by its Dart, keeps of its engine and
/// its fonts.
Directory get _flutterCache =>
    File(Platform.resolvedExecutable).parent.parent.parent;

LockedPackage _locked(String app, String name) =>
    packagesOf(app).singleWhere((package) => package.name == name);

final _http = HttpClient();

/// The bytes at [address]; null where there's nothing.
Future<List<int>?> _fetched(String address) async {
  final response = await (await _http.getUrl(Uri.parse(address))).close();
  final body = await response.fold(BytesBuilder(copy: false), (all, part) {
    return all..add(part);
  });
  return switch (response.statusCode) {
    200 => body.takeBytes(),
    403 || 404 => null,
    final status => throw HttpException('$status', uri: Uri.parse(address)),
  };
}

String _raw(String repository, String revision, String path) =>
    'https://raw.githubusercontent.com/$repository/$revision/$path';

Future<String> _github(String repository, String revision, String path) async {
  final text = await _fetched(_raw(repository, revision, path));
  if (text == null) throw StateError('no $path in $repository at $revision');
  return utf8.decode(text);
}

/// The words of [file] in NuGet's package [name] at [version].
Future<String> _nuget(String name, String version, String file) async {
  final id = name.toLowerCase();
  final package = await _fetched(
    'https://api.nuget.org/v3-flatcontainer/$id/$version/$id.$version.nupkg',
  );
  final scratch = Directory.systemTemp.createTempSync('gather-notices.');
  try {
    final path = '${scratch.path}/$id.zip';
    File(path).writeAsBytesSync(package!);
    return _run('unzip', ['-p', path, file]);
  } finally {
    scratch.deleteSync(recursive: true);
  }
}

final Future<String> _apache = _fetched(
  'https://www.apache.org/licenses/LICENSE-2.0.txt',
).then((text) => utf8.decode(text!));

/// What [program] says, run [from] a folder of the repository, its root
/// unless given.
String _run(String program, List<String> arguments, {String? from}) {
  final ran = Process.runSync(
    program,
    arguments,
    workingDirectory: from,
    stdoutEncoding: utf8,
  );
  if (ran.exitCode != 0) {
    throw ProcessException(program, arguments, '${ran.stderr}', ran.exitCode);
  }
  return '${ran.stdout}';
}
