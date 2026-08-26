import 'package:flutter/foundation.dart';
import 'package:lifora/domain/entities/emergency_packet.dart';
import 'package:lifora/core/builders/emergency_packet_builder.dart';
import 'package:lifora/domain/entities/wearable_event.dart';
import 'package:lifora/domain/entities/device.dart';
import 'package:lifora/domain/entities/contact.dart';
import 'package:lifora/presentation/providers/event_log_provider.dart';
import 'package:lifora/domain/entities/event_log.dart';
import 'package:lifora/data/services/emergency_communication_service.dart';

class EmergencyPacketProvider extends ChangeNotifier {
  final EmergencyCommunicationService _communicationService;
  final EventLogProvider? _eventLogger;

  EmergencyPacketProvider({
    required EmergencyCommunicationService communicationService,
    EventLogProvider? eventLogger,
  })  : _communicationService = communicationService,
        _eventLogger = eventLogger;

  EmergencyPacket? _latestPacket;
  DeliveryResult? _latestDeliveryResult;

  EmergencyPacket? get latestPacket => _latestPacket;
  DeliveryResult? get latestDeliveryResult => _latestDeliveryResult;

  bool _isSending = false;

  bool get isSending => _isSending;

  Future<DeliveryResult> generateAndSendPacket({
    required Device device,
    required WearableEventType triggerType,
    required double latitude,
    required double longitude,
    required String address,
    required List<Contact> contacts,
  }) async {
    // Prevent duplicate SOS packet submissions.
    if (_isSending) {
      _eventLogger?.addLog(
        'Emergency Packet Ignored',
        'An emergency packet is already being sent.',
        EventCategory.system,
      );

      debugPrint(
        'Emergency Packet Ignored: another packet is already being sent.',
      );

      return DeliveryResult.failed();
    }

    _isSending = true;
    notifyListeners();

    try {
      // ==========================================================
      // STEP 1: BUILD EMERGENCY PACKET
      // ==========================================================

      debugPrint('Generating Emergency Packet...');

      final builder = EmergencyPacketBuilder()
          .withDevice(device)
          .withTrigger(triggerType)
          .withLocation(latitude, longitude)
          .withAddress(address)
          .withContacts(contacts);

      _latestPacket = builder.build();

      // ==========================================================
      // STEP 2: VALIDATE PACKET
      // ==========================================================

      final packet = _latestPacket;

      if (packet == null) {
        debugPrint(
          'Emergency Packet Failed: packet could not be created.',
        );

        _eventLogger?.addLog(
          'Emergency Packet Failed',
          'Emergency packet could not be created.',
          EventCategory.system,
        );

        return DeliveryResult.failed();
      }

      if (packet.packetId.isEmpty) {
        _latestPacket = packet.copyWith(
          status: PacketStatus.failed,
        );

        debugPrint(
          'Emergency Packet Failed: packet ID is empty.',
        );

        _eventLogger?.addLog(
          'Emergency Packet Failed',
          'Emergency packet has no packet ID.',
          EventCategory.system,
        );

        notifyListeners();

        return DeliveryResult.failed();
      }

      // ==========================================================
      // STEP 3: VERIFY CONTACT DATA
      // ==========================================================

      final emailContacts = packet.contacts
          .where(
            (contact) =>
                contact.email != null &&
                contact.email!.trim().isNotEmpty,
          )
          .toList();

      final telegramContacts = packet.contacts
          .where(
            (contact) =>
                contact.telegramChatId != null &&
                contact.telegramChatId!.trim().isNotEmpty,
          )
          .toList();

      debugPrint('');
      debugPrint('========== EMERGENCY PACKET DEBUG ==========');
      debugPrint('Packet ID: ${packet.packetId}');
      debugPrint('Trigger: ${packet.triggerType}');
      debugPrint('Total Contacts: ${packet.contacts.length}');
      debugPrint('Contacts With Email: ${emailContacts.length}');
      debugPrint(
        'Contacts With Telegram: ${telegramContacts.length}',
      );

      for (final contact in packet.contacts) {
        debugPrint(
          'Contact: '
          'name=${contact.name}, '
          'email=${contact.email}, '
          'telegramChatId=${contact.telegramChatId}',
        );
      }

      debugPrint('============================================');
      debugPrint('');

      // ==========================================================
      // STEP 4: LOG PACKET CREATION
      // ==========================================================

      _eventLogger?.addLog(
        'Emergency Packet Created',
        'Packet ID: ${packet.packetId}\n'
        'Trigger: ${packet.triggerType}\n'
        'Total Contacts: ${packet.contacts.length}\n'
        'With Email: ${emailContacts.length}\n'
        'With Telegram: ${telegramContacts.length}',
        EventCategory.system,
      );

      // ==========================================================
      // STEP 5: MARK PACKET READY
      // ==========================================================

      _latestPacket = packet.copyWith(
        status: PacketStatus.ready,
      );

      _eventLogger?.addLog(
        'Emergency Packet Ready',
        'Packet ${packet.packetId} is ready to be sent.',
        EventCategory.system,
      );

      debugPrint(
        'Emergency Packet Ready: ${packet.packetId}',
      );

      notifyListeners();

      // ==========================================================
      // STEP 6: SEND PACKET AND WAIT FOR BACKEND
      // ==========================================================

      _eventLogger?.addLog(
        'Emergency Packet Sending',
        'Sending packet ${packet.packetId} to backend.',
        EventCategory.system,
      );

      debugPrint(
        'Sending Emergency Packet to backend...',
      );

      final result = await _communicationService.sendPacket(
        _latestPacket!,
      );

      _latestDeliveryResult = result;

      // ==========================================================
      // STEP 7: HANDLE BACKEND RESPONSE
      // ==========================================================

      if (result.backendReached) {
        _latestPacket = _latestPacket!.copyWith(
          status: PacketStatus.sent,
        );

        _eventLogger?.addLog(
          'Emergency Packet Sent',
          'Packet ${packet.packetId} successfully processed by backend.\n'
          'Email: ${result.emailSent} sent, ${result.emailFailed} failed.\n'
          'Telegram: ${result.telegramSent} sent, ${result.telegramFailed} failed.',
          EventCategory.system,
        );

        debugPrint(
          'Emergency Packet successfully processed by backend.',
        );

        notifyListeners();

        return result;
      }

      // ==========================================================
      // STEP 8: BACKEND REQUEST FAILED
      // ==========================================================

      _latestPacket = _latestPacket!.copyWith(
        status: PacketStatus.failed,
      );

      _eventLogger?.addLog(
        'Emergency Packet Failed',
        'Packet ${packet.packetId} could not be sent to backend.',
        EventCategory.system,
      );

      debugPrint(
        'Emergency Packet failed to reach backend.',
      );

      notifyListeners();

      return result;
    } catch (e, stackTrace) {
      // ==========================================================
      // STEP 9: UNEXPECTED ERROR
      // ==========================================================

      if (_latestPacket != null) {
        _latestPacket = _latestPacket!.copyWith(
          status: PacketStatus.failed,
        );
      }

      debugPrint(
        'Emergency Packet Exception: $e',
      );

      debugPrint(
        'Emergency Packet StackTrace: $stackTrace',
      );

      _eventLogger?.addLog(
        'Emergency Packet Failed',
        'Unexpected error while sending packet: $e',
        EventCategory.system,
      );

      notifyListeners();

      return DeliveryResult.failed();
    } finally {
      // ==========================================================
      // STEP 10: RELEASE SEND LOCK
      // ==========================================================

      _isSending = false;
      notifyListeners();
    }
  }

  void clearPacket() {
    _latestPacket = null;
    _latestDeliveryResult = null;
    notifyListeners();
  }
}