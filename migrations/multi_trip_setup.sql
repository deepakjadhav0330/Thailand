-- ============================================================
-- Migration: Multi-trip support for ThaiTrip Split
-- Run this ONCE in Supabase SQL Editor → New query → Run
-- Safe to inspect before running — no destructive operations
-- ============================================================


-- ── STEP 1: Create the trips table ──────────────────────────
CREATE TABLE IF NOT EXISTS trips (
  id          uuid    DEFAULT gen_random_uuid() PRIMARY KEY,
  name        text    NOT NULL,
  friends     text[]  NOT NULL,
  is_active   boolean DEFAULT false,
  created_at  timestamptz DEFAULT now()
);


-- ── STEP 2: Add trip_id column to existing expenses ─────────
ALTER TABLE expenses
  ADD COLUMN IF NOT EXISTS trip_id uuid REFERENCES trips(id);


-- ── STEP 3: Create the Thailand 2026 trip record ────────────
INSERT INTO trips (name, friends, is_active)
VALUES ('Thailand 2026', ARRAY['DJ','Chotu','Pratik'], false)
ON CONFLICT DO NOTHING;


-- ── STEP 4: Assign all existing expenses to Thailand trip ───
UPDATE expenses
SET trip_id = (SELECT id FROM trips WHERE name = 'Thailand 2026')
WHERE trip_id IS NULL;


-- ── STEP 5: Enable RLS on the trips table ───────────────────
ALTER TABLE trips ENABLE ROW LEVEL SECURITY;

-- Anyone can read trips (needed to load active trip on page open)
CREATE POLICY IF NOT EXISTS "trips_read_all"
  ON trips FOR SELECT
  USING (true);

-- Only DJ can create or modify trips
CREATE POLICY IF NOT EXISTS "trips_admin_write"
  ON trips FOR ALL
  USING     (auth.uid() = 'c8c7ae0f-0907-4dc6-9dbd-16dedced5d8c')
  WITH CHECK(auth.uid() = 'c8c7ae0f-0907-4dc6-9dbd-16dedced5d8c');


-- ── STEP 6: Update expenses SELECT policy ───────────────────
-- Active trip expenses → visible to everyone (anon)
-- Archived trip expenses → visible to DJ only
-- Drop the existing open SELECT policy first (if one exists)
DO $$
BEGIN
  -- Remove any old open-access select policy on expenses
  DROP POLICY IF EXISTS "Enable read access for all users" ON expenses;
  DROP POLICY IF EXISTS "expenses_select"                  ON expenses;
  DROP POLICY IF EXISTS "Allow public read"                ON expenses;
EXCEPTION WHEN OTHERS THEN NULL;
END $$;

CREATE POLICY "expenses_select_by_trip"
  ON expenses FOR SELECT
  USING (
    -- Expense belongs to the currently active trip → public
    trip_id IN (SELECT id FROM trips WHERE is_active = true)
    OR
    -- Or the requester is DJ admin → can see all trips
    auth.uid() = 'c8c7ae0f-0907-4dc6-9dbd-16dedced5d8c'
  );


-- ── VERIFY: should return all your existing expenses ────────
SELECT
  t.name        AS trip_name,
  COUNT(e.id)   AS expense_count,
  t.is_active
FROM trips t
LEFT JOIN expenses e ON e.trip_id = t.id
GROUP BY t.id, t.name, t.is_active;
