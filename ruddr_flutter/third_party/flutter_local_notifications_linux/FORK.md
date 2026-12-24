# flutter_local_notifications_linux, as Ruddr forks it

The Linux part of flutter_local_notifications, 8.0.2 as pub.dev has it, under
its LICENSE (BSD 3-Clause), pinned in the app with `dependency_overrides`.
Every change is marked `Ruddr (A405)` where it is. The tests, the README, the
changelog and the analysis options are left out. Everything else is 8.0.2's.

Why: on Linux, the app asks the desktop's notifications service itself
(`lib/src/shell/linux_notifications.dart`), as this part gives the window no
token for a click and can't take down a notification whose time was up. As
pub.dev has it, 8.0.2 still registers itself as the app starts, so two parts
of the app would hold a connection of their own to the desktop. Here it does
nothing:

1. **It registers nothing.** Its pubspec names no `dartPluginClass`.
   flutter_local_notifications names this package as its Linux part, and
   Flutter warns at each build of one that brings none, so it stands as an
   FFI plugin whose `linux/CMakeLists.txt` builds nothing.
2. **Its D-Bus code is left out.** What's kept is the stub 8.0.2 itself gives
   a system it can't run on, and the classes the plugin's own code names.

It goes once the plugin lets an app leave a platform out.
