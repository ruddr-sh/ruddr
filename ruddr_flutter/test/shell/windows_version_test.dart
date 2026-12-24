import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/windows_version.dart';

// Which Windows puts today's WSL in with its own wsl.exe (A508): Microsoft
// names the updates of November 2022 that taught it to.

void main() {
  test('Given the last Windows 10 as it first came, 19045.2006, '
      "when it's asked whether its wsl.exe puts WSL in, "
      "then it doesn't.", () {
    expect(const WindowsVersion(19045, 2006).putsWslIn, isFalse);
  });

  test('Given a Windows 10 with the update of November 2022, 19044.2311, '
      "when it's asked whether its wsl.exe puts WSL in, "
      'then it does.', () {
    expect(const WindowsVersion(19044, 2311).putsWslIn, isTrue);
  });

  test('Given the first Windows 11 before that update, 22000.1219, '
      "when it's asked whether its wsl.exe puts WSL in, "
      "then it doesn't.", () {
    expect(const WindowsVersion(22000, 1219).putsWslIn, isFalse);
  });

  test('Given the first Windows 11 with it, 22000.1281, '
      "when it's asked whether its wsl.exe puts WSL in, "
      'then it does.', () {
    expect(const WindowsVersion(22000, 1281).putsWslIn, isTrue);
  });

  test('Given a later Windows 11 as it first came, 26100.1, '
      "when it's asked whether its wsl.exe puts WSL in, "
      'then it does.', () {
    expect(const WindowsVersion(26100, 1).putsWslIn, isTrue);
  });
}
