import 'dart:convert';

import 'package:test/test.dart';

import '../../tool/live/shape.dart';
import '../../tool/sanitize_recording.dart' as sanitizer;

/// How a live run's recordings differ in shape from their kit's (S183;
/// tool/live/shape.dart): each recording against its kit's own, a kind of
/// line free to move only between a session's phases.
void main() {
  /// [lines] as a recording's bytes.
  List<int> recording(List<Map<String, Object?>> lines) =>
      utf8.encode([for (final line in lines) '${jsonEncode(line)}\n'].join());

  const turn = 'transcripts/turn.jsonl';
  const image = 'transcripts/image.jsonl';
  const pick = 'transcripts/pick-1.jsonl';
  const asked = {
    'type': 'user',
    'message': {'content': 'Reply with one word.'},
  };
  Map<String, Object?> ended(int durationMs) => {
    'type': 'system',
    'subtype': 'turn_duration',
    'durationMs': durationMs,
  };
  const titled = {'type': 'ai-title', 'aiTitle': 'A title'};

  test(
    'Given a kit whose first turn and image turn each end with their duration, and a live run\'s whose first turn\'s end has none, '
    'when their shapes are compared, '
    'then the first turn is named, as lacking the duration its kit\'s line 2 holds.',
    () {
      final compared = differences(
        {
          turn: recording([asked, ended(1)]),
          image: recording([asked, ended(2)]),
        },
        {
          turn: recording([
            asked,
            {'type': 'system', 'subtype': 'turn_duration'},
          ]),
          image: recording([asked, ended(2)]),
        },
      );

      expect(compared.differs, [
        '$turn: no subtype=turn_duration type=system line holds durationMs, '
            'as its kit\'s $turn:2 does',
      ]);
    },
  );

  test(
    'Given a kit whose title came at the start of its pick\'s first command, and a live run\'s whose title came at its image turn\'s end, '
    'when their shapes are compared, '
    'then nothing differs.',
    () {
      final compared = differences(
        {
          image: recording([asked, ended(1)]),
          pick: recording([titled, asked]),
        },
        {
          image: recording([asked, ended(1), titled]),
          pick: recording([asked]),
        },
      );

      expect(compared.differs, isEmpty);
    },
  );

  test(
    'Given a kit whose title came at the start of its pick\'s first command, and a live run\'s whose title came at its image turn\'s end with a field the kit\'s titles don\'t hold, '
    'when their shapes are compared, '
    'then that field is named, where the run holds it.',
    () {
      final compared = differences(
        {
          image: recording([asked, ended(1)]),
          pick: recording([titled, asked]),
        },
        {
          image: recording([
            asked,
            ended(1),
            {...titled, 'aiSubtitle': 'More'},
          ]),
          pick: recording([asked]),
        },
      );

      expect(compared.differs, [
        '$image:3: aiSubtitle: a field its kit\'s type=ai-title line '
            '$pick:1 doesn\'t hold',
      ]);
    },
  );

  test(
    'Given a kit whose request line, with its timestamp, came in its first turn, and a live run\'s whose request line came in its image turn without one, '
    'when their shapes are compared, '
    'then the image turn\'s line is named, as lacking the timestamp its kit\'s first turn\'s holds.',
    () {
      final compared = differences(
        {
          turn: recording([
            asked,
            {'type': 'api-request-shape', 'timestamp': '2030-01-01T00:00:00Z'},
          ]),
          image: recording([asked]),
        },
        {
          turn: recording([asked]),
          image: recording([
            asked,
            {'type': 'api-request-shape'},
          ]),
        },
      );

      expect(compared.differs, [
        '$image:2: no timestamp, as its kit\'s type=api-request-shape line '
            '$turn:2 holds',
      ]);
    },
  );

  test(
    'Given a kit whose title came at the start of its pick\'s first command, and a live run\'s whose title came in its first turn, two phases before, '
    'when their shapes are compared, '
    'then the title is named, as a kind of line its kit holds none of in the first turn or beside it.',
    () {
      final compared = differences(
        {
          turn: recording([asked, ended(1)]),
          image: recording([asked, ended(2)]),
          pick: recording([titled, asked]),
        },
        {
          turn: recording([asked, ended(1), titled]),
          image: recording([asked, ended(2)]),
          pick: recording([asked]),
        },
      );

      expect(compared.differs, [
        '$turn:3: type=ai-title: a kind of line its kit holds none of here or '
            'beside it',
        '$pick: no line of the kind its kit\'s $pick:1 is, type=ai-title',
      ]);
    },
  );

  test(
    'Given a kit whose first turn\'s statuses name their message, whose pick\'s first command\'s don\'t, and whose second command has none, '
    'and a live run\'s whose first command\'s last status came in its second command, unchanged, '
    'when their shapes are compared, '
    'then nothing differs.',
    () {
      const firstTurn = 'events/turn.jsonl';
      const first = 'events/pick-1.jsonl';
      const second = 'events/pick-2.jsonl';
      Map<String, Object?> status({String? msg}) => {
        'type': 'status',
        'data': {
          'status': {'app': 'claude', 'state': 'working', 'msg': ?msg},
        },
      };
      const labels = {
        'type': 'labels',
        'data': {
          'labels': {'ruddr.model': 'haiku'},
        },
      };

      final compared = differences(
        {
          firstTurn: recording([status(msg: 'Thinking'), status()]),
          first: recording([status(), status()]),
          second: recording([labels]),
        },
        {
          firstTurn: recording([status(msg: 'Thinking'), status()]),
          first: recording([status()]),
          second: recording([labels, status()]),
        },
      );

      expect(compared.differs, isEmpty);
    },
  );

  test(
    'Given a kit\'s Claude usage reading whose five hours\' utilization is a number, and a live run\'s where it is a string, '
    'when both are sanitized and their shapes compared, '
    'then the utilization is named, as a string where its kit\'s is a number.',
    () {
      List<int> usage(Object utilization) => utf8.encode(
        sanitizer.conversation(
          [
            jsonEncode({
              'in': jsonEncode({
                'type': 'control_request',
                'request_id': 'ruddr-2',
                'request': {'subtype': 'get_usage'},
              }),
            }),
            jsonEncode({
              'out': jsonEncode({
                'type': 'control_response',
                'response': {
                  'subtype': 'success',
                  'request_id': 'ruddr-2',
                  'response': {
                    'rate_limits_available': true,
                    'rate_limits': {
                      'five_hour': {
                        'utilization': utilization,
                        'resets_at': '2030-01-01T00:00:00Z',
                      },
                    },
                  },
                },
              }),
            }),
          ].join('\n'),
          const {},
        ),
      );
      const path = 'usage/logged_in.jsonl';

      final compared = differences(
        {path: usage(27)},
        {path: usage('27')},
      );

      expect(
        compared.differs,
        contains(
          '$path:2: out>response.response.rate_limits.five_hour.utilization: '
          'a string, where its kit\'s is a number',
        ),
      );
    },
  );
}
