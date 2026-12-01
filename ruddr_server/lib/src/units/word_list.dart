/// [names] as a sentence lists them (S280, the units' own, lifted for the
/// team's settings too): `S80`, `S80 and S81`, `S80, S81 and S82`; empty
/// for none.
String wordList(List<String> names) => switch (names) {
  [] => '',
  [final only] => only,
  [...final rest, final last] => '${rest.join(', ')} and $last',
};
