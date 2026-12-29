/// What you write for GitHub joins the words of yours that wait there for Post
/// (A620; github.md, *An issue, opened*): [waiting], then [words] under them, a
/// blank line between, as one. The server, which holds what waits, and the app,
/// whose pencil puts that over what its box holds, join them by this alone.
///
/// [words] that end [waiting] so already add nothing: they're the same comment
/// sent again, as after an answer that was lost.
String joinedWords(String waiting, String words) =>
    waiting == words || waiting.endsWith('$_between$words')
    ? waiting
    : '$waiting$_between$words';

const _between = '\n\n';

/// What a box keeps beside its words, in its draft's `extra`, while they're the
/// pencil's edit of what waits for Post: which one that is. Sent, they take its
/// place, and join nothing.
const editsBeside = 'edits';

/// What a comment for GitHub that holds a picture is refused with, which stays
/// in its box (S516): GitHub takes no pictures from Ruddr.
const wordsAloneOnGitHub =
    'GitHub takes no pictures from here. Remove the picture, then post.';
