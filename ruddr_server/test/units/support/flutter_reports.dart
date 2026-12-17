/// flutter test's json report (`--file-reporter json:<path>`) of its
/// run on Linux, with `-j 1`, of test/a_test.dart, whose test fails,
/// test/b_test.dart, whose test passes, and test/windows_test.dart,
/// [windowsOnly], from the folder [app] (L439). It counts the two files
/// it loads (allSuites) and names them; the windows file it leaves out,
/// with no suite. Taken from a real run, its folder's path made [app].
///
/// Ended after test/a_test.dart's failure, as a land's check stops tests
/// whose part lists its files (S487), it names test/a_test.dart alone.
String flutterReportStopped(String app) => _stopped.replaceAll('APP', app);

/// [flutterReportStopped]'s run whole: test/b_test.dart passes whole
/// after test/a_test.dart's failure.
String flutterReportWhole(String app) =>
    '${flutterReportStopped(app)}\n${_rest.replaceAll('APP', app)}';

/// test/windows_test.dart's text: its library runs on Windows alone
/// (`@TestOn`), as the app's sign_in_start_windows_test.dart does.
const windowsOnly = '''
@TestOn('windows')
library;

import 'package:test/test.dart';

void main() {
  test('a windows test', () => expect(1, 1));
}
''';

const _stopped = r'''
{"protocolVersion":"0.1.1","runnerVersion":null,"pid":4242,"type":"start","time":0}
{"suite":{"id":0,"platform":"vm","path":"APP/test/a_test.dart"},"type":"suite","time":0}
{"test":{"id":1,"name":"loading APP/test/a_test.dart","suiteID":0,"groupIDs":[],"metadata":{"skip":false,"skipReason":null},"line":null,"column":null,"url":null},"type":"testStart","time":1}
{"count":2,"time":6,"type":"allSuites"}
{"testID":1,"result":"success","skipped":false,"hidden":true,"type":"testDone","time":11569}
{"group":{"id":2,"suiteID":0,"parentID":null,"name":"","metadata":{"skip":false,"skipReason":null},"testCount":1,"line":null,"column":null,"url":null},"type":"group","time":11577}
{"test":{"id":3,"name":"a test","suiteID":0,"groupIDs":[2],"metadata":{"skip":false,"skipReason":null},"line":4,"column":3,"url":"file://APP/test/a_test.dart"},"type":"testStart","time":11579}
{"testID":3,"error":"Expected: <2>\n  Actual: <1>\n","stackTrace":"package:matcher                                     expect\npackage:flutter_test/src/widget_tester.dart 473:18  expect\ntest/a_test.dart 4:24                    main.<fn>\n","isFailure":true,"type":"error","time":11721}
{"testID":3,"result":"failure","skipped":false,"hidden":false,"type":"testDone","time":11728}''';

const _rest = r'''
{"suite":{"id":4,"platform":"vm","path":"APP/test/b_test.dart"},"type":"suite","time":11856}
{"test":{"id":5,"name":"loading APP/test/b_test.dart","suiteID":4,"groupIDs":[],"metadata":{"skip":false,"skipReason":null},"line":null,"column":null,"url":null},"type":"testStart","time":11858}
{"testID":5,"result":"success","skipped":false,"hidden":true,"type":"testDone","time":14109}
{"group":{"id":6,"suiteID":4,"parentID":null,"name":"","metadata":{"skip":false,"skipReason":null},"testCount":1,"line":null,"column":null,"url":null},"type":"group","time":14111}
{"test":{"id":7,"name":"b test","suiteID":4,"groupIDs":[6],"metadata":{"skip":false,"skipReason":null},"line":4,"column":3,"url":"file://APP/test/b_test.dart"},"type":"testStart","time":14112}
{"testID":7,"result":"success","skipped":false,"hidden":false,"type":"testDone","time":14180}
{"success":false,"type":"done","time":14324}
''';
