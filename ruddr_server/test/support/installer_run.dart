import 'dart:io';

/// Runs the installer at [installer], a `bin/` script of this checkout or a
/// copy of one, with [arguments] and only [environment], on this package's
/// dependencies.
Future<ProcessResult> runInstaller(
  String installer,
  List<String> arguments,
  Map<String, String> environment,
) => Process.run(
  Platform.resolvedExecutable,
  [
    '--packages=${Directory.current.path}/.dart_tool/package_config.json',
    installer,
    ...arguments,
  ],
  environment: environment,
  includeParentEnvironment: false,
);

/// Every file under each of [folders], by its path, with its bytes.
Map<String, List<int>> filesIn(List<String> folders) => {
  for (final folder in folders)
    for (final file in Directory(
      folder,
    ).listSync(recursive: true).whereType<File>())
      file.path: file.readAsBytesSync(),
};
