import 'package:ruddr_server/src/cursor/cursor_settings.dart';
import 'package:ruddr_server/src/cursor/cursor_usage.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

/// What Cursor's own files and its account say (S187): the model its
/// config starts on, and its usage as your Cursor status line reads it,
/// the dashboard endpoint's answer (p2 A).
void main() {
  group(
    'Given Cursor\'s usage answer for a period from Nov 1 to Dec 1, its auto models\' pool 38% used and its named models\' 12%,',
    () {
      final answer = {
        'billingCycleStart': '${DateTime.utc(2026, 11).millisecondsSinceEpoch}',
        'billingCycleEnd': '${DateTime.utc(2026, 12).millisecondsSinceEpoch}',
        'planUsage': {'autoPercentUsed': 38, 'apiPercentUsed': 12.5},
      };

      group('when it is read at Nov 27, 10:00,', () {
        late List<UsageWindow> windows;

        setUpAll(() {
          windows = CursorAccount.usageOf(
            answer,
            DateTime.utc(2026, 11, 27, 10),
          )!.windows;
        });

        test(
          'then it reads as the Auto pool, then the API pool, each by its share used.',
          () {
            expect(
              [for (final window in windows) (window.name, window.usedPercent)],
              [('Auto', 38.0), ('API', 12.5)],
            );
          },
        );

        test(
          'then each pool runs the period\'s 30 days and resets on Dec 1.',
          () {
            expect(
              [for (final window in windows) (window.minutes, window.resetsAt)],
              [
                (30 * 24 * 60, DateTime.utc(2026, 12)),
                (30 * 24 * 60, DateTime.utc(2026, 12)),
              ],
            );
          },
        );

        test('then each is Cursor\'s, read at Nov 27, 10:00.', () {
          expect(
            [for (final window in windows) (window.vendor, window.readAt)],
            [
              (AgentKind.cursor, DateTime.utc(2026, 11, 27, 10)),
              (AgentKind.cursor, DateTime.utc(2026, 11, 27, 10)),
            ],
          );
        });
      });
    },
  );

  test(
    'Given a usage answer whose period moved out of it, '
    'when it is read, '
    'then it reads as no windows, so its row says not reported.',
    () {
      expect(
        CursorAccount.usageOf({
          'planUsage': {'autoPercentUsed': 38},
        }, DateTime.utc(2026, 11, 27)),
        isNull,
      );
    },
  );

  test(
    'Given Cursor\'s config selecting Grok 4.7 at its xhigh reasoning effort, '
    'when its default is read, '
    'then it starts on grok-4.7 at xhigh.',
    () {
      expect(
        cursorDefaultOf(
          '{"model": {"modelId": "composer-2.5"}, '
          '"selectedModel": {"modelId": "grok-4.7", "parameters": ['
          '{"id": "context", "value": "256k"}, '
          '{"id": "reasoning_effort", "value": "xhigh"}]}}',
        ),
        (model: 'grok-4.7', effort: 'xhigh'),
      );
    },
  );
}
