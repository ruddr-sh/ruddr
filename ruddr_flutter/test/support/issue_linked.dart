import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/model/pull_request.dart'
    show IssueComment, IssueGlance;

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

/// kestrel's issue #12, as its server reads it.
final kestrelsTwelve = IssueGlance(
  number: 12,
  title: 'A copy made at night is kept a week',
  url: '$kestrelsIssue',
  post: IssueComment(
    id: 12,
    login: 'quayside',
    at: DateTime(2026, 11, 7, 9),
    body: 'A week is too short.',
  ),
  login: 'quayside',
);
