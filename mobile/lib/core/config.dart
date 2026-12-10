import 'package:flutter/foundation.dart';

/// Alamat API. Timpa dengan: --dart-define=API_BASE_URL=https://api.contoh.id/api
String resolveApiBase() {
  const fromEnv = String.fromEnvironment('API_BASE_URL');
  if (fromEnv.isNotEmpty) return fromEnv;
  if (kIsWeb) {
    final o = Uri.base;
    // Web disajikan oleh server backend yang sama (satu origin)
    if (o.host != 'localhost' && o.host != '127.0.0.1') return '${o.origin}/api';
    if (o.port == 3000) return '${o.origin}/api';
    return 'http://localhost:3000/api';
  }
  if (defaultTargetPlatform == TargetPlatform.android) return 'http://10.0.2.2:3000/api'; // emulator Android
  return 'http://localhost:3000/api'; // iOS simulator / desktop
}

/// Asal server (untuk gambar unggahan)
String apiOrigin(String apiBase) => apiBase.endsWith('/api') ? apiBase.substring(0, apiBase.length - 4) : apiBase;
