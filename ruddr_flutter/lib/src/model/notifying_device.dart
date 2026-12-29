/// What a device's system tells Ruddr of its own notifications there (A599):
/// the phone's push has it, and a computer's notifications where its system
/// says it plainly, as a Mac's and Windows' do.
abstract interface class NotifyingDevice {
  /// Whether the device shows what calls you now, as its settings have it. A
  /// device set to be quiet for a while still does. Null where the system
  /// hasn't asked you yet, or doesn't say.
  Future<bool?> notifies();

  /// Asks you again whether Ruddr may notify, where the system still asks;
  /// false, with nothing asked, where only its settings turn it on.
  Future<bool> askAgain();
}
