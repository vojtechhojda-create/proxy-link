import 'dart:async';
import 'package:flutter/foundation.dart';
import 'connection_payload.dart';

/// Drží aktuální obsah qr. Po vypršení platnosti (nebo na požádání) hned vygeneruje nový.
/// Jednorázové použití tokenu a jeho hash řeší až fáze 3 (připojení).
class ConnectionQrController extends ChangeNotifier {
  ConnectionQrController({
    required this.deviceCode,
    required this.fingerprint,
    required this.host,
    required this.port,
    this.validitySeconds = 120,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now {
    regenerate();
  }

  final String deviceCode;
  final String fingerprint;
  final String host;
  final int port;
  final int validitySeconds;
  final DateTime Function() _clock;

  late ConnectionPayload _payload;
  Timer? _timer;
  bool _disposed = false;

  ConnectionPayload get payload => _payload;

  void regenerate() {
    _timer?.cancel();
    _payload = ConnectionPayload.generate(
      deviceCode: deviceCode,
      fingerprint: fingerprint,
      host: host,
      port: port,
      validitySeconds: validitySeconds,
      now: _clock(),
    );
    _timer = Timer(Duration(seconds: validitySeconds), () {
      if (!_disposed) regenerate();
    });
    if (hasListeners) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }
}
