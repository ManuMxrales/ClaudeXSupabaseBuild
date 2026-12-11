import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

// Sin cuentas: cada dispositivo guarda quién es en cada mesa (equivale al localStorage de la web).

class Me {
  const Me({required this.id, required this.name});

  final String id;
  final String name;
}

class Identity {
  Identity(this._prefs);

  /// Se inicializa en `main()`.
  static late Identity instance;

  final SharedPreferences _prefs;

  static const _lastNameKey = 'cuadre:last-name';
  static String _meKey(String code) => 'cuadre:me:$code';

  Me? getMe(String code) {
    final raw = _prefs.getString(_meKey(code));
    if (raw == null) return null;
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      return Me(id: j['id'] as String, name: j['name'] as String);
    } catch (_) {
      return null;
    }
  }

  Future<void> saveMe(String code, Me me) async {
    await _prefs.setString(_meKey(code), jsonEncode({'id': me.id, 'name': me.name}));
    await _prefs.setString(_lastNameKey, me.name);
  }

  String get lastName => _prefs.getString(_lastNameKey) ?? '';
}
