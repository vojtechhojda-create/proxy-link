/// Akce, u kterých se (po zapnutí "Ověřit při důležitých akcích") vyžaduje ověření.
/// Kritické akce nesmí projít samotným ověřením obličejem (otisk nebo heslo).
/// Rozdělení je návrh autora ke schválení.
enum SensitiveAction {
  acceptDevice(false),
  acceptFile(false),
  unpair(true),
  changeSecurity(true),
  deleteFaceData(true);

  const SensitiveAction(this.isCritical);
  final bool isCritical;
}
