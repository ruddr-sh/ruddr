import 'dart:io';

import 'package:ruddr_server/server.dart' as server;
import 'package:ruddr_server/src/services.dart';

/// The server's own start, then a project named Sled of the folder
/// `PROJECT_FOLDER` names, its id written to `project` in the server's
/// folder once made: what reads a project's repository is then the server's
/// own wiring.
Future<void> main(List<String> args) async {
  await server.run(args);
  final project = await RuddrServices.projects.make(
    Platform.environment['PROJECT_FOLDER']!,
    name: 'Sled',
  );
  await File('project').writeAsString('${project.id}');
}
