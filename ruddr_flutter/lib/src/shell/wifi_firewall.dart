import 'dart:convert';
import 'dart:io';

import 'wsl.dart' show CommandRun, runWithin;

// What Windows' firewall does with Ruddr's Windows app on your Wi-Fi (A310;
// phone.md, *On your own Wi-Fi*): its first listen there asks once, as the
// administrator, and Windows keeps the answer as rules of its own.

/// What Windows' firewall does with a phone's connection to the app on this
/// PC's network.
enum WifiLet {
  /// Windows has no rule for the app yet: its first listen brings
  /// Windows' ask.
  unasked,

  /// A rule lets the app answer there.
  allowed,

  /// Windows says no there by itself, and asks no more until the app's
  /// rules go: a rule blocks the app there, or its rules hold on other
  /// networks alone, which leaves it to Windows' default, blocking what
  /// comes in.
  blocked,
}

/// What Windows' firewall does with the app on this PC's network, and
/// whether that network's Public mark is what keeps the phone out: blocked
/// there, where the app's rules let it answer on a network marked Private.
typedef WifiFirewallRead = ({WifiLet let, bool public});

/// One of Windows' inbound rules for the app: whether it allows or blocks,
/// whether it's on, and the profiles it holds in, as Windows names them
/// (`Domain`, `Private`, `Public` or `Any`).
typedef WifiFirewallRule = ({bool allow, bool enabled, Set<String> profiles});

/// What Windows' firewall does with the app on a network Windows marks
/// [category] (`Public`, `Private` or `DomainAuthenticated`; Public for
/// one it doesn't know, as Windows takes it), by the app's inbound [rules]
/// ([wifiLetOn]); and, blocked on a Public one, whether the app's rules
/// would let it answer were the network marked Private.
WifiFirewallRead wifiFirewallReadOf(
  Iterable<WifiFirewallRule> rules,
  String? category,
) {
  final profile = switch (category) {
    'Private' => 'Private',
    'DomainAuthenticated' => 'Domain',
    _ => 'Public',
  };
  final let = wifiLetOn(rules, profile);
  return (
    let: let,
    public:
        profile == 'Public' &&
        let == WifiLet.blocked &&
        wifiLetOn(rules, 'Private') == WifiLet.allowed,
  );
}

/// What Windows' firewall does with the app on a network of [profile]
/// (`Domain`, `Private` or `Public`), by the app's inbound [rules]: a rule
/// that's on and blocks there wins, as it does in Windows, then one that's
/// on and allows; with neither, Windows' default blocks it, once Windows
/// has any rule for the app, and asks while it has none.
WifiLet wifiLetOn(Iterable<WifiFirewallRule> rules, String profile) {
  bool holds(WifiFirewallRule rule) =>
      rule.enabled &&
      (rule.profiles.contains('Any') || rule.profiles.contains(profile));
  final holding = rules.where(holds);
  if (holding.any((rule) => !rule.allow)) return WifiLet.blocked;
  if (holding.any((rule) => rule.allow)) return WifiLet.allowed;
  return rules.isEmpty ? WifiLet.unasked : WifiLet.blocked;
}

/// What [text], [WindowsFirewall]'s script's words, says: its network's
/// category on its `network` line, and each rule on a `rule` line, its
/// action, whether it's on and its profiles, joined by commas; none
/// without the `read` line the script ends on, as when it stopped short.
WifiFirewallRead? wifiFirewallReadIn(String text) {
  String? category;
  final rules = <WifiFirewallRule>[];
  var read = false;
  for (final line in const LineSplitter().convert(text)) {
    final words = line.trim().split(' ');
    switch (words) {
      case ['network', final named]:
        category = named;
      case ['rule', final action, final enabled, final profiles]:
        rules.add((
          allow: action == 'Allow',
          enabled: enabled == 'True',
          profiles: {for (final profile in profiles.split(',')) profile},
        ));
      case ['read']:
        read = true;
    }
  }
  return read ? wifiFirewallReadOf(rules, category) : null;
}

/// Windows' firewall, as the app reads it for itself.
abstract interface class WifiFirewall {
  /// What Windows' firewall does with the app's connections on the network
  /// of interface [index], the one this PC's default route takes.
  Future<WifiFirewallRead> read(int index);
}

/// Windows' firewall, read through PowerShell's NetSecurity and
/// NetConnection cmdlets, which name what they read in the same words in
/// every language of Windows, as netsh's don't: the inbound rules for
/// [app], the app's own executable, and the category of the network on
/// the interface asked. It reads, and changes nothing.
///
/// Whether a read came through is the script's own last line, `read`, and
/// not PowerShell's exit: a query for the app's rules that finds none, as
/// once they were removed, says so as an error, which the script silences
/// and goes on past, but PowerShell still exits with it.
final class WindowsFirewall implements WifiFirewall {
  WindowsFirewall({String? app, Future<CommandRun?> Function(String)? run})
    : app = app ?? Platform.resolvedExecutable,
      run = run ?? _powerShell;

  final String app;

  /// Runs a script: in PowerShell, on Windows; a test's stand-in.
  final Future<CommandRun?> Function(String script) run;

  /// How long a read may take before it stands failed.
  static const within = Duration(seconds: 20);

  static Future<CommandRun?> _powerShell(String script) => runWithin(
    'powershell.exe',
    ['-NoProfile', '-NonInteractive', '-Command', script],
    within: within,
    text: utf8.decode,
  );

  @override
  Future<WifiFirewallRead> read(int index) async {
    final ran = await run(_script(index));
    if (ran == null) {
      throw WifiFirewallFailed('no answer in ${within.inSeconds} s');
    }
    return wifiFirewallReadIn(ran.out) ??
        (throw WifiFirewallFailed(ran.err.trim()));
  }

  /// The script that reads the rules and the network of interface [index],
  /// in UTF-8, as [wifiFirewallReadIn] reads its words, its last line
  /// written once it ran to its end.
  String _script(int index) {
    final quoted = app.replaceAll("'", "''");
    return [
      r'[Console]::OutputEncoding = [Text.Encoding]::UTF8',
      r"$ErrorActionPreference = 'Stop'",
      '\$network = Get-NetConnectionProfile -InterfaceIndex $index '
          '-ErrorAction SilentlyContinue',
      r'if ($network) { "network $($network.NetworkCategory)" }',
      "Get-NetFirewallApplicationFilter -Program '$quoted' "
          '-ErrorAction SilentlyContinue | Get-NetFirewallRule | '
          r'''Where-Object { "$($_.Direction)" -eq 'Inbound' } | '''
          r'ForEach-Object { "rule $($_.Action) $($_.Enabled) '
          r'''$("$($_.Profile)" -replace ' ', '')" }''',
      "'read'",
    ].join('\n');
  }
}

/// Why Windows' firewall couldn't be read, in PowerShell's words.
final class WifiFirewallFailed implements Exception {
  const WifiFirewallFailed(this.words);

  final String words;

  @override
  String toString() => words;
}
