import 'package:shared_preferences/shared_preferences.dart';

import 'api_service.dart';

class NotifikasiService {
  static const String _readKeyPrefix = 'notif_read_';

  Future<List<Map<String, dynamic>>> getNotifikasi() async {
    final prefs = await SharedPreferences.getInstance();
    final isLoggedIn = prefs.getBool('is_logged_in') ?? false;
    final noHp = isLoggedIn ? prefs.getString('user_no_hp') : null;

    return ApiService.getNotifikasi(noHp: noHp);
  }

  Future<bool> perluLoginUlang() async {
    final prefs = await SharedPreferences.getInstance();
    final isLoggedIn = prefs.getBool('is_logged_in') ?? false;
    final token = prefs.getString(ApiService.authTokenPreferenceKey);

    return isLoggedIn && (token == null || token.isEmpty);
  }

  Future<Set<String>> getIdDibaca() async {
    final prefs = await SharedPreferences.getInstance();
    final noHp = await _getCurrentPhone();
    return (prefs.getStringList(_readKey(noHp)) ?? <String>[]).toSet();
  }

  Future<int> hitungJumlahBelumDibaca([
    List<Map<String, dynamic>>? notifications,
  ]) async {
    final currentNotifications = notifications ?? await getNotifikasi();
    final readIds = await getIdDibaca();

    return currentNotifications.where((notification) {
      final id = notification['id']?.toString();
      return id != null && !readIds.contains(id);
    }).length;
  }

  Future<void> tandaiDibaca(Map<String, dynamic> notification) async {
    final id = notification['id']?.toString();
    if (id == null) {
      return;
    }

    final prefs = await SharedPreferences.getInstance();
    final noHp = await _getCurrentPhone();
    final key = _readKey(noHp);
    final readIds = (prefs.getStringList(key) ?? <String>[]).toSet()..add(id);

    await prefs.setStringList(key, readIds.toList());
  }

  Future<void> tandaiSemuaDibaca(
    List<Map<String, dynamic>> notifications,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final noHp = await _getCurrentPhone();
    final key = _readKey(noHp);
    final readIds = (prefs.getStringList(key) ?? <String>[]).toSet();

    for (final notification in notifications) {
      final id = notification['id']?.toString();
      if (id != null) {
        readIds.add(id);
      }
    }

    await prefs.setStringList(key, readIds.toList());
  }

  Future<String?> _getCurrentPhone() async {
    final prefs = await SharedPreferences.getInstance();
    if (!(prefs.getBool('is_logged_in') ?? false)) {
      return null;
    }

    final noHp = prefs.getString('user_no_hp')?.trim();
    return noHp == null || noHp.isEmpty ? null : noHp;
  }

  String _readKey(String? noHp) {
    return '$_readKeyPrefix${noHp ?? 'umum'}';
  }
}
