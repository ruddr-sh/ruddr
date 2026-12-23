import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../theme/form_factor.dart';
import '../widgets/glyph.dart';
import 'mac_send_key.dart';
import 'window_place.dart';

// The app's theme on the desktop (navigation.md, *Ctrl+Shift+L turns the
// theme*): Auto, which follows the system, then Light, then Dark, and Auto
// again, Ctrl+Shift+L stepping on from anywhere in the window; the
// window's foot says which for a moment, since Auto can look like the one
// before. The choice is the device's, and pages and sites take it too. The
// phone keeps following the system.

/// A theme the device can keep, in the order Ctrl+Shift+L steps through
/// them.
enum ThemeChoice {
  auto(ThemeMode.system, 'Theme follows the system'),
  light(ThemeMode.light, 'Light theme'),
  dark(ThemeMode.dark, 'Dark theme');

  const ThemeChoice(this.mode, this.words);

  /// What the app's theme follows under it.
  final ThemeMode mode;

  /// What the window's foot says as it's turned to.
  final String words;

  /// The one Ctrl+Shift+L turns to from it: Auto after Dark.
  ThemeChoice get next => values[(index + 1) % values.length];

  /// The theme it draws while the system's is [system].
  Brightness drawn(Brightness system) => switch (this) {
    auto => system,
    light => Brightness.light,
    dark => Brightness.dark,
  };

  /// The kit's sun or moon, for the theme it draws while the system's is
  /// [system].
  GlyphData glyph(Brightness system) => switch (drawn(system)) {
    Brightness.light => Glyphs.sun,
    Brightness.dark => Glyphs.moon,
  };
}

/// The file this device keeps its theme in, beside the window's other
/// files ([keptFileHere]).
class ThemeChoiceFile {
  ThemeChoiceFile(this.file);

  final File file;

  /// `theme.json` where the app keeps its files on this device. None
  /// without a folder for it.
  static ThemeChoiceFile? here() => switch (keptFileHere('theme.json')) {
    final file? => ThemeChoiceFile(file),
    null => null,
  };

  /// The theme as kept; Auto while none is, or what's kept can't be read
  /// as one.
  Future<ThemeChoice> read() async {
    try {
      return decode(await file.readAsString());
    } on FileSystemException {
      // None kept yet.
      return ThemeChoice.auto;
    }
  }

  /// Keeps [choice], whole or not at all ([writeWhole]).
  Future<void> write(ThemeChoice choice) => writeWhole(file, encode(choice));

  /// [kept] as a theme; Auto for what names none.
  static ThemeChoice decode(String kept) {
    try {
      if (jsonDecode(kept) case {'theme': final String name}) {
        return ThemeChoice.values.asNameMap()[name] ?? ThemeChoice.auto;
      }
    } on FormatException {
      // Not a choice.
    }
    return ThemeChoice.auto;
  }

  static String encode(ThemeChoice choice) =>
      jsonEncode({'theme': choice.name});
}

/// What a window starts with of the theme [file] keeps, which `main` puts
/// in its scope: where the device keeps it, and the theme kept, Auto while
/// none is; with no file, as on the phone, Auto, kept nowhere.
Future<List<Override>> keptTheme(ThemeChoiceFile? file) async => [
  themeChoiceFileProvider.overrideWithValue(file),
  themeChoiceAtStartProvider.overrideWithValue(
    await file?.read() ?? ThemeChoice.auto,
  ),
];

/// Where this device keeps its theme, which `main` sets on the desktop;
/// none on the phone, which follows the system, nor in tests, unless one
/// gives it.
final themeChoiceFileProvider = Provider<ThemeChoiceFile?>((ref) => null);

/// The theme as the window starts, as kept ([ThemeChoiceFile]), which
/// `main` sets: Auto until you turn it.
final themeChoiceAtStartProvider = Provider<ThemeChoice>(
  (ref) => ThemeChoice.auto,
);

/// The app's theme on this device, kept for the next window.
final themeChoiceProvider = NotifierProvider<ThemeChoices, ThemeChoice>(
  ThemeChoices.new,
);

class ThemeChoices extends Notifier<ThemeChoice> {
  /// The keeping of each turn so far, in turn.
  Future<void> _kept = Future.value();

  @override
  ThemeChoice build() {
    final choice = ref.read(themeChoiceAtStartProvider);
    _toWindow(choice);
    return choice;
  }

  /// Turns the theme to the next ([ThemeChoice.next]), kept for the next
  /// window, the window's foot saying it ([themeSaidProvider]).
  void turn() {
    final choice = state = state.next;
    _toWindow(choice);
    ref.read(themeSaidProvider.notifier).say(choice);
    final file = ref.read(themeChoiceFileProvider);
    if (file == null) return;
    _kept = _kept.then((_) => file.write(choice)).catchError((Object _) {});
  }

  /// Once every turn so far is kept.
  @visibleForTesting
  Future<void> kept() => _kept;

  /// Has a Mac's window take [choice] as its appearance ([MacAppearance]),
  /// as the window starts and at each turn.
  void _toWindow(ThemeChoice choice) =>
      unawaited(ref.read(macAppearanceProvider)?.take(choice));
}

/// A Mac's window, its appearance the theme the device keeps, as the app's
/// own runner sets it (`macos/Runner/MainFlutterWindow.swift`; A374): aqua
/// for Light, darkAqua for Dark, and the system's under Auto. A WKWebView
/// takes its pages' `prefers-color-scheme` from its window's appearance
/// alone, so a page's and a site's view draw in the app's theme, not the
/// system's (navigation.md, *Ctrl+Shift+L turns the theme*).
class MacAppearance {
  const MacAppearance();

  /// Has the window take [choice]'s appearance: `theme`, with its name, on
  /// the app's first channel into its runner ([MacSendKey.channel]).
  Future<void> take(ThemeChoice choice) =>
      MacSendKey.channel.invokeMethod<void>('theme', choice.name);
}

/// A Mac's window, which `main` sets on a Mac; none elsewhere, as on
/// Windows, where each page's and site's view is told the app's scheme
/// itself, nor in tests, unless one gives it.
final macAppearanceProvider = Provider<MacAppearance?>((ref) => null);

/// The theme the window's foot says it turned to, for [ThemeSaid.shownFor]
/// after the turn; null once that passed, or before any.
final themeSaidProvider = NotifierProvider<ThemeSaid, ThemeChoice?>(
  ThemeSaid.new,
);

class ThemeSaid extends Notifier<ThemeChoice?> {
  /// How long the foot says it.
  static const shownFor = Duration(seconds: 3);

  Timer? _going;

  @override
  ThemeChoice? build() {
    ref.onDispose(() => _going?.cancel());
    return null;
  }

  /// Says [choice] for [shownFor], in place of the one said before, if one
  /// still was.
  void say(ThemeChoice choice) {
    _going?.cancel();
    state = choice;
    _going = Timer(shownFor, () => state = null);
  }
}

/// Does what Ctrl+Shift+L does in the window ([Keys.theme]): turns the
/// theme to the next. Nothing on the phone, which follows the system.
void turnTheme(WidgetRef ref) {
  if (ref.read(onPhoneProvider)) return;
  ref.read(themeChoiceProvider.notifier).turn();
}
