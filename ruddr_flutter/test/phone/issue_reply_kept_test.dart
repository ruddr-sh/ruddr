import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/issue_glance.dart' show PostReplyButton;
import 'package:ruddr_flutter/src/shell/kept_sends.dart' show keptAfter;

import '../support/cut_off.dart';
import '../support/issues.dart';
import '../support/phone_issues.dart';
import '../support/semantics.dart';
import 'issue_screen_test.dart' show boxWords;

// Your reply to an issue on the phone, sent as the connection hangs, comes back
// to its box after a restart of the app (A635), as on the desktop:
// `test/shell/issue_reply_kept_test.dart`.

void main() {
  readsSemantics();

  testWidgets(
    "Given A fix is on its way. written on harbor's #6150 on the phone, and Post reply tapped as the connection hangs, "
    'when Android ends Ruddr, and you open the issue again and its box, '
    'then the box holds your words.',
    (tester) async {
      final sends = SendsOnDevice();
      final backend = HarborIssues.backend()
        ..issueRepliesWait.add(Completer<void>().future);
      await openLocalDatabaseOnPhone(
        tester,
        backend,
        overrides: cutOffStart(backend, sends: sends),
      );
      await openBox(tester);
      await tester.enterText(boxWords, 'A fix is on its way.');
      await tester.pump();
      await tapInBox(tester, PostReplyButton.label);
      await tester.pump(keptAfter);

      await closeWindow(tester);
      await openLocalDatabaseOnPhone(
        tester,
        backend,
        overrides: cutOffStart(backend, sends: sends),
      );
      await openBox(tester);

      expect(
        tester.widget<EditableText>(boxWords).controller.text,
        'A fix is on its way.',
      );
    },
  );
}
