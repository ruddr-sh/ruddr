import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/reach.dart';
import 'package:ruddr_flutter/src/backend/reconnecting.dart' show backoff;
import 'package:ruddr_flutter/src/backend/server_backend.dart';

import '../support/app.dart';
import '../support/fake_api.dart';
import '../support/phone.dart';

// The phone on a network that takes all and answers nothing (A597;
// loading.md, *Out of reach*): Home's foot says so while Ruddr is in front,
// and Ruddr put away asks nothing of it.

void main() {
  group(
    "Given Ruddr open on the phone, its PC's server answering nothing,",
    () {
      late FakeApi api;

      setUp(() => api = FakeApi()..isThere = false);

      testWidgets("when 10 s pass, "
          "then Home's foot says it can't reach your server.", (tester) async {
        setWindowSize(tester, phoneDrawing);
        await pumpApp(tester, backend: ServerBackend(api));

        await tester.pump(Reach.askAfter);
        await tester.pump(Reach.lostAfter - Reach.askAfter);
        await deliver(tester);
        final said = find
            .textContaining("Can't reach your server")
            .evaluate()
            .length;
        // Its streams, ended by the silence, have opened again as it closes.
        await tester.pump(backoff(0));

        expect(said, 1);
      });

      testWidgets('when it is put away and 2 min pass, '
          'then it asked nothing of its server.', (tester) async {
        setWindowSize(tester, phoneDrawing);
        await pumpApp(tester, backend: ServerBackend(api));

        _goes(tester, [
          AppLifecycleState.inactive,
          AppLifecycleState.hidden,
          AppLifecycleState.paused,
        ]);
        await tester.pump(const Duration(minutes: 2));
        final asked = api.asked;
        _goes(tester, [
          AppLifecycleState.hidden,
          AppLifecycleState.inactive,
          AppLifecycleState.resumed,
        ]);
        await tester.pump();

        expect(asked, 0);
      });
    },
  );
}

/// The phone takes Ruddr through [states], in turn.
void _goes(WidgetTester tester, List<AppLifecycleState> states) =>
    states.forEach(tester.binding.handleAppLifecycleStateChanged);
