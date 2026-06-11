import 'dart:async';

/// Broadcasts refresh signals from socket events and periodic polling.
class PortalRefreshService {
  PortalRefreshService._();
  static final PortalRefreshService instance = PortalRefreshService._();

  final _controller = StreamController<int>.broadcast();
  Timer? _pollTimer;
  int _tick = 0;

  Stream<int> get ticks => _controller.stream;

  void start({Duration interval = const Duration(seconds: 30)}) {
    stop();
    _pollTimer = Timer.periodic(interval, (_) => notify());
  }

  void notify() {
    _tick++;
    if (!_controller.isClosed) {
      _controller.add(_tick);
    }
  }

  void stop() {
    _pollTimer?.cancel();
    _pollTimer = null;
  }

  void dispose() {
    stop();
    _controller.close();
  }
}
