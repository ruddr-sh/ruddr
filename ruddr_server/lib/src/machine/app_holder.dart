import 'dart:async';

import '../generated/protocol.dart';
import '../tells_in_order.dart';
import 'awake_holder.dart';

/// The computer's own app, which holds it where the server can't, as on
/// Windows around its WSL (S892): it follows what each device is told
/// ([Awake.now]), and says what it holds for as long as it's there
/// ([heldBy]). Two may be there at once, as one takes another's place: the
/// computer is held while either says so.
///
/// An app that was cut, that hasn't answered a new wish, or that a start
/// hasn't heard yet has [answersWithin] to say, and counts as holding till
/// then.
final class AppHolder implements AwakeHolder {
  AppHolder({Timer Function(Duration after, void Function() then)? timer})
    : _timer = timer ?? Timer.new {
    _awaits();
  }

  final Timer Function(Duration after, void Function() then) _timer;

  /// How long an app is given to say what it holds.
  static const answersWithin = Duration(seconds: 20);

  final _changes = TellsInOrder<void>();

  /// What each app there says, the last to come last.
  final _says = <Object, AwakeHeld>{};
  var _wanted = false;
  Timer? _awaited;

  @override
  Stream<void> get changes => _changes.stream;

  @override
  bool get held =>
      _wanted &&
      !onBattery &&
      (_says.values.any((says) => says.held) || _awaited != null);

  @override
  bool get onBattery => _says.values.lastOrNull?.onBattery ?? false;

  @override
  void want(bool wanted) {
    if (wanted == _wanted) return;
    _wanted = wanted;
    if (wanted) _awaits();
  }

  /// What an app says of its hold, for as long as [says] goes on. Gives one
  /// true as it hears the first.
  Stream<bool> heldBy(Stream<AwakeHeld> says) {
    final app = Object();
    StreamSubscription<AwakeHeld>? heard;
    late final StreamController<bool> answer;
    void gone() {
      if (_says.remove(app) == null) return;
      if (_says.isEmpty) _awaits();
      _tell();
    }

    answer = StreamController<bool>(
      onListen: () => heard = says.listen(
        (held) {
          final first = !_says.containsKey(app);
          _says[app] = held;
          if (first) answer.add(true);
          _tell();
        },
        onError: (Object _) {},
        onDone: () {
          gone();
          unawaited(answer.close());
        },
      ),
      onCancel: () async {
        gone();
        await heard?.cancel();
      },
    );
    return answer.stream;
  }

  void _awaits() {
    _awaited?.cancel();
    _awaited = _timer(answersWithin, () {
      _awaited = null;
      _tell();
    });
  }

  void _tell() {
    if (!_changes.isClosed) _changes.add(null);
  }

  @override
  Future<void> close() async {
    _awaited?.cancel();
    _awaited = null;
    await _changes.close();
  }
}
