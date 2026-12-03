import dotenv from "dotenv";
dotenv.config();

import { Pool, types } from "pg";
import { readFileSync } from "node:fs";

// Parse PostgreSQL INT8 (bigint, OID 20) as JavaScript integer
types.setTypeParser(20, (val) => parseInt(val, 10));

// Parse PostgreSQL NUMERIC (OID 1700) as JavaScript float
types.setTypeParser(1700, (val) => parseFloat(val));

const sslMode = process.env.DB_SSL_MODE || "disable";
if (sslMode !== "disable" && sslMode !== "verify-full") {
  throw new Error("DB_SSL_MODE must be disable or verify-full");
}
const caPath = process.env.DB_SSL_CA_FILE;
const max = process.env.DB_POOL_MAX === undefined ? 10 : Number(process.env.DB_POOL_MAX);
if (!Number.isSafeInteger(max) || max < 1) {
  throw new Error("DB_POOL_MAX must be a positive integer");
}

const pool = new Pool({
  host: process.env.DB_HOST,
  port: Number(process.env.DB_PORT) || 5432,
  user: process.env.DB_USER,
  password: process.env.DB_PASSWORD,
  database: process.env.DB_NAME,
  max,
  ssl: sslMode === "verify-full"
    ? { rejectUnauthorized: true, ...(caPath ? { ca: readFileSync(caPath, "utf8") } : {}) }
    : false,
});

pool.on("error", (err) => {
  console.error("Unexpected database error:", err);
});

export default pool;
