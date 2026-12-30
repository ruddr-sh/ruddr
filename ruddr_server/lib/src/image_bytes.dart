// What a picture's first bytes say it is, the same wherever the server asks.

/// The bytes every PNG starts with.
const pngSignature = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];

/// The name of a PNG's header, its first part: `IHDR`.
const pngHeader = [0x49, 0x48, 0x44, 0x52];

/// Whether [bytes], a file's first, are a PNG's.
bool isPng(List<int> bytes) => holdsAt(bytes, pngSignature);

/// Whether [bytes] hold [these] from [at] on.
bool holdsAt(List<int> bytes, List<int> these, [int at = 0]) {
  if (bytes.length < at + these.length) return false;
  for (var i = 0; i < these.length; i++) {
    if (bytes[at + i] != these[i]) return false;
  }
  return true;
}
