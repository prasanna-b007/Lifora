const telegramService = require("../services/telegram.service");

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

    const targetChatId = chatId || process.env.TELEGRAM_CHAT_ID;

    if (!targetChatId) {
      return res.status(400).json({
        success: false,
        message: "Telegram chat ID is not configured.",
      });
    }

    await telegramService.sendTelegramMessage(targetChatId, message);

    return res.status(200).json({
      success: true,
      message: "Emergency alert sent successfully.",
    });
  } catch (error) {
    console.error("Emergency Controller Error:", error);

    return res.status(500).json({
      success: false,
      message: "Failed to send emergency alert.",
      error: error.message,
    });
  }
};

module.exports = {
  sendEmergencyAlert,
};