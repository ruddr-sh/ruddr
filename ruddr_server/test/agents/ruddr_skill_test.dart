import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

/// The calls a text names, as `ruddr <noun> <verb>`.
Set<String> callsIn(String text) => {
  for (final match in RegExp(r'\bruddr ([a-z]+) ([a-z]+)\b').allMatches(text))
    '${match[1]} ${match[2]}',
};

/// The skill Claude's plugin gives every agent the app launches (SPEC §20),
/// `hooks/plugin/skills/ruddr/SKILL.md`, teaches the agents' CLI as it is:
/// `ruddr_client/bin/ruddr.dart`, whose usage lists its calls.
void main() {
  group(
    'Given the usage `ruddr` prints for a command line it has no verb for,',
    () {
      late Set<String> usage;

      setUpAll(() async {
        final client = '${Directory.current.parent.path}/ruddr_client';
        final printed = await Process.run(
          Platform.resolvedExecutable,
          [
            '--packages=$client/.dart_tool/package_config.json',
            '$client/bin/ruddr.dart',
          ],
          environment: {},
          includeParentEnvironment: false,
          stderrEncoding: utf8,
        );
        usage = callsIn(printed.stderr as String);
      });

      group('when the skill is read,', () {
        late Set<String> taught;

        setUpAll(() async {
          taught = callsIn(
            await File('hooks/plugin/skills/ruddr/SKILL.md').readAsString(),
          );
        });

        test(
          'then it names every call the usage lists but agent fresh, which the usage alone teaches, and no other.',
          () {
            // A coordinator's Start fresh of its member (S101), in the
            // usage alone, so no relaunch rides on it.
            expect(taught, usage.difference({'agent fresh'}));
          },
        );
      });
    },
  );
}
