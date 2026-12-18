import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'api.dart';

class AuthStore extends ChangeNotifier {
  AuthStore(this.api) {
    api.onUnauthorized = () => logout();
  }
  final Api api;
  Json? user;
  bool ready = false;
  SharedPreferences? _p;

  bool get loggedIn => user != null;
  bool get isAdmin => user?['role'] == 'admin';
  bool get isMerchant => user?['isMerchant'] == true;
  bool get dark => (user?['settings'] as Map?)?['dark'] == true;
  String get name => (user?['name'] ?? '').toString();

  Future<void> init() async {
    _p = await SharedPreferences.getInstance();
    final token = _p!.getString('token');
    if (token != null) {
      api.token = token;
      try {
        user = (await api.get('/auth/me'))['user'] as Json;
        _cacheUser();
      } on ApiException catch (e) {
        if (e.status == 401) {
          await _clear();
        } else {
          final c = _p!.getString('user'); // offline: pakai data tersimpan
          if (c != null) user = jsonDecode(c) as Json;
        }
      }
    }
    ready = true;
    notifyListeners();
  }

  void _cacheUser() => _p?.setString('user', jsonEncode(user));

  Future<void> _clear() async {
    api.token = null;
    user = null;
    await _p?.remove('token');
    await _p?.remove('user');
  }

  Future<void> _session(dynamic res) async {
    api.token = res['token'] as String;
    user = res['user'] as Json;
    await _p?.setString('token', api.token!);
    _cacheUser();
    notifyListeners();
  }

  Future<void> acceptSession(dynamic res) => _session(res);
  Future<void> login(String id, String pw) async => _session(await api.post('/auth/login', {'identifier': id, 'password': pw}));
  Future<void> verifyOtp(String id, String code, String purpose) async =>
      _session(await api.post('/auth/otp/verify', {'identifier': id, 'code': code, 'purpose': purpose}));

  Future<void> logout() async {
    await _clear();
    notifyListeners();
  }

  Future<void> refresh() async {
    user = (await api.get('/auth/me'))['user'] as Json;
    _cacheUser();
    notifyListeners();
  }

  Future<void> patchMe(Json body) async {
    user = (await api.patch('/auth/me', body))['user'] as Json;
    _cacheUser();
    notifyListeners();
  }

  Future<void> setSetting(String key, bool v) async {
    // optimistis, kembalikan bila gagal
    final old = Map<String, dynamic>.from((user?['settings'] as Map?) ?? {});
    user = {...?user, 'settings': {...old, key: v}};
    notifyListeners();
    try {
      await patchMe({'settings': {key: v}});
    } catch (_) {
      user = {...?user, 'settings': old};
      notifyListeners();
      rethrow;
    }
  }
}

class CartItem {
  CartItem(this.product, this.qty);
  final Json product;
  int qty;
  int get price => (product['price'] as num).toInt();
  String get id => product['id'] as String;
  Json toJson() => {'product': product, 'qty': qty};
}

class CartStore extends ChangeNotifier {
  final List<CartItem> items = [];
  SharedPreferences? _p;
  String? _userId;

  String get _key => _userId == null ? 'cart_guest' : 'cart_$_userId';

  void _load() {
    items.clear();
    final raw = _p?.getString(_key);
    if (raw != null) {
      try {
        for (final e in jsonDecode(raw) as List) {
          items.add(CartItem(Map<String, dynamic>.from(e['product'] as Map), (e['qty'] as num).toInt()));
        }
      } catch (_) {}
    }
  }

  Future<void> init([String? userId]) async {
    _p = await SharedPreferences.getInstance();
    _userId = userId;
    _load();
  }

  void setUser(String? userId) {
    if (_userId == userId) return;
    _userId = userId;
    _load();
    notifyListeners();
  }

  int get count => items.fold(0, (s, i) => s + i.qty);
  int get subtotal => items.fold(0, (s, i) => s + i.price * i.qty);

  void _save() {
    _p?.setString(_key, jsonEncode(items.map((e) => e.toJson()).toList()));
    notifyListeners();
  }

  void add(Json product, int qty) {
    final i = items.indexWhere((e) => e.id == product['id']);
    final max = (product['stock'] as num?)?.toInt() ?? 99;
    if (i >= 0) {
      items[i].qty = (items[i].qty + qty).clamp(1, max < 1 ? 1 : max);
    } else {
      items.add(CartItem(product, qty.clamp(1, max < 1 ? 1 : max)));
    }
    _save();
  }

  void setQty(String id, int qty) {
    final i = items.indexWhere((e) => e.id == id);
    if (i < 0) return;
    if (qty < 1) {
      items.removeAt(i);
    } else {
      items[i].qty = qty;
    }
    _save();
  }

  void clear() {
    items.clear();
    _save();
  }
}
