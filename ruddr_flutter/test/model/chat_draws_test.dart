import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/chat.dart';

import '../support/fixtures.dart';

// A181: a chat told you saw it draws as it did, so that its view and its
// row build nothing again; the list's dot reads its seenAt alone.

void main() {
  group('Given Search, last seen at 14:20,', () {
    late Chat search;

    setUp(
      () => search = ChatState.search.withSeen(DateTime(2026, 11, 6, 14, 20)),
    );

    test('when it is told you saw it at 14:31, '
        'then it draws as it did, seen at 14:31.', () {
      final seen = search.withSeen(DateTime(2026, 11, 6, 14, 31));

      expect(
        (seen.drawsAs(search), seen.seenAt),
        (true, DateTime(2026, 11, 6, 14, 31)),
      );
    });

    test('when it is told you saw it at 14:31 and then at 14:32, '
        'then it still draws as it did at first.', () {
      final seen = search
          .withSeen(DateTime(2026, 11, 6, 14, 31))
          .withSeen(DateTime(2026, 11, 6, 14, 32));

      expect(seen.drawsAs(search), isTrue);
    });

    test('when its latest line changes, '
        'then it no longer draws as it did.', () {
      final moved = search.copyWith(latest: 'Both layouts are drawn.');

      expect(moved.drawsAs(search), isFalse);
    });

    test('when it is told you saw it at 14:31 after its latest line changed, '
        'then it no longer draws as it did.', () {
      final moved = search
          .copyWith(latest: 'Both layouts are drawn.')
          .withSeen(DateTime(2026, 11, 6, 14, 31));

      expect(moved.drawsAs(search), isFalse);
    });
  });
}
