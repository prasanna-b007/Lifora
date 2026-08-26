import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

Future<String?> discoverBackendPlatform() async {
  const backendUrl = 'http://localhost:5000';

  debugPrint(
    'Flutter Web: checking Lifora backend at $backendUrl',
  );

  try {
    final response = await http
        .get(
          Uri.parse('$backendUrl/health'),
        )
        .timeout(
          const Duration(seconds: 5),
        );

    if (response.statusCode == 200) {
      debugPrint(
        'Flutter Web: Lifora backend found at $backendUrl',
      );

      return backendUrl;
    }

    debugPrint(
      'Flutter Web: backend returned ${response.statusCode}',
    );

    return null;
  } catch (error) {
    debugPrint(
      'Flutter Web: backend unavailable: $error',
    );

    return null;
  }
}