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
