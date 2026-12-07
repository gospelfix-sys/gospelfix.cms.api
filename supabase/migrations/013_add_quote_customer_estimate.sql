-- 견적 신청에 고객이 직접 입력하는 예상견적 컬럼을 추가한다(원 단위).
-- estimated_total(NOT NULL, 위저드 자동계산값)과 별개이며 건드리지 않는다.
-- null = 고객이 입력하지 않음. 음수는 CHECK로 막는다.
-- RLS는 기존 정책(insert 공개, select admin)이 컬럼에 그대로 적용되므로 변경하지 않는다.
--
-- content_api_configs(quotes)의 select_columns는 개별 컬럼 화이트리스트라 같은 작업 단위로
-- customer_estimate를 estimated_total 바로 뒤에 추가한다(이미 포함돼 있으면 건너뜀).
--
-- 멱등: 여러 번 실행해도 안전하다.
--
-- ROLLBACK (필요 시):
--   update public.content_api_configs
--      set select_columns = replace(select_columns, 'estimated_total,customer_estimate,', 'estimated_total,'),
--          updated_at = now()
--    where resource_slug = 'quotes';
--   alter table public.gospelfix_quote_submissions drop constraint if exists gospelfix_quote_submissions_customer_estimate_check;
--   alter table public.gospelfix_quote_submissions drop column if exists customer_estimate;

begin;

alter table public.gospelfix_quote_submissions
  add column if not exists customer_estimate integer;

do $$
begin
  if not exists (
    select 1 from pg_constraint
    where conname = 'gospelfix_quote_submissions_customer_estimate_check'
  ) then
    alter table public.gospelfix_quote_submissions
      add constraint gospelfix_quote_submissions_customer_estimate_check
      check (customer_estimate is null or customer_estimate >= 0);
  end if;
end $$;

comment on column public.gospelfix_quote_submissions.customer_estimate is
  '고객이 직접 입력한 예상견적(원). null=미입력. estimated_total(위저드 자동계산값)과 별개';

update public.content_api_configs
   set select_columns = replace(select_columns, 'estimated_total,', 'estimated_total,customer_estimate,'),
       updated_at = now()
 where resource_slug = 'quotes'
   and select_columns not like '%customer_estimate%'
   and select_columns like '%estimated_total,%';

commit;
