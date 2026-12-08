-- ============================================================
-- Migration: Fix friend name typos + mark trip as INR-based
-- Run once in Supabase SQL Editor → New query → Run
-- ============================================================

-- ── 1. Fix typos in trips.friends array ─────────────────────
UPDATE trips
SET friends = array_replace(array_replace(friends, 'Ashsih', 'Ashish'), 'Pnakaj', 'Pankaj')
WHERE 'Ashsih' = ANY(friends) OR 'Pnakaj' = ANY(friends);

-- ── 2. Fix typos in expenses.paid_by ────────────────────────
UPDATE expenses
SET paid_by = CASE
  WHEN paid_by = 'Ashsih' THEN 'Ashish'
  WHEN paid_by = 'Pnakaj' THEN 'Pankaj'
  ELSE paid_by
END
WHERE paid_by IN ('Ashsih', 'Pnakaj');

-- ── 3. Fix typos in expenses.split_between ──────────────────
UPDATE expenses
SET split_between = array_replace(split_between, 'Ashsih', 'Ashish')
WHERE 'Ashsih' = ANY(split_between);

UPDATE expenses
SET split_between = array_replace(split_between, 'Pnakaj', 'Pankaj')
WHERE 'Pnakaj' = ANY(split_between);

-- ── 4. Add base_currency column to trips ────────────────────
ALTER TABLE trips ADD COLUMN IF NOT EXISTS base_currency text NOT NULL DEFAULT 'THB';

-- ── 5. Set active trip to INR ────────────────────────────────
UPDATE trips SET base_currency = 'INR' WHERE is_active = true;

-- ── 6. Re-tag existing expenses in the India trip as INR ────
-- These were entered as rupee values but the form defaulted to THB.
-- The numbers are correct — just the currency tag was wrong.
UPDATE expenses
SET currency = 'INR',
    original_amount = amount
WHERE trip_id = (SELECT id FROM trips WHERE is_active = true)
  AND (currency = 'THB' OR currency IS NULL);

-- ── Verify ───────────────────────────────────────────────────
SELECT name, friends, base_currency FROM trips ORDER BY created_at DESC;
