const nodemailer = require("nodemailer");
const emailConfig = require("../config/email.config");

const createTransporter = () => {
    return nodemailer.createTransport({
        host: emailConfig.host,
        port: emailConfig.port,

        // Keep your existing configuration:
        // true for port 465, false for other ports.
        secure: false,

        auth: {
            user: emailConfig.user,
            pass: emailConfig.password,
        },

        // Prevent a broken/stale SMTP connection from hanging.
        connectionTimeout: 10000,
        greetingTimeout: 10000,
        socketTimeout: 15000,
    });
};

const sendEmergencyEmail = async (recipients, packet) => {
    if (!recipients || recipients.length === 0) {
        console.log(
            "No email recipients provided, skipping email notification."
        );

        return {
            skipped: true,
            reason: "No recipients",
        };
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
    } = packet;

    const mapsLink =
        `https://maps.google.com/?q=${latitude},${longitude}`;

    const htmlContent = `
        <h2>🚨 LIFORA EMERGENCY ALERT 🚨</h2>

        <p><strong>Packet ID:</strong> ${packetId}</p>

        <p><strong>Time:</strong> ${timestamp}</p>

        <p><strong>Trigger:</strong> ${triggerType}</p>

        <p>
            <strong>Address:</strong><br>
            ${address}
        </p>

        <p>
            <strong>Latitude:</strong> ${latitude}<br>
            <strong>Longitude:</strong> ${longitude}
        </p>

        <p>
            <strong>Battery:</strong> ${batteryLevel}%
        </p>

        <p>
            <strong>Device ID:</strong> ${deviceId}
        </p>

        <p>
            <strong>Connection:</strong> ${connectionType}
        </p>

        <p>
            <a href="${mapsLink}">
                🗺️ View on Google Maps
            </a>
        </p>
    `;

    const mailOptions = {
        from: `"Lifora SOS" <${emailConfig.user}>`,
        to: recipients.join(","),
        subject: "🚨 LIFORA EMERGENCY ALERT",
        html: htmlContent,
    };

    let lastError = null;

    // Try up to two times.
    // The second attempt is particularly useful for transient
    // ECONNRESET / connection-reset errors.
    for (let attempt = 1; attempt <= 2; attempt++) {
        let transporter = null;

        try {
            console.log(
                `\n===== EMAIL DELIVERY ATTEMPT ${attempt} =====`
            );

            transporter = createTransporter();

            // Verify the SMTP connection before sending.
            await transporter.verify();

            const info = await transporter.sendMail(mailOptions);

            console.log(
                "Emergency email sent:",
                info.messageId
            );

            console.log(
                `Recipient: ${recipients.join(", ")} -> SENT`
            );

            return {
                success: true,
                messageId: info.messageId,
            };
        } catch (error) {
            lastError = error;

            console.error(
                `Email attempt ${attempt} failed:`,
                error.message
            );

            /*
             * Retry only for temporary connection problems.
             *
             * ECONNRESET = SMTP connection was unexpectedly reset.
             * ECONNREFUSED = SMTP server refused connection.
             * ETIMEDOUT = connection timed out.
             */
            const retryableErrors = [
                "ECONNRESET",
                "ECONNREFUSED",
                "ETIMEDOUT",
                "ESOCKET",
                "EPIPE",
            ];

            const isRetryable =
                retryableErrors.includes(error.code) ||
                retryableErrors.some(
                    (code) =>
                        error.message &&
                        error.message.includes(code)
                );

            if (!isRetryable || attempt === 2) {
                break;
            }

            console.log(
                "Temporary email connection error detected."
            );

            console.log(
                "Retrying email delivery with a fresh SMTP connection..."
            );

            // Small delay before retry.
            await new Promise((resolve) =>
                setTimeout(resolve, 1000)
            );
        } finally {
            if (transporter) {
                try {
                    transporter.close();
                } catch (_) {
                    // Ignore transporter cleanup errors.
                }
            }
        }
    }

    console.error(
        "Email Error:",
        lastError?.message || "Unknown email error"
    );

    console.error(
        `Recipient: ${recipients.join(", ")} -> FAILED`
    );

    return {
        success: false,
        error: lastError?.message || "Email sending failed",
    };
};

module.exports = {
    sendEmergencyEmail,
};