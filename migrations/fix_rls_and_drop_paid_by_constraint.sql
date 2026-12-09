-- ============================================================
-- Migration: Fix RLS security gap + drop hardcoded friend constraint
-- Applied via MCP on the active Supabase project.
-- Keep this file for reference — do NOT re-run (already applied).
-- ============================================================

-- Fix 1: Drop the open SELECT policy that exposed ALL expenses
-- (including archived Thailand trip data) to anonymous requests.
-- The trip-scoped policy below handles correct access.
DROP POLICY IF EXISTS "Allow trip members to read expenses" ON expenses;

-- Fix 2: Replace DJ-only DELETE with active-trip DELETE so that
-- co-admin users (anonymous, PIN-verified client-side) can also
-- delete expenses in the currently active trip.
DROP POLICY IF EXISTS "Only DJ can delete expenses" ON expenses;

CREATE POLICY "Allow delete for active trips"
  ON expenses FOR DELETE
  USING (
    trip_id IN (SELECT id FROM trips WHERE is_active = true)
  );

-- Fix 3: Drop the hardcoded paid_by check constraint that only
-- allowed Thailand trip names (DJ, Chotu, Pratik).
-- Friends are now dynamic — stored in trips.friends — so this
-- constraint breaks every new trip with different participants.
ALTER TABLE expenses DROP CONSTRAINT IF EXISTS expenses_paid_by_check;
