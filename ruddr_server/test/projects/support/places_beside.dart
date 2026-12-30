import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/projects/project_places.dart';
import 'package:ruddr_server/src/projects/project_service.dart';

/// Where a project of [projects] whose folder was moved could point (S837),
/// wired as the server wires it: among the folders in [parent], as New project
/// finds those in no project (mechanics only).
ProjectPlaces placesBeside(ProjectService projects, String parent) {
  final places = ProjectPlaces(
    projects: projects,
    folders: () async => [
      await for (final each in Directory(parent).list(followLinks: false))
        if (each is Directory && await projects.projectAt(each.path) == null)
          ProjectFolder(name: each.path.split('/').last, folder: each.path),
    ],
  );
  projects.placeOf = places.find;
  return places;
}
