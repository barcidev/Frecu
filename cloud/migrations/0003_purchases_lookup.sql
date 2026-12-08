-- Avisos de las tiendas (src/accounts/store_notifications.ts): buscan la
-- compra por su id de consulta, de cualquier cuenta.
CREATE INDEX purchases_lookup ON purchases (store, lookup_id);
