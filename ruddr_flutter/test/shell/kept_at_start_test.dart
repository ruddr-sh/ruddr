import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/kept_at_start.dart';

// Which files each device keeps what the app starts from in, as `main` takes them
// ([KeptAtStart.here]): named alone, and none read or written.

/// The folders [file] ends in and its name, as each system parts them.
String _endOf(File? file) {
  final parts = file?.uri.pathSegments ?? const [];
  return parts.skip(math.max(0, parts.length - 3)).join(' ');
}

void main() {
  test(
    'Given a phone, '
    'when the files it keeps are named, '
    "then your changes to pages have theirs in the folder that's in no backup.",
    () {
      final kept = KeptAtStart.here(desktop: false);

      expect(_endOf(kept.pageEdits?.file), 'ruddr unsent page_edits.json');
    },
  );

  test('Given a computer, '
      'when the files it keeps are named, '
      'then your changes to pages have theirs.', () {
    final kept = KeptAtStart.here(desktop: true);

    expect(_endOf(kept.pageEdits?.file), 'ruddr unsent page_edits.json');
  });
}
