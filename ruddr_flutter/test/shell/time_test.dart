import 'package:command_flutter/src/shell/time.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Given a message older than yesterday in the current year, '
      'when the rail asks when its label next changes, '
      'then that wakeup changes the displayed date.', () {
    final at = DateTime(2026, 11, 1);
    final now = DateTime(2026, 11, 6, 23, 59, 50);

    final changes = whenLabelChanges(at, now);

    expect(whenLabel(at, changes!), isNot(whenLabel(at, now)));
  });

  test('Given a message that came 30 seconds ago, '
      'when the rail says when it came, '
      'then it says now.', () {
    final now = DateTime(2026, 11, 6, 14, 31, 40);

    final label = whenLabel(DateTime(2026, 11, 6, 14, 31, 10), now);

    expect(label, 'now');
  });

  test('Given a message that came earlier today, '
      'when the rail says when it came, '
      'then it gives the time on a 24-hour clock.', () {
    final now = DateTime(2026, 11, 6, 14, 31, 40);

    final label = whenLabel(DateTime(2026, 11, 6, 9, 5), now);

    expect(label, '09:05');
  });

  test('Given a message that came yesterday, '
      'when the rail says when it came, '
      'then it says Yesterday.', () {
    final now = DateTime(2026, 11, 6, 14, 31, 40);

    final label = whenLabel(DateTime(2026, 11, 5, 23, 59), now);

    expect(label, 'Yesterday');
  });

  test('Given a message that came earlier this year, '
      'when the rail says when it came, '
      'then it gives the month and day.', () {
    final now = DateTime(2026, 11, 6, 14, 31, 40);

    final label = whenLabel(DateTime(2026, 11, 4, 18, 40), now);

    expect(label, 'Nov 4');
  });

  test('Given a message that came in another year, '
      'when the rail says when it came, '
      'then it gives the year too.', () {
    final now = DateTime(2026, 11, 6, 14, 31, 40);

    final label = whenLabel(DateTime(2025, 12, 30, 8), now);

    expect(label, 'Dec 30, 2025');
  });

  test('Given a message that came 30 seconds ago, '
      'when the rail asks when its label changes, '
      'then it is the end of the message\'s first minute.', () {
    final now = DateTime(2026, 11, 6, 14, 31, 40);

    final changes = whenLabelChanges(DateTime(2026, 11, 6, 14, 31, 10), now);

    expect(changes, DateTime(2026, 11, 6, 14, 32, 10));
  });

  test('Given a message that came earlier today, '
      'when the rail asks when its label changes, '
      'then it is midnight.', () {
    final now = DateTime(2026, 11, 6, 14, 31, 40);

    final changes = whenLabelChanges(DateTime(2026, 11, 6, 9, 5), now);

    expect(changes, DateTime(2026, 11, 7));
  });

  test('Given a message that came 30 seconds ago, '
      'when its bubble says when it came, '
      'then it gives the time on a 24-hour clock.', () {
    final now = DateTime(2026, 11, 6, 14, 31, 40);

    final label = stampLabel(DateTime(2026, 11, 6, 14, 31, 10), now);

    expect(label, '14:31');
  });

  test('Given a message that came yesterday, '
      'when its bubble asks when its label changes, '
      'then it is midnight.', () {
    final now = DateTime(2026, 11, 6, 14, 31, 40);

    final changes = stampLabelChanges(DateTime(2026, 11, 5, 9, 5), now);

    expect(changes, DateTime(2026, 11, 7));
  });

  test('Given a message that came earlier this year, '
      'when its bubble asks when its label changes, '
      'then it is New Year\'s Day, when the date takes the year.', () {
    final now = DateTime(2026, 11, 6, 14, 31, 40);

    final changes = stampLabelChanges(DateTime(2026, 11, 1, 9, 5), now);

    expect(changes, DateTime(2027));
  });

  test('Given a message that came in another year, '
      'when its bubble asks when its label changes, '
      'then it never does.', () {
    final now = DateTime(2026, 11, 6, 14, 31, 40);

    final changes = stampLabelChanges(DateTime(2025, 12, 30, 8), now);

    expect(changes, isNull);
  });
}
