class ApiConfig {
  // Fiziksel cihaz için PC IP adresi kullanın
  static String baseUrl = const String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://192.168.1.104:8081',
  );
}
