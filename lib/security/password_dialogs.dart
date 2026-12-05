import 'package:flutter/material.dart';
import '../design/proxy_button.dart';
import '../design/tokens.dart';
import '../l10n/app_localizations.dart';
import 'password_store.dart';
import 'security_gate.dart';

/// Dialog pro zadání hesla při ověření důležité akce. Vrací heslo, nebo null při zrušení.
Future<String?> showPasswordPrompt(BuildContext context, PasswordPromptInfo info) {
  final l = AppLocalizations.of(context);
  final c = TextEditingController();
  return showDialog<String>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => AlertDialog(
      backgroundColor: ProxyColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(ProxyRadius.r)),
      title: Text(l.passwordPromptTitle),
      content: info.lockedFor != null
          ? Text(l.passwordLocked(info.lockedFor!.inSeconds + 1))
          : Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: c, obscureText: true, autofocus: true, maxLength: PasswordStore.maxLength, onSubmitted: (v) => Navigator.of(ctx).pop(v)),
              if (info.wrong) Text(l.passwordWrong, style: Theme.of(ctx).textTheme.bodySmall),
            ]),
      actions: [
        ProxyButton(label: l.buttonCancel, onPressed: () => Navigator.of(ctx).pop()),
        ProxyButton(label: l.buttonOk, onPressed: () => Navigator.of(ctx).pop(info.lockedFor != null ? '' : c.text)),
      ],
    ),
  ).whenComplete(c.dispose);
}

/// Dialog pro nastavení nového hesla (dvakrát). Vrací heslo, nebo null.
Future<String?> showNewPasswordDialog(BuildContext context) {
  final l = AppLocalizations.of(context);
  final a = TextEditingController(), b = TextEditingController();
  String? error;
  return showDialog<String>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        backgroundColor: ProxyColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(ProxyRadius.r)),
        title: Text(l.passwordSet),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: a, obscureText: true, maxLength: PasswordStore.maxLength, decoration: InputDecoration(labelText: l.passwordNew)),
          TextField(controller: b, obscureText: true, maxLength: PasswordStore.maxLength, decoration: InputDecoration(labelText: l.passwordConfirm)),
          if (error != null) Text(error!, style: Theme.of(ctx).textTheme.bodySmall),
        ]),
        actions: [
          ProxyButton(label: l.buttonCancel, onPressed: () => Navigator.of(ctx).pop()),
          ProxyButton(
            label: l.buttonSave,
            onPressed: () {
              if (a.text.length < PasswordStore.minLength) return setState(() => error = l.passwordTooShort);
              if (a.text != b.text) return setState(() => error = l.passwordMismatch);
              Navigator.of(ctx).pop(a.text);
            },
          ),
        ],
      ),
    ),
  ).whenComplete(() {
    a.dispose();
    b.dispose();
  });
}
