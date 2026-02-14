-- Enable pg_cron and pg_net extensions
CREATE EXTENSION IF NOT EXISTS pg_cron WITH SCHEMA pg_catalog;
CREATE EXTENSION IF NOT EXISTS pg_net WITH SCHEMA extensions;

-- Store project URL in Vault for cron job reference
SELECT vault.create_secret(
    'https://YOUR_PROJECT_REF.supabase.co',
    'project_url'
);

-- Schedule run-automations every 6 hours
-- NOTE: Requires 'service_role_key' secret to already exist in Vault.
--       Add it via Supabase Dashboard > Project Settings > Vault if not present.
SELECT cron.schedule(
    'run-automations-check',
    '0 */6 * * *',
    $$
    SELECT net.http_post(
        url := (SELECT decrypted_secret FROM vault.decrypted_secrets WHERE name = 'project_url')
               || '/functions/v1/run-automations',
        headers := jsonb_build_object(
            'Content-Type', 'application/json',
            'Authorization', 'Bearer ' || (SELECT decrypted_secret FROM vault.decrypted_secrets WHERE name = 'service_role_key')
        ),
        body := '{}'::jsonb,
        timeout_milliseconds := 30000
    ) AS request_id;
    $$
);
