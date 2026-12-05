import 'dart:async';
import 'package:flutter/widgets.dart';
import 'background/background_manager.dart';
import 'pairing/device_identity.dart';
import 'pairing/lan_transport.dart';
import 'pairing/paired_device.dart';
import 'pairing/pairing_controller.dart';
import 'security/biometric.dart';
import 'security/face.dart';
import 'security/password_dialogs.dart';
import 'security/password_store.dart';
import 'security/security_gate.dart';
import 'security/security_settings.dart';
import 'settings/appearance_settings.dart';
import 'settings/feature_settings.dart';
import 'settings/update_checker.dart';
import 'share/file_saver.dart';
import 'share/share_service.dart';

/// Jediné místo, kde se skládají služby aplikace (žádné paralelní systémy nastavení ani transportu).
class AppServices {
  AppServices._(this.kv, this.identity, this.pairing, this.pairingSettings, this.security, this.features, this.password,
      this.biometric, this.faceEmbedder, this.faceStore, this.gate, this.share, this.appearance, this.updates,
      this.background);

  final SecureKv kv;
  final DeviceIdentity identity;
  final PairingController pairing;
  final PairingSettings pairingSettings;
  final SecuritySettings security;
  final FeatureSettings features;
  final PasswordStore password;
  final BiometricAuthenticator biometric;
  final FaceEmbedder faceEmbedder;
  final FaceStore faceStore;
  final SecurityGate gate;
  final ShareService share;
  final AppearanceSettings appearance;
  final UpdateService updates;
  final BackgroundManager background;

  static Future<AppServices> create(GlobalKey<NavigatorState> nav) async {
    const kv = FlutterSecureKv();
    final identity = await DeviceIdentity.loadOrCreate(kv);
    final security = SecuritySettings(kv);
    final features = FeatureSettings(kv);
    final appearance = AppearanceSettings(kv);
    await Future.wait([security.load(), features.load(), appearance.load()]);
    final password = PasswordStore(kv);
    final biometric = LocalAuthBiometric();
    const face = UnavailableFaceEmbedder(); // model s ověřenou licencí zatím není
    final gate = SecurityGate(
      settings: security,
      password: password,
      biometric: biometric,
      face: face,
      prompt: (info) {
        final ctx = nav.currentContext;
        return ctx == null ? Future.value(null) : showPasswordPrompt(ctx, info);
      },
    );
    final pairingSettings = PairingSettings(kv);
    final pairing = PairingController(
      identity: identity,
      transport: LanTransport(identity: identity),
      store: PairedDeviceStore(kv),
      settings: pairingSettings,
      authorizer: gate.authorize,
    );
    final share = ShareService(
      saver: const FilePickerSaver(),
      isEnabled: () => features.sharingEnabled,
      authorize: gate.authorize,
    );
    pairing.onKnownMessage = (link, m) => unawaited(share.handleMessage(link, m));
    await pairing.load();
    if (pairing.devices.isNotEmpty) await pairing.listenForPeers(); // příjem sdílení a odpárování
    final updates = UpdateService();
    if (features.autoUpdateCheck) unawaited(updates.check()); // jen když to uživatel výslovně zapnul
    final background = BackgroundManager(service: MethodChannelBackgroundService(), features: features, pairing: pairing);
    share.onSent = background.engage;
    await background.start();
    return AppServices._(kv, identity, pairing, pairingSettings, security, features, password, biometric, face,
        FaceStore(kv), gate, share, appearance, updates, background);
  }
}

class Services extends InheritedWidget {
  const Services({super.key, required this.services, required super.child});
  final AppServices services;

  static AppServices of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<Services>()!.services;

  @override
  bool updateShouldNotify(Services old) => !identical(old.services, services);
}
