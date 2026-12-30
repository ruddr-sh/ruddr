import 'dart:collection';
import 'dart:io';

import 'package:ruddr_server/server.dart' as server;
import 'package:ruddr_server/src/generated/protocol.dart' show NoteView;
import 'package:serverpod/serverpod.dart';

import 'whole_file.dart';

/// The server's own start as one older than the app (A642): it lacks what
/// `LACKS` names, apart by commas, each a call or a stream by its endpoint and
/// its method, as `notes.setTitle`, or a whole endpoint, as `pictures`. What
/// is asked of it goes through Serverpod's own dispatch, which answers as an
/// older release's does; it says each time that it was asked for one it lacks
/// ([_LacksMethods]). What it does answer says no more than that release's did
/// ([_answersAsThen]). Once they're gone, it writes `older` to its folder. With
/// none, it is the server as it is, as after its update.
Future<void> main(List<String> args) async {
  final pod = await server.run(args);
  final lacks = {
    for (final name in (Platform.environment['LACKS'] ?? '').split(','))
      if (name.isNotEmpty) name,
  };
  final connectors = pod.endpoints.connectors;
  for (final name in lacks) {
    if (!connectors.values.any((each) => _has(each, name))) {
      stderr.writeln('older: the server has no $name to lack');
      exit(64);
    }
  }
  for (final MapEntry(key: name, value: connector)
      in connectors.entries.toList()) {
    if (lacks.contains(name)) {
      connectors.remove(name);
      continue;
    }
    connectors[name] = EndpointConnector(
      name: connector.name,
      endpoint: connector.endpoint,
      methodConnectors: _LacksMethods(connector, lacks),
    );
  }
  await writeWhole('older', lacks.join('\n'));
}

/// Whether [connector]'s endpoint is [name], or has the method it names.
bool _has(EndpointConnector connector, String name) =>
    name == connector.name ||
    connector.methodConnectors.keys.any(
      (method) => name == '${connector.name}.$method',
    );

/// [EndpointConnector.methodConnectors] of one endpoint but for those that the
/// server lacks, each ask for one of them said on its output, as
/// `lacks notes.setTitle`.
class _LacksMethods extends MapView<String, EndpointMethodConnector> {
  _LacksMethods(EndpointConnector whole, Set<String> lacks)
    : _endpoint = whole.name,
      _lacks = lacks,
      super({
        for (final MapEntry(:key, :value) in whole.methodConnectors.entries)
          if (!lacks.contains('${whole.name}.$key'))
            key: _answersAsThen(value, lacks),
      });

  final String _endpoint;
  final Set<String> _lacks;

  @override
  EndpointMethodConnector? operator [](Object? key) {
    final call = '$_endpoint.$key';
    if (_lacks.contains(call)) stdout.writeln('lacks $call');
    return super[key];
  }
}

/// [method] of a server that lacks [lacks], answering as that one did. One from
/// before a note's title and words had calls of their own (A608) says neither
/// which of its note's pictures each is nor its revision, which came with them,
/// nor whose write each part is, which came later (S832).
EndpointMethodConnector _answersAsThen(
  EndpointMethodConnector method,
  Set<String> lacks,
) {
  if (method is! MethodConnector || !lacks.contains('notes.setTitle')) {
    return method;
  }
  NoteView then(NoteView note) => note.copyWith(
    placements: null,
    rev: null,
    titleWrite: null,
    wordsWrite: null,
  );
  return MethodConnector(
    name: method.name,
    params: method.params,
    returnsVoid: method.returnsVoid,
    call: (session, params) async =>
        switch (await method.call(session, params)) {
          final NoteView note => then(note),
          final List<NoteView> notes => [for (final note in notes) then(note)],
          final answer => answer,
        },
  );
}
