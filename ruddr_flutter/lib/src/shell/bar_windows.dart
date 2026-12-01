import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../model/agents.dart';
import '../model/chat.dart';
import '../model/machine.dart';
import 'machine_state.dart' show BarWindow, barReadingOf;
import 'window_place.dart';

// Which windows the status bar leaves out (other-agents.md, *Usage, read
// alike*; subscriptions.md, *Providers*): each window's row in Providers
// has an eye, which puts its figure on the bar or takes it off, as you left
// it, which this device keeps between starts, as it keeps whether code
// wraps. Every window stands on the bar until you take it off, each
// agent's week leading.

/// One of an agent's windows, by its agent and its name, as its row in
/// Providers says it: Claude's `5 h` or `Fable · week`. One kept before
/// A192 names a model's window by its own name alone, as `Fable`.
typedef KeptWindow = (AgentKind, String);

/// The file this device keeps the windows taken off the status bar in,
/// beside the window's other files ([keptFileHere]): `bar_models.json`,
/// where A167 kept the models' it hid.
class BarWindowsFile {
  BarWindowsFile(this.file);

  final File file;

  /// `bar_models.json` where the app keeps its files on this device. None
  /// without a folder for it.
  static BarWindowsFile? here() => switch (keptFileHere('bar_models.json')) {
    final file? => BarWindowsFile(file),
    null => null,
  };

  /// The windows kept off; none while none is kept, or what's kept can't
  /// be read as them.
  Future<Set<KeptWindow>> read() async {
    try {
      return decode(await file.readAsString());
    } on FileSystemException {
      // None kept yet.
      return const {};
    }
  }

  /// Keeps [hidden], whole or not at all ([writeWhole]).
  Future<void> write(Set<KeptWindow> hidden) =>
      writeWhole(file, encode(hidden));

  /// [kept] as the windows it keeps off; none for what names none.
  static Set<KeptWindow> decode(String kept) {
    try {
      if (jsonDecode(kept) case {'hidden': final Map<String, Object?> hidden}) {
        return {
          for (final MapEntry(key: vendor, value: windows) in hidden.entries)
            if (windows case final List<Object?> names)
              for (final name in names)
                if (name case final String name) (AgentKind(vendor), name),
        };
      }
    } on FormatException {
      // Not a list of windows.
    }
    return const {};
  }

  static String encode(Set<KeptWindow> hidden) => jsonEncode({
    'hidden': {
      for (final vendor in {for (final (vendor, _) in hidden) vendor})
        vendor.name: [
          for (final (each, name) in hidden)
            if (each == vendor) name,
        ]..sort(),
    },
  });
}

/// Where this device keeps the windows taken off the status bar, which
/// `main` sets; none in tests, unless one gives it.
final barWindowsFileProvider = Provider<BarWindowsFile?>((ref) => null);

/// The windows taken off the status bar as the window starts, as kept
/// ([BarWindowsFile]), which `main` sets.
final barWindowsHiddenAtStartProvider = Provider<Set<KeptWindow>>(
  (ref) => const {},
);

/// The windows the status bar leaves out, kept for the next window.
final barWindowsHiddenProvider =
    NotifierProvider<BarWindowsHidden, Set<KeptWindow>>(BarWindowsHidden.new);

/// Whether [agent] stands on the status bar with [hidden] kept off: it
/// keeps a window there, or has none read yet, which reads –.
bool keepsAny(Machine machine, AgentDescriptor agent, Set<KeptWindow> hidden) {
  final windows = barReadingOf(machine, agent).windows;
  return windows.isEmpty ||
      windows.any((window) => !keptOff(hidden, agent.kind, window));
}

/// Whether [hidden] keeps [agent]'s [window] off the status bar: by its
/// name, or as A167 kept a model's, by its own name alone.
bool keptOff(Set<KeptWindow> hidden, AgentKind agent, BarWindow window) =>
    hidden.contains((agent, window.name)) ||
    (window.own != null && hidden.contains((agent, window.own!)));

class BarWindowsHidden extends Notifier<Set<KeptWindow>> {
  /// The keeping of each change so far, in turn.
  Future<void> _kept = Future.value();

  @override
  Set<KeptWindow> build() => ref.read(barWindowsHiddenAtStartProvider);

  /// Takes [agent]'s [window] off the status bar, or puts it back on, kept
  /// for the next window: one A167 kept off by its own name comes back
  /// whole.
  void toggle(AgentKind agent, BarWindow window) {
    final hidden = {...state};
    if (keptOff(hidden, agent, window)) {
      hidden
        ..remove((agent, window.name))
        ..remove((agent, window.own));
    } else {
      hidden.add((agent, window.name));
    }
    state = Set.unmodifiable(hidden);
    final file = ref.read(barWindowsFileProvider);
    if (file == null) return;
    _kept = _kept.then((_) => file.write(hidden)).catchError((Object _) {});
  }

  /// Once every change so far is kept.
  @visibleForTesting
  Future<void> kept() => _kept;
}
