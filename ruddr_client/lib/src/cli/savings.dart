import 'arguments.dart';
import 'command.dart';

/// `ruddr savings [--days <n>]` (S87): how often the owner opened where
/// things stand over the last <n> days, 7 without --days. A command of its
/// own, beside the families, read-only and the owner's too: it calls
/// without RUDDR_TOKEN in the owner's terminal, which the server takes
/// from this machine (`ruddr.savings`, S446). A --days that isn't a number
/// is a wrong command line; one outside the year the log keeps, the
/// server's refusal.
RuddrAction savingsCommand(CliContext context) => RuddrAction(
  'savings',
  context,
  ArgumentShape(
    options: const {'days': CliOption.value},
    validate: (raw, args) => requireArguments(
      args.value('days') == null || int.tryParse(args.value('days')!) != null,
    ),
  ),
  (client, token, args) => client.ruddr.savings(
    switch (args.value('days')) {
      final days? => int.parse(days),
      null => 7,
    },
  ),
  tokenless: true,
);
