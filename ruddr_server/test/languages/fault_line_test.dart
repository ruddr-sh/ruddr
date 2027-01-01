import 'package:ruddr_server/src/languages/fault_line.dart';
import 'package:ruddr_server/src/languages/languages.dart';
import 'package:test/test.dart';

/// Why a package couldn't be prepared, in one line for people (L725), from
/// what `dart pub get` said of it.
void main() {
  /// What a package's review says of [said], by Dart's own as it prepares one
  /// offline.
  String told(String said) =>
      faultLineOf(said, Languages.dart.configuring!.faults);

  /// What it says once you tried it again, which may download.
  String toldAgain(String said) =>
      faultLineOf(said, Languages.dart.configuring!.againFaults);

  test(
    'Given a package whose dependency has no such version on this PC, '
    'when its line is told, '
    'then it says that this PC lacks it, and none of the advice under it.',
    () {
      final line = told('''
Because server_test depends on serverpod 99.2.0 which doesn't match any versions, version solving failed.


You can try the following suggestion to make the pubspec resolve:
* Consider downgrading your constraint on serverpod: dart pub add serverpod:^4.2.0
''');

      expect(
        line,
        "server_test depends on serverpod 99.2.0, which doesn't match any versions on this PC.",
      );
    },
  );

  test(
    'Given a package whose dependency this PC never had, '
    'when its line is told, '
    "then it says that it isn't on this PC.",
    () {
      final line = told('''
Because server_test depends on rope any which doesn't exist (could not find package rope in cache), version solving failed.

Try again without --offline!
''');

      expect(
        line,
        "server_test depends on rope any, which isn't on this PC.",
      );
    },
  );

  test(
    'Given a package whose dependency has no such version anywhere, '
    'when its line is told after you tried again, '
    "then it says so in pub's own words.",
    () {
      final line = toldAgain('''
Because server_test depends on serverpod 99.2.0 which doesn't match any versions, version solving failed.
''');

      expect(
        line,
        "server_test depends on serverpod 99.2.0 which doesn't match any versions.",
      );
    },
  );

  test(
    'Given a package tried again with no network, '
    'when its line is told, '
    "then it says that its site can't be reached.",
    () {
      final line = toldAgain(
        'Got socket error trying to find package rope at https://pub.dev.',
      );

      expect(
        line,
        "rope isn't on this PC, and https://pub.dev can't be reached.",
      );
    },
  );

  test(
    "Given a package from a repository git signs in to by its address and can't reach, "
    'when its line is told after you tried again, '
    'then it says which, with no path and no sign-in.',
    () {
      final line = toldAgain('''
Git error. Command: `git clone --mirror https://you:secret@nowhere.invalid/rope.git /srv/pub-cache/_temp/dirJUVV`
stdout:
stderr: Cloning into bare repository '/srv/pub-cache/_temp/dirJUVV'...
fatal: unable to access 'https://you:secret@nowhere.invalid/rope.git/': Could not resolve host: nowhere.invalid
''');

      expect(
        line,
        "https://nowhere.invalid/rope.git can't be reached: Could not resolve host: nowhere.invalid.",
      );
    },
  );

  test(
    'Given a package whose dependencies ask for two versions of one, '
    'when its line is told, '
    'then it says the conclusion, not the steps to it.',
    () {
      final line = told('''
Because every version of anchor depends on rope ^2.0.0 and mast depends on rope ^1.0.0, anchor is incompatible with mast.
So, because server_test depends on both mast any and anchor any, version solving failed.
''');

      expect(
        line,
        'server_test depends on both mast any and anchor any, by the versions on this PC.',
      );
    },
  );

  test(
    'Given a package that needs a later Dart, '
    'when its line is told, '
    'then it says the version it asks for and the one Ruddr uses (L768).',
    () {
      final line = told('''
The current Dart SDK version is 3.12.2.

Because server_test requires SDK version ^9.5.0, version solving failed.
''');

      expect(
        line,
        'server_test asks for Dart ^9.5.0, and Ruddr uses 3.12.2.',
      );
    },
  );

  test(
    'Given a package that needs a later Dart, for which pub suggests one, '
    'when its line is told after you tried again, '
    'then it says the version it asks for and the one Ruddr uses, and none of the advice (L768).',
    () {
      final line = toldAgain('''
The current Dart SDK version is 3.12.2.

Because harbor_workspace requires SDK version ^3.13.3, version solving failed.


You can try the following suggestion to make the pubspec resolve:
* Try using the Dart SDK version: 3.14.4. See https://dart.dev/get-dart.
''');

      expect(
        line,
        'harbor_workspace asks for Dart ^3.13.3, and Ruddr uses 3.12.2.',
      );
    },
  );

  test(
    'Given a package that needs a later Flutter, below a version it names, '
    'when its line is told, '
    'then it says the versions it asks for and the one Ruddr uses (L768).',
    () {
      final line = told('''
The current Flutter SDK version is 3.44.4.

Because harbor_app requires Flutter SDK version >=9.0.0 <10.0.0, version solving failed.
''');

      expect(
        line,
        'harbor_app asks for Flutter >=9.0.0 <10.0.0, and Ruddr uses 3.44.4.',
      );
    },
  );

  test(
    'Given a package whose dependency needs a later Dart, '
    'when its line is told, '
    'then it says which dependency, the version it asks for and the one Ruddr uses (L768).',
    () {
      final line = told('''
The current Dart SDK version is 3.12.2.

Because harbor_cli depends on rope from path which requires SDK version ^9.5.0, version solving failed.
''');

      expect(
        line,
        'harbor_cli depends on rope from path which asks for Dart ^9.5.0, and Ruddr uses 3.12.2.',
      );
    },
  );

  test(
    'Given a package that needs a later Dart, by steps that pub sums up, '
    'when its line is told, '
    'then it says the conclusion as pub does.',
    () {
      final line = told('''
The current Dart SDK version is 3.12.2.

Because every version of rope requires SDK version ^9.5.0 and harbor_cli depends on rope any, version solving failed.
''');

      expect(
        line,
        'every version of rope requires SDK version ^9.5.0 and harbor_cli depends on rope any.',
      );
    },
  );

  test(
    'Given a package whose pubspec.yaml is broken, '
    'when its line is told, '
    'then it says where, and draws none of its lines.',
    () {
      final line = told('''
Error on line 6, column 3 of pubspec.yaml: Duplicate mapping key.
  ╷
6 │   meta: 1.14.0
  │   ^^^^
  ╵
''');

      expect(
        line,
        'Error on line 6, column 3 of pubspec.yaml: Duplicate mapping key.',
      );
    },
  );

  test(
    'Given a tool that names a file by its whole path, '
    'when its line is told, '
    'then it names the file alone.',
    () {
      final line = told(
        'Could not find a file named "pubspec.yaml" in "/srv/reviews/harbor/dock".',
      );

      expect(line, 'Could not find a file named "pubspec.yaml" in "dock".');
    },
  );

  test(
    'Given a tool that names a folder by its whole path, in quotes, one of the folders over it named with a space, '
    'when its line is told, '
    'then it names the folder alone.',
    () {
      final line = told(
        "Could not lock '/srv/Work Projects/harbor/dock' for its packages",
      );

      expect(line, "Could not lock 'dock' for its packages.");
    },
  );

  test(
    'Given a tool that names a file by its path in a home folder, on Windows, '
    'when its line is told, '
    'then it names the file alone.',
    () {
      final line = told(r'Cannot open C:\Users\you\harbor\pubspec.lock');

      expect(line, 'Cannot open pubspec.lock.');
    },
  );

  test(
    'Given a tool that names a site, '
    'when its line is told, '
    'then its address stays whole.',
    () {
      final line = told(
        'Got socket error trying to find rope at https://pub.dev/packages/rope.',
      );

      expect(
        line,
        'Got socket error trying to find rope at https://pub.dev/packages/rope.',
      );
    },
  );

  test(
    'Given a tool that broke with a stack alone, '
    'when its line is told, '
    'then it says that it stopped, and none of the stack.',
    () {
      final line = told('''
#0      main (package:pub/src/pub.dart:42:7)
#1      _startIsolate (dart:isolate-patch/isolate_patch.dart:301:19)
''');

      expect(line, 'Its tool stopped, and said nothing.');
    },
  );

  test(
    'Given a tool that stopped with no words, '
    'when its line is told, '
    'then it says so.',
    () {
      final line = told('');

      expect(line, 'Its tool stopped, and said nothing.');
    },
  );
}
