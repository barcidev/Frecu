-- Cuentas de Frecu (Google o Apple) y compras de Frecu Pro (docs/cuentas.md).
-- Fechas en milisegundos desde 1970 (UTC).

CREATE TABLE accounts (
  id TEXT PRIMARY KEY,                -- acc_<32 hex>
  provider TEXT NOT NULL CHECK (provider IN ('google', 'apple')),
  sub TEXT NOT NULL,                  -- id de la cuenta en el proveedor
  email TEXT,
  name TEXT,
  apple_refresh_token TEXT,           -- para revocar al borrar la cuenta
  apple_client_id TEXT,               -- client_id con que se canjeó el token
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL,
  UNIQUE (provider, sub)
);

CREATE TABLE purchases (
  purchase_key TEXT PRIMARY KEY,      -- originalTransactionId (iOS) o purchaseToken (Android)
  account_id TEXT NOT NULL REFERENCES accounts (id) ON DELETE CASCADE,
  store TEXT NOT NULL CHECK (store IN ('app_store', 'play')),
  product_id TEXT NOT NULL,
  expires_at INTEGER NOT NULL,
  lookup_id TEXT NOT NULL,            -- id con que se vuelve a consultar la tienda
  updated_at INTEGER NOT NULL
);

CREATE INDEX purchases_account ON purchases (account_id);
