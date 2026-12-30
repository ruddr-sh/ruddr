import 'package:flutter/foundation.dart' show visibleForTesting;

/// What a letter typed in a page goes through beside its own row, which a page's length
/// or its notes make longer: small, so that you don't feel it, for as long as it's
/// gone through no more times than its test allows (docs.md, *You type into the
/// page*, 29; A790).
enum PageWork {
  /// A row whose words are read for what's on the page, as a note.
  rows,

  /// A line of the file, as your changes are put in it.
  lines,

  /// A row of the page, as its Find goes through what it found in each.
  found,
}

/// Told how many of each are gone through, while a test counts them.
@visibleForTesting
void Function(PageWork what, int count)? onPageWork;

/// Tells it of [count] of [what]: asked inside an assert alone, so that no build you
/// use does.
bool worksThrough(PageWork what, int count) {
  onPageWork?.call(what, count);
  return true;
}
