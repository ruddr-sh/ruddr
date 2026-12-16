import 'package:ruddr_flutter/src/model/project.dart';

import 'fixtures.dart';

/// [notes] notes in kestrel, Note 1 the newest, a minute apart from 18:00
/// back (A161's long lists).
List<Note> manyNotes(int notes) => [
  for (var number = 1; number <= notes; number++)
    Note(
      id: 'n$number',
      project: Projects.kestrel.id,
      title: 'Note $number',
      text: 'What note $number keeps, in a line or two.',
      updatedAt: DateTime(
        2026,
        11,
        20,
        18,
      ).subtract(Duration(minutes: number - 1)),
    ),
];
