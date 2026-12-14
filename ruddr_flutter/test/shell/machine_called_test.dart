import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/phone_pairing.dart';
import 'package:ruddr_flutter/src/shell/machine_state.dart';
import 'package:ruddr_flutter/src/theme/form_factor.dart';

import '../support/machine_fixtures.dart';

/// What the app calls its machine where Machine's head says This PC
/// (phone.md, *On your own Wi-Fi*; A315): on the phone, the name the PC
/// was given, by its info or as the phone kept it; on the desktop, This PC
/// still.
void main() {
  /// Studio-PC, as the phone keeps it once paired on the Wi-Fi.
  const studio = PairedPc(
    addresses: ['192.168.1.23'],
    port: 8744,
    key: FakeBackend.phoneKey,
    name: 'Studio-PC',
  );

  /// What [backend]'s app calls its machine once it's read, on the phone
  /// when [onPhone], else on the desktop.
  Future<String> calledOn(FakeBackend backend, {required bool onPhone}) async {
    final container = ProviderContainer(
      overrides: [
        backendProvider.overrideWithValue(backend),
        onPhoneProvider.overrideWithValue(onPhone),
      ],
    );
    addTearDown(container.dispose);
    final listened = container.listen(machineCalledProvider, (_, _) {});
    addTearDown(listened.close);
    await container.read(machineProvider.future);
    return container.read(machineCalledProvider);
  }

  /// The machine page's PC, its server in WSL, which its info names
  /// Studio-PC.
  final namedPc = MachineDrawn.pc.copyWith(name: 'Studio-PC');

  test("Given the machine page's PC, which its info names Studio-PC, "
      'when the desktop calls it, '
      "then it's This PC.", () async {
    final called = await calledOn(
      FakeBackend(machine: namedPc),
      onPhone: false,
    );

    expect(called, 'This PC');
  });

  test("Given the machine page's PC, which its info names Studio-PC, "
      'when the phone calls it, '
      "then it's Studio-PC.", () async {
    final called = await calledOn(FakeBackend(machine: namedPc), onPhone: true);

    expect(called, 'Studio-PC');
  });

  test(
    "Given the machine page's PC, its info naming none, and the phone keeping it as Studio-PC, "
    'when the phone calls it, '
    "then it's Studio-PC.",
    () async {
      final called = await calledOn(
        FakeBackend(machine: MachineDrawn.pc)..pairedPc.value = studio,
        onPhone: true,
      );

      expect(called, 'Studio-PC');
    },
  );

  test(
    "Given the machine page's PC, which its info names Office-PC, and the phone keeping it as Studio-PC, "
    'when the phone calls it, '
    "then it's Office-PC, its info's name over the one kept.",
    () async {
      final called = await calledOn(
        FakeBackend(machine: MachineDrawn.pc.copyWith(name: 'Office-PC'))
          ..pairedPc.value = studio,
        onPhone: true,
      );

      expect(called, 'Office-PC');
    },
  );

  test(
    "Given the machine page's PC, its info naming none, and the phone keeping no PC, "
    'when the phone calls it, '
    "then it's This PC.",
    () async {
      final called = await calledOn(
        FakeBackend(machine: MachineDrawn.pc),
        onPhone: true,
      );

      expect(called, 'This PC');
    },
  );
}
