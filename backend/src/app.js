const express = require("express");
const cors = require("cors");

const emergencyRoutes = require("./routes/emergency.routes");

const app = express();

app.use(cors());
app.use(express.json());

app.get("/health", (req, res) => {
    res.json({
        success: true,
        service: "Lifora backend"
    });
});

app.use("/api", emergencyRoutes);

module.exports = app;