import 'dart:convert';
import 'dart:io';

import 'package:args/args.dart';
import 'package:cli_tools/better_command_runner.dart';
import 'package:config/config.dart';
import 'package:ruddr_client/local_server.dart';
import 'package:ruddr_client/paired_key.dart';
import 'package:ruddr_client/ruddr_client.dart';
import 'package:ruddr_client/text_way.dart';

import 'arguments.dart';

/// A call's transport, token, input and output: every command family shares
/// the same refusal handling and closes the same generated Serverpod client.
final class CliContext {
  const CliContext(this.environment, this.input);

  final Map<String, String> environment;
  final Stream<List<int>> input;

  /// How the agent that calls gives a text (S609), as its launch says.
  TextWay get textWay => TextWay.of(environment);

  Future<String> piped() async =>
      _lastLineEndless(await input.transform(utf8.decoder).join());

  /// What is piped in, for a call whose text is optional, as `unit
  /// release`'s ruling (L205): none when its input is a terminal, as for a
  /// call typed by hand, which pipes in nothing and waits for no end.
  Future<String> pipedIfAny() async => stdin.hasTerminal ? '' : piped();

  /// A call's text (ArgumentShape.text): that of the file its `--file`
  /// names, else what is piped in. Codex's rule allows a command by its own
  /// words, so a Codex member's long text comes from a file (S107): a
  /// command fed by a here-document, a redirect or a pipe is off the rule.
  Future<String> textOf(CliArguments args) async =>
      switch (args.value('file')) {
        final file? => await textIn(file),
        null => await piped(),
      };

  /// [textOf] for a call whose text is optional ([pipedIfAny]).
  Future<String> textIfAnyOf(CliArguments args) async =>
      switch (args.value('file')) {
        final file? => await textIn(file),
        null => await pipedIfAny(),
      };

  /// The text of the file at [path], from the caller's own folder.
  Future<String> textIn(String path) async =>
      _lastLineEndless(await File(path).readAsString());

  static String _lastLineEndless(String text) =>
      text.endsWith('\n') ? text.substring(0, text.length - 1) : text;

  /// Calls the server with [request], which carries the agent's token,
  /// as each call's bearer too (S446): every call to the server takes one,
  /// and a class that requires a login takes an agent's. With [tokenless],
  /// a call that is the owner's too, as a read-only one (S87) or the
  /// pairing's reset (S269), it goes without one where none is set, as in
  /// the owner's own terminal: the server takes it from this machine by the
  /// key it keeps for the account it runs in (S956; [hereKeyIn]). With
  /// [silent], an answer that holds nothing prints nothing, not even its
  /// line's end, for a step that reads whether there's anything (S652). A
  /// refusal names a text's way as [textWay] reads it.
  Future<int> invoke(
    Future<String> Function(Client client, String token) request, {
    Duration? timeout,
    bool sending = false,
    bool tokenless = false,
    bool silent = false,
    TextWay textWay = TextWay.piped,
  }) => invokeEach(
    [request],
    timeout: timeout,
    sending: sending,
    tokenless: tokenless,
    silent: silent,
    textWay: textWay,
  );

  /// [invoke] for several [requests] made at once, as `page shot`'s states
  /// (S810): a line for each, in their order, whatever comes of the others;
  /// 1 once one was refused or failed.
  Future<int> invokeEach(
    List<Future<String> Function(Client client, String token)> requests, {
    Duration? timeout,
    bool sending = false,
    bool tokenless = false,
    bool silent = false,
    TextWay textWay = TextWay.piped,
  }) async {
    final token = environment['RUDDR_TOKEN'] ?? '';
    if (token.isEmpty && !tokenless) {
      stdout.writeln(
        'refused: no RUDDR_TOKEN: only an agent the app started can call',
      );
      return 1;
    }
    final address = localServerAddress(environment);
    final carried = (tokenless ? _hereKeyFor(address) : null) ?? token;
    final client = Client(address, connectionTimeout: timeout)
      ..authKeyProvider = carried.isEmpty ? null : PairedKey(carried);
    try {
      final went = [
        for (final request in requests)
          _lineOf(() => request(client, token), sending, textWay),
      ];
      var status = 0;
      for (final each in went) {
        final (:line, :refused) = await each;
        if (refused) status = 1;
        if (!silent || line.isNotEmpty) stdout.writeln(line);
      }
      return status;
    } finally {
      client.close();
    }
  }

  /// The key of the server installed on this machine, for a call to it at
  /// [address]; none for a server elsewhere, which is never sent it.
  String? _hereKeyFor(String address) {
    final folder = installedDataFolder(environment);
    return folder == null || !_here.contains(Uri.parse(address).host)
        ? null
        : hereKeyIn(folder);
  }

  static const _here = {'localhost', '127.0.0.1', '::1'};

  /// The line [request] prints: its answer, or why it was refused or failed.
  static Future<({String line, bool refused})> _lineOf(
    Future<String> Function() request,
    bool sending,
    TextWay textWay,
  ) async {
    try {
      return (line: await request(), refused: false);
    } on AgentException catch (error) {
      final what =
          sending &&
              (error.kind == AgentErrorKind.blocked ||
                  error.kind == AgentErrorKind.stopped)
          ? 'not sent'
          : 'refused';
      return (line: '$what: ${textWay.read(error.message)}', refused: true);
    } on FileSystemException catch (error) {
      // A call's --file (textIn), before anything is sent.
      return (
        line:
            'refused: can\'t read ${error.path}: '
            '${error.osError?.message ?? error.message}',
        refused: true,
      );
    } on Exception catch (error) {
      return (line: 'failed: $error', refused: true);
    }
  }
}

/// What the line of a command that puts something on the owner's screen
/// ends with, there in the agent's context as it writes its last message
/// (quiet.md, *Kept by Ruddr, not by an agent's memory*; L224).
const onTheirScreen = " · on their screen now: don't retell it";

abstract class RuddrFamily extends BetterCommand<OptionDefinition, int> {
  RuddrFamily(this.context);

  final CliContext context;

  /// Adds the action [name]; with [shown], one whose line, once it goes
  /// through, ends with [onTheirScreen]; with [tokenless], one that calls
  /// without RUDDR_TOKEN, and with [silent], one that prints nothing for an
  /// answer that holds nothing, as [CliContext.invoke] says.
  void action(
    String name,
    ArgumentShape shape,
    Future<String> Function(Client, String, CliArguments) request, {
    bool hidden = false,
    bool sending = false,
    bool shown = false,
    bool tokenless = false,
    bool silent = false,
    Duration? Function(CliArguments)? timeout,
  }) {
    addSubcommand(
      RuddrAction(
        name,
        context,
        shape,
        shown
            ? (client, token, args) async =>
                  '${await request(client, token, args)}$onTheirScreen'
            : request,
        hidden: hidden,
        sending: sending,
        tokenless: tokenless,
        silent: silent,
        timeout: timeout,
      ),
    );
  }

  /// Adds the action [name], which does [run] in place of a call whose
  /// line it prints, and ends with what [run] returns: a hook's own (S268),
  /// which prints only what its agent reads, and ends as its hook must.
  void ownAction(
    String name,
    ArgumentShape shape,
    Future<int> Function(CliArguments args) run, {
    bool hidden = false,
  }) {
    addSubcommand(
      RuddrAction(
        name,
        context,
        shape,
        (client, token, args) async => '',
        hidden: hidden,
        own: run,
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
    this.silent = false,
    this.timeout,
    this.own,
  }) {
    shape.register(argParser);
  }

  /// What it does in place of [request], when given: its exit status
  /// (RuddrFamily.ownAction).
  final Future<int> Function(CliArguments args)? own;

  @override
  final String name;
  @override
  final bool hidden;
  final bool sending;

  /// Whether it calls without RUDDR_TOKEN, as [CliContext.invoke] says.
  final bool tokenless;

  /// Whether an answer that holds nothing prints nothing, as
  /// [CliContext.invoke] says.
  final bool silent;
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
    if (own case final own?) return own(args);
    return context.invoke(
      (client, token) => request(client, token, args),
      sending: sending,
      tokenless: tokenless,
      silent: silent,
      textWay: shape.text ? context.textWay : TextWay.piped,
      timeout: timeout?.call(args),
    );
  }
}
