import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import '../pairing/paired_device.dart';

/// OVĚŘENÍ OBLIČEJEM: zatím jen logika, žádný model. Model embeddingů (MobileFaceNet nebo podobný)
/// se nesmí přibalit, dokud není ověřená licence vah (viz docs/security.md). Bez modelu je
/// [FaceEmbedder.isAvailable] false a aplikace obličej nenabízí (žádný falešný přepínač).
enum FaceAngle { front, right, left }

abstract interface class FaceEmbedder {
  bool get isAvailable;

  /// Embedding z jednoho záběru. Záběr se po výpočtu zahazuje, fotky se neukládají.
  Future<List<double>> embed(Uint8List image);
}

class UnavailableFaceEmbedder implements FaceEmbedder {
  const UnavailableFaceEmbedder();
  @override
  bool get isAvailable => false;
  @override
  Future<List<double>> embed(Uint8List image) => Future.error(StateError('model obličeje není k dispozici'));
}

class FaceTemplate {
  const FaceTemplate(this.embeddings);
  final Map<FaceAngle, List<double>> embeddings;

  Map<String, dynamic> toJson() => {for (final e in embeddings.entries) e.key.name: e.value};

  static FaceTemplate? fromJson(Object? j) {
    if (j is! Map) return null;
    try {
      final m = <FaceAngle, List<double>>{};
      for (final a in FaceAngle.values) {
        final v = j[a.name];
        if (v is! List || v.isEmpty) return null;
        m[a] = v.map((e) => (e as num).toDouble()).toList();
      }
      return FaceTemplate(m);
    } catch (_) {
      return null;
    }
  }
}

class FaceMatcher {
  /// Výchozí práh kosinové podobnosti je OPATRNÝ ODHAD, nic jsem neměřil (žádné FAR/FRR).
  /// Musí se vyladit na skutečném modelu a datech; nastavitelný.
  static const double defaultThreshold = 0.65;

  static double cosine(List<double> a, List<double> b) {
    if (a.length != b.length || a.isEmpty) return -1;
    var dot = 0.0, na = 0.0, nb = 0.0;
    for (var i = 0; i < a.length; i++) {
      dot += a[i] * b[i];
      na += a[i] * a[i];
      nb += b[i] * b[i];
    }
    if (na == 0 || nb == 0) return -1;
    return dot / (sqrt(na) * sqrt(nb));
  }

  /// Náhodné pořadí úhlů při ověření (odolnost proti přehrání předem připravených záběrů).
  static List<FaceAngle> randomOrder([Random? r]) => [...FaceAngle.values]..shuffle(r ?? Random.secure());

  static bool matches(FaceTemplate t, FaceAngle angle, List<double> probe, {double threshold = defaultThreshold}) =>
      cosine(t.embeddings[angle]!, probe) >= threshold;

  /// Ověření projde, když všechny požadované úhly (v daném pořadí) souhlasí.
  static bool verifyAll(FaceTemplate t, Map<FaceAngle, List<double>> probes, {double threshold = defaultThreshold}) =>
      probes.isNotEmpty && probes.entries.every((e) => matches(t, e.key, e.value, threshold: threshold));
}

/// Šablona (embeddingy, ne fotky) v bezpečném úložišti, které klíč drží v systémovém úložišti klíčů.
class FaceStore {
  FaceStore(this._kv);
  final SecureKv _kv;
  static const _key = 'face_template_v1';

  Future<bool> get hasData async => (await _kv.read(_key)) != null;

  Future<void> save(FaceTemplate t) => _kv.write(_key, jsonEncode(t.toJson()));

  Future<FaceTemplate?> load() async {
    final raw = await _kv.read(_key);
    if (raw == null) return null;
    try {
      return FaceTemplate.fromJson(jsonDecode(raw));
    } catch (_) {
      return null;
    }
  }

  Future<void> delete() => _kv.delete(_key);
}
