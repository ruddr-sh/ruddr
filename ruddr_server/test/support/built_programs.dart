import 'dart:convert';
import 'dart:io';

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

/// The folder of package [name]'s program as `dart run` or `dart test`
/// built it for this server, null for none: a package's first run builds
/// it, and every one after starts from that, while it's newer than the
/// packages it was built of. A scratch package on this server's version of
/// [name] ([lockedVersion]) starts from a copy of it, put in its own
/// `.dart_tool/pub/bin/` once its packages are fetched, where each built
/// the same one again (L548).
String? builtProgram(String name) {
  final folder = Directory(
    '${Directory.current.path}/.dart_tool/pub/bin/$name',
  );
  if (!folder.existsSync()) return null;
  final packages = File(
    '.dart_tool/package_config.json',
  ).lastModifiedSync();
  final built = folder.listSync().whereType<File>();
  return built.isNotEmpty &&
          built.every((file) => file.lastModifiedSync().isAfter(packages))
      ? folder.path
      : null;
}
