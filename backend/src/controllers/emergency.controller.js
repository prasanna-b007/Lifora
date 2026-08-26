const telegramService = require("../services/telegram.service");
const emailService = require("../services/email.service");

const sendEmergencyAlert = async (req, res) => {
  try {
    const packet = req.body;

    if (!packet) {
      return res.status(400).json({
        success: false,
        message: "Emergency packet is missing.",
      });
    }

    const {
      packetId,
      timestamp,
      triggerType,
      latitude,
      longitude,
      address,
      batteryLevel,
      deviceId,
      connectionType,
      chatId,
    } = packet;

    const mapsLink = `https://maps.google.com/?q=${latitude},${longitude}`;

    const message = `
🚨 *LIFORA EMERGENCY ALERT* 🚨

🆔 *Packet ID:* ${packetId}

🕒 *Time:* ${timestamp}

🚨 *Trigger:* ${triggerType}

📍 *Address:*
${address}

🌍 *Latitude:* ${latitude}
🌍 *Longitude:* ${longitude}

🔋 *Battery:* ${batteryLevel}%

📱 *Device ID:* ${deviceId}

📡 *Connection:* ${connectionType}

🗺 *Google Maps:*
${mapsLink}
`;

    // =====================================================
    // TELEGRAM DISPATCH
    // =====================================================

    const contacts = Array.isArray(packet.contacts)
      ? packet.contacts
      : [];

    console.log("===== EMERGENCY PACKET RECEIVED =====");
    console.log(`Packet ID: ${packetId}`);
    console.log(`Trigger: ${triggerType}`);
    console.log(`Total Contacts: ${contacts.length}`);
    contacts.forEach((contact, index) => {
      console.log(`\n--- Contact ${index + 1} ---`);
      console.log(`Name: ${contact.name}`);
      console.log(`Email: ${contact.email || "Not configured"}`);
      console.log(`Telegram: ${contact.telegramChatId || "Not configured"}`);
    });
    console.log("=====================================\n");

    const contactTelegramChatIds = [
      ...new Set(
        contacts
          .map((contact) => contact?.telegramChatId)
          .filter(
            (id) =>
              typeof id === "string" &&
              id.trim() !== ""
          )
          .map((id) => id.trim())
      ),
    ];



    const chatIdsToSend = contactTelegramChatIds.length > 0
        ? contactTelegramChatIds
        : (chatId || process.env.TELEGRAM_CHAT_ID ? [chatId || process.env.TELEGRAM_CHAT_ID] : []);

    let telegramResult = {
      success: false,
      skipped: false,
      attempted: chatIdsToSend.length,
      sent: 0,
      failed: chatIdsToSend.length,
    };

    console.log("===== TELEGRAM DELIVERY =====");

    if (chatIdsToSend.length > 0) {
      let successfulSends = 0;
      let lastError = null;

      for (const targetChatId of chatIdsToSend) {
        try {
          await telegramService.sendTelegramMessage(
            targetChatId,
            message
          );
          successfulSends++;
          console.log(`Chat ID: ${targetChatId} → SENT`);
        } catch (telegramError) {
          console.error(`Chat ID: ${targetChatId} → FAILED:`, telegramError.message);
          lastError = telegramError.message;
        }
      }

      if (successfulSends > 0) {
        telegramResult = {
          success: true,
          skipped: false,
          attempted: chatIdsToSend.length,
          sent: successfulSends,
          failed: chatIdsToSend.length - successfulSends,
        };
      } else {
        telegramResult = {
          success: false,
          skipped: false,
          attempted: chatIdsToSend.length,
          sent: 0,
          failed: chatIdsToSend.length,
          error: lastError || "Failed to send to any Telegram Chat ID",
        };
      }
    } else {
      console.log(
        "Telegram skipped: no Telegram chat ID configured."
      );

      telegramResult = {
        success: false,
        skipped: true,
        attempted: 0,
        sent: 0,
        failed: 0,
        reason: "No Telegram chat ID configured",
      };
    }
    console.log("=============================\n");

    // =====================================================
    // EMAIL DISPATCH
    // =====================================================

    const emails = [
      ...new Set(
        contacts
          .map((contact) => contact?.email)
          .filter(
            (email) =>
              typeof email === "string" &&
              email.trim() !== ""
          )
          .map((email) => email.trim())
      ),
    ];

    let emailResult = {
      success: false,
      skipped: false,
      attempted: emails.length,
      sent: 0,
      failed: emails.length,
    };

    console.log("===== EMAIL DELIVERY =====");

    if (emails.length > 0) {
      try {
        const sendResult = await emailService.sendEmergencyEmail(
          emails,
          packet
        );

        emailResult = {
          success: sendResult.success,
          skipped: false,
          attempted: emails.length,
          sent: sendResult.success ? emails.length : 0,
          failed: sendResult.success ? 0 : emails.length,
          ...(sendResult.success ? {} : { error: sendResult.error }),
        };

        if (sendResult.success) {
          emails.forEach(email => console.log(`Recipient: ${email} → SENT`));
        } else {
          emails.forEach(email => console.log(`Recipient: ${email} → FAILED (${sendResult.error})`));
        }
      } catch (emailError) {
        emails.forEach(email => console.log(`Recipient: ${email} → FAILED (${emailError.message})`));

        console.error(
          "Email Error:",
          emailError.message
        );

        emailResult = {
          success: false,
          skipped: false,
          attempted: emails.length,
          sent: 0,
          failed: emails.length,
          error: emailError.message,
        };
      }
    } else {
      console.log(
        "Email skipped: no emergency contact email addresses found."
      );

      emailResult = {
        success: false,
        skipped: true,
        attempted: 0,
        sent: 0,
        failed: 0,
        reason: "No emergency contact email addresses found",
      };
    }
    console.log("==========================\n");

    // =====================================================
    // RESPONSE
    // =====================================================

    console.log("===== FINAL DELIVERY RESULT =====");
    console.log(`Email: ${emailResult.sent}/${emailResult.attempted}`);
    console.log(`Telegram: ${telegramResult.sent}/${telegramResult.attempted}`);
    console.log("=================================\n");

    const emailSent = emailResult.success === true;
    const telegramSent = telegramResult.success === true;

    const finalResponse = {
      success: emailSent || telegramSent,
      message: (emailSent || telegramSent) ? "Emergency alert processing completed." : "Emergency alert could not be sent.",
      packetId,
      delivery: {
        email: {
          attempted: emailResult.attempted,
          sent: emailResult.sent,
          failed: emailResult.failed,
        },
        telegram: {
          attempted: telegramResult.attempted,
          sent: telegramResult.sent,
          failed: telegramResult.failed,
        }
      }
    };

    if (!finalResponse.success) {
      return res.status(500).json(finalResponse);
    }

    return res.status(200).json(finalResponse);
  } catch (error) {
    console.error(
      "Emergency Controller Error:",
      error
    );

    return res.status(500).json({
      success: false,
      message: "Failed to process emergency alert.",
      error: error.message,
    });
  }
};

module.exports = {
  sendEmergencyAlert,
};