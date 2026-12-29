import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart';
import 'package:ruddr_server/src/transcripts/entry.dart';
import 'package:ruddr_server/src/transcripts/launch_reads.dart'
    show VersionNamed;

/// [inner], counting each line it parses, by its text (S475).
final class CountedParses implements TranscriptAdapter {
  CountedParses(this.inner, [Map<String, int>? parses]) : parses = parses ?? {};

  final TranscriptAdapter inner;

  /// How many times each line was parsed, by its text: shared, when
  /// given, by each adapter that counts into it.
  final Map<String, int> parses;

  @override
  TranscriptEntry parse(String line) {
    parses[line] = (parses[line] ?? 0) + 1;
    return inner.parse(line);
  }

  @override
  List<String> get queueHints => inner.queueHints;

  @override
  bool mayTellAnswer(String line) => inner.mayTellAnswer(line);

  @override
  bool maySay(String line) => inner.maySay(line);

  @override
  String lineMarkOf(String itemId) => inner.lineMarkOf(itemId);

  @override
  VersionNamed? versionOf(String line) => inner.versionOf(line);

  @override
  List<ChatItem> settle(List<ChatItem> items) => inner.settle(items);
}
