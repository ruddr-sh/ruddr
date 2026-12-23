// A stand-in for Codex's app server (S145), run as
// `dart fake_codex_app_server.dart <account.json> [its flags…]`: JSON lines
// on its input and output, as `codex app-server` speaks them, for the
// account `account.json` holds, never Codex's own:
//
// - `rateLimits`: what `account/rateLimits/read` answers as its windows;
// - `resetsLeft`: how many resets the account holds;
// - `consume`: what `account/rateLimitResetCredit/consume` comes to, else
//   `reset` while it holds one and `noCredit` after; a reset uses one and
//   starts each window over, at 0% used;
// - `account`: what `account/read` answers as the account its login is
//   signed in as (S572), none when it holds none;
// - `fails`: `exit` to end at the account's read, before answering it,
//   `hang` to never answer it, nor end when its input does, nor at SIGTERM,
//   which it ignores from its start: only SIGKILL stops it.
//
// It stands for the failures no live run can produce, and a reset, which a
// live run would spend (fake_accounts.dart); a refusal while logged out is
// Codex's kit's recording (S179).
//
// Each request's method goes on a line of `account.json.calls`, its pid to
// `account.json.pid`, the folder it runs in to `account.json.folder`, and
// the homes its environment names, `CODEX_HOME` then `CODEX_SQLITE_HOME`,
// each on a line, to `account.json.homes` (S572).
// It prints a line of no JSON first, as a login shell's profile may, and an
// `account/updated` notification after its start. A request before
// `initialize` is refused, as Codex refuses it.
import 'dart:convert';
import 'dart:io';

Future<void> main(List<String> args) async {
  final file = File(args.first);
  final hangs =
      file.existsSync() &&
      (jsonDecode(file.readAsStringSync()) as Map<String, Object?>)['fails'] ==
          'hang';
  final deaf = hangs ? ProcessSignal.sigterm.watch().listen((_) {}) : null;
  File('${file.path}.pid').writeAsStringSync('$pid');
  File('${file.path}.folder').writeAsStringSync(Directory.current.path);
  File('${file.path}.homes').writeAsStringSync(
    '${Platform.environment['CODEX_HOME'] ?? ''}\n'
    '${Platform.environment['CODEX_SQLITE_HOME'] ?? ''}\n',
  );
  final calls = File('${file.path}.calls');
  stdout.writeln('Welcome back to your shell.');
  void send(Map<String, Object?> message) =>
      stdout.writeln(jsonEncode(message));
  var initialized = false;
  await for (final line
      in stdin.transform(utf8.decoder).transform(const LineSplitter())) {
    final message = jsonDecode(line) as Map<String, Object?>;
    final method = message['method'] as String;
    calls.writeAsStringSync('$method\n', mode: FileMode.append);
    final id = message['id'];
    if (id == null) continue;
    final account = jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
    if (method == 'initialize') {
      initialized = true;
      send({
        'id': id,
        'result': {'userAgent': 'fake', 'codexHome': '/fake'},
      });
      send({'method': 'account/updated', 'params': {}});
      continue;
    }
    if (!initialized) {
      send({
        'id': id,
        'error': {'code': -32600, 'message': 'Not initialized'},
      });
      continue;
    }
    switch (method) {
      case 'account/rateLimits/read':
        switch (account['fails']) {
          case 'exit':
            exit(1);
          case 'hang':
            // Stuck: it answers nothing more, and neither its input ending
            // nor SIGTERM ends it; only SIGKILL does.
            await Future<void>.delayed(const Duration(hours: 1));
            await deaf?.cancel();
          default:
            send({
              'id': id,
              'result': {
                'rateLimits': account['rateLimits'],
                'rateLimitResetCredits': {
                  'availableCount': account['resetsLeft'],
                  'credits': null,
                },
              },
            });
        }
      case 'account/read':
        send({
          'id': id,
          'result': {'account': account['account'], 'requiresOpenaiAuth': true},
        });
      case 'account/rateLimitResetCredit/consume':
        final left = account['resetsLeft'] as int;
        final outcome = account['consume'] ?? (left > 0 ? 'reset' : 'noCredit');
        if (outcome == 'reset') {
          final limits = account['rateLimits'] as Map<String, Object?>;
          account['resetsLeft'] = left - 1;
          account['rateLimits'] = {
            for (final MapEntry(:key, :value) in limits.entries)
              key: value is Map ? {...value, 'usedPercent': 0} : value,
          };
          file.writeAsStringSync(jsonEncode(account));
        }
        send({
          'id': id,
          'result': {'outcome': outcome},
        });
      default:
        send({
          'id': id,
          'error': {'code': -32601, 'message': 'no such method'},
        });
    }
  }
}
