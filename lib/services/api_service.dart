import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../config/app_config.dart';

class ApiService {
  static String get baseUrl => AppConfig.clientApiBaseUrl;
  
  static Future<Map<String, dynamic>> login(String clientId, String mobile) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/auth'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'clientId': clientId,
          'mobile': mobile,
        }),
      ).timeout(const Duration(seconds: 15));

      final data = jsonDecode(response.body);
      
      if (response.statusCode == 200 && data['success'] == true) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('client_token', data['data']['token']);
        await prefs.setString('saved_client_id', clientId);
        return {'success': true, 'data': data['data']};
      }
      return {'success': false, 'message': data['message'] ?? 'Login failed'};
    } catch (e) {
      return {'success': false, 'message': 'Network error occurred. Please check your connection.'};
    }
  }

  static Future<Map<String, dynamic>> getMe() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('client_token');
      
      if (token == null) return {'success': false, 'message': 'Not logged in'};

      final response = await http.get(
        Uri.parse('$baseUrl/me'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      ).timeout(const Duration(seconds: 15));

      final data = jsonDecode(response.body);
      
      if (response.statusCode == 200 && data['success'] == true) {
        final client = data['data']?['client'];
        final companyName = client?['companyName']?.toString().trim();
        if (companyName != null && companyName.isNotEmpty) {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('cached_company_name', companyName);
        }
        return {'success': true, 'data': data['data']};
      }
      return {'success': false, 'message': data['message'] ?? 'Failed to fetch data'};
    } catch (e) {
      return {'success': false, 'message': 'Network error occurred'};
    }
  }

  static Future<Map<String, dynamic>> getTraffic() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('client_token');
      
      if (token == null) return {'success': false, 'message': 'Not logged in'};

      final response = await http.get(
        Uri.parse('$baseUrl/traffic'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      ).timeout(const Duration(seconds: 10));

      final data = jsonDecode(response.body);
      
      if (response.statusCode == 200 && data['success'] == true) {
        return {'success': true, 'data': data['data']};
      }
      return {'success': false, 'message': data['message'] ?? 'Failed to fetch data'};
    } catch (e) {
      return {'success': false, 'message': 'Network error occurred'};
    }
  }

  static Future<Map<String, dynamic>> getSessionStats() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('client_token');
      
      if (token == null) return {'success': false, 'message': 'Not logged in'};

      final response = await http.get(
        Uri.parse('$baseUrl/session'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      ).timeout(const Duration(seconds: 10));

      final data = jsonDecode(response.body);
      
      if (response.statusCode == 200 && data['success'] == true) {
        return {'success': true, 'data': data['data']};
      }
      return {'success': false, 'message': data['message'] ?? 'Failed to fetch data'};
    } catch (e) {
      return {'success': false, 'message': 'Network error occurred'};
    }
  }

  /// Initiates an online checkout session via bKash, Nagad, etc.
  static Future<Map<String, dynamic>> initiatePayment({
    required double amount,
    required String gatewayCode,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('client_token');

      if (token == null) return {'success': false, 'message': 'Session expired. Please log in again.'};

      final response = await http.post(
        Uri.parse('$baseUrl/payment/initiate'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'amount': amount,
          'gatewayCode': gatewayCode,
        }),
      ).timeout(const Duration(seconds: 25));

      final data = jsonDecode(response.body);

      if (response.statusCode == 200 && data['success'] == true) {
        return {'success': true, 'data': data['data']};
      }
      return {'success': false, 'message': data['message'] ?? 'Unable to initiate payment'};
    } catch (e) {
      return {'success': false, 'message': 'Network error while contacting payment gateway'};
    }
  }

  /// Fetches subscriber payment receipt history
  static Future<Map<String, dynamic>> getPaymentHistory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('client_token');

      if (token == null) return {'success': false, 'message': 'Not logged in'};

      final response = await http.get(
        Uri.parse('$baseUrl/payment/history'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      ).timeout(const Duration(seconds: 15));

      final data = jsonDecode(response.body);

      if (response.statusCode == 200 && data['success'] == true) {
        return {'success': true, 'data': data['data']};
      }
      return {'success': false, 'message': data['message'] ?? 'Failed to fetch payment history'};
    } catch (e) {
      return {'success': false, 'message': 'Network error while loading payment history'};
    }
  }

  /// Fetches enabled active payment gateways from the server
  static Future<List<dynamic>> getActiveGateways() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('client_token');
      final headers = <String, String>{'Content-Type': 'application/json'};
      if (token != null) {
        headers['Authorization'] = 'Bearer $token';
      }

      final response = await http.get(
        Uri.parse('${AppConfig.activeServerUrl}/api/payments/initiate'),
        headers: headers,
      ).timeout(const Duration(seconds: 8));

      final data = jsonDecode(response.body);
      if (response.statusCode == 200 && data['success'] == true && data['data'] != null) {
        return List<dynamic>.from(data['data']);
      }
    } catch (_) {}
    return [];
  }

  static Future<String> getCachedCompanyName() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final name = prefs.getString('cached_company_name');
      if (name != null && name.trim().isNotEmpty) {
        return name.trim();
      }
    } catch (_) {}
    return 'StreamNet';
  }

  static Future<String?> fetchBrandingCompanyName() async {
    try {
      final response = await http.get(
        Uri.parse('${AppConfig.activeServerUrl}/api/branding'),
      ).timeout(const Duration(seconds: 6));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final name = (data['companyName'] ?? '').toString().trim();
        if (name.isNotEmpty) {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('cached_company_name', name);
          return name;
        }
      }
    } catch (_) {}
    return null;
  }

  static Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('client_token');
  }

  static Future<bool> isLoggedIn() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('client_token') != null;
  }
}
