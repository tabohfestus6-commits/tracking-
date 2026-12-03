-- ─────────────────────────────────────────────────────────
-- CARGO SYNCGLOBAL DATABASE SETUP SCRIPT
-- Copy this entire file and run it in the Supabase SQL Editor
-- ─────────────────────────────────────────────────────────

-- Enable UUID extension if not already enabled
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- 1. Create Shipments Table
CREATE TABLE IF NOT EXISTS public.shipments (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tracking_number TEXT NOT NULL UNIQUE,
    status TEXT NOT NULL,
    status_reason TEXT,
    description TEXT,
    sender_name TEXT,
    sender_phone TEXT,
    receiver_name TEXT,
    receiver_phone TEXT,
    receiver_email TEXT,
    client_email TEXT,
    origin TEXT,
    origin_city TEXT,
    origin_country TEXT,
    origin_lat NUMERIC,
    origin_lng NUMERIC,
    destination TEXT,
    destination_city TEXT,
    destination_country TEXT,
    destination_lat NUMERIC,
    destination_lng NUMERIC,
    lat NUMERIC,
    lng NUMERIC,
    weight NUMERIC,
    package_type TEXT,
    service_type TEXT,
    transport_type TEXT,
    distance_km NUMERIC,
    eta_display TEXT,
    quantity INTEGER,
    dimensions TEXT,
    declared_value TEXT,
    shipping_cost TEXT,
    estimated_delivery TEXT,
    shipped_date TEXT,
    current_stop_index INTEGER DEFAULT 0,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- 2. Create Milestones Table
CREATE TABLE IF NOT EXISTS public.milestones (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    shipment_id UUID NOT NULL REFERENCES public.shipments(id) ON DELETE CASCADE,
    message TEXT NOT NULL,
    location TEXT,
    location_name TEXT,
    timestamp TIMESTAMPTZ NOT NULL,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- 3. Create Route Stops Table
-- Matches admin.js (stop_index, name, stop_type, reason) and tracking pages
CREATE TABLE IF NOT EXISTS public.route_stops (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    shipment_id UUID NOT NULL REFERENCES public.shipments(id) ON DELETE CASCADE,
    stop_index INTEGER NOT NULL DEFAULT 0,
    name TEXT NOT NULL,
    lat NUMERIC,
    lng NUMERIC,
    stop_type TEXT,
    reason TEXT,
    stop_order INTEGER,
    location_name TEXT,
    eta TEXT,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- 4. Create Quote Requests Table
CREATE TABLE IF NOT EXISTS public.quote_requests (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    name TEXT NOT NULL,
    email TEXT NOT NULL,
    destination TEXT,
    weight TEXT,
    message TEXT,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- 5. Indexes for fast tracking lookups & dashboard sorting
CREATE INDEX IF NOT EXISTS idx_shipments_updated_at ON public.shipments (updated_at DESC);
CREATE INDEX IF NOT EXISTS idx_milestones_shipment_ts ON public.milestones (shipment_id, timestamp DESC);
CREATE INDEX IF NOT EXISTS idx_route_stops_shipment_idx ON public.route_stops (shipment_id, stop_index ASC);
CREATE INDEX IF NOT EXISTS idx_quote_requests_created_at ON public.quote_requests (created_at DESC);

-- ─────────────────────────────────────────────────────────
-- Set up Row Level Security (RLS) & Role Grants
-- ─────────────────────────────────────────────────────────

GRANT USAGE ON SCHEMA public TO anon, authenticated, service_role;
GRANT ALL ON ALL TABLES IN SCHEMA public TO anon, authenticated, service_role;
GRANT ALL ON ALL SEQUENCES IN SCHEMA public TO anon, authenticated, service_role;
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT ALL ON TABLES TO anon, authenticated, service_role;
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT ALL ON SEQUENCES TO anon, authenticated, service_role;

ALTER TABLE public.shipments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.milestones ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.route_stops ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.quote_requests ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Enable all actions for shipments" ON public.shipments;
CREATE POLICY "Enable all actions for shipments" ON public.shipments FOR ALL USING (true) WITH CHECK (true);

DROP POLICY IF EXISTS "Enable all actions for milestones" ON public.milestones;
CREATE POLICY "Enable all actions for milestones" ON public.milestones FOR ALL USING (true) WITH CHECK (true);

DROP POLICY IF EXISTS "Enable all actions for route_stops" ON public.route_stops;
CREATE POLICY "Enable all actions for route_stops" ON public.route_stops FOR ALL USING (true) WITH CHECK (true);

DROP POLICY IF EXISTS "Enable all actions for quote_requests" ON public.quote_requests;
CREATE POLICY "Enable all actions for quote_requests" ON public.quote_requests FOR ALL USING (true) WITH CHECK (true);

-- ─────────────────────────────────────────────────────────
-- Enable Supabase Realtime for live tracking updates
-- ─────────────────────────────────────────────────────────

ALTER TABLE public.shipments REPLICA IDENTITY FULL;
ALTER TABLE public.milestones REPLICA IDENTITY FULL;
ALTER TABLE public.route_stops REPLICA IDENTITY FULL;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_publication_tables
    WHERE pubname = 'supabase_realtime' AND schemaname = 'public' AND tablename = 'shipments'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.shipments;
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_publication_tables
    WHERE pubname = 'supabase_realtime' AND schemaname = 'public' AND tablename = 'milestones'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.milestones;
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_publication_tables
    WHERE pubname = 'supabase_realtime' AND schemaname = 'public' AND tablename = 'route_stops'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.route_stops;
  END IF;
END $$;

-- ─────────────────────────────────────────────────────────
-- Storage bucket for any uploaded assets
-- ─────────────────────────────────────────────────────────

INSERT INTO storage.buckets (id, name, public)
VALUES ('assets', 'assets', true)
ON CONFLICT (id) DO NOTHING;

DROP POLICY IF EXISTS "Public Access" ON storage.objects;
CREATE POLICY "Public Access" ON storage.objects FOR ALL USING (bucket_id = 'assets') WITH CHECK (bucket_id = 'assets');
