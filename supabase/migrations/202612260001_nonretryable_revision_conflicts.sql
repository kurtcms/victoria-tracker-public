-- PostgREST retries serialization failures (40001). A stale client revision
-- requires fresh input, so use the existing non-retryable validation path.
-- Preserve each deployed signature, ACL, security settings and function body
-- apart from the exact revision check. Abort on unexpected definition drift.
do $migration$
declare
  target regprocedure;
  definition text;
  old_clause text;
begin
  foreach target in array array[
    'public.execute_care_command(uuid,uuid,text,text,timestamptz,public.input_source,jsonb,text,integer,jsonb)'::regprocedure,
    'public.save_child(uuid,text,date,text,boolean,boolean,integer,boolean)'::regprocedure,
    'public.save_child_with_pronoun(uuid,text,date,text,boolean,boolean,integer,boolean,text)'::regprocedure
  ] loop
    definition := pg_get_functiondef(target);
    old_clause := 'changed. Refresh and review it again.'' using errcode=''40001''';
    if position(old_clause in definition) = 0 then
      raise exception 'Unexpected revision check in %', target;
    end if;
    execute replace(definition, old_clause, replace(old_clause, '40001', '22023'));
  end loop;
end
$migration$;
