import 'dart:io';

/// The WSL distro the server runs in, found once at its start and given to
/// every part that needs it (S141): the machine's loop finds WSL's disk
/// image by it, and Files' Open in VS Code on Windows names it
/// (`vscode://vscode-remote/wsl+<distro>/…`). Lifted from the machine's
/// loop, which read it alone before (S65); ThisMachine (S137) can take it
/// over as one of its own.
abstract final class WslDistro {
  /// Its name: `WSL_DISTRO_NAME` in [environment] when set; else the one
  /// [windowsRoot] gives, `wslpath -w /`'s `\\wsl.localhost\<name>\`, or
  /// older WSL's `\\wsl$\<name>\`; null for neither, as outside WSL. A
  /// service's environment has no `WSL_DISTRO_NAME`.
  static String? find(
    Map<String, String> environment, {
    String? Function()? windowsRoot,
  }) {
    final named = environment['WSL_DISTRO_NAME'];
    if (named != null && named.isNotEmpty) return named;
    final root = (windowsRoot ?? _windowsRoot)();
    if (root == null) return null;
    return _distroRoot.firstMatch(root.trim())?.group(1);
  }

  /// A distro's root as Windows names it, `\\wsl.localhost\<name>\` or
  /// `\\wsl$\<name>\`.
  static final _distroRoot = RegExp(
    r'^\\\\wsl(?:\.localhost|\$)\\([^\\]+)\\?$',
    caseSensitive: false,
  );

  /// `wslpath -w /`: WSL's root as Windows names it; null without it.
  static String? _windowsRoot() {
    try {
      final result = Process.runSync('wslpath', ['-w', '/']);
      return result.exitCode == 0 ? '${result.stdout}' : null;
    } on ProcessException {
      return null;
    }
  }
}
