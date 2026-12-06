-- Auditoría antes de publicar, bloque C (docs/cuentas.md).

-- Época de las sesiones: va firmada en cada sesión y debe coincidir con la de
-- la cuenta. Subirla cierra todas las sesiones de la cuenta (Apple
-- `consent-revoked`). Las sesiones emitidas antes, sin época, valen como 0.
ALTER TABLE accounts ADD COLUMN session_epoch INTEGER NOT NULL DEFAULT 0;

-- 1 si Apple avisó `email-disabled` (dejó de reenviar al correo de relevo).
ALTER TABLE accounts ADD COLUMN email_disabled INTEGER NOT NULL DEFAULT 0;

-- Entorno de la compra según la tienda: 'Production' o 'Sandbox' (App Review,
-- TestFlight y testers de licencia de Play). NULL en las guardadas antes.
ALTER TABLE purchases ADD COLUMN environment TEXT;
