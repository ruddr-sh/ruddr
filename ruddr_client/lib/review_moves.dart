/// A unit's review moved to another reviewer (S395), as its `moved` step
/// says it: the one way the server writes that step's text and the server
/// and the app read it, as `its review from server-reviewer to
/// server-reviewer-2`. Apart from the client's main library, as it holds no
/// protocol.
library;

const _from = 'its review from ';
const _to = ' to ';

/// The text of a review's move from reviewer [from] to reviewer [to].
String reviewMoveText(String from, String to) => '$_from$from$_to$to';

/// The reviewers a `moved` step's [text] moved a review from and to; null
/// for the text of another move, as a unit's to another member, or none.
({String from, String to})? reviewMoveIn(String? text) {
  if (text == null || !text.startsWith(_from)) return null;
  final names = text.substring(_from.length).split(_to);
  if (names.length != 2 || names.any((name) => name.isEmpty)) return null;
  return (from: names[0], to: names[1]);
}
