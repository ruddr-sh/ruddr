import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/licences_view.dart';
import 'package:ruddr_flutter/src/widgets/control.dart';
import 'package:ruddr_flutter/src/widgets/glide_list.dart';

import 'motion.dart';
import 'release_fixtures.dart' show inSheet;

// What Ruddr is made with, as Flutter's LicenseRegistry holds it
// (changelog.md, *Licences*; design page 107).

/// Has the registry hold [entries] alone, until the test ends, in place of
/// what the build's packages bring.
void registryHolds(List<LicenseEntry> entries) {
  LicenseRegistry.reset();
  addTearDown(LicenseRegistry.reset);
  LicenseRegistry.addLicense(() => Stream.fromIterable(entries));
}

/// An entry of the registry: [text], over the parts it covers, [names].
LicenseEntry licensed(List<String> names, String text) =>
    LicenseEntryWithLineBreaks(names, text);

/// The licences' own texts, as far as each is known by, after a copyright
/// line where they have one.
abstract final class LicenceTexts {
  static String mit(String holder) =>
      '''
MIT License

Copyright (c) 2026 $holder

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.''';

  static const _bsd = '''
Redistribution and use in source and binary forms, with or without
modification, are permitted provided that the following conditions are met:

1. Redistributions of source code must retain the above copyright notice, this
   list of conditions and the following disclaimer.

2. Redistributions in binary form must reproduce the above copyright notice,
   this list of conditions and the following disclaimer in the documentation
   and/or other materials provided with the distribution.''';

  static String bsd2(String holder) => 'Copyright (c) 2026, $holder\n\n$_bsd';

  static String bsd3(String holder) =>
      '''
${bsd2(holder)}

3. Neither the name of the copyright holder nor the names of its contributors
   may be used to endorse or promote products derived from this software
   without specific prior written permission.''';

  static const apache = '''
                                 Apache License
                           Version 2.0, January 2004
                        http://www.apache.org/licenses/

   TERMS AND CONDITIONS FOR USE, REPRODUCTION, AND DISTRIBUTION''';

  static const unlicense = '''
This is free and unencumbered software released into the public domain.''';

  static const epl = '''
Eclipse Public License - v 2.0

THE ACCOMPANYING PROGRAM IS PROVIDED UNDER THE TERMS OF THIS ECLIPSE PUBLIC
LICENSE ("AGREEMENT").''';

  /// Geist's, as page 107 draws it.
  static const geist = '''
Copyright 2024 The Geist Project Authors (https://github.com/vercel/geist-font.git)

This Font Software is licensed under the SIL Open Font License, Version 1.1.
This license is copied below, and is also available with a FAQ at:
https://openfontlicense.org''';

  /// One that lets you choose, as many of iroh's crates have.
  static final either =
      '''
Licensed under either of the two below, at your option.

${mit('Ada')}

$apache''';
}

/// Page 107's parts, as the registry holds them, in no order.
final pageLicences = [
  licensed(['mermaid_core'], LicenceTexts.mit('The mermaid_core authors')),
  licensed(['iroh'], LicenceTexts.either),
  licensed(['Geist'], LicenceTexts.geist),
  licensed([
    'JetBrains Mono',
  ], LicenceTexts.geist.replaceFirst('The Geist', 'The JetBrains Mono')),
  licensed([
    'flutter',
    'firebase_messaging',
    'mobile_scanner',
  ], LicenceTexts.bsd3('The authors')),
  licensed(['elk'], LicenceTexts.mit('The elk authors')),
  licensed(['elk'], LicenceTexts.epl),
  licensed(['cryptography'], LicenceTexts.apache),
];

/// Presses each of [words] in the sheet in turn, letting what it moves come
/// to rest: `Licences`, then a part's name, as far as the test goes.
Future<void> pressInSheet(WidgetTester tester, List<String> words) async {
  for (final each in words) {
    await tester.tap(inSheet(each));
    await settle(tester);
  }
}

/// Licences' scroll, in its sheet.
final licencesScroll = find
    .ancestor(
      of: find.descendant(
        of: find.byType(LicencesView),
        matching: find.byType(GlideList),
      ),
      matching: find.byType(Scrollable),
    )
    .first;

/// The [n]th part of a long registry, by its name, and in its order.
String partNamed(int n) => 'part ${'$n'.padLeft(3, '0')}';

/// A registry of [count] parts under MIT, [partNamed].
List<LicenseEntry> manyParts(int count) => [
  for (var n = 0; n < count; n++)
    licensed([partNamed(n)], LicenceTexts.mit('Author $n')),
];

/// The row of the part called [name] in Licences.
Finder partRow(String name) =>
    find.ancestor(of: inSheet(name), matching: find.byType(Control)).first;

/// What the row of the part called [name] says at its end; null for one
/// that says nothing there.
String? licenceSaid(WidgetTester tester, String name) {
  final said = [
    for (final text in tester.widgetList<Text>(
      find.descendant(of: partRow(name), matching: find.byType(Text)),
    ))
      text.data,
  ];
  return switch (said) {
    [_] => null,
    [_, final licence] => licence,
    _ => throw StateError('More than a name and a licence: $said'),
  };
}
