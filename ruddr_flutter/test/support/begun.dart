import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/kept_sends.dart';
import 'package:ruddr_flutter/src/shell/write_count.dart';

import 'cut_off.dart' show SendsOnDevice;

// What you've begun writing, over a quit and on another device (A533;
// chat.md, *Your draft follows you*).

/// One of your devices: what its Ruddr keeps on it of what the server
/// doesn't have, which stays there over a quit.
class Device {
  /// Its file of what waits for the server.
  final file = SendsOnDevice();

  /// Whether it keeps anything.
  bool get keeps => file.holds != null;

  /// What starts Ruddr on it, with what it keeps now.
  List<Override> get start => [
    keptSendsFileProvider.overrideWithValue(file),
    keptSendsAtStartProvider.overrideWithValue(switch (file.holds) {
      final holds? => KeptSendsFile.decode(holds),
      null => KeptSends.none,
    }),
    writeCountProvider.overrideWithValue(file.startsCounting()),
  ];
}

/// Types [words] in [field], and quits no later than the frame that draws
/// them: no pause after what you type passes.
Future<void> type(WidgetTester tester, Finder field, String words) async {
  await tester.enterText(field, words);
  await tester.pump();
}

/// Android puts Ruddr away, then ends it, as it makes room for another app.
Future<void> androidEndsRuddr(WidgetTester tester) async {
  for (final state in [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
  ]) {
    tester.binding.handleAppLifecycleStateChanged(state);
    await tester.pump();
  }
  // The next start's, in the same test, comes to the front.
  for (final state in [
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ]) {
    tester.binding.handleAppLifecycleStateChanged(state);
  }
  await tester.pumpWidget(const SizedBox());
  await tester.pump();
}

/// What [field] holds, as you read it: its words, with each chip's.
String heldIn(WidgetTester tester, Finder field) =>
    tester.widget<EditableText>(field).controller.text;
