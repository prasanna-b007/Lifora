import 'backend_discovery_platform.dart';

class BackendDiscoveryService {
  Future<String?> discoverBackend() {
    return discoverBackendPlatform();
  }
}