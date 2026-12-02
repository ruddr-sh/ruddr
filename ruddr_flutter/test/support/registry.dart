import 'package:ruddr_flutter/src/shell/sign_in_start.dart';

// Windows' registry as the tests keep it (A195): HKEY_CURRENT_USER's keys
// in memory, so that no test writes the owner's Run key, and Startup apps'
// switch as Windows writes it.

/// The Run key, whose values Startup apps lists.
const runKey = r'Software\Microsoft\Windows\CurrentVersion\Run';

/// Where Windows keeps each of Startup apps' switches, by its entry's name.
const switchesKey =
    r'Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run';

/// A switch Startup apps set off: 3, then when it was switched.
const switchedOff = [3, 0, 0, 0, 106, 46, 145, 76, 91, 98, 220, 1];

/// HKEY_CURRENT_USER as a test keeps it: each key's values, by name; one
/// that [refuses] throws as Windows refuses a write.
class MemoryRegistry implements Registry {
  MemoryRegistry({this.refuses = false});

  final bool refuses;

  final _keys = <String, Map<String, Object>>{};

  /// Sets [name] in [key] to [value], a string or bytes, as Windows or the
  /// owner set it before the test.
  void seed(String key, String name, Object value) =>
      (_keys[key] ??= {})[name] = value;

  /// What [name] in [key] holds; null for none.
  Object? valueOf(String key, String name) => _keys[key]?[name];

  @override
  void write(String key, String name, String value) {
    // ERROR_ACCESS_DENIED.
    if (refuses) throw const RegistryFailed(5);
    seed(key, name, value);
  }
}
