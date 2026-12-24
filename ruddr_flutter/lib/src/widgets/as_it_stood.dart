import 'package:flutter_hooks/flutter_hooks.dart';

/// What a view that reads its state itself draws: [now], and, once it's
/// [leaving], the last it had before, so that it leaves as it stood
/// (motion.md, *Phone*): what closes it empties the state it reads while
/// it's still on screen.
T useAsItStood<T>(T now, {required bool leaving}) {
  final stood = useRef(now);
  if (!leaving) stood.value = now;
  return stood.value;
}
