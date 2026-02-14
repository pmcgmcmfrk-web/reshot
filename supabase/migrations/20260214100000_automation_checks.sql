-- automation_checks: stores every check result for audit trail + price history
CREATE TABLE IF NOT EXISTS automation_checks (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    automation_id UUID NOT NULL REFERENCES automations(id) ON DELETE CASCADE,
    result JSONB NOT NULL,
    triggered BOOLEAN DEFAULT false,
    checked_at TIMESTAMPTZ DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_automation_checks_automation_id
    ON automation_checks(automation_id);
CREATE INDEX IF NOT EXISTS idx_automation_checks_checked_at
    ON automation_checks(checked_at DESC);

-- RLS
ALTER TABLE automation_checks ENABLE ROW LEVEL SECURITY;

-- Users can read checks for their own automations
DO $$ BEGIN
CREATE POLICY "Users read own automation checks" ON automation_checks
    FOR SELECT TO authenticated
    USING (automation_id IN (
        SELECT id FROM automations WHERE user_id = auth.uid()
    ));
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

-- Service role full access (for Edge Functions)
DO $$ BEGIN
CREATE POLICY "Service role full access automation_checks" ON automation_checks
    FOR ALL TO service_role USING (true);
EXCEPTION WHEN duplicate_object THEN NULL; END $$;
