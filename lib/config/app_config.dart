class AppConfig {
  // Hardcoded server endpoint per production requirements
  static const String serverUrl = 'https://app.linkupbd.online';

  static String get activeServerUrl => serverUrl;
  static String get clientApiBaseUrl => '$serverUrl/api/mobile/client';

  static Future<void> init() async {
    // Initialization hook if needed
  }
}
