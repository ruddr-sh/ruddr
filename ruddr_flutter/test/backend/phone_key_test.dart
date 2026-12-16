import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/phone_key.dart';

import '../support/keychains.dart';

// The phone's own key (anywhere.md, *How the two meet*; A331): an Ed25519
// key, its EndpointId the public key as the wire names one (S477), from
// the same 32 bytes iroh takes as its secret key (A332).

void main() {
  test(
    "Given RFC 8032's first test key, its 32 bytes 9d61b19d…1cae7f60, "
    'when the phone reads them as its key, '
    "then its EndpointId is that key's public key, d75a9801…f707511a, as base64url with no padding.",
    () async {
      final key = await phoneKeyOf(
        '9d61b19deffd5a60ba844af492ec2cc44449c5697b326919703bac031cae7f60',
      );

      expect(key.endpointId, '11qYAYKxCrfVS_7TyWQHOg7hcvPapiMlrwIaaPcHURo');
    },
  );

  test('Given what the keychain keeps of a key, 31 bytes, '
      'when the phone reads it, '
      'then it reads as no key.', () async {
    final read = await PhoneKey.read(
      'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA',
    );

    expect(read, isNull);
  });
}
