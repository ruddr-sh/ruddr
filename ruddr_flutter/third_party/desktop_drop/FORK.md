# desktop_drop, as Ruddr forks it

What's dragged from another app onto Ruddr's window, on a desktop: desktop_drop
0.8.0, as pub.dev has it, under its LICENSE (Apache 2.0). Every change is marked
`Ruddr (A541)`, or by its own unit, where it is. The Android and web parts, the
example, the tests, the README, the changelog and the analysis options are left
out. Everything else in the native parts is 0.8.0's.

Why this one: it's the last that fits the app. 0.8.1 to 0.8.4 ask for dbus 0.7,
and 0.9 for a newer Flutter.

1. **Its Dart is left out,** but for a library with nothing in it. The app hears
   the channel itself, and finds by Flutter's own hit test which box takes a
   drop, so that a dialog over a chat keeps it.
2. **Windows: a picture dragged from a browser comes too.** It has no path, only
   its bytes (`CFSTR_FILECONTENTS`), which are written into a folder of their
   own in `%TEMP%`, as a Mac's own part does with what's promised. 0.8.0 told
   the app of an empty drop.
3. **Windows: a path is given whole,** past `MAX_PATH` too, and is no longer
   written to the program's output.
4. **Windows: only files are taken.** The pointer says no over Ruddr for
   anything else, such as words, where 0.8.0 said yes to all.
5. **macOS: its view lies under the app's own,** and takes no press. On top, it
   stood over the pages' web views, which take their own drops, and over what
   keeps macOS from moving the window by the app's head (WindowHead.swift).
6. **Linux: words are no longer taken,** which 0.8.0 gave the app as paths, and
   a drop that brings nothing is left alone.
7. **Linux: what Chrome drags is taken.** It gives no `text/uri-list`: a picture
   comes as its bytes, whose type holds its name
   (`application/octet-stream;name="…"`), written into a folder of their own as
   on Windows, or else as its address (`text/x-moz-url`). GTK's own handling
   takes only types named beforehand, so the plugin says itself what it takes.
8. **What a drop writes is taken away by the app** (`Ruddr (L681)`): a picture
   once it's read, anything else a week later (`system_drops.dart`, which names
   each system's folders). On a Mac, that folder is `ruddr-drops`, where 0.8.0's
   `Drops` is any app's that uses it, and is made for what's promised alone.
