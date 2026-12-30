// How a file is named by its path, and its lines beside it, wherever the app
// says them.

/// The name of the file at [path], its folders left out.
String fileNameOf(String path) => path.substring(path.lastIndexOf('/') + 1);

/// The folder of the file at [path] as a row says it beside its name, with its
/// last slash, `lib/src/`; empty at the top.
String folderOf(String path) => path.substring(0, path.lastIndexOf('/') + 1);

/// The folder that holds what's at [path], `lib/src`; empty at the top.
String parentOf(String path) {
  final cut = path.lastIndexOf('/');
  return cut < 0 ? '' : path.substring(0, cut);
}

/// Lines [first] to [last] of a file named elsewhere: "Line 4", "Lines 4–9".
String linesNamed(int first, int last) =>
    first == last ? 'Line $first' : 'Lines $first–$last';

/// Lines [first] to [last] of the file at [path], with its name:
/// `socket_path.dart 7–13`, or one line's number alone.
String fileLinesLabel(String path, int first, int last) =>
    '${fileNameOf(path)} ${first == last ? '$first' : '$first–$last'}';
