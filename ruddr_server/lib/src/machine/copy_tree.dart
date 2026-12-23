import 'dart:io';

/// Copies the folder [source] into [target], which it makes: each file with
/// its mode, each link as a link.
Future<void> copyTree(Directory source, Directory target) async {
  await target.create(recursive: true);
  await for (final entity in source.list(followLinks: false)) {
    final name = entity.path.substring(entity.path.lastIndexOf('/') + 1);
    final into = '${target.path}/$name';
    switch (entity) {
      case Link():
        await Link(into).create(await entity.target());
      case Directory():
        await copyTree(entity, Directory(into));
      case File():
        await entity.copy(into);
    }
  }
}
