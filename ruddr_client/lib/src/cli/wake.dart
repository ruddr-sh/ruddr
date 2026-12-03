import 'arguments.dart';
import 'command.dart';

/// `ruddr wake`: your asks to be woken once a unit's land ends, another
/// agent rests (S157), or a set time comes (S297): each answers at once,
/// and its line comes typed in.
final class WakeCommand extends RuddrFamily {
  WakeCommand(super.context) {
    action(
      'land',
      const ArgumentShape(positional: ['unit']),
      (client, token, args) => client.wakes.land(token, args[0]),
    );
    action(
      'rest',
      const ArgumentShape(positional: ['name']),
      (client, token, args) => client.wakes.rest(token, args[0]),
    );
    action(
      'at',
      const ArgumentShape(positional: ['time']),
      (client, token, args) => client.wakes.at(token, args[0]),
    );
    action(
      'list',
      const ArgumentShape(),
      (client, token, args) => client.wakes.list(token),
    );
    action(
      'drop',
      const ArgumentShape(positional: ['wake']),
      (client, token, args) => client.wakes.drop(token, args[0]),
    );
  }

  @override
  String get name => 'wake';
}
