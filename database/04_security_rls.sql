-- ============================================
-- STAGE 04: ROW LEVEL SECURITY
-- GROUP 1: REFERENCE TABLES
-- ============================================


-- 1. Remove existing table privileges
REVOKE ALL PRIVILEGES
ON public.driver_types,
   public.transport_modes,
   public.places,
   public.fares
FROM anon, authenticated;

-- 2. Allow guests to view reference data
GRANT SELECT
ON public.driver_types,
   public.transport_modes,
   public.places,
   public.fares
TO anon;

-- 3. Allow signed-in users to view reference data
GRANT SELECT
ON public.driver_types,
   public.transport_modes,
   public.places,
   public.fares
TO authenticated;

-- ============================================
-- 4. REFERENCE TABLE READ POLICIES
-- Guests and signed-in users can view reference data
-- ============================================

-- Driver types
CREATE POLICY "Anyone can view driver types"
ON public.driver_types
FOR SELECT
TO anon, authenticated
USING (true);


-- Transport modes
CREATE POLICY "Anyone can view transport modes"
ON public.transport_modes
FOR SELECT
TO anon, authenticated
USING (true);


-- Places
CREATE POLICY "Anyone can view places"
ON public.places
FOR SELECT
TO anon, authenticated
USING (true);


-- Fares
CREATE POLICY "Anyone can view fares"
ON public.fares
FOR SELECT
TO anon, authenticated
USING (true);


-- ============================================
-- STAGE 04: ROW LEVEL SECURITY
-- GROUP 2: USER ACCOUNT POLICIES
-- ============================================


-- ============================================
-- PART A: REMOVE OLD PERMISSIONS
-- ============================================

-- Remove existing table-level permissions
REVOKE ALL PRIVILEGES
ON public.profiles, public.drivers
FROM anon, authenticated;

-- Remove existing column-level permissions on profiles
REVOKE ALL PRIVILEGES (
    id,
    username,
    full_name,
    phone,
    role,
    country,
    preferred_currency,
    theme_dark,
    accent,
    is_suspended,
    suspend_reason,
    created_at,
    updated_at
)
ON public.profiles
FROM anon, authenticated;

-- Remove existing column-level permissions on drivers
REVOKE ALL PRIVILEGES (
    profile_id,
    driver_type,
    vehicle_description,
    plate_number,
    is_verified,
    verified_at,
    verified_by,
    created_at
)
ON public.drivers
FROM anon, authenticated;


-- ============================================
-- PART B: GRANT REQUIRED PERMISSIONS
-- ============================================

-- Authenticated users can read profiles
GRANT SELECT
ON public.profiles
TO authenticated;

-- Users can update only their permitted profile details
GRANT UPDATE (
    username,
    full_name,
    phone,
    country,
    preferred_currency,
    theme_dark,
    accent
)
ON public.profiles
TO authenticated;

-- Authenticated users can read driver records
GRANT SELECT
ON public.drivers
TO authenticated;

-- Drivers can register using only these columns
GRANT INSERT (
    profile_id,
    driver_type,
    vehicle_description,
    plate_number
)
ON public.drivers
TO authenticated;

-- Drivers can update only their permitted vehicle details
GRANT UPDATE (
    driver_type,
    vehicle_description,
    plate_number
)
ON public.drivers
TO authenticated;


-- ============================================
-- PART C: ADMINISTRATOR HELPER FUNCTION
-- ============================================

-- Check whether the signed-in user is an active administrator
CREATE OR REPLACE FUNCTION public.is_active_admin()
RETURNS BOOLEAN
LANGUAGE SQL
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
    SELECT EXISTS (
        SELECT 1
        FROM public.profiles
        WHERE id = (SELECT auth.uid())
          AND role = 'administrator'
          AND is_suspended = false
    );
$$;

-- Restrict access to the administrator-check function
REVOKE EXECUTE
ON FUNCTION public.is_active_admin()
FROM PUBLIC, anon;

GRANT EXECUTE
ON FUNCTION public.is_active_admin()
TO authenticated;


-- ============================================
-- PART D: PROFILE POLICIES
-- ============================================

-- 1. Users can view their own profile
CREATE POLICY "Users can view their own profile"
ON public.profiles
FOR SELECT
TO authenticated
USING (
    id = (SELECT auth.uid())
);


-- 2. Administrators can view all profiles
CREATE POLICY "Administrators can view all profiles"
ON public.profiles
FOR SELECT
TO authenticated
USING (
    (SELECT public.is_active_admin())
);


-- 3. Active users can update their own profile
CREATE POLICY "Users can update their own profile"
ON public.profiles
FOR UPDATE
TO authenticated
USING (
    id = (SELECT auth.uid())
    AND is_suspended = false
)
WITH CHECK (
    id = (SELECT auth.uid())
    AND is_suspended = false
);


-- ============================================
-- PART E: DRIVER POLICIES
-- ============================================

-- 4. Drivers can view their own driver record
CREATE POLICY "Drivers can view their own driver record"
ON public.drivers
FOR SELECT
TO authenticated
USING (
    profile_id = (SELECT auth.uid())
);


-- 5. Administrators can view all driver records
CREATE POLICY "Administrators can view all driver records"
ON public.drivers
FOR SELECT
TO authenticated
USING (
    (SELECT public.is_active_admin())
);


-- 6. Drivers can register their own driver record
CREATE POLICY "Drivers can register their own driver record"
ON public.drivers
FOR INSERT
TO authenticated
WITH CHECK (
    profile_id = (SELECT auth.uid())
    AND is_verified = false
    AND verified_at IS NULL
    AND verified_by IS NULL
    AND EXISTS (
        SELECT 1
        FROM public.profiles p
        WHERE p.id = (SELECT auth.uid())
          AND p.role = 'driver'
          AND p.is_suspended = false
    )
);


-- 7. Drivers can update their own driver details
CREATE POLICY "Drivers can update their own driver details"
ON public.drivers
FOR UPDATE
TO authenticated
USING (
    profile_id = (SELECT auth.uid())
    AND EXISTS (
        SELECT 1
        FROM public.profiles p
        WHERE p.id = (SELECT auth.uid())
          AND p.role = 'driver'
          AND p.is_suspended = false
    )
)
WITH CHECK (
    profile_id = (SELECT auth.uid())
    AND EXISTS (
        SELECT 1
        FROM public.profiles p
        WHERE p.id = (SELECT auth.uid())
          AND p.role = 'driver'
          AND p.is_suspended = false
    )
);


-- ============================================
-- END OF GROUP 2
-- ============================================

-- ============================================
-- TRANSPORT REQUEST ID GENERATION
-- ============================================

-- request_id is already an IDENTITY column.
-- PostgreSQL automatically generates request IDs.
-- No additional sequence configuration is required.
-- -- =====================================================
-- GROUP 3A: TRANSPORT OPERATIONS
-- TABLE PERMISSIONS AND RLS POLICIES
-- =====================================================


-- =====================================================
-- 1. REMOVE UNNECESSARY TABLE PERMISSIONS
-- =====================================================

REVOKE ALL PRIVILEGES
ON public.transport_requests,
   public.declined_drivers,
   public.payments
FROM anon;

REVOKE ALL PRIVILEGES
ON public.transport_requests,
   public.declined_drivers,
   public.payments
FROM authenticated;


-- =====================================================
-- 2. TRANSPORT REQUEST PERMISSIONS
-- =====================================================

-- Authenticated users can view requests allowed by RLS.
GRANT SELECT
ON public.transport_requests
TO authenticated;

-- Passengers can only insert the fields needed to
-- create their own transport requests.
GRANT INSERT (
    passenger_id,
    pickup_place_id,
    destination_place_id,
    mode_name,
    people,
    free_seats,
    scheduled_at,
    note,
    fare_text,
    fare_total_nle,
    pay_currency,
    pay_amount,
    pay_rate_nle
)
ON public.transport_requests
TO authenticated;


-- =====================================================
-- 3. DECLINED DRIVERS PERMISSIONS
-- =====================================================

-- Reading is permitted through RLS.
-- Direct INSERT, UPDATE and DELETE are not granted.
GRANT SELECT
ON public.declined_drivers
TO authenticated;


-- =====================================================
-- 4. PAYMENTS PERMISSIONS
-- =====================================================

-- Reading is permitted through RLS.
-- Direct payment creation and modification are not granted.
GRANT SELECT
ON public.payments
TO authenticated;


-- =====================================================
-- 5. TRANSPORT REQUEST SELECT POLICIES
-- =====================================================

CREATE POLICY "Passengers can view their own requests"
ON public.transport_requests
FOR SELECT
TO authenticated
USING (
    passenger_id = (SELECT auth.uid())
);

CREATE POLICY "Drivers can view their assigned requests"
ON public.transport_requests
FOR SELECT
TO authenticated
USING (
    driver_id = (SELECT auth.uid())
);

CREATE POLICY "Administrators can view all transport requests"
ON public.transport_requests
FOR SELECT
TO authenticated
USING (
    (SELECT public.is_active_admin())
);


-- =====================================================
-- 6. TRANSPORT REQUEST INSERT POLICY
-- =====================================================

CREATE POLICY "Passengers can create their own requests"
ON public.transport_requests
FOR INSERT
TO authenticated
WITH CHECK (
    passenger_id = (SELECT auth.uid())

    AND EXISTS (
        SELECT 1
        FROM public.profiles p
        WHERE p.id = (SELECT auth.uid())
          AND p.role = 'passenger'
          AND p.is_suspended = false
    )
);


-- =====================================================
-- 7. DECLINED DRIVERS SELECT POLICIES
-- =====================================================

CREATE POLICY "Drivers can view their own declined records"
ON public.declined_drivers
FOR SELECT
TO authenticated
USING (
    driver_id = (SELECT auth.uid())
);

CREATE POLICY "Administrators can view all declined records"
ON public.declined_drivers
FOR SELECT
TO authenticated
USING (
    (SELECT public.is_active_admin())
);


-- =====================================================
-- 8. PAYMENTS SELECT POLICIES
-- =====================================================

CREATE POLICY "Passengers can view their own payments"
ON public.payments
FOR SELECT
TO authenticated
USING (
    EXISTS (
        SELECT 1
        FROM public.transport_requests tr
        WHERE tr.request_id = payments.request_id
          AND tr.passenger_id = (SELECT auth.uid())
    )
);

CREATE POLICY "Administrators can view all payments"
ON public.payments
FOR SELECT
TO authenticated
USING (
    (SELECT public.is_active_admin())
);

-- ============================================
-- GROUP 4: PAYMENT OPERATIONS
-- ============================================

-- 1. Remove broad permissions from guests
REVOKE ALL PRIVILEGES
ON public.payments
FROM anon;


-- 2. Remove broad permissions from signed-in users
REVOKE ALL PRIVILEGES
ON public.payments
FROM authenticated;


-- 3. Allow signed-in users to view permitted payment records
GRANT SELECT
ON public.payments
TO authenticated;

-- ============================================
-- GROUP 4: PAYMENT POLICIES
-- ============================================

-- 1. Passengers can view payments for their own requests
CREATE POLICY "Passengers can view their own payments"
ON public.payments
FOR SELECT
TO authenticated
USING (
    EXISTS (
        SELECT 1
        FROM public.transport_requests tr
        WHERE tr.request_id = payments.request_id
          AND tr.passenger_id = (SELECT auth.uid())
    )
);


-- 2. Drivers can view payments for requests assigned to them
CREATE POLICY "Drivers can view payments for assigned requests"
ON public.payments
FOR SELECT
TO authenticated
USING (
    EXISTS (
        SELECT 1
        FROM public.transport_requests tr
        WHERE tr.request_id = payments.request_id
          AND tr.driver_id = (SELECT auth.uid())
    )
);


-- 3. Administrators can view all payment records
CREATE POLICY "Administrators can view all payments"
ON public.payments
FOR SELECT
TO authenticated
USING (
    (SELECT public.is_active_admin())
);

-- ============================================
-- GROUP 5: REVIEWS
-- ============================================

-- 1. Remove guest permissions
REVOKE ALL PRIVILEGES
ON public.reviews
FROM anon;

-- 2. Remove existing signed-in user permissions
REVOKE ALL PRIVILEGES
ON public.reviews
FROM authenticated;

-- 3. Allow signed-in users to view reviews
GRANT SELECT
ON public.reviews
TO authenticated;

-- 4. Allow passengers to submit reviews
GRANT INSERT (
    request_id,
    driver_id,
    passenger_id,
    rating,
    comment
)
ON public.reviews
TO authenticated;

-- ============================================
-- GROUP 5: REVIEW POLICIES
-- ============================================

-- 1. Signed-in users can view reviews
CREATE POLICY "Authenticated users can view reviews"
ON public.reviews
FOR SELECT
TO authenticated
USING (true);


-- 2. Passengers can review their own completed journeys
CREATE POLICY "Passengers can create reviews for completed journeys"
ON public.reviews
FOR INSERT
TO authenticated
WITH CHECK (
    passenger_id = (SELECT auth.uid())

    AND EXISTS (
        SELECT 1
        FROM public.transport_requests tr
        WHERE tr.request_id = reviews.request_id
          AND tr.passenger_id = (SELECT auth.uid())
          AND tr.driver_id = reviews.driver_id
          AND tr.status = 'completed'
    )
);

-- ============================================
-- GROUP 6: REPORTS
-- ============================================


-- ============================================
-- PART A: REPORT PERMISSIONS
-- ============================================

-- 1. Remove guest permissions on both report tables

REVOKE ALL PRIVILEGES
ON public.user_reports, public.fare_reports
FROM anon;


-- 2. Remove existing signed-in user permissions

REVOKE ALL PRIVILEGES
ON public.user_reports, public.fare_reports
FROM authenticated;


-- 3. Allow signed-in users to view reports

GRANT SELECT
ON public.user_reports, public.fare_reports
TO authenticated;


-- 4. Allow passengers to submit reports about other users

GRANT INSERT (
    reporter_id,
    subject_id,
    request_id,
    report_text
)
ON public.user_reports
TO authenticated;


-- 5. Allow passengers to submit incorrect fare reports

GRANT INSERT (
    passenger_id,
    pickup_place_id,
    destination_place_id,
    mode_name,
    reported_amount_nle,
    system_fare_text,
    note
)
ON public.fare_reports
TO authenticated;

-- ============================================
-- PART B: REPORT POLICIES
-- ============================================


-- ============================================
-- USER REPORT POLICIES
-- ============================================

-- 1. Users can view reports they submitted

CREATE POLICY "Users can view their own reports"
ON public.user_reports
FOR SELECT
TO authenticated
USING (
    reporter_id = (SELECT auth.uid())
);


-- 2. Administrators can view all user reports

CREATE POLICY "Administrators can view all user reports"
ON public.user_reports
FOR SELECT
TO authenticated
USING (
    (SELECT public.is_active_admin())
);


-- 3. Passengers can report drivers connected to their requests

CREATE POLICY "Passengers can report drivers"
ON public.user_reports
FOR INSERT
TO authenticated
WITH CHECK (
    reporter_id = (SELECT auth.uid())

    AND reporter_id <> subject_id

    AND EXISTS (
        SELECT 1
        FROM public.profiles p
        WHERE p.id = (SELECT auth.uid())
          AND p.role = 'passenger'
          AND p.is_suspended = false
    )

    AND EXISTS (
        SELECT 1
        FROM public.transport_requests tr
        WHERE tr.request_id = user_reports.request_id
          AND tr.passenger_id = (SELECT auth.uid())
          AND tr.driver_id = user_reports.subject_id
    )
);


-- ============================================
-- FARE REPORT POLICIES
-- ============================================

-- 4. Passengers can view their own fare reports

CREATE POLICY "Passengers can view their own fare reports"
ON public.fare_reports
FOR SELECT
TO authenticated
USING (
    passenger_id = (SELECT auth.uid())
);


-- 5. Administrators can view all fare reports

CREATE POLICY "Administrators can view all fare reports"
ON public.fare_reports
FOR SELECT
TO authenticated
USING (
    (SELECT public.is_active_admin())
);


-- 6. Passengers can submit their own fare reports

CREATE POLICY "Passengers can submit fare reports"
ON public.fare_reports
FOR INSERT
TO authenticated
WITH CHECK (
    passenger_id = (SELECT auth.uid())

    AND EXISTS (
        SELECT 1
        FROM public.profiles p
        WHERE p.id = (SELECT auth.uid())
          AND p.role = 'passenger'
          AND p.is_suspended = false
    )
);

-- ============================================
-- GROUP 7: NOTIFICATIONS
-- ============================================


-- ============================================
-- PART A: NOTIFICATION PERMISSIONS
-- ============================================

-- 1. Remove guest permissions

REVOKE ALL PRIVILEGES
ON public.notifications
FROM anon;


-- 2. Remove existing signed-in user permissions

REVOKE ALL PRIVILEGES
ON public.notifications
FROM authenticated;


-- 3. Allow signed-in users to view notifications

GRANT SELECT
ON public.notifications
TO authenticated;


-- 4. Allow users to update only the read status

GRANT UPDATE (is_read)
ON public.notifications
TO authenticated;

-- ============================================
-- PART B: NOTIFICATION POLICIES
-- ============================================


-- 1. Users can view their own notifications

CREATE POLICY "Users can view their own notifications"
ON public.notifications
FOR SELECT
TO authenticated
USING (
    recipient_id = (SELECT auth.uid())
);


-- 2. Users can update the read status of their own notifications

CREATE POLICY "Users can update their own notification status"
ON public.notifications
FOR UPDATE
TO authenticated
USING (
    recipient_id = (SELECT auth.uid())
)
WITH CHECK (
    recipient_id = (SELECT auth.uid())
);

-- ============================================
-- GROUP 8: AUDIT LOGS
-- ============================================


-- ============================================
-- PART A: AUDIT LOG PERMISSIONS
-- ============================================

-- 1. Remove guest permissions

REVOKE ALL PRIVILEGES
ON public.audit_logs
FROM anon;


-- 2. Remove signed-in user permissions

REVOKE ALL PRIVILEGES
ON public.audit_logs
FROM authenticated;


-- 3. Allow administrators to view audit logs

GRANT SELECT
ON public.audit_logs
TO authenticated;

-- ============================================
-- PART B: AUDIT LOG POLICIES
-- ============================================


-- 1. Only active administrators can view audit logs

CREATE POLICY "Administrators can view audit logs"
ON public.audit_logs
FOR SELECT
TO authenticated
USING (
    (SELECT public.is_active_admin())
);