import 'package:flutter/foundation.dart';

/// Whether Ruddr asks you for a star on GitHub, as the server tells it
/// (stars.md; S642): the GitHub login this machine's `gh` has, none for
/// null; whether its card may show, which the server says once it's your
/// second day, ten messages or answers of yours went, the card was never
/// closed and that login hasn't starred Ruddr; and whether it has.
@immutable
final class StarAsk {
  const StarAsk({this.login, this.asks = false, this.starred = false});

  final String? login;
  final bool asks;
  final bool starred;

  StarAsk copyWith({bool? asks, bool? starred}) => StarAsk(
    login: login,
    asks: asks ?? this.asks,
    starred: starred ?? this.starred,
  );

  @override
  bool operator ==(Object other) =>
      other is StarAsk &&
      other.login == login &&
      other.asks == asks &&
      other.starred == starred;

  @override
  int get hashCode => Object.hash(login, asks, starred);

  @override
  String toString() => 'StarAsk(login: $login, asks: $asks, starred: $starred)';
}

/// What came of a star the server was asked for (S642's `star()`).
enum StarOutcome {
  /// GitHub took it, as the login the server named.
  starred,

  /// No login on this machine, so the server couldn't give it.
  noLogin,

  /// GitHub refused it.
  refused,
}
