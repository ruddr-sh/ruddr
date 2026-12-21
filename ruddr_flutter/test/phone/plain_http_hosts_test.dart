import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:xml/xml.dart';

// The hosts a phone's web view may load plain HTTP from (SPEC §13; S548):
// Android's network security config and the iPhone's App Transport
// Security name the same, the tailnet's *.ts.net, 127.0.0.1 and
// localhost, and let no other host through.

/// The plain HTTP hosts a runner names: each by its name and whether its
/// subdomains go with it, and whether it lets any other host through.
typedef PlainHosts = ({Set<(String, bool)> hosts, bool others});

/// Android's, as its network security config names them.
PlainHosts _android() {
  final config = XmlDocument.parse(
    File(
      'android/app/src/main/res/xml/network_security_config.xml',
    ).readAsStringSync(),
  );
  bool plain(XmlElement element) =>
      element.getAttribute('cleartextTrafficPermitted') == 'true';
  return (
    hosts: {
      for (final domains in config.findAllElements('domain-config'))
        if (plain(domains))
          for (final domain in domains.findElements('domain'))
            (
              domain.innerText.trim(),
              domain.getAttribute('includeSubdomains') == 'true',
            ),
    },
    others: config.findAllElements('base-config').any(plain),
  );
}

/// The iPhone's, as its Info.plist's App Transport Security names them.
PlainHosts _iPhone() {
  final plist = XmlDocument.parse(
    File('ios/Runner/Info.plist').readAsStringSync(),
  );
  // A plist's dict holds each key's element before its value's.
  Map<String, XmlElement> entries(XmlElement? dict) {
    final children = dict?.childElements.toList() ?? const [];
    return {
      for (var at = 0; at + 1 < children.length; at += 2)
        children[at].innerText: children[at + 1],
    };
  }

  bool yes(XmlElement? value) => value?.name.local == 'true';
  final security = entries(
    entries(plist.rootElement.childElements.single)['NSAppTransportSecurity'],
  );
  return (
    hosts: {
      for (final MapEntry(key: host, value: exception) in entries(
        security['NSExceptionDomains'],
      ).entries)
        if (yes(entries(exception)['NSExceptionAllowsInsecureHTTPLoads']))
          (host, yes(entries(exception)['NSIncludesSubdomains'])),
    },
    others: [
      'NSAllowsArbitraryLoads',
      'NSAllowsArbitraryLoadsInWebContent',
      'NSAllowsArbitraryLoadsForMedia',
      'NSAllowsLocalNetworking',
    ].any((key) => yes(security[key])),
  );
}

void main() {
  test(
    "Given Android's network security config and the iPhone's App Transport Security, "
    'when each is read for the hosts its web view may load plain HTTP from, '
    "then both name the tailnet's *.ts.net, 127.0.0.1 and localhost alone, and let no other host through (S548).",
    () {
      final android = _android();
      final iPhone = _iPhone();

      expect(
        {
          'android': [android.hosts, android.others],
          'iPhone': [iPhone.hosts, iPhone.others],
        },
        {
          'android': [
            {('ts.net', true), ('127.0.0.1', false), ('localhost', false)},
            false,
          ],
          'iPhone': [
            {('ts.net', true), ('127.0.0.1', false), ('localhost', false)},
            false,
          ],
        },
      );
    },
  );
}
