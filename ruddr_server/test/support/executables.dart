/// The executables the tests make, a stand-in program or a copy of a
/// built one, each put in place by a child (S329): `install -m 755`, from
/// a file written and closed under another name. This VM never holds open
/// for writing a file that something runs.
///
/// `dart test` runs its files as isolates of one VM. A file the VM holds
/// open for writing is held too by the child that another isolate's
/// `Process.start` forks, until that child's own exec; running the file
/// meanwhile fails with "Text file busy" (ETXTBSY). A copy made by
/// `File.copy` and run at once failed so 10 times in 400 while four
/// isolates started processes, against none in 400 made by a child
/// (S329's probe).
library;

import 'dart:io';

/// Makes [path] an executable that holds [content], its folder made when
/// it has none, written and closed under another name first. Returns it.
File writeExecutable(String path, String content) {
  final draft = Directory.systemTemp.createTempSync('executable.');
  try {
    final source = File('${draft.path}/source')..writeAsStringSync(content);
    return copyExecutable(source.path, path);
  } finally {
    draft.deleteSync(recursive: true);
  }
}

/// Puts at [to] an executable copy of [from], a file already written and
/// closed, such as a build's or one of this package's scripts, its folder
/// made when it has none. Returns it.
File copyExecutable(String from, String to) {
  File(to).parent.createSync(recursive: true);
  final installed = Process.runSync('install', ['-m', '755', from, to]);
  if (installed.exitCode != 0) {
    throw StateError('install $to: ${installed.stderr}');
  }
  return File(to);
}
