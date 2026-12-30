import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/said_aloud.dart' show announced;
import '../support/semantics.dart';

// What a phone's reader says aloud as it changes (A775): its own engine says a live
// region, so nothing is announced beside it. The desktop's: test/shell/said_aloud_test.

/// Retry fix's chat open on the phone, its agent asking nothing yet; and what serves
/// it.
Future<FakeBackend> _openRetryFix(WidgetTester tester) async {
  setPhoneDrawingSize(tester);
  final before = ChatState.retryFix.copyWith(approvals: const []);
  final backend = FakeBackend(
    chats: [before],
    threads: {before.id: FailedState.thread},
  );
  await pumpApp(tester, backend: backend);
  await showChat(tester, before.id);
  return backend;
}

/// The names of the live regions a screen reader reaches.
List<String> _live() => [
  for (final node in screenReaderNodes())
    if (node.flagsCollection.isLiveRegion) node.label,
];

void main() {
  readsSemantics();

  testWidgets('Given Retry fix open on an Android phone, '
      'when its agent asks for permission, '
      'then Allow? is a live region, and is not announced too.', (
    tester,
  ) async {
    final backend = await _openRetryFix(tester);

    await changeChat(
      tester,
      backend,
      ChatState.retryFix.id,
      (_) => FailedState.asking,
    );
    await settle(tester);

    expect(_live(), ['Allow?']);
    expect(announced(tester), isEmpty);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('Given Retry fix open on an iPhone, '
      'when its agent asks for permission, '
      'then Allow? is a live region, and is not announced too.', (
    tester,
  ) async {
    final backend = await _openRetryFix(tester);

    await changeChat(
      tester,
      backend,
      ChatState.retryFix.id,
      (_) => FailedState.asking,
    );
    await settle(tester);

    expect(_live(), ['Allow?']);
    expect(announced(tester), isEmpty);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
}
