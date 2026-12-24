import 'arguments.dart';
import 'command.dart';

/// The chat a housekeeping call names, when it names one: a name in the
/// caller's team or `chat:<n>`; none, the caller's own.
const _chatOrOwn = ArgumentShape(rest: 'chat', validate: _oneChat);

/// The same for a call that takes a text, `--file` before or after it.
const _chatOrOwnWithText = ArgumentShape(
  rest: 'chat',
  text: true,
  validate: _oneChat,
);

/// One chat at most.
void _oneChat(List<String> raw, CliArguments args) =>
    requireArguments(args.tail(0).length <= 1);

/// The chat [args] name, or none for the caller's own.
String? _chatOf(CliArguments args) => args.tail(0).firstOrNull;

/// `ruddr chat`: your housekeeping on your ask (S358; SPEC §20): the chats
/// Ruddr's list holds, and a chat's rename, archive and delete.
final class ChatCommand extends RuddrFamily {
  ChatCommand(super.context) {
    action(
      'ls',
      const ArgumentShape(),
      (client, token, args) => client.chats.listByAgent(token),
    );
    action(
      'rename',
      _chatOrOwnWithText,
      (client, token, args) async => client.chats.renameByAgent(
        token,
        _chatOf(args),
        await context.textOf(args),
      ),
    );
    action(
      'archive',
      _chatOrOwn,
      (client, token, args) =>
          client.chats.archiveByAgent(token, _chatOf(args)),
    );
    action(
      'delete',
      const ArgumentShape(positional: ['chat']),
      (client, token, args) => client.chats.deleteByAgent(token, args[0]),
    );
  }

  @override
  String get name => 'chat';
}
