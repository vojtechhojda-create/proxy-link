import 'package:flutter/widgets.dart';
import 'panel_controller.dart';

/// Zpřístupňuje řadič panelu celé aplikaci.
class ProxyPanelScope extends InheritedWidget {
  const ProxyPanelScope({super.key, required this.controller, required super.child});
  final ProxyPanelController controller;

  static ProxyPanelController of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ProxyPanelScope>()!.controller;

  @override
  bool updateShouldNotify(ProxyPanelScope old) => !identical(old.controller, controller);
}
