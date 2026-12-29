import '../generated/protocol.dart';
import '../transcripts/adapter.dart' show isAskNote;

extension HeldAsks on HeldMessage {
  /// Whether it's an ask you sent with no words of your own (S900;
  /// [isAskNote]). It shows nowhere as it waits, and goes in as Ruddr's own
  /// does, but one that can't is yours to hear of.
  bool get asksAlone => caller == null && !pulledBack && isAskNote(text);
}
