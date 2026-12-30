import 'dart:io';

import 'package:dbus/dbus.dart';
import 'package:ruddr_server/src/machine/awake_holder.dart';
import 'package:ruddr_server/src/machine/linux_power.dart';

/// Holds this computer awake as the server does, till it's killed (S892;
/// mechanics only): a Mac, or with a bus's address given, a Linux machine whose
/// services are on it. Says `holds` once it began.
void main(List<String> args) {
  final holder = args.isEmpty
      ? MacHolder(battery: () => false)
      : LinuxHolder(
          goesToSleep: () async {},
          woke: () {},
          system: () => DBusClient(DBusAddress(args.single)),
          session: () => DBusClient(DBusAddress(args.single)),
        );
  holder.want(true);
  stdout.writeln('holds');
}
