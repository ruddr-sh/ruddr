import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/goes_on_closed.dart';

// What a device keeps of the notification that says, the first time you close
// Ruddr's window, that it still calls you (A546): in closed.json, through each
// start of Ruddr.

void main() {
  late Directory folder;

  setUp(() async {
    folder = await Directory.systemTemp.createTemp('ruddr-closed');
    addTearDown(() => folder.delete(recursive: true));
  });

  test('Given a device where Ruddr was never closed, '
      'when it looks whether it has said so, '
      "then it hasn't.", () async {
    final told = await ClosedToldFile(
      File('${folder.path}/closed.json'),
    ).read();

    expect(told, isFalse);
  });

  test('Given a device where Ruddr has said so, '
      'when its next start looks whether it has, '
      'then it has.', () async {
    await ClosedToldFile(File('${folder.path}/closed.json')).write();

    final told = await ClosedToldFile(
      File('${folder.path}/closed.json'),
    ).read();

    expect(told, isTrue);
  });

  test('Given a closed.json that was cut short, '
      'when Ruddr looks whether it has said so, '
      "then it hasn't.", () async {
    final file = File('${folder.path}/closed.json');
    await file.writeAsString('{"told": tr');

    final told = await ClosedToldFile(file).read();

    expect(told, isFalse);
  });
}
