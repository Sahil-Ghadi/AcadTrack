import fs from "fs";
import dotenv from "dotenv";
dotenv.config();

import { Pool, types } from "pg";

// Parse PostgreSQL INT8 (bigint, OID 20) as JavaScript integer
types.setTypeParser(20, (val) => parseInt(val, 10));

// Parse PostgreSQL NUMERIC (OID 1700) as JavaScript float
types.setTypeParser(1700, (val) => parseFloat(val));

function buildSslConfig() {
  const mode = (process.env.DB_SSL_MODE || "").trim().toLowerCase();
  if (!mode || mode === "disable") return undefined;

  const caFile = process.env.DB_SSL_CA_FILE?.trim();
  const rejectUnauthorized = mode === "verify-full" || mode === "verify-ca";
  if (caFile && fs.existsSync(caFile)) {
    return {
      ca: fs.readFileSync(caFile, "utf8"),
      rejectUnauthorized,
    };
  }
  return { rejectUnauthorized: false };
}

const poolMax = Number(process.env.DB_POOL_MAX);

const pool = new Pool({
  host: process.env.DB_HOST,
  port: Number(process.env.DB_PORT) || 5432,
  user: process.env.DB_USER,
  password: process.env.DB_PASSWORD,
  database: process.env.DB_NAME,
  ssl: buildSslConfig(),
  ...(Number.isFinite(poolMax) && poolMax > 0 ? { max: poolMax } : {}),
});

pool.on("error", (err) => {
  console.error("Unexpected database error:", err);
});

export default pool;
