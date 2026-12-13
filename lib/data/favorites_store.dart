import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Favoriler — cihazda saklanır, sunucu yok.
///
/// Sadece kimlik değil, favoriye alındığı ANDAKİ fiyat da saklanıyor.
/// Sebebi: katalogdaki `previousPrice` yalnızca son taramayla kıyas veriyor
/// (6 saatlik pencere). Kullanıcı bir ürünü bir hafta önce favorilediyse asıl
/// merak ettiği "o günden bu yana ne oldu". İki ölçüt farklı sorulara cevap
/// veriyor, ikisi de tutuluyor.
class FavoritesStore {
  FavoritesStore._(this._prefs, this._entries);

  static const _key = 'favoriler_v1';

  final SharedPreferences _prefs;
  final Map<String, FavoriteEntry> _entries;

  static Future<FavoritesStore> load() async {
    final prefs = await SharedPreferences.getInstance();
    return FavoritesStore._(prefs, _decode(prefs.getString(_key)));
  }

  static Map<String, FavoriteEntry> _decode(String? raw) {
    if (raw == null || raw.isEmpty) return {};
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return map.map((k, v) =>
          MapEntry(k, FavoriteEntry.fromJson(v as Map<String, dynamic>)));
    } catch (_) {
      // Bozuk kayıt yüzünden uygulama açılmamazlık etmesin.
      return {};
    }
  }

  Iterable<String> get ids => _entries.keys;
  int get count => _entries.length;
  bool contains(String id) => _entries.containsKey(id);
  FavoriteEntry? entry(String id) => _entries[id];

  /// Favoriye ekler ya da çıkarır; yeni durumu döner.
  Future<bool> toggle(String id, {double? priceNow}) async {
    final nowFavorite = !_entries.containsKey(id);
    if (nowFavorite) {
      _entries[id] = FavoriteEntry(
        addedAt: DateTime.now(),
        priceWhenAdded: priceNow,
      );
    } else {
      _entries.remove(id);
    }
    await _persist();
    return nowFavorite;
  }

  Future<void> _persist() => _prefs.setString(
        _key,
        jsonEncode(_entries.map((k, v) => MapEntry(k, v.toJson()))),
      );
}

class FavoriteEntry {
  const FavoriteEntry({required this.addedAt, this.priceWhenAdded});

  final DateTime addedAt;
  final double? priceWhenAdded;

  factory FavoriteEntry.fromJson(Map<String, dynamic> json) => FavoriteEntry(
        addedAt: DateTime.tryParse(json['addedAt'] as String? ?? '') ??
            DateTime.now(),
        priceWhenAdded: (json['priceWhenAdded'] as num?)?.toDouble(),
      );

  Map<String, dynamic> toJson() => {
        'addedAt': addedAt.toIso8601String(),
        if (priceWhenAdded != null) 'priceWhenAdded': priceWhenAdded,
      };
}
