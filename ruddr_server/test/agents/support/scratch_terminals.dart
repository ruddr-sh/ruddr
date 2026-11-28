import 'dart:async';

import 'package:hc_client/hc_client.dart';
import 'package:hc_client/testing.dart' show ScratchCore;

import '../../hc/support/waits.dart';

/// Terminals on a real hc core of a test's own (S142, S228), and a
/// gateway to it: what a test runs there, and what hc says of each. Stop
/// it when done; a test's teardown does.
final class ScratchTerminals {
  ScratchTerminals._(this.core, this.gateway);

  /// A scratch core, and a gateway connected to it.
  static Future<ScratchTerminals> start() async {
    final core = await ScratchCore.start();
    final gateway = HcGateway(socketPath: core.socketPath)..start();
    await gateway.firstTry;
    return ScratchTerminals._(core, gateway);
  }

  final ScratchCore core;
  final HcGateway gateway;

  Future<void> stop() async {
    await gateway.stop();
    await core.stop();
  }

  /// The screen of the terminal at [address] once it shows [text], a
  /// string or a pattern, waited for up to [hangAfter].
  Future<String> screenShows(String address, Pattern text) async {
    final deadline = DateTime.now().add(hangAfter);
    while (true) {
      final screen = (await gateway.read(address, lines: 0)).text;
      if (screen.contains(text)) return screen;
      if (DateTime.now().isAfter(deadline)) {
        throw TimeoutException('waited for "$text" on $address');
      }
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
  }

  /// A terminal running [script] in `sh`, at hc's size for a program
  /// started with no viewer, 200 × 120, once its screen shows [ready].
  /// Returns its address.
  Future<String> run(String script, {required String ready}) async {
    final record = await gateway.call('terminal.run', {
      'argv': ['sh', '-c', script],
      'cwd': core.home,
      'no_parent': true,
    });
    final address = (record! as Map)['address'] as String;
    await screenShows(address, ready);
    return address;
  }

  /// The terminal at [address]'s size, as hc has it.
  Future<(int, int)> sizeOf(String address) async {
    final record = await core.hc(['get', address, '--json']);
    return (record['cols']! as int, record['rows']! as int);
  }

  /// The terminal at [address]'s size once it's [size], waited for up to
  /// [hangAfter]: hc takes a viewer's resize as it comes, after the call
  /// that sent it.
  Future<(int, int)> sizeBecomes(String address, (int, int) size) async {
    final deadline = DateTime.now().add(hangAfter);
    while (true) {
      final now = await sizeOf(address);
      if (now == size || DateTime.now().isAfter(deadline)) return now;
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
  }
}
