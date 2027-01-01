import 'dart:convert';

/// Words said on GitHub as it draws them, in HTML (S1037; GitHubClient.drawn), for
/// where their pictures are: at addresses of its own hosts, each with the address
/// its words have beside it, where that's another.
///
/// It's GitHub's own writing, whatever the words brought: each attribute in double
/// quotes, and what they said between tags escaped. So its tags are read as they
/// stand, and no HTML of anybody else's ever is.
final class DrawnWords {
  /// [html], as GitHub gave it [at].
  DrawnWords(String html, {required DateTime at}) {
    var until = at.add(_atMost);
    for (final tag in _tag.allMatches(html)) {
      final attributes = {
        for (final attribute in _attribute.allMatches(tag[0]!))
          attribute[1]!: _unescaped(attribute[2]!),
      };
      final said = attributes['data-canonical-src'];
      // A `source` may name several, each for a density: the first.
      final (at, saidAt) = tag[1] == 'source'
          ? (_firstOf(attributes['srcset']), _firstOf(said))
          : (attributes['src'], said);
      final place = _uriOf(at);
      if (place == null) continue;
      if (_endOf(place) case final end? when end.isBefore(until)) until = end;
      _pictures.add((said: _uriOf(saidAt) ?? place, place: place));
    }
    this.until = until;
  }

  final _pictures = <({Uri said, Uri place})>[];

  /// Until when the addresses open their pictures: a picture put up there names
  /// the end of its own, some minutes on.
  late final DateTime until;

  /// How long they're taken to last at most, where none says so.
  static const _atMost = Duration(minutes: 5);

  /// How long before its end an address isn't asked any more.
  static const _before = Duration(seconds: 10);

  /// Where the picture is that the words have at [address]; null for one they
  /// don't hold. One put up on GitHub is told by its id, which GitHub's own
  /// address of it ends with.
  Uri? placeOf(String address) {
    final said = _uriOf(address);
    if (said == null) return null;
    final id = _putUpAs(said);
    for (final picture in _pictures) {
      if (picture.said == said) return picture.place;
      if (id != null && _idIn(picture.place) == id) return picture.place;
    }
    return null;
  }

  /// Whether what's at [address] never changes: it's a picture put up on GitHub.
  static bool lasts(String address) => switch (_uriOf(address)) {
    final said? =>
      _putUpAs(said) != null ||
          said.host == 'user-images.githubusercontent.com',
    null => false,
  };

  /// The id of the picture put up on GitHub that [said], an address of words',
  /// names; null for any other.
  static String? _putUpAs(Uri said) =>
      said.host == 'github.com' && _putUp.hasMatch(said.path) ||
          said.host == 'private-user-images.githubusercontent.com'
      ? _idIn(said)
      : null;

  /// Where GitHub's own pages have what's put up there, now and until 2024.
  static final _putUp = RegExp(
    r'^/(?:user-attachments/assets|[^/]+/[^/]+/assets/\d+)/[^/]+$',
  );

  static String? _idIn(Uri place) =>
      _id.firstMatch(place.pathSegments.lastOrNull ?? '')?[1]?.toLowerCase();

  /// When [place] opens its picture no more, by the token it carries, a little
  /// before it does; null for one that carries none.
  static DateTime? _endOf(Uri place) {
    final parts = place.queryParameters['jwt']?.split('.');
    if (parts == null || parts.length != 3) return null;
    try {
      final claims = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
      );
      return switch (claims) {
        {'exp': final int end} => DateTime.fromMillisecondsSinceEpoch(
          end * 1000,
          isUtc: true,
        ).subtract(_before),
        _ => null,
      };
    } on FormatException {
      return null;
    }
  }

  static Uri? _uriOf(String? address) => address == null || address.isEmpty
      ? null
      : Uri.tryParse(address.trim())?.normalizePath();

  static String? _firstOf(String? set) =>
      set?.trim().split(RegExp(r',?\s')).first;

  static String _unescaped(String said) => said
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&amp;', '&');

  static final _tag = RegExp(r'<(img|source)\s(?:[^>"]|"[^"]*")*>');
  static final _attribute = RegExp(r'([a-z-]+)="([^"]*)"');

  /// The id of what's put up on GitHub, which its address ends with, maybe with
  /// a number of GitHub's before it and its kind after.
  static final _id = RegExp(
    r'(?:^|-)([0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12})(?:\.\w+)?$',
    caseSensitive: false,
  );
}
