import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/network_marks.dart';

// How Windows marks the networks this PC is on, which the runner reads for
// the app (A444; windows/runner/network_marks.cpp).

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  /// Has the runner answer as [answers] does what the app asks of the
  /// networks.
  void runnerAnswers(Future<Object?> Function(MethodCall) answers) {
    const channel = MethodChannel('ruddr/networks');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          ..setMockMethodCallHandler(channel, answers);
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
  }

  test('Given Windows marking the networks of interfaces 12 and 9 Private, '
      'when the app reads the marks, '
      'then they are 12 and 9.', () async {
    runnerAnswers((call) async => call.method == 'private' ? [12, 9] : null);

    final private = await const WindowsNetworkMarks().private();

    expect(private, {12, 9});
  });

  test("Given Windows refusing to say how its networks are marked, "
      'when the app reads the marks, '
      "then they're unknown, not Public.", () async {
    runnerAnswers(
      (call) async =>
          throw PlatformException(code: 'windows', message: 'Access is denied'),
    );

    final private = await const WindowsNetworkMarks().private();

    expect(private, isNull);
  });
}
