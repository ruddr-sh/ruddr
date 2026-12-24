/// Where a line stands in a chat's transcripts (S674): the transcript that
/// holds it, by its path, and the offset it starts at there. A line's order
/// is its place, never the time it's dated: an agent dates some of its lines
/// before the one above them, and a computer's clock may step back between
/// two of them.
///
/// What Ruddr does stands among them too: at the last byte read by then
/// ([readTo]), after every line read and before every line read later.
final class TranscriptPlace {
  const TranscriptPlace(this.path, this.offset);

  /// The place of what's done once the lines before [end] were read, the
  /// start of the next: the last byte of those read.
  const TranscriptPlace.readTo(this.path, int end) : offset = end - 1;

  /// Before every line of every transcript: what was done before any was
  /// read.
  static const start = TranscriptPlace('', -1);

  final String path;
  final int offset;

  /// Whether it comes after [other] in the one transcript both are in;
  /// null in two, whose order their chat tells.
  bool? isAfter(TranscriptPlace other) =>
      path == other.path ? offset > other.offset : null;

  /// As a row keeps it, `<offset>:<path>`.
  @override
  String toString() => '$offset:$path';

  /// The place [kept] says ([toString]); null for none, or for a text this
  /// server didn't write.
  static TranscriptPlace? parse(String? kept) {
    final colon = kept?.indexOf(':') ?? -1;
    if (kept == null || colon < 1) return null;
    final offset = int.tryParse(kept.substring(0, colon));
    return offset == null
        ? null
        : TranscriptPlace(kept.substring(colon + 1), offset);
  }

  @override
  bool operator ==(Object other) =>
      other is TranscriptPlace && other.path == path && other.offset == offset;

  @override
  int get hashCode => Object.hash(path, offset);
}
