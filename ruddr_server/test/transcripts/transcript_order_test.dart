import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/transcript_order.dart';
import 'package:ruddr_server/src/transcripts/transcript_place.dart';
import 'package:test/test.dart';

// The order of the lines of one chat's transcripts (S674; S648): each stands
// in its stretch of its transcript, whatever it's dated, and by its date only
// where nothing tells its stretch.

const claude = '/transcripts/claude.jsonl';
const codex = '/transcripts/codex.jsonl';

/// 15:[minute] on the day these chats ran.
DateTime at(int minute) => DateTime.utc(2026, 12, 23, 15, minute);

/// A chat's transcript at [path], the [id]th it had, last labelled by a
/// [source] at [labelled], in [parts], none for one shown whole.
ChatTranscript transcript(
  int id,
  String path, {
  required String source,
  required DateTime labelled,
  List<TranscriptPart>? parts,
}) => ChatTranscript(
  id: id,
  chatId: 1,
  sessionId: 's-$id',
  path: path,
  source: source,
  at: labelled,
  parts: parts,
);

/// The line that starts at [offset] of the transcript at [path], dated
/// [dated].
PlacedLine line(String path, int offset, {required DateTime dated}) =>
    (place: TranscriptPlace(path, offset), at: dated);

/// [stretches] as each one's transcript and the offsets it runs between.
List<(String, int, int?)> spanned(List<TranscriptStretch> stretches) => [
  for (final (:row, part: _, :from, :to, at: _) in stretches)
    (row.path, from, to),
];

void main() {
  group(
    'Given a chat on Claude from 15:01, on Codex from 15:10, and back on Claude\'s session from 15:20, which went on from its byte 100,',
    () {
      late TranscriptOrder order;

      setUpAll(() {
        order = TranscriptOrder([
          transcript(
            1,
            claude,
            source: 'resume',
            labelled: at(20),
            parts: [
              TranscriptPart(from: 0, at: at(1)),
              TranscriptPart(from: 100, at: at(20)),
            ],
          ),
          transcript(2, codex, source: 'startup', labelled: at(10)),
        ], current: claude);
      });

      test(
        'when Codex\'s line of 15:11 is held against Claude\'s of 15:02, at byte 50, '
        'then Codex\'s comes after.',
        () {
          final after = order.comesAfter(
            line(codex, 10, dated: at(11)),
            line(claude, 50, dated: at(2)),
          );

          expect(after, isTrue);
        },
      );

      test(
        'when Codex\'s line of 15:11 is held against one Claude wrote at byte 120, dated 15:05 by a clock that stepped back, '
        'then Claude\'s comes after.',
        () {
          final after = order.comesAfter(
            line(codex, 10, dated: at(11)),
            line(claude, 120, dated: at(5)),
          );

          expect(after, isFalse);
        },
      );

      test(
        'when what can follow Claude\'s line at byte 50 is asked, '
        'then it is each stretch from that line\'s on, in the order they came.',
        () {
          final since = order.since(const TranscriptPlace(claude, 50));

          expect(spanned(since), [
            (claude, 0, 100),
            (codex, 0, null),
            (claude, 100, null),
          ]);
        },
      );

      test(
        'when what can follow a message typed as Claude came back, none of its lines read since, is asked, '
        'then it is what Claude writes from byte 100 alone.',
        () {
          final since = order.since(const TranscriptPlace.readTo(claude, 100));

          expect(spanned(since), [(claude, 100, null)]);
        },
      );
    },
  );

  group(
    'Given a chat on Claude, on Codex, back on Claude\'s session from its byte 100, and on Codex\'s again from its byte 80, whose label isn\'t kept yet,',
    () {
      late TranscriptOrder order;

      setUpAll(() {
        order = TranscriptOrder([
          transcript(
            1,
            claude,
            source: 'resume',
            labelled: at(20),
            parts: [
              TranscriptPart(from: 0, at: at(1)),
              TranscriptPart(from: 100, at: at(20)),
            ],
          ),
          transcript(
            2,
            codex,
            source: 'startup',
            labelled: at(10),
            parts: [
              TranscriptPart(from: 0, at: at(10)),
              TranscriptPart(from: 80, at: at(30)),
            ],
          ),
        ], current: codex);
      });

      test(
        'when Claude\'s line at byte 120 is held against Codex\'s at byte 40, '
        'then Claude\'s comes after.',
        () {
          final after = order.comesAfter(
            line(claude, 120, dated: at(21)),
            line(codex, 40, dated: at(11)),
          );

          expect(after, isTrue);
        },
      );

      test(
        'when Claude\'s line at byte 120 is held against Codex\'s at byte 90, '
        'then Codex\'s comes after.',
        () {
          final after = order.comesAfter(
            line(claude, 120, dated: at(21)),
            line(codex, 90, dated: at(31)),
          );

          expect(after, isFalse);
        },
      );
    },
  );

  group(
    'Given a chat whose first session was left for another at 15:10 and taken up again at 15:20 by `/resume`, no part kept of it,',
    () {
      late TranscriptOrder order;

      setUpAll(() {
        order = TranscriptOrder([
          transcript(1, claude, source: 'resume', labelled: at(20)),
          transcript(2, codex, source: 'clear', labelled: at(10)),
        ], current: claude);
      });

      test(
        'when its first session\'s line of 15:02 is held against the other\'s of 15:11, '
        'then the other\'s comes after.',
        () {
          final after = order.comesAfter(
            line(claude, 50, dated: at(2)),
            line(codex, 10, dated: at(11)),
          );

          expect(after, isFalse);
        },
      );

      test(
        'when its first session\'s line of 15:21 is held against the other\'s of 15:11, '
        'then the first session\'s comes after.',
        () {
          final after = order.comesAfter(
            line(claude, 120, dated: at(21)),
            line(codex, 10, dated: at(11)),
          );

          expect(after, isTrue);
        },
      );
    },
  );

  group(
    'Given a chat whose session, taken up again at 15:20, was left by a `/clear` for another its clock, stepped back, dates 15:05,',
    () {
      late TranscriptOrder order;

      setUpAll(() {
        order = TranscriptOrder([
          transcript(1, claude, source: 'resume', labelled: at(20)),
          transcript(2, codex, source: 'clear', labelled: at(5)),
        ], current: codex);
      });

      test(
        'when the other\'s first line, dated 15:06, is held against the last of the one left, dated 15:21, '
        'then the other\'s comes after.',
        () {
          final after = order.comesAfter(
            line(codex, 10, dated: at(6)),
            line(claude, 120, dated: at(21)),
          );

          expect(after, isTrue);
        },
      );

      test(
        'when what can follow the last line of the one left is asked, '
        'then it is that one\'s from there on, then the other\'s.',
        () {
          final since = order.since(const TranscriptPlace(claude, 120));

          expect(spanned(since), [(claude, 0, null), (codex, 0, null)]);
        },
      );
    },
  );
}
