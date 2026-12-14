import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/phone_pairing.dart';

// Pair a phone's QR (phone.md, *On your own Wi-Fi*; A308): what it carries,
// written as its payload and read back through the one model a phone's
// scan reads it with (A309).

void main() {
  test(
    'Given a QR of 192.168.1.23 then 100.101.102.103, port 8744, the code KTF4QX, a key and the name "Studio PC · Ana", '
    'when its payload is read back, '
    'then it reads the same.',
    () {
      const qr = PairingQr(
        addresses: ['192.168.1.23', '100.101.102.103'],
        port: 8744,
        code: 'KTF4QX',
        key: '3f9ac21e7b04d5a8e61f2c93b8d047ae5c19f6b2a83d40e7c5b91f28d6a4e03b',
        name: 'Studio PC · Ana',
      );

      final read = PairingQr.read(qr.payload);

      expect(read, qr);
    },
  );

  test('Given a payload with an address, a port and a code, but no key, '
      'when it is read, '
      'then it reads as none.', () {
    final read = PairingQr.read(
      'ruddr://pair?a=192.168.1.23&p=8744&c=KTF4QX&n=Studio-PC',
    );

    expect(read, isNull);
  });

  test("Given another app's address in a QR, "
      'when it is read, '
      'then it reads as none.', () {
    final read = PairingQr.read('https://example.com/pair?a=192.168.1.23');

    expect(read, isNull);
  });
}
