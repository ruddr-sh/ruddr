import 'dart:convert';
import 'dart:io';

import 'package:yaml/yaml.dart';

/// The version of package [name] this server's packages were fetched at,
/// as its lock has it: the end of its folder's name in the pub cache.
String lockedVersion(String name) =>
    packageFolder(name).split('/').last.substring(name.length + 1);

/// The folder of package [name] in the pub cache, as this server's packages
/// were fetched.
String packageFolder(String name) {
  final config =
      jsonDecode(File('.dart_tool/package_config.json').readAsStringSync())
          as Map<String, dynamic>;
  final package = (config['packages'] as List)
      .cast<Map<String, dynamic>>()
      .firstWhere((package) => package['name'] == name);
  final folder = Uri.parse('${package['rootUri']}').toFilePath();
  return folder.endsWith('/') ? folder.substring(0, folder.length - 1) : folder;
}

/// A pub cache in the new folder [cache] of this server's own packages alone,
/// each a link to the one it was fetched to: what a scratch package's `dart
/// pub get --offline` picks its own from, with [cache] as its PUB_CACHE. It
/// reads every version a cache holds of each package it needs, so the cost
/// follows what this machine has fetched over the years: 5 s of CPU and more
/// of the PC's 1,753 folders, and 1 of these (S821).
///
/// A package this server takes from git, as an override of a hosted one
/// (S827), is there as the hosted one of its version, so what a scratch
/// package needs of it is what this server runs on.
Future<void> ownPubCache(String cache) async {
  final config =
      jsonDecode(File('.dart_tool/package_config.json').readAsStringSync())
          as Map<String, dynamic>;
  final hosted = RegExp(r'^(.*)/hosted/([^/]+)/([^/]+?)/?$');
  // <cache>/git/<repository>-<its commit>/<the package's folder in it>.
  final fromGit = RegExp(r'/git/[^/]+-[0-9a-f]{40}(/|$)');
  final hashes = <String>{};
  for (final package
      in (config['packages'] as List).cast<Map<String, dynamic>>()) {
    final folder = Uri.parse('${package['rootUri']}');
    if (!folder.isScheme('file')) continue;
    if (fromGit.hasMatch(folder.path)) {
      final pubspec = await File.fromUri(
        folder.replace(path: '${folder.path}/pubspec.yaml'),
      ).readAsString();
      final version = (loadYaml(pubspec) as Map)['version'];
      await Link(
        '$cache/hosted/pub.dev/${package['name']}-$version',
      ).create(folder.toFilePath(), recursive: true);
      continue;
    }
    final found = hosted.firstMatch(folder.toFilePath());
    if (found == null) continue;
    final [_, whole!, host!, name!] = found.groups([0, 1, 2, 3]);
    await Link('$cache/hosted/$host/$name').create(
      '$whole/hosted/$host/$name',
      recursive: true,
    );
    hashes.add('$whole/hosted-hashes');
  }
  // What a lock says of each package, its sha256, is beside them.
  for (final kept in hashes.where((it) => Directory(it).existsSync())) {
    await Link('$cache/hosted-hashes').create(kept);
  }
}

/// Where `dart run` and `dart test` keep the programs they built for the
/// package they run in, a folder of each one's package, by its name, whose
/// `bin/` holds `<program>.dart.snapshot` and what it was built of (Dart 3.14;
/// `.dart_tool/pub/bin` before it).
const builtPrograms = '.dart_tool/dartdev/bin';

/// The folder of package [name]'s program as `dart run` or `dart test`
/// built it for this server, null for none: a package's first run builds
/// it, and every one after starts from that, while it's newer than the
/// packages it was built of. A scratch package on this server's version of
/// [name] ([lockedVersion]) starts from a copy of it, put in its own
/// [builtPrograms] once its packages are fetched, where each built the same
/// one again (L548).
String? builtProgram(String name) {
  // [builtPrograms] in full: a land's check reads a test's paths as strings.
  final folder = Directory(
    '${Directory.current.path}/.dart_tool/dartdev/bin/$name',
  );
  if (!folder.existsSync()) return null;
  final packages = File(
    '.dart_tool/package_config.json',
  ).lastModifiedSync();
  final built = folder.listSync(recursive: true).whereType<File>();
  return built.isNotEmpty &&
          built.every((file) => file.lastModifiedSync().isAfter(packages))
      ? folder.path
      : null;
}
