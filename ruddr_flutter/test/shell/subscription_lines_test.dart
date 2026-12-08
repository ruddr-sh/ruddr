import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart' show FakeAgents;
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/machine.dart' show UsageWindowKind;
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/info_run.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

// The lines of a chat's subscription (S221, A166; the limits page's `#desk`
// and `#pin`): each line's icon, its words with the subscription drawn as
// code, and what follows them, who chose it and when, or when a wait goes
// on. The page's lines were drawn at 11:12 on Friday, 27 November 2026.

/// When the page's lines were drawn, and read.
final _now = DateTime(2026, 11, 27, 11, 12);

/// [change]'s line as drawn, a chat of Claude's: its icon, its words, the
/// part drawn as code, and what follows them, at the page's time.
(GlyphData, String, String?, String?) lineOf(SubscriptionChange change) => (
  subscriptionGlyph(change, FakeAgents.claude),
  subscriptionLabel(change, FakeAgents.claude.name),
  subscriptionCode(change),
  subscriptionDetail(change, _now),
);

void main() {
  test(
    "Given the line where you pinned the chat to Second at 11:12, "
    'when it is drawn, '
    'then it reads Pinned to Second subscription, by you at 11:12, after the pin.',
    () {
      final line = lineOf(
        SubscriptionChange(
          id: 'switch:1',
          at: _now,
          ranOut: false,
          subscription: 'Second',
          pinned: true,
        ),
      );

      expect(line, (
        Glyphs.pinTo,
        'Pinned to Second subscription',
        'Second',
        '· by you, 11:12',
      ));
    },
  );

  test(
    'Given the line where you unpinned the chat from Second at 11:14, '
    'when it is drawn, '
    'then it reads Unpinned from Second subscription, by you at 11:14, after the pin.',
    () {
      final line = lineOf(
        SubscriptionChange(
          id: 'switch:2',
          at: DateTime(2026, 11, 27, 11, 14),
          ranOut: false,
          subscription: 'Second',
          pinned: false,
        ),
      );

      expect(line, (
        Glyphs.pinTo,
        'Unpinned from Second subscription',
        'Second',
        '· by you, 11:14',
      ));
    },
  );

  test(
    'Given the line where its coordinator picked Main for the chat at 11:12, '
    'when it is drawn, '
    'then it reads Moves to Main subscription at its next rest, by the coordinator at 11:12, after the two arrows.',
    () {
      final line = lineOf(
        SubscriptionChange(
          id: 'switch:3',
          at: _now,
          ranOut: false,
          subscription: 'Main',
          picked: true,
          by: 'coordinator',
        ),
      );

      expect(line, (
        Glyphs.swap,
        'Moves to Main subscription at its next rest',
        'Main',
        '· by the coordinator, 11:12',
      ));
    },
  );

  test(
    "Given a wait's line for Second's 5 hours, which go on at 11:00, "
    'when it is drawn, '
    "then it reads Waits for Second's 5 hours, going on at 11:00, after the clock.",
    () {
      final line = lineOf(
        SubscriptionChange(
          id: 'switch:4',
          at: DateTime(2026, 11, 27, 6, 26),
          ranOut: false,
          subscription: 'Second',
          window: UsageWindowKind.fiveHours,
          waitsFor: LimitWait.itsReset,
          goesOnAt: DateTime(2026, 11, 27, 11),
        ),
      );

      expect(line, (
        Glyphs.clock,
        "Waits for Second's 5 hours",
        'Second',
        '· goes on at 11:00',
      ));
    },
  );

  test(
    "Given a wait's line on Friday for room, which none has until Sunday at 01:00, "
    'when it is drawn, '
    'then it reads No subscription has room, waiting until Sun 01:00, naming none.',
    () {
      final line = lineOf(
        SubscriptionChange(
          id: 'switch:5',
          at: DateTime(2026, 11, 27, 6, 7),
          ranOut: false,
          subscription: 'Main',
          waitsFor: LimitWait.room,
          goesOnAt: DateTime(2026, 11, 29, 1),
        ),
      );

      expect(line, (
        Glyphs.clock,
        'No subscription has room',
        null,
        '· waits until Sun 01:00',
      ));
    },
  );
}
