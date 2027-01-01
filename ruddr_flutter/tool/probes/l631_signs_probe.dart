/// The signs of L631 as this system draws them, in the app's own type: in
/// prose, in code and in a terminal, each beside the same line with no sign.
/// It draws them once, prints the picture as base64 between `SIGNS<` and
/// `>SIGNS`, and ends. tool/ci/look_signs.sh runs it on each system.
// Its words go where each system's log takes them.
// ignore_for_file: avoid_print
library;

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/theme/tokens.dart';
import 'package:xterm2/xterm.dart' as xterm;

/// An emoji by itself, one as text by U+FE0E, and text by itself.
const _signs = '✅ ❌ ⭐ ⏳ ⚡ 🎉 | ✅\uFE0E ❌\uFE0E ⚡\uFE0E | ✔ ✖ ⚠ ⏺ ✳ ❯';

/// The app's terminal's line height (shell/live_terminal.dart).
const _terminalHeight = 1.2;

final _picture = GlobalKey();

Future<void> main() async {
  runApp(const _Page());
  // The system's font for a sign may come a frame after the sign.
  await Future<void>.delayed(const Duration(seconds: 3));
  final boundary =
      _picture.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final image = await boundary.toImage(pixelRatio: 2);
  final png = (await image.toByteData(format: ui.ImageByteFormat.png))!;
  final words = base64.encode(png.buffer.asUint8List());
  // In lines short enough for each system's log to keep whole.
  print('SIGNS<');
  for (var at = 0; at < words.length; at += 400) {
    print('SIGN:${words.substring(at, (at + 400).clamp(0, words.length))}');
  }
  print('>SIGNS');
  await Future<void>.delayed(const Duration(seconds: 1));
  exit(0);
}

class _Page extends StatefulWidget {
  const _Page();

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> {
  final _terminal = xterm.Terminal();

  @override
  void initState() {
    super.initState();
    _terminal
      ..resize(60, 3)
      ..write('$_signs\r\n|1234567890|\r\n✅|⏺|');
  }

  /// [words] in [family], on a ground as tall as their line.
  Widget _line(String family, String words) => ColoredBox(
    color: const Color(0xFFE4ECFF),
    child: Text(
      words,
      style: TextStyle(
        fontFamily: family,
        fontFamilyFallback: Fonts.fallback,
        fontSize: FontSizes.m,
        height: Fonts.height,
        color: const Color(0xFF191A1E),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    home: Material(
      color: Colors.white,
      child: Align(
        alignment: Alignment.topLeft,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: RepaintBoundary(
            key: _picture,
            child: ColoredBox(
              color: Colors.white,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 6,
                  children: [
                    Text(Platform.operatingSystemVersion),
                    for (final family in [Fonts.ui, Fonts.code]) ...[
                      _line(family, '$family: no sign'),
                      _line(family, '$family: $_signs'),
                    ],
                    SizedBox(
                      width: 620,
                      height: 60,
                      child: xterm.TerminalView(
                        _terminal,
                        autoResize: false,
                        readOnly: true,
                        textStyle: const xterm.TerminalStyle(
                          fontSize: FontSizes.m,
                          height: _terminalHeight,
                          fontFamily: Fonts.mono,
                          fontFamilyFallback: Fonts.fallback,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
