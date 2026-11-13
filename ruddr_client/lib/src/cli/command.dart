import 'dart:convert';
import 'dart:io';

import 'package:args/args.dart';
import 'package:cli_tools/better_command_runner.dart';
import 'package:config/config.dart';
import 'package:ruddr_client/ruddr_client.dart';

import 'arguments.dart';

/// A call's transport, token, input and output: every command family shares
/// the same refusal handling and closes the same generated Serverpod client.
final class CliContext {
  const CliContext(this.environment, this.input);

  final Map<String, String> environment;
  final Stream<List<int>> input;

  Future<String> piped() async {
    final text = await input.transform(utf8.decoder).join();
    return text.endsWith('\n') ? text.substring(0, text.length - 1) : text;
  }

  /// Calls the server with [request], which carries the agent's token;
  /// with [tokenless], a read-only call that is the owner's too (S87),
  /// it goes without one.
  Future<int> invoke(
    Future<String> Function(Client client, String token) request, {
    Duration? timeout,
    bool sending = false,
    bool tokenless = false,
  }) async {
    final token = environment['RUDDR_TOKEN'] ?? '';
    if (token.isEmpty && !tokenless) {
      stdout.writeln(
        'refused: no RUDDR_TOKEN: only an agent the app started can call',
      );
      return 1;
    }
    final server = environment['RUDDR_SERVER'] ?? 'http://localhost:8740/';
    final client = Client(
      server.endsWith('/') ? server : '$server/',
      connectionTimeout: timeout,
    );
    try {
      stdout.writeln(await request(client, token));
      return 0;
    } on AgentException catch (error) {
      final what =
          sending &&
              (error.kind == AgentErrorKind.blocked ||
                  error.kind == AgentErrorKind.stopped)
          ? 'not sent'
          : 'refused';
      stdout.writeln('$what: ${error.message}');
      return 1;
    } on Exception catch (error) {
      stdout.writeln('failed: $error');
      return 1;
    } finally {
      client.close();
    }
  }
}

abstract class RuddrFamily extends BetterCommand<OptionDefinition, int> {
  RuddrFamily(this.context);

  final CliContext context;

  void action(
    String name,
    ArgumentShape shape,
    Future<String> Function(Client, String, CliArguments) request, {
    bool hidden = false,
    bool sending = false,
    Duration? Function(CliArguments)? timeout,
  }) {
    addSubcommand(
      RuddrAction(
        name,
        context,
        shape,
        request,
        hidden: hidden,
        sending: sending,
        timeout: timeout,
      ),
    );
  }

  @override
  String get description => name;

  @override
  int? runWithConfig(Configuration<OptionDefinition> commandConfig) => null;
}

final class RuddrAction extends BetterCommand<OptionDefinition, int> {
  RuddrAction(
    this.name,
    this.context,
    this.shape,
    this.request, {
    this.hidden = false,
    this.sending = false,
    this.tokenless = false,
    this.timeout,
  }) {
    shape.register(argParser);
  }

  @override
  final String name;
  @override
  final bool hidden;
  final bool sending;

  /// Whether it calls without RUDDR_TOKEN, as [CliContext.invoke] says.
  final bool tokenless;
  final CliContext context;
  final ArgumentShape shape;
  final Future<String> Function(Client, String, CliArguments) request;
  final Duration? Function(CliArguments)? timeout;

  @override
  String get description => name;

  // A runner is created per invocation; only the explicitly supplied empty
  // lists need this marker, since args doesn't represent a valueless multi-option.
  Set<String> emptyLists = const {};

  @override
  Configuration<OptionDefinition> resolveConfiguration(
    ArgResults? argResults,
  ) => Configuration.resolveNoExcept(
    options: options,
    argResults: argResults,
    env: envVariables,
    // The command's ArgumentShape checks positional arity before dispatch.
    ignoreUnexpectedPositionalArgs: true,
  );

  @override
  Future<int> runWithConfig(Configuration<OptionDefinition> commandConfig) {
    final args = CliArguments(argResults!, emptyLists);
    return context.invoke(
      (client, token) => request(client, token, args),
      sending: sending,
      tokenless: tokenless,
      timeout: timeout?.call(args),
    );
  }
}

Future<String> nextNotes(Client client, String token) async {
  var given = '';
  while (given.isEmpty) {
    given = await client.decisions.nextNotes(token);
  }
  return given;
}
