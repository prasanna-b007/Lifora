import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:nsd/nsd.dart';

Future<String?> discoverBackendPlatform() async {
  Discovery? discovery;
  final completer = Completer<String?>();

  const serviceType = '_http._tcp';
  const serviceName = 'Lifora Backend';

  debugPrint(
    'Android: searching for Lifora Backend using mDNS...',
  );

  try {
    discovery = await startDiscovery(
      serviceType,
      autoResolve: true,
      ipLookupType: IpLookupType.any,
    );

    discovery.addServiceListener(
      (service, status) async {
        if (status != ServiceStatus.found) {
          return;
        }

        debugPrint(
          'mDNS service found: ${service.name}',
        );

        if (service.name != serviceName) {
          return;
        }

        final host = service.host;
        final port = service.port;

        if (host == null || port == null) {
          debugPrint(
            'Lifora service found but host/port is missing.',
          );
          return;
        }

        final backendUrl = 'http://$host:$port';

        debugPrint(
          'Lifora backend candidate: $backendUrl',
        );

        final isHealthy = await _verifyBackend(
          backendUrl,
        );

        if (isHealthy && !completer.isCompleted) {
          debugPrint(
            'Lifora backend verified: $backendUrl',
          );

          completer.complete(backendUrl);
        }
      },
    );

    final result = await completer.future.timeout(
      const Duration(seconds: 10),
      onTimeout: () {
        debugPrint(
          'mDNS discovery timed out.',
        );

        return null;
      },
    );

    return result;
  } catch (error) {
    debugPrint(
      'mDNS discovery error: $error',
    );

    return null;
  } finally {
    if (discovery != null) {
      try {
        await stopDiscovery(discovery);
      } catch (error) {
        debugPrint(
          'Error stopping mDNS discovery: $error',
        );
      }
    }
  }
}

Future<bool> _verifyBackend(String backendUrl) async {
  try {
    final response = await http
        .get(
          Uri.parse('$backendUrl/health'),
        )
        .timeout(
          const Duration(seconds: 5),
        );

    debugPrint(
      'Health check $backendUrl/health '
      '-> ${response.statusCode}',
    );

    return response.statusCode == 200;
  } catch (error) {
    debugPrint(
      'Health check failed for $backendUrl: $error',
    );

    return false;
  }
}