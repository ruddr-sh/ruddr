/// What `codex update` printed on Codex's standalone install in S436's
/// probe (.ruddr/scratch/s436-probe): a copy of Codex 0.169.0 on a
/// scratch HOME and CODEX_HOME, never the owner's, updating to 0.177.3,
/// then run again offline in a network namespace of its own. The scratch
/// folder is written `/scratch`.
abstract final class CodexUpdateProbe {
  /// Its stdout as it updated 0.169.0 to 0.177.3, ending 0, its stderr
  /// empty.
  static const updated = r'''

Updating Codex via `sh -c 's=$(curl -fsSL https://chatgpt.com/codex/install.sh) && CODEX_NON_INTERACTIVE=1 eval "$s"'`...
==> Updating Codex CLI from 0.169.0 to 0.177.3
==> Detected platform: Linux (x64)
==> Resolved version: 0.177.3
==> Downloading Codex CLI
==> Installing standalone package to /scratch/home/.codex/packages/standalone/releases/0.177.3-x86_64-unknown-linux-musl
==> /scratch/home/.local/bin is already on PATH
==> Current terminal: codex
==> Future terminals: open a new terminal and run: codex
Codex CLI 0.177.3 installed successfully.

🎉 Update ran successfully! Please restart Codex.
''';

  /// Its stdout offline, ending 1.
  static const offline = r'''

Updating Codex via `sh -c 's=$(curl -fsSL https://chatgpt.com/codex/install.sh) && CODEX_NON_INTERACTIVE=1 eval "$s"'`...
''';

  /// Its stderr offline: curl's error, then Codex's own, its last line.
  static const offlineErrors = r'''
curl: (6) Could not resolve host: chatgpt.com
Error: `sh -c 's=$(curl -fsSL https://chatgpt.com/codex/install.sh) && CODEX_NON_INTERACTIVE=1 eval "$s"'` failed with status exit status: 6
''';
}
