import 'dart:io';

// The guard on where the app opens the server's streams (S446; A783): each on the
// streams' own connection, through `_watched` or `_yours`, so that it waits for the
// pairing, ends as the network changes and follows the server where it's found. One
// on the calls' connection stands still there, as a project's terminals did.

/// A member of the client's that gives a stream, by its name, whatever the stream tells.
final _stream = RegExp(
  r'^\s*(?:@\w+\s+)*Stream<[\s\S]*?>\s+(?:get\s+)?(\w+)(?:<\w+>)?\s*(?:\(|=>|\{|async)',
);

/// How a watch opens.
final _asWatch = RegExp(
  r'\b(?:_watched|_yours)(?:<[^()]*>)?\(\s*\(\)\s*=>\s*streams\.',
);

/// The calls' connection.
final _calls = RegExp(r'\b_?client\b');

final _comment = RegExp(r'//[^\n]*');

/// Between a class's members, as `dart format` leaves them.
final _members = RegExp(r'\n\s*\n(?=  \S)');

/// The streams that [source], of the app's client, opens otherwise than a watch, each
/// by its method, in the order it has them: whatever it does instead, so that one
/// opened in a way the guard doesn't know is among them. Its own helpers, whose names
/// begin with `_`, are read where a stream of its uses them.
List<String> streamsOpenedOtherwise(String source) => [
  for (final member in source.replaceAll(_comment, '').split(_members))
    if (_stream.firstMatch(member)?.group(1) case final name?
        when !name.startsWith('_') &&
            (!_asWatch.hasMatch(member) || _calls.hasMatch(member)))
      name,
];

/// The same of the app's client as it is.
List<String> streamsTheAppOpensOtherwise() => streamsOpenedOtherwise(
  File(
    'lib/src/backend/server_api.dart',
  ).readAsStringSync().split('class ClientApi implements ServerApi').last,
);
