import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../app_info.dart';
import '../design/proxy_button.dart';
import '../design/proxy_status.dart';
import '../design/proxy_theme.dart';
import '../design/tokens.dart';
import '../l10n/app_localizations.dart';
import '../services.dart';
import 'update_checker.dart';

/// Nastavení > O aplikaci: verze, autor, kontrola aktualizací (po stisku), licence.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final u = Services.of(context).updates;
    final tt = Theme.of(context).textTheme;
    final p = ProxyTheme.of(context);

    Widget row(ProxyStatus s, String text) => Padding(
          padding: const EdgeInsets.symmetric(vertical: ProxySpace.s4),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            ProxyStatusIcon(s),
            const SizedBox(width: ProxySpace.s8),
            Expanded(child: Text(text, style: tt.bodyLarge?.copyWith(color: p.accentText))),
          ]),
        );

    return Scaffold(
      body: SafeArea(
        child: ListenableBuilder(
          listenable: u,
          builder: (context, _) {
            final r = u.last;
            return ListView(padding: const EdgeInsets.all(ProxySpace.s16), children: [
              Text(l.appName, style: tt.displayLarge),
              Text(l.slogan, style: tt.bodySmall),
              const SizedBox(height: ProxySpace.s16),
              Text(l.aboutVersion(kAppVersion), style: tt.bodyLarge),
              Text(l.aboutCreatedBy(kAuthor), style: tt.bodyLarge),
              const SizedBox(height: ProxySpace.s16),
              ProxyButton(label: l.aboutCheckUpdates, icon: 'update', width: 260, onPressed: u.busy ? null : u.check),
              if (u.busy) row(ProxyStatus.info, l.aboutChecking),
              if (r is UpToDate) row(ProxyStatus.success, l.aboutUpToDate),
              if (r is UpdateFailed) row(ProxyStatus.warning, l.aboutUpdateFailed),
              if (r is UpdateAvailable) ...[
                row(ProxyStatus.info, l.aboutUpdateAvailable(r.version)),
                SelectableText(r.apkUrl ?? r.pageUrl, style: tt.bodySmall),
                Text(r.sha256 != null ? l.aboutChecksum(r.sha256!) : l.aboutChecksumMissing, style: tt.bodySmall),
                const SizedBox(height: ProxySpace.s4),
                ProxyButton(label: l.aboutCopyLink, onPressed: () => Clipboard.setData(ClipboardData(text: r.apkUrl ?? r.pageUrl))),
                Text(l.aboutNoSilentInstall, style: tt.bodySmall),
              ],
              const SizedBox(height: ProxySpace.s24),
              Text(l.aboutLicenses, style: tt.titleMedium),
              const SizedBox(height: ProxySpace.s8),
              Text(l.aboutFontsLicense, style: tt.bodyMedium),
              Text(l.aboutModelLicense, style: tt.bodyMedium),
              const SizedBox(height: ProxySpace.s8),
              ProxyButton(
                label: l.aboutShowLicenses,
                icon: 'about',
                width: 260,
                onPressed: () => showLicensePage(
                    context: context, applicationName: l.appName, applicationVersion: kAppVersion, applicationLegalese: l.aboutCreatedBy(kAuthor)),
              ),
              const SizedBox(height: ProxySpace.s16),
              ProxyButton(label: l.buttonBack, icon: 'back', width: 180, onPressed: () => Navigator.of(context).pop()),
            ]);
          },
        ),
      ),
    );
  }
}
