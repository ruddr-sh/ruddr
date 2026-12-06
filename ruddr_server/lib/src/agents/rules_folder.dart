import 'dart:io';

import '../whole_file.dart';

/// The rules an agent that reads them in a folder of its chat's own is
/// given (S337; AgentProgram.rulesFiles): its role's [body], where it has
/// one, then Ruddr's [skills], where there are any, a blank line between.
String rulesOf({String? body, String? skills}) => [
  if (body != null && body.trim().isNotEmpty) body.trim(),
  ?skills,
].join('\n\n');

/// Writes [folder] whole, holding [files] by their paths in it, alone, so
/// what anything else wrote there is gone (S337). Each file is written
/// whole in its place ([writeFileWhole]), and the folder never moves, so a
/// read at any moment finds each file, old or new, never none, a write cut
/// short too; what it leaves beside a file goes at the next write.
Future<void> writeWhole(String folder, Map<String, String> files) async {
  await Directory(folder).create(recursive: true);
  final kept = <String>{folder};
  for (final MapEntry(key: path, value: text) in files.entries) {
    final file = File('$folder/$path');
    await writeFileWhole(file.path, text);
    // The file and each folder it's in.
    var at = file.path;
    while (kept.add(at)) {
      at = File(at).parent.path;
    }
  }
  final entries = await Directory(
    folder,
  ).list(recursive: true, followLinks: false).toList();
  for (final entry in entries) {
    if (kept.contains(entry.path)) continue;
    // Gone already with a folder it was in.
    if (FileSystemEntity.typeSync(entry.path, followLinks: false) ==
        FileSystemEntityType.notFound) {
      continue;
    }
    await entry.delete(recursive: true);
  }
}
