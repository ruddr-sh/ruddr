import 'dart:convert';

// Words with pictures as GitHub draws them (S1037), in the shape a public issue's
// had on 30 December 2026: each picture in a link of its own, at an address of
// GitHub's hosts, and one of another site's with the address its words have.

/// The picture that the words have at [said], as GitHub draws it at [place]: one
/// put up there with GitHub's address alone, any other with its own beside it.
String drawnPicture(Uri place, {String? said}) {
  final at = _escaped('$place');
  final own = said == null ? '' : ' data-canonical-src="${_escaped(said)}"';
  return '<p dir="auto"><a target="_blank" rel="noopener noreferrer" '
      'href="$at"><img src="$at" alt="The tide > the pier"$own '
      'style="max-width: 100%;"></a></p>';
}

/// The picture at [light] with the one for the dark theme at [dark], whose
/// addresses in the words are [lightSaid] and [darkSaid], as GitHub draws it.
String drawnForBoth({
  required Uri light,
  required String lightSaid,
  required Uri dark,
  required String darkSaid,
}) =>
    '<themed-picture data-catalyst-inline="true"><picture>'
    '<source media="(prefers-color-scheme: dark)" '
    'srcset="${_escaped('$dark')}" '
    'data-canonical-src="${_escaped(darkSaid)}">'
    '<img alt="tide" src="${_escaped('$light')}" '
    'data-canonical-src="${_escaped(lightSaid)}"></picture></themed-picture>';

String _escaped(String address) =>
    address.replaceAll('&', '&amp;').replaceAll('"', '&quot;');

/// [place], a picture put up on GitHub, as GitHub names it in words it draws: with
/// a token of made-up claims that opens it until [until].
Uri signedUntil(Uri place, DateTime until) {
  String part(Object claims) =>
      base64Url.encode(utf8.encode(jsonEncode(claims))).replaceAll('=', '');
  final end = until.millisecondsSinceEpoch ~/ 1000;
  return place.replace(
    queryParameters: {
      'jwt':
          '${part({'typ': 'JWT'})}.${part({'exp': end, 'nbf': end - 300})}.bWFkZS11cA',
    },
  );
}

/// The path of [address] with its query, as a request for it names it.
String askedAs(Uri address) => '${address.path}?${address.query}';
