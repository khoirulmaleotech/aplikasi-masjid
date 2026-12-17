import 'package:flutter/foundation.dart';

/// Alamat API. Timpa dengan: --dart-define=API_BASE_URL=https://api.contoh.id/api
String resolveApiBase() {
  const fromEnv = String.fromEnvironment('API_BASE_URL');
  if (fromEnv.isNotEmpty) return fromEnv;
  if (kIsWeb) {
    final o = Uri.base;
    // Jika web disajikan oleh backend yang sama di domain/IP live, gunakan origin-nya
    if (o.host != 'localhost' && o.host != '127.0.0.1') return '${o.origin}/api';
  }
  return 'http://157.245.199.198/api';
}

/// Asal server (untuk gambar unggahan)
String apiOrigin(String apiBase) => apiBase.endsWith('/api') ? apiBase.substring(0, apiBase.length - 4) : apiBase;
