import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/phone/phone_model.dart';

// What a phone calls itself to its PC (S574; phone.md, *On your own Wi-Fi*):
// an Android phone its model, through MainActivity's channel, and an iPhone
// iPhone.

void main() {
  late TestDefaultBinaryMessenger messenger;

  setUp(() {
    messenger =
        TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  });

  /// Has the runner answer the channel's `model` with [model], and nothing
  /// else, as MainActivity does, until the test ends.
  void runnerSays(String model) {
    messenger.setMockMethodCallHandler(
      phoneModelChannel,
      (call) async => call.method == 'model' ? model : null,
    );
    addTearDown(
      () => messenger.setMockMethodCallHandler(phoneModelChannel, null),
    );
  }

  test('Given an Android phone whose runner answers that it is a Pixel 9, '
      'when the app asks its model, '
      'then it is a Pixel 9.', () async {
    runnerSays('Pixel 9');

    final model = await phoneModel(TargetPlatform.android);

    expect(model, 'Pixel 9');
  });

  test('Given an Android phone whose runner has no channel for it, '
      'when the app asks its model, '
      "then it can't say.", () async {
    final model = await phoneModel(TargetPlatform.android);

    expect(model, isNull);
  });

  test('Given an iPhone, '
      'when the app asks its model, '
      'then it is an iPhone.', () async {
    final model = await phoneModel(TargetPlatform.iOS);

    expect(model, 'iPhone');
  });
}
