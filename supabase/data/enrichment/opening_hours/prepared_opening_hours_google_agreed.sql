-- QA-611 follow-up: 11 'review' rows, applied after the Google cross-check.
-- Written and approved 2026-12-02 (user in this session: "Yes, apply the 11").
-- Each row's weekly hours were already complete in the staging file (venue site
-- or MICHELIN, medium certainty), and Google Maps, opened by the stored Place ID,
-- shows the same days and times (google_check_review_rows.csv, agrees).
-- Noor is left out: it closes after 10 December 2026 (QA-619).
-- Same guards as prepared_opening_hours.sql: match on restaurant_code +
-- country_code, never overwrite a restaurant that already has hours,
-- updated_by NULL.
begin;
create temp table _staged (restaurant_code text, country_code text, hours jsonb) on commit drop;
insert into _staged values
  ('rest_0014', 'NL', '[{"weekday":3,"opens":"12:00","closes":"14:30"},{"weekday":3,"opens":"18:30","closes":"21:00"},{"weekday":4,"opens":"12:00","closes":"14:30"},{"weekday":4,"opens":"18:30","closes":"21:00"},{"weekday":5,"opens":"12:00","closes":"14:30"},{"weekday":5,"opens":"18:30","closes":"21:00"},{"weekday":6,"opens":"12:30","closes":"14:30"},{"weekday":6,"opens":"19:00","closes":"21:00"}]'),
  ('rest_0017', 'NL', '[{"weekday":1,"opens":"18:00","closes":"22:00"},{"weekday":4,"opens":"18:00","closes":"22:00"},{"weekday":5,"opens":"18:00","closes":"22:00"},{"weekday":6,"opens":"12:00","closes":"16:00"},{"weekday":6,"opens":"18:00","closes":"22:00"},{"weekday":7,"opens":"12:00","closes":"16:00"},{"weekday":7,"opens":"18:00","closes":"22:00"}]'),
  ('rest_0018', 'NL', '[{"weekday":3,"opens":"18:30","closes":"00:00"},{"weekday":4,"opens":"11:30","closes":"16:30"},{"weekday":4,"opens":"18:30","closes":"00:00"},{"weekday":5,"opens":"11:30","closes":"16:30"},{"weekday":5,"opens":"18:30","closes":"00:00"},{"weekday":6,"opens":"11:30","closes":"16:30"},{"weekday":6,"opens":"18:30","closes":"00:00"}]'),
  ('rest_0023', 'NL', '[{"weekday":2,"opens":"18:00","closes":"22:00"},{"weekday":3,"opens":"18:00","closes":"22:00"},{"weekday":4,"opens":"18:00","closes":"22:00"},{"weekday":5,"opens":"12:00","closes":"14:00"},{"weekday":5,"opens":"18:00","closes":"22:00"},{"weekday":6,"opens":"18:00","closes":"22:00"}]'),
  ('rest_0024', 'NL', '[{"weekday":2,"opens":"18:00","closes":"00:00"},{"weekday":3,"opens":"18:00","closes":"00:00"},{"weekday":4,"opens":"18:00","closes":"00:00"},{"weekday":5,"opens":"18:00","closes":"00:00"},{"weekday":6,"opens":"18:00","closes":"00:00"}]'),
  ('rest_0079', 'NL', '[{"weekday":1,"opens":"12:00","closes":"15:00"},{"weekday":1,"opens":"18:30","closes":"21:00"},{"weekday":4,"opens":"12:00","closes":"15:00"},{"weekday":4,"opens":"18:30","closes":"21:00"},{"weekday":5,"opens":"12:00","closes":"15:00"},{"weekday":5,"opens":"18:30","closes":"21:00"},{"weekday":6,"opens":"18:30","closes":"21:00"},{"weekday":7,"opens":"12:30","closes":"15:00"}]'),
  ('rest_0086', 'NL', '[{"weekday":3,"opens":"18:00","closes":"23:00"},{"weekday":4,"opens":"18:00","closes":"23:00"},{"weekday":5,"opens":"12:00","closes":"14:00"},{"weekday":5,"opens":"18:30","closes":"23:00"},{"weekday":6,"opens":"12:00","closes":"14:00"},{"weekday":6,"opens":"18:30","closes":"23:00"}]'),
  ('rest_0091', 'NL', '[{"weekday":1,"opens":"12:00","closes":"13:30"},{"weekday":1,"opens":"18:30","closes":"20:30"},{"weekday":4,"opens":"18:30","closes":"20:30"},{"weekday":5,"opens":"18:30","closes":"20:30"},{"weekday":6,"opens":"18:30","closes":"20:30"},{"weekday":7,"opens":"12:00","closes":"13:30"},{"weekday":7,"opens":"18:30","closes":"20:30"}]'),
  ('rest_4229', 'NL', '[{"weekday":3,"opens":"17:00","closes":"22:00"},{"weekday":4,"opens":"17:00","closes":"22:00"},{"weekday":5,"opens":"17:00","closes":"22:00"},{"weekday":6,"opens":"17:00","closes":"22:00"}]'),
  ('rest_4258', 'NL', '[{"weekday":1,"opens":"12:00","closes":"16:00"},{"weekday":1,"opens":"16:30","closes":"23:00"},{"weekday":2,"opens":"12:00","closes":"16:00"},{"weekday":2,"opens":"16:30","closes":"23:00"},{"weekday":3,"opens":"12:00","closes":"16:00"},{"weekday":3,"opens":"16:30","closes":"23:00"},{"weekday":4,"opens":"12:00","closes":"16:00"},{"weekday":4,"opens":"16:30","closes":"23:00"},{"weekday":5,"opens":"12:00","closes":"16:00"},{"weekday":5,"opens":"16:30","closes":"23:00"},{"weekday":6,"opens":"12:00","closes":"16:00"},{"weekday":6,"opens":"16:30","closes":"23:00"},{"weekday":7,"opens":"12:00","closes":"16:00"},{"weekday":7,"opens":"16:30","closes":"23:00"}]'),
  ('rest_4287', 'NL', '[{"weekday":1,"opens":"17:30","closes":"23:00"},{"weekday":2,"opens":"17:30","closes":"23:00"},{"weekday":3,"opens":"17:30","closes":"23:00"},{"weekday":4,"opens":"17:30","closes":"23:00"},{"weekday":5,"opens":"10:00","closes":"16:30"},{"weekday":5,"opens":"17:30","closes":"00:00"},{"weekday":6,"opens":"10:00","closes":"16:30"},{"weekday":6,"opens":"17:30","closes":"00:00"},{"weekday":7,"opens":"10:00","closes":"16:30"},{"weekday":7,"opens":"17:30","closes":"23:00"}]');

-- Every staged code must resolve to exactly one restaurant.
do $$ begin
  if (select count(*) from _staged s join public.restaurants r
        on r.restaurant_code = s.restaurant_code and r.country_code = s.country_code)
     <> (select count(*) from _staged) then
    raise exception 'A staged code does not match restaurant_code + country_code';
  end if;
end $$;

insert into public.restaurant_opening_hours (restaurant_id, weekday, slot, opens_at, closes_at)
select r.id, h.weekday,
       row_number() over (partition by r.id, h.weekday order by h.opens::time),
       h.opens::time, h.closes::time
  from _staged s
  join public.restaurants r
    on r.restaurant_code = s.restaurant_code and r.country_code = s.country_code
  cross join lateral jsonb_to_recordset(s.hours) as h(weekday smallint, opens text, closes text)
 where not exists (select 1 from public.restaurant_opening_hours x where x.restaurant_id = r.id);

commit;
