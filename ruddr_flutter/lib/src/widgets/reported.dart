import 'package:flutter/foundation.dart';

/// Reports [error], which came [doing], as "while reading a page": the one way
/// the app says that something failed which stops nothing.
void reportError(Object error, StackTrace stack, String doing) =>
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stack,
        library: 'ruddr',
        context: ErrorDescription(doing),
      ),
    );

/// Waits for [done], where there is any, reporting what it throws, which came
/// [doing] ([reportError]), and letting it go.
Future<void> quietly(Future<void>? done, String doing) async {
  try {
    await done;
  } catch (error, stack) {
    reportError(error, stack, doing);
  }
}
