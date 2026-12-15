import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/wifi_firewall.dart';

// What Windows' firewall does with Ruddr's Windows app on your Wi-Fi (A310;
// phone.md, *On your own Wi-Fi*), read from the words the app's PowerShell
// script writes: the network's category, then each inbound rule for the
// app, its action, whether it's on and its profiles, then `read`, once it
// ran to its end.

void main() {
  test(
    'Given Windows letting the app answer on Private networks and blocking it on Public ones, the Wi-Fi marked Private, '
    'when the app reads its firewall, '
    'then the app may answer there.',
    () {
      final read = wifiFirewallReadIn(
        'network Private\n'
        'rule Allow True Private\n'
        'rule Allow True Private\n'
        'rule Block True Public\n'
        'rule Block True Public\n'
        'read\n',
      );

      expect(read, (let: WifiLet.allowed, public: false));
    },
  );

  test(
    'Given Windows letting the app answer on Private networks and blocking it on Public ones, the Wi-Fi marked Public, '
    'when the app reads its firewall, '
    "then it's blocked there, on a Wi-Fi marked Public.",
    () {
      final read = wifiFirewallReadIn(
        'network Public\n'
        'rule Allow True Private\n'
        'rule Block True Public\n'
        'read\n',
      );

      expect(read, (let: WifiLet.blocked, public: true));
    },
  );

  test(
    "Given Windows told no on a Private Wi-Fi, its rules blocking the app there, "
    'when the app reads its firewall, '
    "then it's blocked there, on a Wi-Fi not marked Public.",
    () {
      final read = wifiFirewallReadIn(
        'network Private\n'
        'rule Block True Private\n'
        'read\n',
      );

      expect(read, (let: WifiLet.blocked, public: false));
    },
  );

  test(
    'Given a rule blocking the app on every network and one letting it answer on Private ones, the Wi-Fi marked Private, '
    'when the app reads its firewall, '
    "then it's blocked there, as Windows has a block win.",
    () {
      final read = wifiFirewallReadIn(
        'network Private\n'
        'rule Allow True Private\n'
        'rule Block True Any\n'
        'read\n',
      );

      expect(read, (let: WifiLet.blocked, public: false));
    },
  );

  test(
    'Given a rule blocking the app on Private networks turned off, and one letting it answer on Private and Public ones, the Wi-Fi marked Private, '
    'when the app reads its firewall, '
    'then the app may answer there.',
    () {
      final read = wifiFirewallReadIn(
        'network Private\n'
        'rule Block False Private\n'
        'rule Allow True Private,Public\n'
        'read\n',
      );

      expect(read, (let: WifiLet.allowed, public: false));
    },
  );

  test("Given no rule of Windows' for the app, the Wi-Fi marked Private, "
      'when the app reads its firewall, '
      "then Windows hasn't been asked there.", () {
    final read = wifiFirewallReadIn('network Private\nread\n');

    expect(read, (let: WifiLet.unasked, public: false));
  });

  test(
    'Given a rule letting the app answer on Private networks alone, the Wi-Fi marked Public, '
    'when the app reads its firewall, '
    "then it's blocked there, as Windows' default blocks what no rule lets in, by the Wi-Fi's Public mark alone.",
    () {
      final read = wifiFirewallReadIn(
        'network Public\n'
        'rule Allow True Private\n'
        'read\n',
      );

      expect(read, (let: WifiLet.blocked, public: true));
    },
  );

  test(
    "Given a network Windows names no category for, a rule letting the app answer on Private networks, "
    'when the app reads its firewall, '
    "then it's blocked there, by the Public mark Windows takes it for alone.",
    () {
      final read = wifiFirewallReadIn('rule Allow True Private\nread\n');

      expect(read, (let: WifiLet.blocked, public: true));
    },
  );

  test(
    'Given a rule blocking the app on every network, the Wi-Fi marked Public, '
    'when the app reads its firewall, '
    "then it's blocked there, and not by the Wi-Fi's Public mark, as the rule blocks it on Private ones too.",
    () {
      final read = wifiFirewallReadIn(
        'network Public\n'
        'rule Block True Any\n'
        'read\n',
      );

      expect(read, (let: WifiLet.blocked, public: false));
    },
  );

  test(
    "Given the PC's network on its domain, a rule letting the app answer on Domain networks, "
    'when the app reads its firewall, '
    'then the app may answer there.',
    () {
      final read = wifiFirewallReadIn(
        'network DomainAuthenticated\n'
        'rule Allow True Domain\n'
        'read\n',
      );

      expect(read, (let: WifiLet.allowed, public: false));
    },
  );

  test(
    "Given PowerShell's words for a Wi-Fi marked Private, no rule for the app and the script's last line, its exit 1, as a query for the app's rules that found none leaves it, "
    'when the app reads its firewall, '
    "then Windows hasn't been asked there.",
    () async {
      final firewall = WindowsFirewall(
        app: r'C:\Program Files\Ruddr\ruddr.exe',
        run: (_) async => (
          code: 1,
          out: 'network Private\nread\n',
          err: 'No application filter matches the program.',
        ),
      );

      final read = await firewall.read(12);

      expect(read, (let: WifiLet.unasked, public: false));
    },
  );

  test(
    "Given PowerShell's words for a Wi-Fi marked Private that stop short of the script's last line, as a query that failed leaves them, "
    'when the app reads its firewall, '
    "then the read fails with PowerShell's words.",
    () async {
      final firewall = WindowsFirewall(
        app: r'C:\Program Files\Ruddr\ruddr.exe',
        run: (_) async =>
            (code: 1, out: 'network Private\n', err: 'Access is denied.'),
      );

      final failed = await firewall
          .read(12)
          .then<Object?>((read) => read, onError: (Object error) => error);

      expect(failed.toString(), 'Access is denied.');
    },
  );
}
