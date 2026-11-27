import 'dart:convert';

import 'package:test/test.dart';

import 'package:ruddr_server/src/agents/outside_sessions.dart';

import '../../tool/contract_live.dart' show hidesOf;
import '../../tool/sanitize_recording.dart' as sanitizer;

/// What the recordings' sanitizer keeps of a live run's recording (S179,
/// S183; tool/sanitize_recording.dart): what's of the owner's hidden
/// wherever it falls, and what a reader would read of its shape.
void main() {
  /// A terminal recording whose output came in [chunks].
  String terminalOf(List<String> chunks) => [
    for (final chunk in chunks)
      jsonEncode({'out': base64.encode(utf8.encode(chunk))}),
  ].join('\n');

  /// The output of [recording], a terminal's, chunk by chunk.
  List<String> outputOf(String recording) => [
    for (final line in const LineSplitter().convert(recording))
      utf8.decode(base64.decode((jsonDecode(line) as Map)['out'] as String)),
  ];

  /// Claude's usage reading, whose five hours' window is [window].
  String claudeUsage(Map<String, Object?> window) => [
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
            'rate_limits': {'five_hour': window},
          },
        },
      }),
    }),
  ].join('\n');

  /// The five hours' window [recording], Claude's usage reading, holds.
  Object? fiveHoursIn(String recording) {
    final said =
        jsonDecode(
              (jsonDecode(const LineSplitter().convert(recording).last)
                      as Map)['out']
                  as String,
            )
            as Map;
    return (((said['response'] as Map)['response'] as Map)['rate_limits']
        as Map)['five_hour'];
  }

  group(
    'Given a terminal recording whose output splits an organisation\'s name, Madeup Org, across two chunks, "Account: Made" and "up Org",',
    () {
      late String recording;

      setUpAll(() {
        recording = terminalOf(['Account: Made', 'up Org']);
      });

      group('when it is sanitized with that name hidden,', () {
        late List<String> output;

        setUpAll(() {
          output = outputOf(
            sanitizer.terminal(recording, {'Madeup Org': 'Someone Co'}),
          );
        });

        test('then its output holds the name\'s stand-in, never the name.', () {
          expect(output.join(), 'Account: Someone Co');
        });

        test('then each chunk keeps its length.', () {
          expect(
            [for (final chunk in output) chunk.length],
            ['Account: Made'.length, 'up Org'.length],
          );
        });
      });
    },
  );

  test(
    'Given a home, /home/madeup, '
    'when a live run\'s hides are read for it, '
    'then the name Claude gives a project folder in it, -home-madeup, stands as the stand-in home\'s, -home-someone.',
    () {
      final hides = hidesOf('/home/madeup', '/nonexistent', const {});

      expect(
        hides[OutsideSessions.claudeProjectOf('/home/madeup')],
        OutsideSessions.claudeProjectOf('/home/someone'),
      );
    },
  );

  test(
    'Given Claude\'s usage reading whose five hours\' utilization is a string, '
    'when it is sanitized, '
    'then its made-up utilization is a string too, and its reset a string.',
    () {
      final window = fiveHoursIn(
        sanitizer.conversation(
          claudeUsage({
            'utilization': '27',
            'resets_at': '2030-01-01T00:00:00Z',
          }),
          const {},
        ),
      );

      expect(
        switch (window) {
          {'utilization': final used, 'resets_at': final reset} => (
            used.runtimeType,
            reset.runtimeType,
          ),
          _ => window,
        },
        (String, String),
      );
    },
  );

  test(
    'Given Cursor\'s usage answer, its period from 1792612800000 to 1795204800000 ms and its auto and named models\' pools 38% and 12% used (S187), '
    'when it is sanitized, '
    'then its period ends at the first made-up reset, a month after it starts, and its pools\' shares are the first made-up figures, in order.',
    () {
      final sanitized = sanitizer.conversation(
        jsonEncode({
          'out': jsonEncode({
            'usage': {
              'billingCycleStart': '1792612800000',
              'billingCycleEnd': '1795204800000',
              'planUsage': {'autoPercentUsed': 38, 'apiPercentUsed': 12},
            },
          }),
        }),
        const {},
      );

      expect(jsonDecode((jsonDecode(sanitized) as Map)['out'] as String), {
        'usage': {
          'billingCycleStart':
              '${(sanitizer.madeUpResetEpoch - 30 * 24 * 3600) * 1000}',
          'billingCycleEnd': '${sanitizer.madeUpResetEpoch * 1000}',
          'planUsage': {
            'autoPercentUsed': sanitizer.madeUpUsed,
            'apiPercentUsed': sanitizer.madeUpUsed + 1,
          },
        },
      });
    },
  );

  test(
    'Given Claude\'s usage reading whose five hours\' window holds no reset, '
    'when it is sanitized, '
    'then its made-up window holds none either.',
    () {
      final window = fiveHoursIn(
        sanitizer.conversation(claudeUsage({'utilization': 27}), const {}),
      );

      expect((window as Map?)?.keys, ['utilization']);
    },
  );

  group(
    'Given the result of a token\'s check (S203), Claude\'s turn, with its session and its model\'s usage,',
    () {
      /// The check's result, its error [isError] with [status], its words
      /// [words], its session `0f1e` and its usage, as sanitized.
      Object? sanitizedResult({
        required bool isError,
        required int? status,
        required String words,
      }) => jsonDecode(
        (jsonDecode(
                  sanitizer.conversation(
                    jsonEncode({
                      'out': jsonEncode({
                        'type': 'result',
                        'subtype': 'success',
                        'is_error': isError,
                        'api_error_status': status,
                        'result': words,
                        'session_id': '0f1e',
                        'usage': {'input_tokens': 12},
                      }),
                    }),
                    const {},
                  ),
                )
                as Map)['out']
            as String,
      );

      test(
        'when one its login refused, 401 "Failed to authenticate.", is sanitized, '
        'then it keeps whether it failed, on what and Claude\'s words, and neither its session nor its usage.',
        () {
          expect(
            sanitizedResult(
              isError: true,
              status: 401,
              words: 'Failed to authenticate.',
            ),
            {
              'type': 'result',
              'subtype': 'success',
              'is_error': true,
              'api_error_status': 401,
              'result': 'Failed to authenticate.',
            },
          );
        },
      );

      test(
        'when one that went through, its model\'s words "OK", is sanitized, '
        'then its words are made up.',
        () {
          expect(
            (sanitizedResult(isError: false, status: null, words: 'OK')
                as Map)['result'],
            'made up',
          );
        },
      );
    },
  );

  test(
    'Given a token\'s check\'s turn reporting the account\'s week 64% used until a reset, its status allowed and its overage, in a rate_limit_event (L222), '
    'when it is sanitized, '
    'then it keeps the week alone, its share made up as the first window\'s figure and its reset as the first window\'s, both numbers.',
    () {
      final sanitized = sanitizer.conversation(
        jsonEncode({
          'out': jsonEncode({
            'type': 'rate_limit_event',
            'rate_limit_info': {
              'status': 'allowed',
              'rateLimitType': 'seven_day',
              'overageStatus': 'rejected',
              'unifiedWindows': {
                'seven_day': {'utilization': 0.64, 'resetsAt': 1796047200},
              },
            },
            'session_id': '0f1e',
          }),
        }),
        const {},
      );

      expect(
        jsonDecode((jsonDecode(sanitized) as Map)['out'] as String),
        {
          'type': 'rate_limit_event',
          'rate_limit_info': {
            'unifiedWindows': {
              'seven_day': {
                'utilization': sanitizer.madeUpUsed / 100,
                'resetsAt': sanitizer.madeUpResetEpoch,
              },
            },
          },
        },
      );
    },
  );
}
