import 'dart:convert';
import 'dart:io';

import '../../projects/support/folders.dart';
import '../../support/executables.dart';
import '../../support/kernel_programs.dart';

/// The server's CI scripts, tool/ci/server.sh and tool/ci/hc.sh, in a
/// scratch checkout of their own (S457, S639), whose ruddr_server holds the test files [tests], each
/// by its path from there, and a dart_test.yaml that skips the tag hc. Its
/// Dart is a stand-in: its pub does nothing, its run runs a tool of this
/// package's, test_batches.dart compiled once for its jobs ([kernelTools];
/// L548), Cursor's SDK never fetched, and its test runs the files it's
/// given with this package's Dart and dart_test.yaml, noting what ran, its
/// json report where it's asked for too.
///
/// Its run hands over [programs], the names of the builds it says it does
/// (S735; tool/ci/programs.sh), none unless given.
Future<ServerSuite> serverSuite(
  Map<String, String> tests, {
  String programs = '',
}) async {
  final checkout = await scratchFolder('checkout');
  final repository = Directory.current.parent.path;
  for (final script in ['server.sh', 'hc.sh', 'fetch.sh', 'seconds.py']) {
    copyExecutable('$repository/tool/ci/$script', '$checkout/tool/ci/$script');
  }
  writeExecutable(
    '$checkout/tool/ci/programs.sh',
    '#!/bin/sh\necho "$programs"\n',
  );
  final server = '$checkout/ruddr_server';
  await Directory('$checkout/ruddr_client').create();
  await Directory('$checkout/reports').create();
  await Directory('$server/tool').create(recursive: true);
  await File(
    '${Directory.current.path}/tool/test_batches.dart',
  ).copy('$server/tool/test_batches.dart');
  await File('$server/tool/grok_sdk.dart').writeAsString('void main() {}\n');
  await File('$server/dart_test.yaml').writeAsString('''
tags:
  hc:
    skip: 'starts a scratch hc core'
  here: {}
''');
  for (final MapEntry(key: path, value: text) in tests.entries) {
    await File('$server/$path').create(recursive: true);
    await File('$server/$path').writeAsString(text);
  }
  writeExecutable('$checkout/bin/dart', r'''#!/usr/bin/env bash
set -euo pipefail
# Tests started with no switch (S754; tool/ci/server.sh) fail.
[[ $1 != test ]] || { echo "dart test, with no switch" >&2; exit 2; }
[[ $1 != --max-polymorphic-checks=1 ]] || shift
case $1 in
  pub) exit 0 ;;
  run)
    shift
    tool=$TOOLS/$(basename "$1" .dart).dill
    if [ -f "$tool" ]; then
      shift
      set -- "$tool" "$@"
    fi
    exec "$REAL_DART" --packages="$PACKAGES" "$@"
    ;;
  test)
    shift
    args=()
    asked=
    for arg in "$@"; do
      case $arg in
        --file-reporter) ;;
        json:*) asked=${arg#json:} ;;
        *.dart) args+=("$PWD/$arg") ;;
        *) args+=("$arg") ;;
      esac
    done
    cd "$SERVER"
    ended=0
    "$REAL_DART" test --file-reporter "json:$REPORTS/$$.json" "${args[@]}" ||
      ended=$?
    [ -z "$asked" ] || cp "$REPORTS/$$.json" "$asked"
    exit "$ended"
    ;;
esac
exit 2
''');
  return ServerSuite._(checkout, await kernelTools(['tool/test_batches.dart']));
}

/// A scratch checkout whose tool/ci/server.sh and tool/ci/hc.sh run
/// ([serverSuite]).
final class ServerSuite {
  ServerSuite._(this._checkout, this._tools);

  final String _checkout;

  /// Where its tools are, compiled.
  final String _tools;

  /// Runs [script] of tool/ci as its job [shard] of [total], with [given] in
  /// its environment.
  Future<ProcessResult> job(
    String script, {
    required int shard,
    required int total,
    Map<String, String> given = const {},
  }) => Process.run(
    '$_checkout/tool/ci/$script',
    ['$shard', '$total'],
    workingDirectory: _checkout,
    environment: {
      'PATH': '$_checkout/bin:${Platform.environment['PATH']}',
      'REAL_DART': Platform.resolvedExecutable,
      'PACKAGES': '${Directory.current.path}/.dart_tool/package_config.json',
      'TOOLS': _tools,
      'SERVER': Directory.current.path,
      'REPORTS': '$_checkout/reports',
      ...given,
    },
  );

  /// The test files its jobs gave dart test, each from ruddr_server, once
  /// for each time, sorted.
  List<String> files() => [
    for (final event in _events())
      if (event case {
        'type': 'suite',
        'suite': {'path': final String path},
      })
        _fromServer(path),
  ]..sort();

  /// The tests its jobs ran, each its file from ruddr_server, its name and
  /// how it ended, `skipped` for one skipped, sorted.
  List<String> tests() {
    final suites = <(String, int), String>{};
    final started = <(String, int), String>{};
    final ended = <String>[];
    for (final report in _reports()) {
      for (final event in _eventsOf(report)) {
        switch (event) {
          case {
            'type': 'suite',
            'suite': {'id': final int id, 'path': final String path},
          }:
            suites[(report.path, id)] = _fromServer(path);
          case {
            'type': 'testStart',
            'test': {
              'id': final int id,
              'suiteID': final int suite,
              'name': final String name,
            },
          }:
            started[(report.path, id)] =
                '${suites[(report.path, suite)]} $name';
          case {
            'type': 'testDone',
            'testID': final int id,
            'hidden': false,
            'skipped': final bool skipped,
            'result': final String result,
          }:
            ended.add(
              '${started[(report.path, id)]}: ${skipped ? 'skipped' : result}',
            );
        }
      }
    }
    return ended..sort();
  }

  String _fromServer(String path) =>
      path.substring('$_checkout/ruddr_server/'.length);

  Iterable<File> _reports() =>
      Directory('$_checkout/reports').listSync().whereType<File>();

  Iterable<Object?> _events() => _reports().expand(_eventsOf);

  Iterable<Object?> _eventsOf(File report) =>
      LineSplitter.split(report.readAsStringSync()).map(jsonDecode);
}
