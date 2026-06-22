-- Create subscription_plans table
CREATE TABLE IF NOT EXISTS public.subscription_plans (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    library_id TEXT NOT NULL,
    name TEXT NOT NULL,
    price DOUBLE PRECISION NOT NULL,
    duration_days INTEGER NOT NULL,
    discount DOUBLE PRECISION DEFAULT 0.0 NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- Enable RLS
ALTER TABLE public.subscription_plans ENABLE ROW LEVEL SECURITY;

-- Create Policies
CREATE POLICY "Allow read access to authenticated users" 
ON public.subscription_plans FOR SELECT TO authenticated USING (true);

CREATE POLICY "Allow all access to authenticated users" 
ON public.subscription_plans FOR ALL TO authenticated USING (true);

-- Alter subscription_plans to add discount if not exists
ALTER TABLE public.subscription_plans 
ADD COLUMN IF NOT EXISTS discount DOUBLE PRECISION DEFAULT 0.0 NOT NULL;

ALTER TABLE public.user_profiles 
ADD COLUMN IF NOT EXISTS subscription_plan_id TEXT,
ADD COLUMN IF NOT EXISTS subscription_plan_name TEXT,
ADD COLUMN IF NOT EXISTS requires_password_reset BOOLEAN DEFAULT false,
ADD COLUMN IF NOT EXISTS dob DATE;

-- ── RLS HELPER FUNCTIONS (Avoids Infinite Recursion) ──

-- Get current authenticated user's role safely (SECURITY DEFINER runs with database owner privileges)
CREATE OR REPLACE FUNCTION public.get_my_role()
RETURNS text AS $$
  SELECT role FROM public.user_profiles WHERE id = auth.uid();
$$ LANGUAGE sql SECURITY DEFINER;

-- Get current authenticated user's library_id safely
CREATE OR REPLACE FUNCTION public.get_my_library_id()
RETURNS text AS $$
  SELECT library_id FROM public.user_profiles WHERE id = auth.uid();
$$ LANGUAGE sql SECURITY DEFINER;

-- ── RLS POLICIES FOR user_profiles ──

-- Enable Row Level Security
ALTER TABLE public.user_profiles ENABLE ROW LEVEL SECURITY;

-- Drop existing policies to avoid conflicts
DROP POLICY IF EXISTS "Allow select for users in same library" ON public.user_profiles;
DROP POLICY IF EXISTS "Allow users to update their own profile" ON public.user_profiles;
DROP POLICY IF EXISTS "Allow admins to manage profiles" ON public.user_profiles;
DROP POLICY IF EXISTS "Allow insert for users and admins" ON public.user_profiles;
DROP POLICY IF EXISTS "Allow update for users and admins" ON public.user_profiles;
DROP POLICY IF EXISTS "Allow delete for admins" ON public.user_profiles;

-- 1. SELECT Policy: Users can view other profiles in the same library
CREATE POLICY "Allow select for users in same library"
ON public.user_profiles
FOR SELECT
TO authenticated
USING (
  library_id = public.get_my_library_id()
);

-- 2. INSERT Policy: Users can insert their own profile during signup, or admins can insert offline student profiles
CREATE POLICY "Allow insert for users and admins"
ON public.user_profiles
FOR INSERT
TO authenticated
WITH CHECK (
  auth.uid() = id OR public.get_my_role() = 'admin'
);

-- 3. UPDATE Policy: Users can update their own profile, or admins can update profiles of students in their library
-- Note: library_id IS NULL check allows admins to claim trigger-created stub rows
CREATE POLICY "Allow update for users and admins"
ON public.user_profiles
FOR UPDATE
TO authenticated
USING (
  auth.uid() = id OR (public.get_my_role() = 'admin' AND (library_id IS NULL OR library_id = public.get_my_library_id()))
)
WITH CHECK (
  auth.uid() = id OR (public.get_my_role() = 'admin' AND library_id = public.get_my_library_id())
);

-- 4. DELETE Policy: Only admins can delete profiles in their library
CREATE POLICY "Allow delete for admins"
ON public.user_profiles
FOR DELETE
TO authenticated
USING (
  public.get_my_role() = 'admin' AND library_id = public.get_my_library_id()
);

-- Create fee_payments table
CREATE TABLE IF NOT EXISTS public.fee_payments (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    library_id TEXT NOT NULL,
    student_id TEXT NOT NULL,
    student_name TEXT NOT NULL,
    amount DOUBLE PRECISION NOT NULL,
    plan_name TEXT,
    paid_date TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL,
    collected_by TEXT NOT NULL
);

-- Enable RLS
ALTER TABLE public.fee_payments ENABLE ROW LEVEL SECURITY;

-- Allow read access to admins (for all in library) and students (for their own records)
CREATE POLICY "Allow select for users and admins" 
ON public.fee_payments FOR SELECT TO authenticated 
USING (
  (public.get_my_role() = 'admin' AND library_id = public.get_my_library_id())
  OR 
  (student_id = auth.uid()::text)
);

-- Allow all write access to admins only
CREATE POLICY "Allow write for admins only" 
ON public.fee_payments FOR ALL TO authenticated 
USING (
  public.get_my_role() = 'admin' AND library_id = public.get_my_library_id()
)
WITH CHECK (
  public.get_my_role() = 'admin' AND library_id = public.get_my_library_id()
);
);

ALTER TABLE public.user_profiles ADD COLUMN IF NOT EXISTS is_deleted BOOLEAN DEFAULT false;
ALTER TABLE public.user_profiles ADD COLUMN IF NOT EXISTS student_id TEXT;

-- ── ADMIN PASSWORD RESET RPC ──
CREATE EXTENSION IF NOT EXISTS pgcrypto;

CREATE OR REPLACE FUNCTION public.admin_reset_password(target_user_id UUID, new_password TEXT)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
    admin_lib_id TEXT;
    target_lib_id TEXT;
BEGIN
    -- Check if caller is admin
    IF public.get_my_role() != 'admin' THEN
        RAISE EXCEPTION 'Only admins can reset passwords';
    END IF;

    admin_lib_id := public.get_my_library_id();

    -- Check if target user belongs to same library
    SELECT library_id INTO target_lib_id FROM public.user_profiles WHERE id = target_user_id;
    IF target_lib_id != admin_lib_id THEN
        RAISE EXCEPTION 'Cannot reset password for a student outside your library';
    END IF;

    -- Update auth.users password
    UPDATE auth.users
    SET encrypted_password = crypt(new_password, gen_salt('bf'))
    WHERE id = target_user_id;

    -- Also set requires_password_reset to true in profiles
    UPDATE public.user_profiles
    SET requires_password_reset = true
    WHERE id = target_user_id;
END;
$$;

-- ── Library Configs Updates ──
ALTER TABLE IF EXISTS public.library_configs ADD COLUMN IF NOT EXISTS upi_id TEXT;

-- ── Payment Requests ──
CREATE TABLE IF NOT EXISTS public.payment_requests (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    library_id TEXT NOT NULL,
    student_id UUID NOT NULL REFERENCES public.user_profiles(id) ON DELETE CASCADE,
    student_name TEXT NOT NULL,
    plan_id TEXT,
    plan_name TEXT,
    amount DOUBLE PRECISION NOT NULL,
    screenshot_url TEXT NOT NULL,
    status TEXT DEFAULT 'pending' CHECK (status IN ('pending', 'approved', 'rejected')),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

ALTER TABLE public.payment_requests ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Allow students to insert their own payment requests" 
ON public.payment_requests FOR INSERT TO authenticated 
WITH CHECK (auth.uid() = student_id);

CREATE POLICY "Allow students to view their own payment requests" 
ON public.payment_requests FOR SELECT TO authenticated 
USING (auth.uid() = student_id);

CREATE POLICY "Allow admins to view all requests in their library" 
ON public.payment_requests FOR SELECT TO authenticated 
USING (public.get_my_role() = 'admin' AND library_id = public.get_my_library_id());

CREATE POLICY "Allow admins to update requests in their library" 
ON public.payment_requests FOR UPDATE TO authenticated 
USING (public.get_my_role() = 'admin' AND library_id = public.get_my_library_id())
WITH CHECK (public.get_my_role() = 'admin' AND library_id = public.get_my_library_id());

-- ── Storage Bucket ──
INSERT INTO storage.buckets (id, name, public) 
VALUES ('payment_screenshots', 'payment_screenshots', true)
ON CONFLICT (id) DO NOTHING;

CREATE POLICY "Allow authenticated uploads to payment_screenshots" 
ON storage.objects FOR INSERT TO authenticated 
WITH CHECK (bucket_id = 'payment_screenshots');

CREATE POLICY "Allow public viewing of payment_screenshots" 
ON storage.objects FOR SELECT TO public 
USING (bucket_id = 'payment_screenshots');

-- ==========================================================
-- ── SUPER ADMIN RLS POLICIES ──
-- ==========================================================
-- Grant SELECT and ALL (write) permissions to users with role = 'super_admin'

-- 1. user_profiles
DROP POLICY IF EXISTS super_admin_select_user_profiles ON public.user_profiles;
CREATE POLICY super_admin_select_user_profiles ON public.user_profiles
    FOR SELECT TO authenticated USING (public.get_my_role() = 'super_admin');

DROP POLICY IF EXISTS super_admin_all_user_profiles ON public.user_profiles;
CREATE POLICY super_admin_all_user_profiles ON public.user_profiles
    FOR ALL TO authenticated USING (public.get_my_role() = 'super_admin') WITH CHECK (public.get_my_role() = 'super_admin');

-- 2. seats
DROP POLICY IF EXISTS super_admin_select_seats ON public.seats;
CREATE POLICY super_admin_select_seats ON public.seats
    FOR SELECT TO authenticated USING (public.get_my_role() = 'super_admin');

DROP POLICY IF EXISTS super_admin_all_seats ON public.seats;
CREATE POLICY super_admin_all_seats ON public.seats
    FOR ALL TO authenticated USING (public.get_my_role() = 'super_admin') WITH CHECK (public.get_my_role() = 'super_admin');

-- 3. fee_payments
DROP POLICY IF EXISTS super_admin_select_fee_payments ON public.fee_payments;
CREATE POLICY super_admin_select_fee_payments ON public.fee_payments
    FOR SELECT TO authenticated USING (public.get_my_role() = 'super_admin');

DROP POLICY IF EXISTS super_admin_all_fee_payments ON public.fee_payments;
CREATE POLICY super_admin_all_fee_payments ON public.fee_payments
    FOR ALL TO authenticated USING (public.get_my_role() = 'super_admin') WITH CHECK (public.get_my_role() = 'super_admin');

-- 4. check_in_logs
DROP POLICY IF EXISTS super_admin_select_check_in_logs ON public.check_in_logs;
CREATE POLICY super_admin_select_check_in_logs ON public.check_in_logs
    FOR SELECT TO authenticated USING (public.get_my_role() = 'super_admin');

DROP POLICY IF EXISTS super_admin_all_check_in_logs ON public.check_in_logs;
CREATE POLICY super_admin_all_check_in_logs ON public.check_in_logs
    FOR ALL TO authenticated USING (public.get_my_role() = 'super_admin') WITH CHECK (public.get_my_role() = 'super_admin');

-- 5. payment_requests
DROP POLICY IF EXISTS super_admin_select_payment_requests ON public.payment_requests;
CREATE POLICY super_admin_select_payment_requests ON public.payment_requests
    FOR SELECT TO authenticated USING (public.get_my_role() = 'super_admin');

DROP POLICY IF EXISTS super_admin_all_payment_requests ON public.payment_requests;
CREATE POLICY super_admin_all_payment_requests ON public.payment_requests
    FOR ALL TO authenticated USING (public.get_my_role() = 'super_admin') WITH CHECK (public.get_my_role() = 'super_admin');

-- 6. library_configs
DROP POLICY IF EXISTS super_admin_select_library_configs ON public.library_configs;
CREATE POLICY super_admin_select_library_configs ON public.library_configs
    FOR SELECT TO authenticated USING (public.get_my_role() = 'super_admin');

DROP POLICY IF EXISTS super_admin_all_library_configs ON public.library_configs;
CREATE POLICY super_admin_all_library_configs ON public.library_configs
    FOR ALL TO authenticated USING (public.get_my_role() = 'super_admin') WITH CHECK (public.get_my_role() = 'super_admin');

-- 7. subscription_plans
DROP POLICY IF EXISTS super_admin_select_subscription_plans ON public.subscription_plans;
CREATE POLICY super_admin_select_subscription_plans ON public.subscription_plans
    FOR SELECT TO authenticated USING (public.get_my_role() = 'super_admin');

DROP POLICY IF EXISTS super_admin_all_subscription_plans ON public.subscription_plans;
CREATE POLICY super_admin_all_subscription_plans ON public.subscription_plans
    FOR ALL TO authenticated USING (public.get_my_role() = 'super_admin') WITH CHECK (public.get_my_role() = 'super_admin');

-- ── SEATS FOREIGN KEY RELATION ON DELETE SET NULL ──
-- 1. For assigned_student_id
ALTER TABLE public.seats DROP CONSTRAINT IF EXISTS seats_assigned_student_id_fkey;
ALTER TABLE public.seats 
ADD CONSTRAINT seats_assigned_student_id_fkey 
FOREIGN KEY (assigned_student_id) 
REFERENCES public.user_profiles(id) 
ON DELETE SET NULL;

-- 2. For current_student_id
ALTER TABLE public.seats DROP CONSTRAINT IF EXISTS seats_current_student_id_fkey;
ALTER TABLE public.seats 
ADD CONSTRAINT seats_current_student_id_fkey 
FOREIGN KEY (current_student_id) 
REFERENCES public.user_profiles(id) 
ON DELETE SET NULL;


-- ── USER PROFILES FOREIGN KEY TO AUTH USERS (ON DELETE CASCADE) ──
ALTER TABLE public.user_profiles DROP CONSTRAINT IF EXISTS user_profiles_id_fkey;
ALTER TABLE public.user_profiles
ADD CONSTRAINT user_profiles_id_fkey
FOREIGN KEY (id)
REFERENCES auth.users(id)
ON DELETE CASCADE;


-- ── FIX SEAT UPDATE TRIGGER FUNCTION ──
CREATE OR REPLACE FUNCTION public.check_seat_update()
RETURNS TRIGGER AS $$
DECLARE
    v_is_approved BOOLEAN;
BEGIN
    -- Check assigned_student_id only if it is being set to a non-NULL value
    IF NEW.assigned_student_id IS NOT NULL AND (OLD.assigned_student_id IS NULL OR NEW.assigned_student_id != OLD.assigned_student_id) THEN
        SELECT is_approved INTO v_is_approved FROM public.user_profiles WHERE id = NEW.assigned_student_id;
        IF v_is_approved IS NOT TRUE THEN
            RAISE EXCEPTION 'Unauthorized: Only approved students can check in or out';
        END IF;
    END IF;

    -- Check current_student_id only if it is being set to a non-NULL value
    IF NEW.current_student_id IS NOT NULL AND (OLD.current_student_id IS NULL OR NEW.current_student_id != OLD.current_student_id) THEN
        SELECT is_approved INTO v_is_approved FROM public.user_profiles WHERE id = NEW.current_student_id;
        IF v_is_approved IS NOT TRUE THEN
            RAISE EXCEPTION 'Unauthorized: Only approved students can check in or out';
        END IF;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;


-- ── CHECK-IN LOGS FOREIGN KEY TO USER PROFILES (ON DELETE CASCADE) ──
ALTER TABLE public.check_in_logs DROP CONSTRAINT IF EXISTS check_in_logs_student_id_fkey;
ALTER TABLE public.check_in_logs
ADD CONSTRAINT check_in_logs_student_id_fkey
FOREIGN KEY (student_id)
REFERENCES public.user_profiles(id)
ON DELETE CASCADE;

-- ── SEATS RLS POLICIES FOR ADMINS AND USERS ──
-- Enable Row Level Security on seats
ALTER TABLE public.seats ENABLE ROW LEVEL SECURITY;

-- Drop existing policies to avoid conflicts
DROP POLICY IF EXISTS "Allow select for users in same library on seats" ON public.seats;
DROP POLICY IF EXISTS "Allow all for admins on seats" ON public.seats;

-- 1. SELECT policy: Users can view seats in their library
CREATE POLICY "Allow select for users in same library on seats"
ON public.seats
FOR SELECT
TO authenticated
USING (
  library_id = public.get_my_library_id()
);

-- 2. ALL policy: Admins can manage seats in their library
CREATE POLICY "Allow all for admins on seats"
ON public.seats
FOR ALL
TO authenticated
USING (
  public.get_my_role() = 'admin' AND library_id = public.get_my_library_id()
)
WITH CHECK (
  public.get_my_role() = 'admin' AND library_id = public.get_my_library_id()
);

-- ── CHECK-IN LOGS FOREIGN KEY TO SEATS (ON DELETE SET NULL) ──
ALTER TABLE public.check_in_logs DROP CONSTRAINT IF EXISTS check_in_logs_seat_id_fkey;
ALTER TABLE public.check_in_logs
ADD CONSTRAINT check_in_logs_seat_id_fkey
FOREIGN KEY (seat_id)
REFERENCES public.seats(id)
ON DELETE SET NULL;


