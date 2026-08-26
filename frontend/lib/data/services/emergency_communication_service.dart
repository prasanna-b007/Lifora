import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:lifora/core/api_constants.dart';
import 'package:lifora/domain/entities/emergency_packet.dart';

class DeliveryResult {
  final bool backendReached;
  final int emailAttempted;
  final int emailSent;
  final int emailFailed;
  final int telegramAttempted;
  final int telegramSent;
  final int telegramFailed;

  const DeliveryResult({
    required this.backendReached,
    this.emailAttempted = 0,
    this.emailSent = 0,
    this.emailFailed = 0,
    this.telegramAttempted = 0,
    this.telegramSent = 0,
    this.telegramFailed = 0,
  });

  factory DeliveryResult.failed() {
    return const DeliveryResult(backendReached: false);
  }
}

abstract class EmergencyCommunicationService {
  Future<DeliveryResult> sendPacket(EmergencyPacket packet);
}

class TelegramCommunicationService
    implements EmergencyCommunicationService {
  @override
  Future<DeliveryResult> sendPacket(EmergencyPacket packet) async {
    try {
      final url = await ApiConstants.getSendEmergencyUrl();

      final response = await http.post(
        Uri.parse(url),
        headers: {
          'Content-Type': 'application/json',
        },
        body: jsonEncode(packet.toJson()),
      )
      .timeout(const Duration(seconds: 15));

      debugPrint(
        'Emergency Packet Status: ${response.statusCode}',
      );

      debugPrint(
        'Emergency Packet Response: ${response.body}',
      );

      if (response.statusCode >= 200 &&
          response.statusCode < 300) {
        debugPrint(
          'Emergency packet successfully processed by backend.',
        );

        try {
          final data = jsonDecode(response.body);
          final delivery = data['delivery'] ?? {};
          final email = delivery['email'] ?? {};
          final telegram = delivery['telegram'] ?? {};

          return DeliveryResult(
            backendReached: true,
            emailAttempted: email['attempted'] ?? 0,
            emailSent: email['sent'] ?? 0,
            emailFailed: email['failed'] ?? 0,
            telegramAttempted: telegram['attempted'] ?? 0,
            telegramSent: telegram['sent'] ?? 0,
            telegramFailed: telegram['failed'] ?? 0,
          );
        } catch (e) {
          debugPrint('Error parsing DeliveryResult: $e');
          return const DeliveryResult(backendReached: true);
        }
      }

      debugPrint(
        'Emergency packet failed. '
        'HTTP ${response.statusCode}',
      );

      return DeliveryResult.failed();
    } on TimeoutException {
      debugPrint(
        'Emergency packet sending timed out.',
      );

      return DeliveryResult.failed();
    } catch (e) {
      debugPrint(
        'Emergency packet send error: $e',
      );

      return DeliveryResult.failed();
    }
  }
}