import 'backend_discovery_service.dart';

class ApiConstants {
  static String? _baseUrl;

  static final BackendDiscoveryService _discoveryService =
      BackendDiscoveryService();

  /// Returns the currently discovered Lifora backend URL.
  static Future<String> getBaseUrl() async {
    if (_baseUrl != null) {
      return _baseUrl!;
    }

    final discoveredUrl =
        await _discoveryService.discoverBackend();

    if (discoveredUrl == null) {
      throw Exception(
        'Lifora backend could not be found. '
        'Make sure the backend is running and connected '
        'to the same network.',
      );
    }

    _baseUrl = discoveredUrl;

    return _baseUrl!;
  }

  /// Returns the emergency packet endpoint.
  static Future<String> getSendEmergencyUrl() async {
    final baseUrl = await getBaseUrl();

    return '$baseUrl/api/send';
  }

  /// Clears the cached backend URL.
  ///
  /// Useful when the network changes.
  static void clearBackendUrl() {
    _baseUrl = null;
  }

  /// Returns whether a backend URL is currently cached.
  static bool get isBackendConfigured {
    return _baseUrl != null;
  }
}