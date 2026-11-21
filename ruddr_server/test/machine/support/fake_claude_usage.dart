// A stand-in for a headless Claude answering control requests (S145), run
// as `dart fake_claude_usage.dart <account.json> [its flags…]`: stream-json
// lines on its input and output, for the account `account.json` holds,
// never Claude's own:
//
// - `rate_limits`: what `get_usage` answers as its plan's windows;
// - `fails`: `exit` to end at `get_usage`, before answering it, `refuse` to
//   answer it with an error.
//
// Each control request's subtype goes on a line of `account.json.calls`, and
// the folder it runs in, with what that holds, to `account.json.folder`. It
// prints a line of no JSON first, as a login shell's profile may.
import 'dart:convert';
import 'dart:io';

Future<void> main(List<String> args) async {
  final file = File(args.first);
  final folder = Directory.current;
  File('${file.path}.folder').writeAsStringSync(
    jsonEncode({
      'path': folder.path,
      'holds': [for (final entry in folder.listSync()) entry.path],
    }),
  );
  final calls = File('${file.path}.calls');
  stdout.writeln('Welcome back to your shell.');
  void answer(String id, Map<String, Object?> response) => stdout.writeln(
    jsonEncode({
      'type': 'control_response',
      'response': {'request_id': id, ...response},
    }),
  );
  await for (final line
      in stdin.transform(utf8.decoder).transform(const LineSplitter())) {
    final message = jsonDecode(line) as Map<String, Object?>;
    if (message['type'] != 'control_request') continue;
    final id = message['request_id'] as String;
    final request = message['request'] as Map<String, Object?>;
    final subtype = request['subtype'] as String;
    calls.writeAsStringSync('$subtype\n', mode: FileMode.append);
    final account = jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
    switch (subtype) {
      case 'initialize':
        answer(id, {
          'subtype': 'success',
          'response': {'commands': <Object?>[]},
        });
      case 'get_usage':
        switch (account['fails']) {
          case 'exit':
            exit(1);
          case 'refuse':
            answer(id, {'subtype': 'error', 'error': 'usage unavailable'});
          default:
            answer(id, {
              'subtype': 'success',
              'response': {
                'rate_limits_available': true,
                'rate_limits': account['rate_limits'],
              },
            });
        }
      default:
        answer(id, {'subtype': 'error', 'error': 'unknown request'});
    }
  }
}
