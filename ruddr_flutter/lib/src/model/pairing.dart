/// Where this app stands with its server's pairing (S269; platform.md,
/// *Answering as you*): what you send in your voice is taken only with the
/// token it was given at pairing.
enum AppPairing {
  /// Not told yet, or its server is from before pairing, which takes what
  /// you send as it always did.
  unknown,

  /// Paired: what you send carries its token.
  paired,

  /// A phone waiting for the code its server pushes to it, which pairs it
  /// by itself.
  waiting,

  /// Another holds the claim this app would make, the open claim for a
  /// desktop, its push target for a phone: `ruddr pairing reset`, in your
  /// own terminal, clears it, and it pairs again.
  held,
}
