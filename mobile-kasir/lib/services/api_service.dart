import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../config/api_config.dart';

class ApiService {
  static Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('pos_token');
  }

  static Future<Map<String, dynamic>?> getSavedUser() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('pos_user');
    if (raw == null) return null;
    return jsonDecode(raw) as Map<String, dynamic>;
  }

  static Future<void> saveSession(String token, Map<String, dynamic> user) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('pos_token', token);
    await prefs.setString('pos_user', jsonEncode(user));
  }

  static Future<void> clearSession() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('pos_token');
    await prefs.remove('pos_user');
  }

  static Future<Map<String, String>> _headers() async {
    final token = await getToken();
    return {
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  static dynamic _handleResponse(http.Response res) {
    final body = res.body.isNotEmpty ? jsonDecode(res.body) : {};
    if (res.statusCode >= 200 && res.statusCode < 300) {
      return body;
    }
    final message = (body is Map && body['error'] != null)
        ? body['error'].toString()
        : 'Terjadi kesalahan (${res.statusCode})';
    throw Exception(message);
  }

  static Future<dynamic> get(String path) async {
    final res = await http
        .get(
          Uri.parse('${ApiConfig.baseUrl}$path'),
          headers: await _headers(),
        )
        .timeout(const Duration(seconds: 10));
    return _handleResponse(res);
  }

  static Future<dynamic> post(String path, Map<String, dynamic> data) async {
    final res = await http
        .post(
          Uri.parse('${ApiConfig.baseUrl}$path'),
          headers: await _headers(),
          body: jsonEncode(data),
        )
        .timeout(const Duration(seconds: 10));
    return _handleResponse(res);
  }

  static Future<dynamic> put(String path, Map<String, dynamic> data) async {
    final res = await http
        .put(
          Uri.parse('${ApiConfig.baseUrl}$path'),
          headers: await _headers(),
          body: jsonEncode(data),
        )
        .timeout(const Duration(seconds: 10));
    return _handleResponse(res);
  }

  static Future<dynamic> patch(String path, [Map<String, dynamic>? data]) async {
    final res = await http
        .patch(
          Uri.parse('${ApiConfig.baseUrl}$path'),
          headers: await _headers(),
          body: jsonEncode(data ?? {}),
        )
        .timeout(const Duration(seconds: 10));
    return _handleResponse(res);
  }

  static Future<dynamic> delete(String path) async {
    final res = await http
        .delete(
          Uri.parse('${ApiConfig.baseUrl}$path'),
          headers: await _headers(),
        )
        .timeout(const Duration(seconds: 10));
    return _handleResponse(res);
  }
}
