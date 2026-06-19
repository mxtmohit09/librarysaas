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

-- Alter user_profiles to add plan reference columns
ALTER TABLE public.user_profiles 
ADD COLUMN IF NOT EXISTS subscription_plan_id TEXT,
ADD COLUMN IF NOT EXISTS subscription_plan_name TEXT;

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
CREATE POLICY "Allow update for users and admins"
ON public.user_profiles
FOR UPDATE
TO authenticated
USING (
  auth.uid() = id OR (public.get_my_role() = 'admin' AND library_id = public.get_my_library_id())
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


