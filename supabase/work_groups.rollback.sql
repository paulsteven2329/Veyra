-- Disable group access without losing group history. Rerun work_groups.sql to resume.
revoke execute on function public.work_group(text,uuid,uuid,text,text,uuid,bigint) from authenticated;
notify pgrst,'reload schema';
