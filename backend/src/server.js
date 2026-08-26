require("dotenv").config();

const { Bonjour } = require("bonjour-service");
const app = require("./app");

const PORT = process.env.PORT || 5000;

// Start the HTTP server
const server = app.listen(PORT, "0.0.0.0", () => {
    console.log(`Server running on port ${PORT}`);

    // Start local-network service discovery
    const bonjour = new Bonjour();

    const service = bonjour.publish({
        name: "Lifora Backend",
        type: "lifora",
        protocol: "tcp",
        port: Number(PORT),
        txt: {
            service: "lifora-backend",
            version: "1.0"
        }
    });

    service.on("error", (error) => {
        console.error("Lifora mDNS service error:", error);
    });

    console.log(
        `Lifora backend advertised on the local network as Lifora Backend on port ${PORT}`
    );

    // Clean shutdown
    const shutdown = () => {
        console.log("Shutting down Lifora backend...");

        try {
            service.stop();
            bonjour.destroy();
        } catch (error) {
            console.error("Error stopping mDNS service:", error);
        }

        server.close(() => {
            console.log("Lifora backend stopped.");
            process.exit(0);
        });
    };

    process.on("SIGINT", shutdown);
    process.on("SIGTERM", shutdown);
});