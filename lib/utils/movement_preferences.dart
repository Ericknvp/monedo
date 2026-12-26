import 'package:shared_preferences/shared_preferences.dart';

class MovementPreferences {
  final String uid;
  final SharedPreferences prefs;
  MovementPreferences(this.uid, this.prefs);

  static Future<MovementPreferences> load(String uid) async =>
      MovementPreferences(uid, await SharedPreferences.getInstance());

  String get _key => 'movement_default_account_$uid';
  String? get preferred => prefs.getString(_key);

  Future<bool> choose(String? id) => id == null
      ? prefs.remove(_key)
      : prefs.setString(_key, id);

  String? initialAccount(List<String> active) {
    if (active.length == 1) return active.single;
    return active.contains(preferred) ? preferred : null;
  }
}
