-- ============================================================
-- Migration: Multi-trip support for ThaiTrip Split
-- Run this ONCE in Supabase SQL Editor → New query → Run
-- Safe to run more than once (all operations are idempotent)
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
SELECT 'Thailand 2026', ARRAY['DJ','Chotu','Pratik'], false
WHERE NOT EXISTS (SELECT 1 FROM trips WHERE name = 'Thailand 2026');


-- ── STEP 4: Assign all existing expenses to Thailand trip ───
UPDATE expenses
SET trip_id = (SELECT id FROM trips WHERE name = 'Thailand 2026')
WHERE trip_id IS NULL;


-- ── STEP 5: Enable RLS on the trips table ───────────────────
ALTER TABLE trips ENABLE ROW LEVEL SECURITY;

-- Anyone can read trips (needed to load active trip on page open)
DROP POLICY IF EXISTS "trips_read_all" ON trips;
CREATE POLICY "trips_read_all"
  ON trips FOR SELECT
  USING (true);

-- Only DJ can create or modify trips
DROP POLICY IF EXISTS "trips_admin_write" ON trips;
CREATE POLICY "trips_admin_write"
  ON trips FOR ALL
  USING     (auth.uid() = 'c8c7ae0f-0907-4dc6-9dbd-16dedced5d8c')
  WITH CHECK(auth.uid() = 'c8c7ae0f-0907-4dc6-9dbd-16dedced5d8c');


-- ── STEP 6: Update expenses SELECT policy ───────────────────
-- Drop any existing open-access select policies
DROP POLICY IF EXISTS "Enable read access for all users" ON expenses;
DROP POLICY IF EXISTS "expenses_select"                  ON expenses;
DROP POLICY IF EXISTS "Allow public read"                ON expenses;
DROP POLICY IF EXISTS "expenses_select_by_trip"         ON expenses;

-- Active trip expenses → visible to everyone (anon)
-- Archived trip expenses → visible to DJ only
CREATE POLICY "expenses_select_by_trip"
  ON expenses FOR SELECT
  USING (
    trip_id IN (SELECT id FROM trips WHERE is_active = true)
    OR
    auth.uid() = 'c8c7ae0f-0907-4dc6-9dbd-16dedced5d8c'
  );


-- ── VERIFY: should show Thailand 2026 with your expense count ──
SELECT
  t.name        AS trip_name,
  t.friends     AS friends,
  t.is_active,
  COUNT(e.id)   AS expense_count
FROM trips t
LEFT JOIN expenses e ON e.trip_id = t.id
GROUP BY t.id, t.name, t.friends, t.is_active;
