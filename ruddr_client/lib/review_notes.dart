/// A review's note on the review itself (S206; review.md, Round 4: "Note
/// writes a note on the review itself, for what belongs to no line"): the
/// one path the server and the app give it, on the wire and in its page's
/// thread, in place of a note's file and lines. Apart from the client's
/// main library, as it holds no protocol.
library;

/// The path of a note on the review itself, as `pages.note` takes it and
/// its entry keeps it: one that names no lines, no commit and no element.
const reviewItselfPath = 'review';

/// The path of your review's summary's thread in a PR's review (S258;
/// review.md, Round 4: "Your review waits at its foot, its summary drafted
/// by the coordinator, until Post review"): Draft comment on your review
/// begins it, and its draft is the summary Post review sends. Like
/// [reviewItselfPath], it names no lines, commit or element.
const reviewSummaryPath = 'summary';
