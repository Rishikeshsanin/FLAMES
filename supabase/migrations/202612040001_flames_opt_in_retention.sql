-- Scope: only FLAMES; legacy consent (2026-10-25) keeps the original 30/90-day expiries.
select hub.assert_app_scope('flames','flames');

-- New explicitly consented plays: results are retained until deletion;
-- names are NEVER stored unless separately opted in, and then until deletion.
-- Historical rows and other app schemas are intentionally unchanged.
CREATE OR REPLACE FUNCTION flames.ingest_attempt(p_session_id uuid, p_attempt_id uuid, p_parent_attempt_id uuid, p_client_occurred_at timestamp with time zone, p_consent_version text, p_names_consent boolean, p_deletion_token_hash text, p_name_one text, p_name_two text, p_result_letter text, p_remaining_count integer, p_is_alternative boolean, p_previous_result_letter text, p_algorithm_version text, p_variations jsonb DEFAULT '[]'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'flames'
AS $function$
declare v_bucket timestamptz := date_trunc('hour', now()); v_count integer; v_inserted boolean := false;
begin
  perform flames.enforce_retention();
  if p_consent_version not in ('2026-10-25','2026-12-04') or p_deletion_token_hash !~ '^[0-9a-f]{64}$' then
    raise exception 'invalid consent proof';
  end if;
  if p_result_letter is not null and p_result_letter not in ('F','L','A','M','E','S') then raise exception 'invalid result'; end if;
  if p_remaining_count < 0 or p_remaining_count > 320 then raise exception 'invalid count'; end if;
  if p_names_consent and (coalesce(char_length(trim(p_name_one)),0) < 1 or coalesce(char_length(trim(p_name_two)),0) < 1
    or char_length(p_name_one) > 120 or char_length(p_name_two) > 120) then raise exception 'invalid names'; end if;

  insert into flames.rate_limits(session_id,bucket_start) values(p_session_id,v_bucket)
  on conflict(session_id,bucket_start) do update set request_count=flames.rate_limits.request_count+1
  returning request_count into v_count;
  if v_count > 40 then raise exception 'rate limit exceeded'; end if;

  insert into flames.sessions(session_id,consent_version,analytics_consent,names_consent,deletion_token_hash,names_expires_at,records_expires_at)
  values(p_session_id,p_consent_version,true,p_names_consent,p_deletion_token_hash,
    case when p_names_consent then
      case when p_consent_version='2026-12-04' then 'infinity'::timestamptz else now()+interval '30 days' end
    end,
    case when p_consent_version='2026-12-04' then 'infinity'::timestamptz else now()+interval '90 days' end)
  on conflict(session_id) do update set
    updated_at=now(),
    names_consent=flames.sessions.names_consent or excluded.names_consent,
    names_expires_at=case when flames.sessions.consent_version='2026-12-04' and excluded.names_expires_at='infinity'::timestamptz
      then 'infinity'::timestamptz else flames.sessions.names_expires_at end,
    records_expires_at=case when flames.sessions.consent_version='2026-12-04' and excluded.consent_version='2026-12-04'
      then 'infinity'::timestamptz else flames.sessions.records_expires_at end
    where flames.sessions.deletion_token_hash=excluded.deletion_token_hash;
  if not found then raise exception 'session token mismatch'; end if;

  insert into flames.attempts(attempt_id,session_id,parent_attempt_id,client_occurred_at,name_one,name_two,
    result_letter,remaining_count,is_alternative,previous_result_letter,algorithm_version)
  values(p_attempt_id,p_session_id,p_parent_attempt_id,p_client_occurred_at,
    case when p_names_consent then trim(p_name_one) end,case when p_names_consent then trim(p_name_two) end,
    p_result_letter,p_remaining_count,p_is_alternative,p_previous_result_letter,p_algorithm_version)
  on conflict(attempt_id) do nothing;
  get diagnostics v_count = row_count; v_inserted := v_count = 1;

  if p_names_consent and jsonb_typeof(p_variations)='array' then
    insert into flames.name_variations(attempt_id,person_side,variation_type,name_value)
    select p_attempt_id, (x->>'person_side')::smallint, x->>'variation_type', left(trim(x->>'name_value'),120)
    from jsonb_array_elements(p_variations) x
    where (x->>'person_side') in ('1','2') and (x->>'variation_type') in ('full-name','first-name','first-last','nickname')
      and coalesce(char_length(trim(x->>'name_value')),0) between 1 and 120
    on conflict do nothing;
  end if;
  return jsonb_build_object('attempt_id',p_attempt_id,'stored',true,'duplicate',not v_inserted);
end $function$;

-- Existing token-verified deletion is available only to the FLAMES submitter role.
grant execute on function flames.delete_session_data(uuid,text) to flames_public_submitter;

insert into hub.schema_versions(app_id,migration_key,notes)
select id,'202612040001_flames_opt_in_retention',
  'Consented indefinite result storage, separately opted-in name retention, proof-verified erasure'
from hub.apps where slug='flames'
on conflict do nothing;
