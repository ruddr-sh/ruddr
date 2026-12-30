import 'package:ruddr_flutter/src/model/project.dart';

import 'fixtures.dart';

/// kestrel on GitHub at tide-dev/kestrel, and its issue #12 there (A753).
final kestrelOnGitHub = Project(
  id: Projects.kestrel.id,
  name: Projects.kestrel.name,
  folder: Projects.kestrel.folder,
  palette: Projects.kestrel.palette,
  gitHub: 'tide-dev/kestrel',
);
final kestrelsIssue = Uri.parse(
  'https://github.com/tide-dev/kestrel/issues/12',
);
