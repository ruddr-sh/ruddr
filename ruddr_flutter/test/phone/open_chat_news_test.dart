import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/chat_area.dart';
import 'package:ruddr_flutter/src/shell/live_line.dart';

import '../support/builds.dart';
import '../support/decision_panel.dart' show wordsIn;
import '../support/large_team.dart';
import '../support/open_chat.dart';

// A524: on the phone too, an open chat's news builds what says it, and
// nothing beside it.

const search = ChatId(1);

void main() {
  testWidgets(
    'Given a chat open on the phone while its agent works, '
    'when its latest line comes, '
    'then nothing of its thread, its live line or its composer builds, lays out or paints but the face that moves.',
    (tester) async {
      final backend = await openOnPhone(
        tester,
        [
          chatAtWork(
            1,
            name: 'Search',
            step: const StepWords('Reads the brief'),
          ),
        ],
        open: search,
        threads: {
          search: [
            ...exchange(1),
            ...exchange(2).take(1),
            callOf(1, 'dart test', running: true),
          ],
        },
      );

      final work = await workUnder(
        find.byType(ChatBody),
        apart: workingFaces,
        () => tellLine(tester, backend, search, 'Runs the tests'),
      );

      expect(work, (built: 0, made: 0, laidOut: 0, painted: 0));
    },
  );

  testWidgets('Given a chat open on the phone while its agent works, '
      'when its step changes, '
      'then its live line says it, and it alone builds.', (tester) async {
    final backend = await openOnPhone(
      tester,
      [chatAtWork(1, name: 'Search', step: const StepWords('Reads the brief'))],
      open: search,
      threads: {
        search: [
          ...exchange(1),
          ...exchange(2).take(1),
          callOf(1, 'dart test', running: true),
        ],
      },
    );

    final built = await partsBuilt(
      () => tellStep(tester, backend, search, 'Writes the filters'),
    );

    expect(
      (
        says: wordsIn(tester, find.byType(LiveLine)).first,
        built: built.join(', '),
      ),
      (says: 'Writes the filters…', built: 'the live line'),
    );
  });

  testWidgets('Given a chat open on the phone while its agent works, '
      'when its agent writes a message, '
      'then the message builds, and no other does, nor its composer.', (
    tester,
  ) async {
    final backend = await openOnPhone(
      tester,
      [chatAtWork(1, name: 'Search', step: const StepWords('Reads the brief'))],
      open: search,
      threads: {
        search: [
          ...exchange(1),
          ...exchange(2).take(1),
          callOf(1, 'dart test', running: true),
        ],
      },
    );

    final built = await partsBuilt(
      () => tellMessage(tester, backend, search, 'Half way: the field is in.'),
    );

    expect(built.difference({'the live line', 'the run'}), {'Half way'});
  });
}
