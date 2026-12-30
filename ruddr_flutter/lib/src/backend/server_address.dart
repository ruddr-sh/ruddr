import 'package:flutter/foundation.dart';
import 'package:ruddr_client/local_server.dart';

import '../model/phone_platform.dart';

/// A DNS name under ts.net, such as `pc.tailnet.ts.net`, as [Uri.host] gives
/// it, in lowercase: labels of letters, digits and hyphens, so never an IP
/// literal or a zone.
final _tailnetName = RegExp(r'^(?:[a-z0-9](?:[a-z0-9-]*[a-z0-9])?\.)+ts\.net$');

/// The server the app talks to: the one the build [defined] with
/// `--dart-define=RUDDR_SERVER=<url>`, such as `http://<host>.ts.net:8740/`
/// on the phone for now (SPEC §13, D10), or on a Mac for the server on
/// another machine on the tailnet (A123). Without one, a debug build on
/// Android talks to 10.0.2.2, the emulator's way to Windows' localhost, and
/// every build away from the phone to this machine's server, which Windows
/// reaches through WSL's localhost and a Mac on its own (SPEC §14): at 8740
/// until [localServerFor] finds it on another of its ports (A121).
///
/// Away from the phone, the address is the build's as it names it, plain
/// http to a `*.ts.net` host included: dart:io's sockets aren't held to
/// macOS's App Transport Security, which the app's web view alone is.
///
/// On the phone ([isPhone]) the app talks to its server over https, or over
/// http to a `*.ts.net` host on the tailnet, or to the emulator's
/// `10.0.2.2` in an Android debug build. dart:io's sockets follow neither
/// Android's network security config nor iOS's App Transport Security, so
/// the address is checked here: a build that names any other server is
/// refused with an [ArgumentError] that names `RUDDR_SERVER`. A phone's
/// build that names none has none built in (null), but Android's debug
/// build, whose emulator reaches the PC: the phone goes to the PC it paired
/// with on the Wi-Fi (phone.md, *On your own Wi-Fi*; A314). An iPhone's
/// debug build has none either (S548), as the simulator's localhost is the
/// Mac's own, whose server is yours.
Uri? serverAddress({
  required String defined,
  required TargetPlatform platform,
  required bool debug,
}) {
  if (!isPhone(platform)) {
    return Uri.parse(
      defined.isEmpty ? 'http://localhost:${serverPorts.first}/' : defined,
    );
  }
  final emulates = debug && platform == TargetPlatform.android;
  if (defined.isEmpty) {
    return emulates ? Uri.parse('http://10.0.2.2:8740/') : null;
  }
  final address = Uri.parse(defined);
  final tailnet = _tailnetName.hasMatch(address.host);
  final emulator = emulates && address.host == '10.0.2.2';
  if (address.scheme != 'https' &&
      !(address.scheme == 'http' && (tailnet || emulator))) {
    throw ArgumentError.value(
      defined,
      'RUDDR_SERVER',
      'a phone\'s build talks to its server over https, or over http to a '
          '*.ts.net host, or in an Android debug build to the emulator\'s '
          '10.0.2.2',
    );
  }
  return address;
}

/// Ruddr's server on this machine for a desktop build that names none
/// (A121), looked for as the app starts, behind its window (A614;
/// [findLocalServer]): at the port the server wrote in its data folder on
/// Linux and macOS, else at the first of [ports] that answers as Ruddr's,
/// all of them asked at once within [within]. Windows reads no data folder,
/// as its server is WSL's. Null for a build that names its server, which
/// the app goes to as [serverAddress] says, and for the phone's.
LocalServer? localServerFor({
  required String defined,
  required TargetPlatform platform,
  required Map<String, String> environment,
  List<int> ports = serverPorts,
  Duration within = lookWithin,
}) {
  if (defined.isNotEmpty) return null;
  final macOS = platform == TargetPlatform.macOS;
  final windows = platform == TargetPlatform.windows;
  if (!macOS && !windows && platform != TargetPlatform.linux) return null;
  return LocalServer(
    find: () => findLocalServer(
      environment,
      readsFolder: !windows,
      macOS: macOS,
      ports: ports,
      within: within,
    ),
    fallback: Uri.parse('http://localhost:${ports.first}/'),
  )..firstLook().ignore();
}

/// Ruddr's server on this machine, for a desktop build that names none
/// (A121): where [find] last found it, else [fallback], the app's at 8740,
/// where the app waits for it as it did before it looked. Each stream to it
/// that is lost looks for it again ([lookAgain]), so a server that comes up
/// later on another of its ports is reached with no restart. A phone's PC
/// can answer nearer than where the phone reaches it, too, with no stream
/// lost ([lookNearer]).
final class LocalServer {
  LocalServer({
    required this.find,
    required this.fallback,
    this.nearer,
    this.onFound,
  }) : _address = fallback;

  /// Its first look, once, as the app starts, behind its window (A614), and
  /// for a phone's paired runtime as it starts (A387): done once the look has
  /// ended, what it found trusted then. Until it does, it isn't [trusted],
  /// so each stream waits for it.
  Future<void> firstLook() => _first ??= lookAgain().then((_) {
    _trusted = _found.value;
    _foundAtStart.value = _found.value;
  });
  Future<void>? _first;

  /// Whether its [firstLook] found it; null until that has ended.
  ValueListenable<bool?> get foundAtStart => _foundAtStart;
  final _foundAtStart = ValueNotifier<bool?>(null);

  /// Where it is now, or null when nothing answers as Ruddr's.
  final Future<Uri?> Function() find;

  /// Where the app waits for it until it's found.
  final Uri fallback;

  /// Where it answers nearer than at the address given, where it is now, as
  /// a phone's PC on its Wi-Fi once the phone is back on it (A435); null
  /// where nothing nearer answers. None for a desktop, whose server is
  /// nowhere nearer.
  final Future<Uri?> Function(Uri at)? nearer;

  /// Told where it is each time it's found, once its calls and streams go
  /// there.
  final void Function(Uri address)? onFound;

  /// Opens its streams' connection at the address given, where it was just
  /// found nearer ([lookNearer]): whether one stands there. Asked before
  /// anything moves, as a way that answers a call can still hold a
  /// stream's connect, and what goes on where it was goes on until then.
  /// [ClientApi] sets it; none moves it on the call's answer alone.
  Future<bool> Function(Uri address)? opensAt;

  Uri _address;
  Future<Uri>? _looking;
  final _found = ValueNotifier(false);
  bool _trusted = false;

  /// Where it was last found, else [fallback].
  Uri get address => _address;

  /// Whether its last look found it: none answered when it didn't, as a
  /// phone whose ways in all failed (A309).
  bool get found => _found.value;

  /// [found], told as each look ends, as the phone's foot says its PC
  /// moved only while a look found none (A315).
  ValueListenable<bool> get finds => _found;

  /// Whether a stream may open at [address] without a look first: once the
  /// look as the app started found it, or a stream read from it since; not
  /// once a stream to it was lost, until one reads from it again. A later
  /// look alone never trusts it, as the port the server wrote in its data
  /// folder stays there while it's down.
  bool get trusted => _trusted;

  /// A stream read from it at [address].
  void heard() => _trusted = true;

  /// A stream to it was lost, as when the server is gone.
  void lost() => _trusted = false;

  /// Looks for it again, one look at a time, a call while one runs sharing
  /// it: where it is then, or where it was last found while nothing
  /// answers. A look for it nearer gives way to it, as it asks the same ways
  /// and more, and never holds it (A616): only one that found it nearer
  /// already, and opens its streams' connection there, goes first, and this
  /// one looks where that moved nothing.
  Future<Uri> lookAgain() {
    if (_looking case final looking?) return looking;
    final told = _told;
    final Future<Uri> looking;
    if (_lookingNearer case final nearer? when _opensNearer) {
      looking = nearer.then(
        (moved) async => moved || told != _told ? _address : _look(),
      );
    } else {
      _lookingNearer = null;
      _nearerLooks++;
      looking = _look();
    }
    _looking = looking;
    looking.whenComplete(() {
      if (identical(_looking, looking)) _looking = null;
    }).ignore();
    return looking;
  }

  /// How many times it was told where it is ([foundAt]): a look ends having
  /// moved it only while it was told nothing since the look started.
  var _told = 0;

  Future<Uri> _look() async {
    final told = _told;
    Uri? found;
    try {
      found = await find();
    } catch (_) {}
    if (told != _told) return _address;
    _found.value = found != null;
    if (found == null) return _address;
    _address = found;
    onFound?.call(found);
    return found;
  }

  /// The look for it nearer under way, whether it moved it; and the one
  /// that follows the look under way, of either kind.
  Future<bool>? _lookingNearer;
  Future<void>? _nearerNext;

  /// How many looks for it nearer started or gave way ([lookAgain]): one
  /// goes on only while none did since.
  var _nearerLooks = 0;

  /// Whether the look for it nearer found it, and opens its streams'
  /// connection there.
  var _opensNearer = false;

  /// Looks whether it answers nearer than where it is ([nearer]), as once
  /// the phone's network changed (A435): there, once its streams'
  /// connection stands ([opensAt]), its calls and streams move ([moved]),
  /// those under way where it was as [ClientApi] says; where nothing
  /// nearer answers, or no stream opens there, nothing changes, whatever
  /// it found before.
  /// One look at a time: called while one runs, of either kind, one more
  /// follows it, however often it's called meanwhile.
  Future<void> lookNearer() {
    final nearer = this.nearer;
    if (nearer == null) return Future.value();
    if (_nearerNext case final next?) return next;
    final running = _looking ?? _lookingNearer;
    if (running != null) {
      return _nearerNext = running.then((_) {
        _nearerNext = null;
        return lookNearer();
      });
    }
    return _moveNearer(nearer);
  }

  /// It answered nearer to a look that had moved it elsewhere before
  /// (A615): [answered] says where, given where it is once the looks under
  /// way have ended, or null where that's no longer nearer. It moves there
  /// as [lookNearer] has it move, asked no second time.
  Future<void> heardNearer(Uri? Function(Uri at) answered) async {
    final running = _looking ?? _lookingNearer;
    if (running != null) {
      await running;
      return heardNearer(answered);
    }
    await _moveNearer((at) async => answered(at));
  }

  /// Moves it to where [asks], given where it is, says it's nearer, with one
  /// such move at a time ([lookNearer]).
  Future<bool> _moveNearer(Future<Uri?> Function(Uri at) asks) {
    final looking = _lookingNearer = _nearerBy(asks);
    looking.whenComplete(() {
      if (identical(_lookingNearer, looking)) _lookingNearer = null;
    }).ignore();
    return looking;
  }

  Future<bool> _nearerBy(Future<Uri?> Function(Uri at) asks) async {
    final told = _told;
    final look = ++_nearerLooks;
    _opensNearer = false;
    Uri? found;
    var opened = true;
    try {
      found = await asks(_address);
      if (look != _nearerLooks) return false;
      if (found != null && told == _told) {
        _opensNearer = true;
        opened = await opensAt?.call(found) ?? true;
      }
    } catch (_) {
      return false;
    } finally {
      if (look == _nearerLooks) _opensNearer = false;
    }
    if (found == null || !opened || told != _told) return false;
    _address = found;
    _found.value = true;
    // It answered there just now.
    _trusted = true;
    _moved.value++;
    onFound?.call(found);
    return true;
  }

  /// Told each time it was found nearer ([lookNearer]), at once: where its
  /// calls and streams go from then on. It still answers where it was.
  Listenable get moved => _moved;
  final _moved = ValueNotifier(0);

  /// It was found at [address], where a phone just paired with its PC
  /// (A314): its calls and streams go there at once. A look under way, for
  /// where it was before, ends without moving it, and the next one starts
  /// anew.
  void foundAt(Uri address) {
    _told++;
    _looking = null;
    _lookingNearer = null;
    _address = address;
    _found.value = true;
    _trusted = true;
    onFound?.call(address);
  }
}
