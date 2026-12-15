import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/wifi_firewall.dart';
import 'package:ruddr_flutter/src/shell/wifi_forward.dart';

// What the forwarding of your Wi-Fi keeps between the app's starts (A310):
// whether Pair a phone's Allow was clicked and what Windows' firewall last
// said, so the next start opens on them (the coordinator on A310, 2).

/// A file in a scratch folder of its own, gone with the test.
Future<File> scratchFile() async {
  final folder = await Directory.systemTemp.createTemp('wifi_kept_test');
  addTearDown(() => folder.delete(recursive: true));
  return File('${folder.path}/wifi.json');
}

void main() {
  test(
    "Given Allow clicked and Windows' rules read blocking the app on a Wi-Fi marked Public, kept in its file, "
    'when the next start reads the file, '
    "then it has Allow clicked and Windows' rules blocking the app on a Wi-Fi marked Public.",
    () async {
      final file = await scratchFile();
      await WifiKeptFile(file).write((
        allowed: true,
        last: (let: WifiLet.blocked, public: true),
        waiting: false,
      ));

      final kept = await WifiKeptFile(file).read();

      expect(kept, (allowed: true, last: (let: WifiLet.blocked, public: true)));
    },
  );

  test('Given its file holding words no version of the app writes, '
      'when the next start reads the file, '
      'then nothing is kept.', () async {
    final file = await scratchFile();
    await file.writeAsString('{"allowed": "yes"}');

    final kept = await WifiKeptFile(file).read();

    expect(kept, isNull);
  });
}
