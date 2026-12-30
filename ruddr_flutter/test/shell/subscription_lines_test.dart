import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart' show FakeAgents;
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/machine.dart' show UsageWindowKind;
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/info_run.dart';
import 'package:ruddr_flutter/src/shell/time.dart' show Hours;
import 'package:ruddr_flutter/src/widgets/glyph.dart';

// The lines of a chat's subscription (S221, A166; the limits page's `#desk`
// and `#pin`): each line's icon, its words with the subscription drawn as
// code, and what follows them, who chose it and when, or when a wait goes
// on. The page's lines were drawn at 11:12 on Friday, 27 November 2026.

/// When the page's lines were drawn, and read.
final _now = DateTime(2026, 11, 27, 11, 12);

/// [change]'s line as drawn, a chat of Claude's, a member's whose
/// coordinator's chat is named [coordinator]: its icon, its words, the part
/// drawn as code, and what follows them, at the page's time.
(GlyphData, String, String?, String?) lineOf(
  SubscriptionChange change, {
  String? coordinator,
}) => (
  subscriptionGlyph(change, FakeAgents.claude),
  subscriptionLabel(change, FakeAgents.claude.name),
  subscriptionCode(change),
  subscriptionDetail(change, _now, Hours.twentyFour, coordinator: coordinator),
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
    'Given the line where you removed Second, which the chat was pinned to, '
    'when it is drawn, '
    'then it reads The subscription Second was removed. This chat runs on Main from its next start., after the two arrows (S779).',
    () {
      final line = lineOf(
        SubscriptionChange(
          id: 'switch:5',
          at: _now,
          ranOut: false,
          subscription: 'Second',
          went: SubscriptionWent.removed,
          runsNextOn: 'Main',
        ),
      );

      expect(line, (
        Glyphs.swap,
        'The subscription Second was removed. This chat runs on Main from its next start.',
        'Second',
        null,
      ));
    },
  );

  test(
    "Given the line where Claude refused Second's token, which the chat ran on, "
    'when it is drawn, '
    "then it reads Claude didn't accept Second's sign-in. Add the subscription again. This chat runs on Main from its next start., after the two arrows (S779).",
    () {
      final line = lineOf(
        SubscriptionChange(
          id: 'switch:6',
          at: _now,
          ranOut: false,
          subscription: 'Second',
          went: SubscriptionWent.refused,
          runsNextOn: 'Main',
        ),
      );

      expect(line, (
        Glyphs.swap,
        "Claude didn't accept Second's sign-in. Add the subscription again. This chat runs on Main from its next start.",
        'Second',
        null,
      ));
    },
  );

  test(
    'Given the line where you removed Second, which the chat was pinned to, a usage limit holding it, '
    'when it is drawn, '
    'then it reads The subscription Second was removed. alone (S779).',
    () {
      final line = lineOf(
        SubscriptionChange(
          id: 'switch:7',
          at: _now,
          ranOut: false,
          subscription: 'Second',
          went: SubscriptionWent.removed,
        ),
      );

      expect(line, (
        Glyphs.swap,
        'The subscription Second was removed.',
        'Second',
        null,
      ));
    },
  );

  test(
    'Given the line where its coordinator, the chat Sync v2, picked Main for the chat at 11:12, '
    'when it is drawn, '
    'then it reads Moves to Main subscription at its next rest, by Sync v2 at 11:12, after the two arrows (L539).',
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
        coordinator: 'Sync v2',
      );

      expect(line, (
        Glyphs.swap,
        'Moves to Main subscription at its next rest',
        'Main',
        '· by Sync v2, 11:12',
      ));
    },
  );

  test(
    "Given a wait's line for Second's 5 hours, which reset at 11:00, its agent resuming at 11:01, "
    'when it is drawn, '
    "then it reads Waits for Second's 5 hours, resuming at 11:01, after the clock.",
    () {
      final line = lineOf(
        SubscriptionChange(
          id: 'switch:4',
          at: DateTime(2026, 11, 27, 6, 26),
          ranOut: false,
          subscription: 'Second',
          window: UsageWindowKind.fiveHours,
          waitsFor: LimitWait.itsReset,
          goesOnAt: DateTime(2026, 11, 27, 11, 1),
        ),
      );

      expect(line, (
        Glyphs.clock,
        "Waits for Second's 5 hours",
        'Second',
        '· resumes at 11:01',
      ));
    },
  );

  test(
    "Given the line of a wait that's over, resuming at 11:01, its chat in another since, until 11:31, "
    'when it is drawn at 11:12, '
    "then it says its own minute, never that it's resuming.",
    () {
      final detail = subscriptionDetail(
        SubscriptionChange(
          id: 'switch:9',
          at: DateTime(2026, 11, 27, 6, 26),
          ranOut: false,
          subscription: 'Second',
          window: UsageWindowKind.fiveHours,
          waitsFor: LimitWait.itsReset,
          goesOnAt: DateTime(2026, 11, 27, 11, 1),
        ),
        _now,
        Hours.twentyFour,
        wait: Interruption(
          cause: InterruptionCause.usageLimit,
          nextTryAt: DateTime(2026, 11, 27, 11, 31),
          waitsFor: LimitWait.itsReset,
          waitsOn: 'Second',
        ),
      );

      expect(detail, '· resumes at 11:01');
    },
  );

  test(
    "Given the limit's line where Claude's Fable week ran out on Second, which resets Sunday at 12:00, "
    'when it is drawn, '
    "then it reads Claude's usage limit ran out on Second, its Fable week, resetting Sun 12:00, after Claude's mark (S502).",
    () {
      final line = lineOf(
        SubscriptionChange(
          id: 'limit:6',
          at: _now,
          ranOut: true,
          subscription: 'Second',
          window: UsageWindowKind.model,
          model: 'Fable',
          resetsAt: DateTime(2026, 11, 29, 12),
        ),
      );

      expect(line, (
        agentMarkOf(FakeAgents.claude),
        "Claude's usage limit ran out on Second",
        'Second',
        '· its Fable week · resets Sun 12:00',
      ));
    },
  );

  test(
    "Given the limit's line from a server before S502, on a model's own week it doesn't name, which resets Sunday at 12:00, "
    'when it is drawn, '
    "then it reads Claude's usage limit ran out on Second, resetting Sun 12:00, naming no window.",
    () {
      final line = lineOf(
        SubscriptionChange(
          id: 'limit:7',
          at: _now,
          ranOut: true,
          subscription: 'Second',
          window: UsageWindowKind.model,
          resetsAt: DateTime(2026, 11, 29, 12),
        ),
      );

      expect(line, (
        agentMarkOf(FakeAgents.claude),
        "Claude's usage limit ran out on Second",
        'Second',
        '· resets Sun 12:00',
      ));
    },
  );

  test(
    "Given a wait's line for Second's Fable week, its agent resuming Sunday at 12:01, "
    'when it is drawn, '
    "then it reads Waits for Second's Fable week, resuming at Sun 12:01, after the clock (S502).",
    () {
      final line = lineOf(
        SubscriptionChange(
          id: 'switch:8',
          at: _now,
          ranOut: false,
          subscription: 'Second',
          window: UsageWindowKind.model,
          model: 'Fable',
          waitsFor: LimitWait.itsReset,
          goesOnAt: DateTime(2026, 11, 29, 12, 1),
        ),
      );

      expect(line, (
        Glyphs.clock,
        "Waits for Second's Fable week",
        'Second',
        '· resumes at Sun 12:01',
      ));
    },
  );

  test(
    "Given a wait's line on Friday for room, which none has until Sunday at 01:00, "
    'when it is drawn, '
    'then it reads No subscription has usage left, waiting until Sun 01:00, naming none.',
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
        'No subscription has usage left',
        null,
        '· waits until Sun 01:00',
      ));
    },
  );

  test("Given Claude's switch to Second at 11:12, on Opus at high, "
      'when its line asks when what follows its words next reads otherwise, '
      'then it never does, reading no clock.', () {
    final changes = subscriptionDetailChanges(
      SubscriptionChange(
        id: 'switch:6',
        at: _now,
        ranOut: false,
        subscription: 'Second',
        runsOn: const RunsOn('Opus', 'high'),
      ),
      _now,
    );

    expect(changes, isNull);
  });

  test("Given a wait's line at 11:12 for Second's 5 hours, going on at 16:00, "
      'when its line asks when what follows its words next reads otherwise, '
      'then it never does, its time read from when it was decided.', () {
    final changes = subscriptionDetailChanges(
      SubscriptionChange(
        id: 'switch:7',
        at: _now,
        ranOut: false,
        subscription: 'Second',
        window: UsageWindowKind.fiveHours,
        waitsFor: LimitWait.itsReset,
        goesOnAt: DateTime(2026, 11, 27, 16),
      ),
      _now,
    );

    expect(changes, isNull);
  });

  test(
    "Given Claude's limit's line at 11:12 on Main's week, resetting Saturday at 09:00, "
    'when its line asks when what follows its words next reads otherwise, '
    'then it is midnight, when its reset is today.',
    () {
      final changes = subscriptionDetailChanges(
        SubscriptionChange(
          id: 'switch:8',
          at: _now,
          ranOut: true,
          subscription: 'Main',
          window: UsageWindowKind.week,
          resetsAt: DateTime(2026, 11, 28, 9),
        ),
        _now,
      );

      expect(changes, DateTime(2026, 11, 28));
    },
  );

  test(
    "Given Claude's limit's line at 11:12 on Main's week, resetting today at 16:00, "
    'when its line asks when what follows its words next reads otherwise, '
    'then it never does.',
    () {
      final changes = subscriptionDetailChanges(
        SubscriptionChange(
          id: 'switch:9',
          at: _now,
          ranOut: true,
          subscription: 'Main',
          window: UsageWindowKind.week,
          resetsAt: DateTime(2026, 11, 27, 16),
        ),
        _now,
      );

      expect(changes, isNull);
    },
  );

  test('Given the line where you pinned the chat to Second at 11:12, '
      'when its line asks when what follows its words next reads otherwise, '
      'then it is midnight, when its stamp reads yesterday.', () {
    final changes = subscriptionDetailChanges(
      SubscriptionChange(
        id: 'switch:10',
        at: _now,
        ranOut: false,
        subscription: 'Second',
        pinned: true,
      ),
      _now,
    );

    expect(changes, DateTime(2026, 11, 28));
  });
}
