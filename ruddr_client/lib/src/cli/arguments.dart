import 'package:args/args.dart';
import 'package:args/command_runner.dart';

/// The original CLI accepts literal positional values (including `--help`),
/// rejects repeated flags, and gives --who all names up to the next long flag.
/// Normalize that grammar before cli_tools parses and dispatches the command.
/// This keeps args' extra syntaxes, help and option permutation out of the wire
/// contract while letting its registered options produce the actual ArgResults.
final class ArgumentShape {
  const ArgumentShape({
    this.positional = const [],
    this.options = const {},
    this.rest,
    this.minimumRest = 0,
    this.intermixed = false,
    this.validate,
  });

  final List<String> positional;
  final Map<String, CliOption> options;
  final String? rest;
  final int minimumRest;
  final bool intermixed;
  final void Function(List<String> raw, CliArguments args)? validate;

  void register(ArgParser parser) {
    for (final MapEntry(:key, :value) in options.entries) {
      switch (value) {
        case CliOption.flag:
          parser.addFlag(key, negatable: false);
        case CliOption.value:
          parser.addOption(key);
        case CliOption.names || CliOption.remainder:
          parser.addMultiOption(key, splitCommas: false);
      }
    }
  }

  /// Returns each option and value as separate tokens, followed by `--` and
  /// the positional values. args rejects CR/LF in attached `--key=value`
  /// tokens; a separate value preserves those bytes, including leading dashes.
  PreparedArguments prepare(List<String> raw) {
    final normalized = <String>[];
    final values = <String>[];
    final seen = <String>{};
    final emptyLists = <String>{};
    var i = 0;
    if (!intermixed) {
      requireArguments(raw.length >= positional.length);
      values.addAll(raw.take(positional.length));
      i = positional.length;
      if (rest != null) {
        values.addAll(raw.skip(i));
        i = raw.length;
      }
    }
    while (i < raw.length) {
      final token = raw[i++];
      final key = token.startsWith('--') ? token.substring(2) : '';
      final option = options[key];
      if (option == null) {
        requireArguments(intermixed && !token.startsWith('--'));
        values.add(token);
        continue;
      }
      requireArguments(seen.add(key));
      switch (option) {
        case CliOption.flag:
          normalized.add('--$key');
        case CliOption.value:
          requireArguments(i < raw.length);
          normalized
            ..add('--$key')
            ..add(raw[i++]);
        case CliOption.names || CliOption.remainder:
          final names = <String>[];
          while (i < raw.length &&
              (option == CliOption.remainder || !raw[i].startsWith('--'))) {
            names.add(raw[i++]);
          }
          if (option == CliOption.remainder) requireArguments(names.isNotEmpty);
          if (names.isEmpty) emptyLists.add(key);
          for (final name in names) {
            normalized
              ..add('--$key')
              ..add(name);
          }
      }
    }
    requireArguments(
      rest == null
          ? values.length == positional.length
          : values.length >= positional.length + minimumRest,
    );
    return PreparedArguments([...normalized, '--', ...values], emptyLists);
  }
}

enum CliOption { flag, value, names, remainder }

final class PreparedArguments {
  const PreparedArguments(this.normalized, this.emptyLists);

  final List<String> normalized;
  final Set<String> emptyLists;
}

final class CliArguments {
  const CliArguments(this.results, this.emptyLists);

  final ArgResults results;
  final Set<String> emptyLists;

  String operator [](int index) => results.rest[index];
  List<String> tail(int start) => results.rest.skip(start).toList();
  String? value(String key) => results.option(key);
  bool flag(String key) => results.flag(key);
  List<String>? names(String key) =>
      results.wasParsed(key) || emptyLists.contains(key)
      ? results.multiOption(key)
      : null;
}

void requireArguments(bool valid) {
  if (!valid) throw UsageException('', '');
}
