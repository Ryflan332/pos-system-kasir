import 'dart:convert';
import 'dart:io';
import 'package:shared_preferences/shared_preferences.dart';
import 'api_service.dart';

class OfflineService {
  static const _keyCachedProducts = 'offline_cached_products';
  static const _keyCachedCategories = 'offline_cached_categories';
  static const _keyCachedSettings = 'offline_cached_settings';
  static const _keyCachedShift = 'offline_cached_shift';
  static const _keyPendingQueue = 'offline_tx_queue';
  static const _keyLocalHolds = 'offline_local_holds';

  static Future<bool> hasInternet() async {
    try {
      await ApiService.get('/health');
      return true;
    } on SocketException {
      return false;
    } catch (_) {
      // Fallback: if /health returned 404 or non-socket error, check DNS/socket
      try {
        final res = await InternetAddress.lookup('google.com')
            .timeout(const Duration(seconds: 2));
        return res.isNotEmpty && res.first.rawAddress.isNotEmpty;
      } catch (_) {
        return false;
      }
    }
  }

  static Future<void> cacheProducts(List<dynamic> products) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyCachedProducts, jsonEncode(products));
  }

  static Future<List<dynamic>> getCachedProducts() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyCachedProducts);
    if (raw == null) return [];
    return jsonDecode(raw) as List<dynamic>;
  }

  static Future<void> cacheCategories(List<dynamic> categories) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyCachedCategories, jsonEncode(categories));
  }

  static Future<List<dynamic>> getCachedCategories() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyCachedCategories);
    if (raw == null) return [];
    return jsonDecode(raw) as List<dynamic>;
  }

  static Future<void> cacheStoreSettings(Map<String, dynamic> settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyCachedSettings, jsonEncode(settings));
  }

  static Future<Map<String, dynamic>> getCachedStoreSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyCachedSettings);
    if (raw == null) return {};
    return Map<String, dynamic>.from(jsonDecode(raw) as Map);
  }

  static Future<int> getQueueCount() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyPendingQueue);
    if (raw == null) return 0;
    return (jsonDecode(raw) as List<dynamic>).length;
  }

  static Future<void> cacheShiftStatus(bool isOpen) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyCachedShift, isOpen);
  }

  static Future<bool> getCachedShiftStatus() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyCachedShift) ?? false;
  }

  static Future<void> enqueueTransaction(Map<String, dynamic> payload) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyPendingQueue);
    final list = raw != null ? (jsonDecode(raw) as List<dynamic>) : <dynamic>[];
    list.add(payload);
    await prefs.setString(_keyPendingQueue, jsonEncode(list));
  }

  static Future<void> saveLocalHoldOrder(Map<String, dynamic> tx) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyLocalHolds);
    final list = raw != null ? (jsonDecode(raw) as List<dynamic>) : <dynamic>[];
    list.add(tx);
    await prefs.setString(_keyLocalHolds, jsonEncode(list));
  }

  static Future<int> syncQueue() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyPendingQueue);
    if (raw == null) return 0;
    final list = jsonDecode(raw) as List<dynamic>;
    if (list.isEmpty) return 0;

    final remaining = <dynamic>[];
    int synced = 0;
    for (final item in list) {
      try {
        await ApiService.post('/transactions', Map<String, dynamic>.from(item as Map));
        synced++;
      } catch (_) {
        remaining.add(item);
      }
    }
    await prefs.setString(_keyPendingQueue, jsonEncode(remaining));
    return synced;
  }
}
