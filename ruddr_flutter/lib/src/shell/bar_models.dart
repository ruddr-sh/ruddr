import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../model/chat.dart';
import 'window_place.dart';

// Which models' own windows the status bar leaves out (subscriptions.md,
// *Providers*; the providers page's n4 and n8): each model's row in
// Providers has an eye, which shows or hides its figure on the bar, as you
// left it, which this device keeps between starts, as it keeps whether
// code wraps. Each shows until you hide it.

/// A model's own window, by its vendor and its name, as Fable is Claude's.
typedef BarModel = (AgentKind, String);

/// The file this device keeps the models hidden from the status bar in,
/// beside the window's other files ([keptFileHere]).
class BarModelsFile {
  BarModelsFile(this.file);

  final File file;

  /// `bar_models.json` where the app keeps its files on this device. None
  /// without a folder for it.
  static BarModelsFile? here() => switch (keptFileHere('bar_models.json')) {
    final file? => BarModelsFile(file),
    null => null,
  };

  /// The models kept hidden; none while none is kept, or what's kept can't
  /// be read as them.
  Future<Set<BarModel>> read() async {
    try {
      return decode(await file.readAsString());
    } on FileSystemException {
      // None kept yet.
      return const {};
    }
  }

  /// Keeps [hidden], whole or not at all ([writeWhole]).
  Future<void> write(Set<BarModel> hidden) => writeWhole(file, encode(hidden));

  /// [kept] as the models it hides; none for what names none.
  static Set<BarModel> decode(String kept) {
    try {
      if (jsonDecode(kept) case {'hidden': final Map<String, Object?> hidden}) {
        return {
          for (final MapEntry(key: vendor, value: models) in hidden.entries)
            if (models case final List<Object?> names)
              for (final name in names)
                if (name case final String name) (AgentKind(vendor), name),
        };
      }
    } on FormatException {
      // Not a list of models.
    }
    return const {};
  }

  static String encode(Set<BarModel> hidden) => jsonEncode({
    'hidden': {
      for (final vendor in {for (final (vendor, _) in hidden) vendor})
        vendor.name: [
          for (final (each, name) in hidden)
            if (each == vendor) name,
        ]..sort(),
    },
  });
}

/// Where this device keeps the models hidden from the status bar, which
/// `main` sets; none in tests, unless one gives it.
final barModelsFileProvider = Provider<BarModelsFile?>((ref) => null);

/// The models hidden from the status bar as the window starts, as kept
/// ([BarModelsFile]), which `main` sets.
final barModelsHiddenAtStartProvider = Provider<Set<BarModel>>(
  (ref) => const {},
);

/// The models whose own windows the status bar leaves out, kept for the
/// next window.
final barModelsHiddenProvider =
    NotifierProvider<BarModelsHidden, Set<BarModel>>(BarModelsHidden.new);

class BarModelsHidden extends Notifier<Set<BarModel>> {
  /// The keeping of each change so far, in turn.
  Future<void> _kept = Future.value();

  @override
  Set<BarModel> build() => ref.read(barModelsHiddenAtStartProvider);

  /// Hides [model]'s figure from the status bar, or shows it again, kept
  /// for the next window.
  void toggle(BarModel model) {
    final hidden = {...state};
    if (!hidden.remove(model)) hidden.add(model);
    state = Set.unmodifiable(hidden);
    final file = ref.read(barModelsFileProvider);
    if (file == null) return;
    _kept = _kept.then((_) => file.write(hidden)).catchError((Object _) {});
  }

  /// Once every change so far is kept.
  @visibleForTesting
  Future<void> kept() => _kept;
}
