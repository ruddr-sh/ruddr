import 'dart:convert';

import 'package:dart_jsonwebtoken/dart_jsonwebtoken.dart';
import 'package:ruddr_pass/ruddr_pass.dart';

/// The pass [key] signs saying [account] holds [plan] from [issuedAt] to
/// [endsAt] on [machine], [plan] as the word it names, such as one the
/// cloud no longer sells, which [PassSigningKey.sign] can't name (S442;
/// mechanics only): its claims and header as that sign writes them, as
/// ruddr_pass's own tests sign one.
String passNaming(
  PassSigningKey key, {
  required String plan,
  required String account,
  required String machine,
  required DateTime issuedAt,
  required DateTime endsAt,
}) {
  final seed = key.password.substring(key.password.indexOf(':') + 1);
  return JWT(
    {
      'sub': account,
      'aud': machine,
      'plan': plan,
      'iat': issuedAt.millisecondsSinceEpoch ~/ 1000,
      'exp': endsAt.millisecondsSinceEpoch ~/ 1000,
    },
    header: {'kid': key.id},
  ).sign(
    EdDSAPrivateKey(base64Url.decode(base64Url.normalize(seed))),
    algorithm: JWTAlgorithm.EdDSA,
    noIssueAt: true,
  );
}
