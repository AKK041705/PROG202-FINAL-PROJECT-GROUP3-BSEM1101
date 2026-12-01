-- =========================================
-- 1. AUTOMATIC UPDATED_AT TRIGGER
-- =========================================

-- Function to update the timestamp
CREATE OR REPLACE FUNCTION update_updated_at()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    NEW.updated_at = NOW();

    RETURN NEW;
END;
$$;


-- Trigger for profiles
CREATE TRIGGER update_profiles_updated_at
BEFORE UPDATE ON profiles
FOR EACH ROW
EXECUTE FUNCTION update_updated_at();


-- Trigger for fares
CREATE TRIGGER update_fares_updated_at
BEFORE UPDATE ON fares
FOR EACH ROW
EXECUTE FUNCTION update_updated_at();


-- Trigger for transport requests
CREATE TRIGGER update_requests_updated_at
BEFORE UPDATE ON transport_requests
FOR EACH ROW
EXECUTE FUNCTION update_updated_at();


-- Trigger for reviews
CREATE TRIGGER update_reviews_updated_at
BEFORE UPDATE ON reviews
FOR EACH ROW
EXECUTE FUNCTION update_updated_at();


-- Trigger for fare reports
CREATE TRIGGER update_fare_reports_updated_at
BEFORE UPDATE ON fare_reports
FOR EACH ROW
EXECUTE FUNCTION update_updated_at();

-- =========================================
-- 2. FARE HISTORY TRIGGER
-- =========================================

-- Function to record fare changes
CREATE OR REPLACE FUNCTION public.record_fare_history()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN

    -- Only record a history entry if the fare actually changes
    IF OLD.amount_nle IS DISTINCT FROM NEW.amount_nle THEN

        INSERT INTO public.fare_history (
            fare_id,
            old_amount_nle,
            new_amount_nle,
            changed_by
        )
        VALUES (
            OLD.fare_id,
            OLD.amount_nle,
            NEW.amount_nle,
            auth.uid()
        );

    END IF;

    RETURN NEW;

END;
$$;

-- =========================================
-- 3. TRANSPORT REQUEST AUDIT TRIGGER
-- =========================================

-- Function to record transport request changes
CREATE OR REPLACE FUNCTION public.log_transport_request_changes()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN

    -- Record a new transport request
    IF TG_OP = 'INSERT' THEN

        INSERT INTO public.audit_logs (
            actor_id,
            action,
            table_name,
            record_id,
            details
        )
        VALUES (
            auth.uid(),
            'INSERT',
            'transport_requests',
            NEW.request_id::text,
            jsonb_build_object(
                'new_values', to_jsonb(NEW)
            )
        );

        RETURN NEW;

    -- Record updates to a transport request
    ELSIF TG_OP = 'UPDATE' THEN

        INSERT INTO public.audit_logs (
            actor_id,
            action,
            table_name,
            record_id,
            details
        )
        VALUES (
            auth.uid(),
            'UPDATE',
            'transport_requests',
            NEW.request_id::text,
            jsonb_build_object(
                'old_values', to_jsonb(OLD),
                'new_values', to_jsonb(NEW)
            )
        );

        RETURN NEW;

    -- Record deleted transport requests
    ELSIF TG_OP = 'DELETE' THEN

        INSERT INTO public.audit_logs (
            actor_id,
            action,
            table_name,
            record_id,
            details
        )
        VALUES (
            auth.uid(),
            'DELETE',
            'transport_requests',
            OLD.request_id::text,
            jsonb_build_object(
                'old_values', to_jsonb(OLD)
            )
        );

        RETURN OLD;

    END IF;

    RETURN NULL;

END;
$$;


-- Trigger for transport request changes
CREATE TRIGGER audit_transport_request_changes
AFTER INSERT OR UPDATE OR DELETE
ON transport_requests
FOR EACH ROW
EXECUTE FUNCTION log_transport_request_changes();

-- ============================================
-- 4. AUTOMATIC PROFILE CREATION TRIGGER
-- UPDATED FUNCTION
-- ============================================

CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    new_username TEXT;
    new_full_name TEXT;
    new_phone TEXT;
BEGIN

    -- Get registration details
    new_username := LOWER(BTRIM(NEW.raw_user_meta_data ->> 'username'));
    new_full_name := BTRIM(NEW.raw_user_meta_data ->> 'full_name');
    new_phone := BTRIM(NEW.raw_user_meta_data ->> 'phone');

    -- If registration details are missing,
    -- allow the Auth account to be created.
    IF new_username IS NULL OR new_username = ''
       OR new_full_name IS NULL OR new_full_name = ''
       OR new_phone IS NULL OR new_phone = '' THEN

        RETURN NEW;
    END IF;

    -- Create the user's profile
    INSERT INTO public.profiles (
        id,
        username,
        full_name,
        phone,
        role
    )
    VALUES (
        NEW.id,
        new_username,
        new_full_name,
        new_phone,
        'passenger'
    );

    RETURN NEW;
END;
$$;

-- ============================================
-- 5. GET AVAILABLE REQUESTS FOR DRIVERS
-- ============================================

-- Function to show matching pending requests
-- to verified and active drivers.

CREATE OR REPLACE FUNCTION public.get_available_requests()
RETURNS TABLE (
    request_id BIGINT,
    request_code TEXT,
    passenger_name TEXT,
    pickup_location TEXT,
    destination TEXT,
    people SMALLINT,
    free_seats SMALLINT,
    mode_name TEXT,
    fare_text TEXT,
    fare_total_nle NUMERIC,
    scheduled_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN

    -- Only signed-in users can access this function.
    IF auth.uid() IS NULL THEN
        RAISE EXCEPTION 'You must be logged in to view requests.';
    END IF;

    -- Return matching requests for the current driver.
    RETURN QUERY

    SELECT
        tr.request_id,
        tr.request_code,
        passenger.full_name,
        pickup.name,
        destination_place.name,
        tr.people,
        tr.free_seats,
        tr.mode_name,
        tr.fare_text,
        tr.fare_total_nle,
        tr.scheduled_at,
        tr.created_at

    FROM public.transport_requests tr

    -- Match the request to the driver's transport type.
    JOIN public.transport_modes tm
        ON tm.mode_name = tr.mode_name

    -- Get the current driver's record.
    JOIN public.drivers d
        ON d.profile_id = auth.uid()

    -- Check the driver's account status.
    JOIN public.profiles driver
        ON driver.id = d.profile_id

    -- Get the passenger's name.
    JOIN public.profiles passenger
        ON passenger.id = tr.passenger_id

    -- Get pickup and destination names.
    JOIN public.places pickup
        ON pickup.place_id = tr.pickup_place_id

    JOIN public.places destination_place
        ON destination_place.place_id = tr.destination_place_id

    WHERE
        -- Driver must be verified.
        d.is_verified = TRUE

        -- Driver must not be suspended.
        AND driver.is_suspended = FALSE

        -- Account must have the driver role.
        AND driver.role = 'driver'

        -- Request must match the driver's transport type.
        AND tm.driver_type = d.driver_type

        -- Only unassigned pending requests are available.
        AND tr.status = 'pending'
        AND tr.driver_id IS NULL

        -- Exclude requests already declined by this driver.
        AND NOT EXISTS (
            SELECT 1
            FROM public.declined_drivers dd
            WHERE dd.request_id = tr.request_id
            AND dd.driver_id = auth.uid()
        )

    ORDER BY tr.created_at DESC;

END;
$$;


-- Restrict access to signed-in users.
REVOKE EXECUTE
ON FUNCTION public.get_available_requests()
FROM PUBLIC, anon;

GRANT EXECUTE
ON FUNCTION public.get_available_requests()
TO authenticated;