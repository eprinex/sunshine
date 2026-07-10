import 'dart:async';

/// Fired after cloud restore writes local SharedPreferences so UI can reload.
class RestoreSignal {
  RestoreSignal._();

  static final _controller = StreamController<int>.broadcast();
  static int _generation = 0;

  static Stream<int> get events async* {
    yield _generation;
    yield* _controller.stream;
  }

  static void notifyDataRestored() {
    _generation++;
    if (!_controller.isClosed) {
      _controller.add(_generation);
    }
  }
}
