import 'package:ruddr_flutter/src/model/project.dart';

import 'fixtures.dart';

/// [notes] of herdr's notes and [flags] flags Design pages' chat left on
/// it, every word made up: "Note 1" updated last, at 18:00 on 20 November,
/// each after it a minute before the one before it, then "Flag 1", the
/// newest flag, at 12:00, each after it a minute older, the last the
/// oldest.
List<Note> notesAndFlags({required int notes, required int flags}) => [
  for (var number = 1; number <= notes; number++)
    Note(
      id: 'n$number',
      project: Projects.herdr.id,
      title: 'Note $number',
      text: 'What note $number keeps, in a line or two.',
      updatedAt: DateTime(
        2026,
        11,
        20,
        18,
      ).subtract(Duration(minutes: number - 1)),
    ),
  for (var number = 1; number <= flags; number++)
    Note(
      id: 'f$number',
      project: Projects.herdr.id,
      title: 'Flag $number',
      text: 'What flag $number says was left as it is.',
      updatedAt: DateTime(
        2026,
        11,
        20,
        12,
      ).subtract(Duration(minutes: number - 1)),
      by: NoteBy(ChatState.designPages.id, unit: 'L$number'),
    ),
];
