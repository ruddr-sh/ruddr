/// A review's note on the review itself (S206; review.md, Round 4: "Note
/// writes a note on the review itself, for what belongs to no line"): the
/// one path the server and the app give it, on the wire and in its page's
/// thread, in place of a note's file and lines. Apart from the client's
/// main library, as it holds no protocol.
library;

/// The path of a note on the review itself, as `pages.note` takes it and
/// its entry keeps it: one that names no lines, no commit and no element.
const reviewItselfPath = 'review';
