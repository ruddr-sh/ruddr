import 'package:ruddr_server/src/transcripts/transcript_mirror.dart';

/// What a mirror reads of a session's files, given whole as lists of lines, as
/// the server reads each line on in its turn (mechanics only).
extension MirrorLists on TranscriptMirror {
  /// When each message of [transcript] went in, in order.
  List<DateTime> sentIn(Iterable<String> transcript) =>
      _toldBy(transcript).sent;

  /// What the turns of [transcript] ran on last; null where it tells none.
  MirrorRunsOn? runsOnIn(Iterable<String> transcript) =>
      _toldBy(transcript).runsOn;

  MirrorTold _toldBy(Iterable<String> transcript) {
    final told = MirrorTold(this);
    transcript.forEach(told.take);
    return told;
  }

  /// The lines [session]'s rest lines, those so far [written], gain from
  /// [rest].
  List<String> linesFor(
    String session, {
    required List<String> written,
    required MirrorRest rest,
  }) {
    final told = rests();
    written.forEach(told.take);
    return told.linesFor(session, rest);
  }
}
