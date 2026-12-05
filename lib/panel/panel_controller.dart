import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'panel_models.dart';

/// Udržení displeje zapnutého, dokud se čeká na odpověď. Za rozhraním kvůli testům.
abstract interface class KeepAwake {
  Future<void> enable();
  Future<void> disable();
}

class WakelockKeepAwake implements KeepAwake {
  const WakelockKeepAwake();
  @override
  Future<void> enable() => WakelockPlus.enable();
  @override
  Future<void> disable() => WakelockPlus.disable();
}

/// Řídí zobrazení panelu. Jeden panel naraz: nový panel nahradí předchozí (ten skončí jako dismissed).
class ProxyPanelController extends ChangeNotifier {
  ProxyPanelController({KeepAwake keepAwake = const WakelockKeepAwake()}) : _keepAwake = keepAwake;

  final KeepAwake _keepAwake;
  ProxyPanelData? _current;
  Completer<ProxyPanelResult>? _completer;
  Timer? _expiry;
  bool _awake = false;

  /// Aktuálně zobrazený panel, null = skrytý.
  ProxyPanelData? get current => _current;
  bool get isVisible => _current != null;

  /// Zobrazí panel a vrátí výsledek. U žádosti se displej nevypne, dokud se čeká na odpověď.
  Future<ProxyPanelResult> show(ProxyPanelData data) {
    _finish(ProxyPanelResult.dismissed, hide: false);
    final c = Completer<ProxyPanelResult>();
    _completer = c;
    _current = data;
    _setAwake(data.isRequest);
    if (data.isRequest && data.expiresIn != null) {
      _expiry = Timer(data.expiresIn!, _onExpired);
    }
    notifyListeners();
    return c.future;
  }

  void _onExpired() {
    final cur = _current;
    if (cur == null || !cur.isRequest) return;
    // nejdřív výsledek, pak se panel změní na stav "vypršelo" (zůstane, dokud ho uživatel nezavře)
    final c = _completer;
    _completer = null;
    c?.complete(ProxyPanelResult.expired);
    _expiry = null;
    _current = cur.expired;
    _setAwake(false);
    if (_current == null) {
      notifyListeners();
      return;
    }
    // stav "vypršelo" se už s ničím neváže, zavírá se křížkem
    _completer = Completer<ProxyPanelResult>();
    notifyListeners();
  }

  /// Tlačítko Přijmout.
  void accept() {
    if (_current?.isRequest ?? false) _finish(ProxyPanelResult.accepted);
  }

  /// Tlačítko Zamítnout (u žádosti také křížek a Zpět).
  void reject() {
    if (_current?.isRequest ?? false) _finish(ProxyPanelResult.rejected);
  }

  /// Křížek: u žádosti Zamítnout, jinak zavření.
  void close() {
    if (_current == null) return;
    _finish(_current!.isRequest ? ProxyPanelResult.rejected : ProxyPanelResult.dismissed);
  }

  /// Zavře panel jen když je to ještě čekající žádost (stav "vypršelo" nechá, dokud ho uživatel nezavře).
  void closeIfRequest() {
    if (_current?.isRequest ?? false) close();
  }

  /// Systémové tlačítko Zpět: zavře panel jako Zamítnout (u žádosti). Vrací true, když to zpracovalo.
  bool handleBack() {
    if (_current == null) return false;
    close();
    return true;
  }

  void _finish(ProxyPanelResult r, {bool hide = true}) {
    _expiry?.cancel();
    _expiry = null;
    final c = _completer;
    _completer = null;
    if (hide) _current = null;
    _setAwake(false);
    if (c != null && !c.isCompleted) c.complete(r);
    if (hide) notifyListeners();
  }

  void _setAwake(bool on) {
    if (on == _awake) return;
    _awake = on;
    unawaited((on ? _keepAwake.enable() : _keepAwake.disable()).catchError((_) {}));
  }

  @override
  void dispose() {
    _finish(ProxyPanelResult.dismissed, hide: false);
    super.dispose();
  }
}

/// Systémové tlačítko Zpět má při zobrazeném panelu přednost před zavíráním obrazovek.
/// Registruje se v main() PŘED runApp, aby se zavolal dřív než navigátor aplikace.
class ProxyPanelBackObserver with WidgetsBindingObserver {
  ProxyPanelBackObserver(this.controller);
  final ProxyPanelController controller;

  @override
  Future<bool> didPopRoute() async => controller.handleBack();
}
