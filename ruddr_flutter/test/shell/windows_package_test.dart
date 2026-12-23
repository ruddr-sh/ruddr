import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/windows_package.dart';

// Where the Windows app keeps its files (A406; platform.md, *How people get
// it*): in the package's own folder for one that runs from a package, as
// the Microsoft Store installs it, else where it always did.

void main() {
  group(r"Given Windows' local app data at C:\Users\you\AppData\Local,", () {
    const localAppData = r'C:\Users\you\AppData\Local';

    test(
      'when Ruddr run from the package LemonSoftware.Ruddr_8wekyb3d8bbwe looks for where it keeps its files, '
      "then it's that package's own folder.",
      () {
        expect(
          windowsKeepsIn(
            localAppData,
            const WindowsPackage('LemonSoftware.Ruddr_8wekyb3d8bbwe!Ruddr'),
          ),
          r'C:\Users\you\AppData\Local\Packages\LemonSoftware.Ruddr_8wekyb3d8bbwe\LocalState',
        );
      },
    );

    test('when Ruddr run with no package looks for where it keeps its files, '
        "then it's the local app data itself.", () {
      expect(windowsKeepsIn(localAppData, null), localAppData);
    });
  });
}
