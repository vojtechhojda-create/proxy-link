import 'package:flutter/material.dart';
import '../design/proxy_button.dart';
import '../design/proxy_status.dart';
import '../design/proxy_switch.dart';
import '../design/proxy_theme.dart';
import '../design/tokens.dart';
import '../l10n/app_localizations.dart';
import '../services.dart';
import 'password_dialogs.dart';
import 'security_settings.dart';
import 'sensitive_action.dart';

/// Nastavení > Zabezpečení. Kontrola zabezpečení připojení tu přepínač nemá (běží vždy).
class SecurityScreen extends StatefulWidget {
  const SecurityScreen({super.key});
  @override
  State<SecurityScreen> createState() => _SecurityScreenState();
}

class _SecurityScreenState extends State<SecurityScreen> {
  bool? _bio, _pwSet, _allowMore, _faceData;
  String? _msg;
  ProxyStatus _msgKind = ProxyStatus.info;

  Future<void> _refresh() async {
    final s = Services.of(context);
    final v = await Future.wait<bool>([
      s.biometric.isAvailable,
      s.password.isSet,
      s.pairingSettings.allowAdditional(),
      s.faceStore.hasData,
    ]);
    if (mounted) {
      setState(() {
        _bio = v[0];
        _pwSet = v[1];
        _allowMore = v[2];
        _faceData = v[3];
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_bio == null) _refresh();
  }

  void _say(ProxyStatus k, String m) => setState(() {
        _msgKind = k;
        _msg = m;
      });

  Future<bool> _auth() async {
    final s = Services.of(context);
    final ok = await s.gate.authorize(SensitiveAction.changeSecurity);
    if (!ok && mounted && s.gate.lastDenied != 'cancelled') _say(ProxyStatus.warning, AppLocalizations.of(context).authDenied);
    return ok;
  }

  Future<void> _setPassword() async {
    final l = AppLocalizations.of(context);
    final s = Services.of(context);
    if (_pwSet == true && !await _auth()) return;
    if (!mounted) return;
    final pw = await showNewPasswordDialog(context);
    if (pw == null) return;
    await s.password.setPassword(pw);
    _say(ProxyStatus.success, l.passwordSaved);
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final s = Services.of(context);
    final tt = Theme.of(context).textTheme;
    final p = ProxyTheme.of(context);
    return Scaffold(
      body: SafeArea(
        child: ListenableBuilder(
          listenable: s.security,
          builder: (context, _) {
            final cfg = s.security;
            String label(AuthMethod m) => switch (m) {
                  AuthMethod.face => l.methodFace,
                  AuthMethod.password => l.methodPassword,
                  AuthMethod.fingerprint => l.methodFingerprint,
                };
            final faceAvail = s.faceEmbedder.isAvailable;
            final methods = [
              AuthMethod.password,
              if (_bio == true) AuthMethod.fingerprint,
              if (faceAvail) AuthMethod.face,
            ];
            return ListView(padding: const EdgeInsets.all(ProxySpace.s16), children: [
              Text(l.securityTitle, style: tt.headlineMedium),
              const SizedBox(height: ProxySpace.s16),
              ProxySwitchTile(
                label: l.securityRequire,
                value: cfg.requireAuth,
                // zapnutí vyžaduje heslo (slouží vždy jako záloha); změna zabezpečení se sama ověřuje
                onChanged: (v) async {
                  if (v && _pwSet != true) return _say(ProxyStatus.warning, l.passwordNeeded);
                  if (!await _auth()) return;
                  await cfg.setRequireAuth(v);
                },
              ),
              Text(l.securityMethod, style: tt.titleMedium),
              const SizedBox(height: ProxySpace.s8),
              Wrap(spacing: ProxySpace.s8, runSpacing: ProxySpace.s8, children: [
                for (final m in methods)
                  ProxyButton(
                    label: label(m),
                    icon: cfg.method == m ? 'accept' : null,
                    width: 160,
                    onPressed: () async {
                      if (!await _auth()) return;
                      await cfg.setMethod(m);
                    },
                  ),
              ]),
              const SizedBox(height: ProxySpace.s8),
              if (_bio == false) _note(ProxyStatus.info, l.biometricUnavailable, tt, p),
              if (!faceAvail) _note(ProxyStatus.info, l.faceUnavailable, tt, p),
              if (faceAvail) _note(ProxyStatus.warning, l.faceNotice, tt, p),
              const SizedBox(height: ProxySpace.s16),
              ProxyButton(label: _pwSet == true ? l.passwordChange : l.passwordSet, icon: 'password', width: 220, onPressed: _setPassword),
              const SizedBox(height: ProxySpace.s16),
              ProxySwitchTile(
                label: l.securityAllowAdditional,
                value: _allowMore ?? false,
                onChanged: (v) async {
                  if (!await _auth()) return;
                  await s.pairingSettings.setAllowAdditional(v);
                  await _refresh();
                },
              ),
              if (_faceData == true)
                ProxyButton(
                  label: l.faceDelete,
                  width: 220,
                  onPressed: () async {
                    if (!await s.gate.authorize(SensitiveAction.deleteFaceData)) return;
                    await s.faceStore.delete();
                    await _refresh();
                  },
                ),
              if (_msg != null) _note(_msgKind, _msg!, tt, p),
              const SizedBox(height: ProxySpace.s16),
              ProxyButton(label: l.buttonBack, icon: 'back', width: 180, onPressed: () => Navigator.of(context).pop()),
            ]);
          },
        ),
      ),
    );
  }

  Widget _note(ProxyStatus k, String text, TextTheme tt, ProxyTheme p) => Padding(
        padding: const EdgeInsets.symmetric(vertical: ProxySpace.s4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ProxyStatusIcon(k, size: 20),
          const SizedBox(width: ProxySpace.s8),
          Expanded(child: Text(text, style: tt.bodyMedium?.copyWith(color: p.accentText))),
        ]),
      );
}
