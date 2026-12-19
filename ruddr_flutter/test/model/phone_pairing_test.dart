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

  test(
    "Given a QR of 192.168.1.23, port 8744, the code KTF4QX, a key, the name Studio-PC and its server's EndpointId 11qYAYKx…, "
    'when its payload is read back, '
    'then it reads the same, the EndpointId with it.',
    () {
      const qr = PairingQr(
        addresses: ['192.168.1.23'],
        port: 8744,
        code: 'KTF4QX',
        key: '3f9ac21e7b04d5a8e61f2c93b8d047ae5c19f6b2a83d40e7c5b91f28d6a4e03b',
        name: 'Studio-PC',
        endpointId: '11qYAYKxCrfVS_7TyWQHOg7hcvPapiMlrwIaaPcHURo',
      );

      final read = PairingQr.read(qr.payload);

      expect(read, qr);
    },
  );

  test(
    "Given Pair a phone's code KTF4QX, on port 8744, with the listener's key and the server's EndpointId 11qYAYKx…, "
    'when its QR is made for 192.168.1.23 and Studio-PC, '
    'then the QR carries both keys (A331).',
    () {
      final offer = PairingOffer(
        code: 'KTF4QX',
        endsAt: DateTime.utc(2026, 12, 15, 10, 5),
        port: 8744,
        key: '3f9ac21e7b04d5a8e61f2c93b8d047ae5c19f6b2a83d40e7c5b91f28d6a4e03b',
        endpointId: '11qYAYKxCrfVS_7TyWQHOg7hcvPapiMlrwIaaPcHURo',
      );

      final qr = PairingQr.of(
        offer,
        addresses: const ['192.168.1.23'],
        name: 'Studio-PC',
      );

      expect(
        (qr.key, qr.endpointId),
        (
          '3f9ac21e7b04d5a8e61f2c93b8d047ae5c19f6b2a83d40e7c5b91f28d6a4e03b',
          '11qYAYKxCrfVS_7TyWQHOg7hcvPapiMlrwIaaPcHURo',
        ),
      );
    },
  );

  test(
    'Given a payload with an address, a port, a code and a key, and an EndpointId of 31 bytes, '
    'when it is read, '
    'then it reads as none.',
    () {
      final read = PairingQr.read(
        'ruddr://pair?a=192.168.1.23&p=8744&c=KTF4QX'
        '&k=3f9ac21e7b04d5a8e61f2c93b8d047ae5c19f6b2a83d40e7c5b91f28d6a4e03b'
        '&n=Studio-PC&e=AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA',
      );

      expect(read, isNull);
    },
  );

  test(
    "Given a QR of 192.168.1.23, port 8744, the code KTF4QX, a key, the name Studio-PC, its server's EndpointId 11qYAYKx… and the pairing ticket 8tWqf3vZ…, "
    'when its payload is read back, '
    'then it reads the same, the ticket with it (A332).',
    () {
      const qr = PairingQr(
        addresses: ['192.168.1.23'],
        port: 8744,
        code: 'KTF4QX',
        key: '3f9ac21e7b04d5a8e61f2c93b8d047ae5c19f6b2a83d40e7c5b91f28d6a4e03b',
        name: 'Studio-PC',
        endpointId: '11qYAYKxCrfVS_7TyWQHOg7hcvPapiMlrwIaaPcHURo',
        ticket: '8tWqf3vZ0kQx1RmE7yH2Lg',
      );

      final read = PairingQr.read(qr.payload);

      expect(read?.ticket, '8tWqf3vZ0kQx1RmE7yH2Lg');
    },
  );

  test(
    "Given Pair a phone's code KTF4QX, on port 8744, with the listener's key, the server's EndpointId 11qYAYKx… and the pairing ticket 8tWqf3vZ… ruddr.sh took, "
    'when its QR is made for 192.168.1.23 and Studio-PC, '
    'then the QR carries the ticket beside both keys (A332).',
    () {
      final offer = PairingOffer(
        code: 'KTF4QX',
        endsAt: DateTime.utc(2026, 12, 15, 10, 5),
        port: 8744,
        key: '3f9ac21e7b04d5a8e61f2c93b8d047ae5c19f6b2a83d40e7c5b91f28d6a4e03b',
        endpointId: '11qYAYKxCrfVS_7TyWQHOg7hcvPapiMlrwIaaPcHURo',
        ticket: '8tWqf3vZ0kQx1RmE7yH2Lg',
      );

      final qr = PairingQr.of(
        offer,
        addresses: const ['192.168.1.23'],
        name: 'Studio-PC',
      );

      expect(
        Uri.parse(qr.payload).queryParameters['t'],
        '8tWqf3vZ0kQx1RmE7yH2Lg',
      );
    },
  );

  test(
    'Given a payload with an address, a port, a code, a key and a ticket of 15 bytes, '
    'when it is read, '
    'then it reads as none.',
    () {
      final read = PairingQr.read(
        'ruddr://pair?a=192.168.1.23&p=8744&c=KTF4QX'
        '&k=3f9ac21e7b04d5a8e61f2c93b8d047ae5c19f6b2a83d40e7c5b91f28d6a4e03b'
        '&n=Studio-PC&t=8tWqf3vZ0kQx1RmE7yH2',
      );

      expect(read, isNull);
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
