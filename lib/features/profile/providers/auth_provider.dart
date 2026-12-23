import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/services/google_api_service.dart';

/// Whether Google Calendar and Tasks access is connected.
class GoogleConnectionNotifier extends Notifier<bool> {
  final _service = GoogleApiService();

  @override
  bool build() {
    _service.reconnectSilently().then((connected) {
      if (ref.mounted) state = connected;
    });
    return _service.isConnected;
  }

  Future<bool> connect() async {
    final connected = await _service.connect();
    if (ref.mounted) state = connected;
    return connected;
  }

  Future<void> disconnect() async {
    await _service.disconnect();
    if (ref.mounted) state = false;
  }
}

final googleConnectionProvider = NotifierProvider<GoogleConnectionNotifier, bool>(GoogleConnectionNotifier.new);
