# What each release kept on a device

Each folder holds what that release of Ruddr wrote on a device, by its own
code, under the names it gives them there. A folder in it holds what it wrote
at another time, as `two-messages` and `a-picture`, each with that time's
`unsent/sends.json`. `keychain.json` is what it kept in the device's keychain,
by its keys.

| Release | The device | What it holds |
|---|---|---|
| 1.0.0 | a phone | its choices' files, and its keychain |
| 1.1.0-27 | an Android phone | its keychain, once it paired with a real server. Its choices' files are 1.0.0's, byte for byte, so they aren't here again |
| 1.1.0-50 | a desktop | its keychain, what waited for the server, and where the window stood. Its choices' files are 1.0.0's too |

Each file is whole and as that release wrote it, but for what follows, made up
in the keychains after they were written:

- the token, the PC's name, its certificate's key and its EndpointId;
- the phone's own key and the notes', which each release makes at random, so
  that they differed from one release's keychain to the next's. The ones here
  are the same two in each.

`test/shell/kept_by_releases_test.dart` starts today's app on them. An update
loses nothing you wrote and never asks you to pair again, so a file here never
changes: when that test fails, the app learns to read the file.

A release that keeps something new, or in a new form, adds its files in a
folder of its own.
