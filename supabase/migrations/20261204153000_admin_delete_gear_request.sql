CREATE OR REPLACE FUNCTION public.admin_delete_gear_request(p_request_id uuid, p_actor_id uuid)
RETURNS boolean LANGUAGE plpgsql SECURITY INVOKER SET search_path = public, pg_temp AS $$
DECLARE
  lifecycle public.booking_lifecycle_status;
  outcome public.booking_lifecycle_status;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.profiles WHERE id=p_actor_id AND role='Admin' AND status='Active') THEN
    RAISE EXCEPTION 'Active admin required';
  END IF;
  PERFORM 1 FROM public.gear_requests WHERE id=p_request_id FOR UPDATE;
  IF NOT FOUND THEN RETURN false; END IF;
  SELECT status INTO lifecycle FROM public.bookings WHERE source_type='gear_request' AND source_id=p_request_id FOR UPDATE;
  -- In-progress bookings cannot transition to cancelled.
  outcome := CASE WHEN lifecycle IN ('active','checked_out','overdue') THEN 'failed' ELSE 'cancelled' END;
  PERFORM public.release_gear_request_atomic(p_request_id,p_actor_id,outcome,'Deleted by administrator');
  DELETE FROM public.gear_requests WHERE id=p_request_id;
  RETURN FOUND;
END;
$$;
REVOKE ALL ON FUNCTION public.admin_delete_gear_request(uuid,uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.admin_delete_gear_request(uuid,uuid) TO service_role;
