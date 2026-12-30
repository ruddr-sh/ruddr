@Tags(['here', 'live'])
@Timeout(Duration(hours: 1))
library;

import 'package:test/test.dart';

import 'support/nights.dart';

/// Claude at night (S849; docs/features/other-agents.md, *Two tiers*): a newer
/// version of it here is met with a live run of the contract (tool/live/night.dart).
void main() {
  test(
    'Given the Claude installed on this machine, '
    'when the night meets a version newer than its kit\'s and than the last it met, '
    'then a live run of it has its kit\'s shape, and the suite holds on it.',
    () => tonight('claude'),
  );
}
