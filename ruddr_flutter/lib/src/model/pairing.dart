/// Where this app stands with its server's pairing (S269; platform.md,
/// *Answering as you*): what you send in your voice is taken only with the
/// token it was given at pairing.
enum AppPairing {
  /// Not told yet, or its server is from before pairing, which takes what
  /// you send as it always did.
  unknown,

  /// Paired: what you send carries its token.
  paired,

  /// A desktop that waits for you to open its keyring, which asks for its
  /// password, before it knows whether it's paired (A542).
  locked,

  /// A phone waiting for the code its server pushes to it, which pairs it
  /// by itself.
  waiting,

  /// Another holds the claim this app would make, the open claim for a
  /// desktop, its push target for a phone: `ruddr pairing reset`, in your
  /// own terminal, clears it, and it pairs again.
  held,

  /// Another app holds the pairing of this desktop's own computer, its
  /// server's, as after Ruddr is put in again there: Pair this app pairs
  /// this one in its place, by one click (A537). So does a pairing that's free
  /// and was refused this app, as while the key of the account its server runs
  /// in can't be read (S956).
  heldHere,

  /// A phone that holds no token and keeps no PC, as a new one: it opens
  /// on Pair with your PC, which pairs it with its PC on the Wi-Fi
  /// (phone.md, *On your own Wi-Fi*; A315). A code its server pushes still
  /// pairs it.
  unpaired,

  /// A phone that pairs on the Wi-Fi, as it starts, while its keychain is
  /// read: it shows neither Home nor Pair with your PC until the read says
  /// whether it keeps a token (A315).
  reading,
}
