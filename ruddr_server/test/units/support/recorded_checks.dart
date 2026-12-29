import 'dart:io';

import 'package:ruddr_server/src/units/land_record.dart';
import 'package:ruddr_server/src/units/land_steps.dart';

import '../../projects/support/folders.dart' show scratchFolder;

/// A scratch folder holding tests.sh, a nightly's tests as dart test runs
/// them, to their end (S473; mechanics only): each file given, in turn,
/// noted in the folder's ran as it starts. A file of `BROKEN` fails its
/// test; one of `UNRUN` runs nothing, its report naming none of it, as a
/// runner that stopped before it; any other passes, in the json report at
/// `RUDDR_TESTS_REPORT`, as dart test writes it, which counts the files given
/// as it starts (allSuites). It ends with 1 when one failed, else 0.
Future<String> nightlyFakes() async {
  final folder = await scratchFolder('nightly-fakes');
  await File('$folder/tests.sh').writeAsString(r'''
report=${RUDDR_TESTS_REPORT:-/dev/null}
echo '{"protocolVersion":"0.1.2","type":"start","time":0}' >> "$report"
echo "{\"count\":$#,\"type\":\"allSuites\",\"time\":0}" >> "$report"
status=0
id=0
for file in "$@"; do
  [[ " $UNRUN " == *" $file "* ]] && continue
  echo "$file" >> "$FAKES/ran"
  if [[ " $BROKEN " == *" $file "* ]]; then
    echo "00:00 +0 -1: $file: a test [E]"
    status=1
    continue
  fi
  echo "00:00 +1: $file: a test"
  {
    echo "{\"suite\":{\"id\":$id,\"platform\":\"vm\",\"path\":\"$file\"},\"type\":\"suite\",\"time\":0}"
    echo "{\"group\":{\"id\":$((id + 1)),\"suiteID\":$id,\"parentID\":null,\"name\":\"\",\"testCount\":1},\"type\":\"group\",\"time\":0}"
    echo "{\"test\":{\"id\":$((id + 2)),\"name\":\"a test\",\"suiteID\":$id,\"groupIDs\":[$((id + 1))]},\"type\":\"testStart\",\"time\":0}"
    echo "{\"testID\":$((id + 2)),\"result\":\"success\",\"skipped\":false,\"hidden\":false,\"type\":\"testDone\",\"time\":0}"
  } >> "$report"
  id=$((id + 3))
done
exit "$status"
''');
  return folder;
}

/// A check of [steps], run in [worktree] as a land's by pull request runs it
/// here, to write its record as the check [of]'s (S885): its exit, where its
/// record goes, and its script, with [elsewhere] the files the server found run
/// on other platforms alone (mechanics only).
Future<({int exit, String record, String script})> recordedCheck(
  String worktree,
  List<LandStep> steps, {
  required String of,
  List<String> elsewhere = const [],
}) async {
  final record = '${await scratchFolder('land-record')}/land.ran';
  final script = landStepsScript(
    'qa',
    steps,
    grace: 0,
    record: (path: record, of: of, elsewhere: elsewhere),
  );
  final ran = await Process.run('/bin/bash', [
    '-c',
    script,
  ], workingDirectory: worktree);
  return (exit: ran.exitCode, record: record, script: script);
}

/// What the record [check] left comes to, read as the check [of]'s, which was
/// to run [plan], or what its script says (mechanics only).
Future<LandRecordSays> saysOf(
  ({int exit, String record, String script}) check, {
  required String of,
  List<LandPlanned>? plan,
}) => landRecordAt(
  check.record,
  of: of,
  plan: plan ?? landPlanOf(check.script),
);
