import 'package:ruddr_client/endpoint_id.dart';
import 'package:test/test.dart';

/// An EndpointId as the wire writes it (S477, A331), the one encoding the
/// server names its own with and a phone its own: an Ed25519 public key's
/// 32 bytes, as base64url with no padding.
void main() {
  test(
    "Given RFC 8032's first Ed25519 public key, d75a9801…f707511a, "
    'when its EndpointId is written, '
    'then it is its 32 bytes as base64url with no padding.',
    () {
      final publicKey = [
        for (var at = 0; at < 64; at += 2)
          int.parse(
            'd75a980182b10ab7d54bfed3c964073a0ee172f3daa62325af021a68f707511a'
                .substring(at, at + 2),
            radix: 16,
          ),
      ];

      expect(
        endpointIdOf(publicKey),
        '11qYAYKxCrfVS_7TyWQHOg7hcvPapiMlrwIaaPcHURo',
      );
    },
  );

  test(
    'Given a 32-byte public key encoded as unpadded base64url, '
    'when the words are checked, '
    'then they name an EndpointId.',
    () {
      expect(isEndpointId('11qYAYKxCrfVS_7TyWQHOg7hcvPapiMlrwIaaPcHURo'), true);
    },
  );

  test(
    'Given a 32-byte public key encoded as padded base64url, '
    'when the words are checked, '
    'then they name none.',
    () {
      expect(
        isEndpointId('11qYAYKxCrfVS_7TyWQHOg7hcvPapiMlrwIaaPcHURo='),
        false,
      );
    },
  );

  test(
    'Given a 31-byte value encoded as unpadded base64url, '
    'when the words are checked, '
    'then they name none.',
    () {
      expect(isEndpointId('11qYAYKxCrfVS_7TyWQHOg7hcvPapiMlrwIaaPcHUQ'), false);
    },
  );

  test(
    'Given words that are no base64url, "not an id!", '
    'when the words are checked, '
    'then they name none.',
    () {
      expect(isEndpointId('not an id!'), false);
    },
  );
}
