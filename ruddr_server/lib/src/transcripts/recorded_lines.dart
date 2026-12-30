import '../generated/protocol.dart';

/// The lines of a chat that only the server's own records hold, all as they
/// stand at one moment, once [records]' are made (S1008): its decisions' and its
/// pages', which may take a while, whatever else the server does let in between.
/// Its [approvals]' are read before, so that they're held, and taken after, so
/// that one that went meanwhile is there; [others] are held, and wait for
/// nothing.
Future<List<ChatItem>> recordedAtOnce({
  required Future<List<ChatItem>> Function() approvals,
  required Future<List<ChatItem>> Function() records,
  required List<ChatItem> Function() others,
}) async {
  await approvals();
  final made = await records();
  final went = await approvals();
  return [...others(), ...made, ...went];
}
