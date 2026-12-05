import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;

import '../support/motion.dart';
import '../support/pages.dart';
import '../support/tabs.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart';
import 'threads_test.dart' show filterTab;

// A panel's tabs are the rail's at the phone's size (look.md, *Tabs*; the
// coordinator's answer to A222: "one picker, at its device's size").

void main() {
  testWidgets('Given Design pages on the phone, '
      'when its Threads show, '
      "then their filter's Open stands as the rail's tabs do on the phone.", (
    tester,
  ) async {
    await startThreadedPhone(tester, Threaded.backend());

    await goThrough(tester, PanelKind.threads);
    await settle(tester);

    expect(
      tabLookOf(tester, filterTab('Open')),
      railTabLookOn(tester, filterTab('Open')),
    );
  });
}
