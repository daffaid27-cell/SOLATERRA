-- ============================================================================
-- SOLATERRA Hotfix Migration: Explicit Table & Sequence Grants for `authenticated`
-- File: supabase/migrations/20261208_grant_authenticated_tables.sql
--
-- Tujuan:
--   Memastikan role `authenticated` memiliki hak SELECT, INSERT, UPDATE, DELETE
--   pada seluruh tabel cloud SOLATERRA sehingga RLS policy (`auth.uid() = user_id`)
--   dapat berjalan tanpa error HTTP 403 (`permission denied for table ...`).
-- ============================================================================

grant usage on schema public to anon, authenticated;

grant select, insert, update, delete on table
  public.user_profiles,
  public.solagrow_plants,
  public.solaharvest_records,
  public.solaseed_records,
  public.solasoil_records,
  public.solacare_records,
  public.solaspace_plans,
  public.solaclimate_history,
  public.solaly_messages,
  public.solafarm_states,
  public.user_module_kv
to authenticated;

grant usage, select on all sequences in schema public to authenticated;
