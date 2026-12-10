-- Demo data for the store reviewer account (+998 99 000 00 00, test OTP 123456).
-- Run in the Supabase SQL Editor. Safe to run again: it first removes the
-- previous demo data of this account, then recreates it.
--
-- Creates: 3 demo workers (sign-in accounts that can't log in: no OTP is ever
-- sent to their numbers), 3 projects with income, expenses, advances and
-- salaries, materials, tasks, custom categories and notifications.
-- Also gives the reviewer account admin access.

do $$
declare
  me uuid;
  w1 uuid := gen_random_uuid();  -- Akmal, usta
  w2 uuid := gen_random_uuid();  -- Bobur, elektrik
  w3 uuid := gen_random_uuid();  -- Jasur, santexnik
  p1 uuid := gen_random_uuid();
  p2 uuid := gen_random_uuid();
  p3 uuid := gen_random_uuid();
  rate numeric := 12800;
begin
  select id into me from public.profiles
   where phone in ('998990000000', '+998990000000') limit 1;
  if me is null then
    raise exception 'Reviewer account not found. Sign in once with +998 99 000 00 00 first.';
  end if;

  ---------------------------------------------------------------- clean up
  delete from public.transactions where ob_id in (select id from public.obyektlar where owner_id = me);
  delete from public.materials    where ob_id in (select id from public.obyektlar where owner_id = me);
  delete from public.tasks        where ob_id in (select id from public.obyektlar where owner_id = me);
  delete from public.ob_members   where ob_id in (select id from public.obyektlar where owner_id = me);
  delete from public.obyektlar    where owner_id = me;
  delete from public.my_workers   where owner_id = me;
  delete from public.categories   where user_id = me;
  delete from public.notifications where user_id = me;
  delete from auth.users where phone in ('998990000001', '998990000002', '998990000003');

  ---------------------------------------------------------------- reviewer profile
  update public.profiles
     set full_name = 'Demo Prorab', kasb = 'Prorab', staj = 8, is_admin = true
   where id = me;

  ---------------------------------------------------------------- demo workers
  insert into auth.users (
    instance_id, id, aud, role, phone, phone_confirmed_at,
    raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
    confirmation_token, recovery_token, email_change_token_new, email_change,
    email_change_token_current, phone_change, phone_change_token, reauthentication_token
  )
  select '00000000-0000-0000-0000-000000000000', v.id, 'authenticated', 'authenticated',
         v.phone, now(), '{"provider":"phone","providers":["phone"]}', '{}', now(), now(),
         '', '', '', '', '', '', '', ''
    from (values (w1, '998990000001'), (w2, '998990000002'), (w3, '998990000003')) v(id, phone);

  -- Profiles are created by the on_auth_user_created trigger; make sure they exist.
  insert into public.profiles (id, phone)
  values (w1, '998990000001'), (w2, '998990000002'), (w3, '998990000003')
  on conflict (id) do nothing;

  update public.profiles set full_name = 'Akmal Karimov',   kasb = 'Usta',      staj = 12 where id = w1;
  update public.profiles set full_name = 'Bobur Rahimov',   kasb = 'Elektrik',  staj = 6  where id = w2;
  update public.profiles set full_name = 'Jasur Toshmatov', kasb = 'Santexnik', staj = 9  where id = w3;

  insert into public.my_workers (owner_id, worker_id, kasb) values
    (me, w1, 'Usta'), (me, w2, 'Elektrik'), (me, w3, 'Santexnik');

  ---------------------------------------------------------------- projects
  insert into public.obyektlar
    (id, owner_id, user_id, nomi, boshlanish, muddat, status, manzil, mijoz, bosqich, kirim, chiqim)
  values
    (p1, me, me, 'Chilonzor kvartira ta''miri', current_date - 40, 90, 'active',
     'Toshkent, Chilonzor 9-kvartal, 14-uy', 'Dilshod Aliyev', 'Pardozlash ishlari', 0, 0),
    (p2, me, me, 'Yunusobod hovli uyi', current_date - 100, 180, 'active',
     'Toshkent, Yunusobod 4-mavze', 'Nodira Saidova', 'Karkas', 0, 0),
    (p3, me, me, 'Mirobod ofis ta''miri', current_date - 150, 60, 'done',
     'Toshkent, Mirobod ko''chasi 21', 'Orient Trade MChJ', 'Topshirildi', 0, 0);

  insert into public.ob_members (ob_id, user_id, role, balance, ishaqi, olingan, kirim, chiqim, kasb, boshlanish)
  values
    (p1, me, 'owner',  0, 0, 0, 0, 0, null, null),
    (p2, me, 'owner',  0, 0, 0, 0, 0, null, null),
    (p3, me, 'owner',  0, 0, 0, 0, 0, null, null),
    (p1, w1, 'member', 0, 0, 0, 0, 0, 'Usta',      current_date - 38),
    (p1, w2, 'member', 0, 0, 0, 0, 0, 'Elektrik',  current_date - 30),
    (p2, w1, 'member', 0, 0, 0, 0, 0, 'Usta',      current_date - 95),
    (p2, w3, 'member', 0, 0, 0, 0, 0, 'Santexnik', current_date - 60),
    (p3, w2, 'member', 0, 0, 0, 0, 0, 'Elektrik',  current_date - 145);

  ---------------------------------------------------------------- transactions
  insert into public.transactions
    (ob_id, from_user, to_user, summa, tur, kategoriya, izoh, tx_date,
     currency, exchange_rate, summa_usd, summa_uzs, created_by, files)
  select v.ob, v.fu, v.tu, v.s, v.t, v.k, v.i, now() - make_interval(days => v.d),
         'UZS', rate, round(v.s / rate, 2), v.s, me, '[]'::jsonb
    from (values
      -- Chilonzor
      (p1, null::uuid, me, 60000000::numeric, 'income',  'Mijoz',       'Birinchi to''lov',           39),
      (p1, null,       me, 40000000,          'income',  'Mijoz',       'Ikkinchi to''lov',           12),
      (p1, me,         null, 18500000,        'spend',   'Materiallar', 'Kafel va laminat',           35),
      (p1, me,         null, 7200000,         'spend',   'Materiallar', 'Gipsokarton va profil',      28),
      (p1, me,         null, 850000,          'spend',   'Transport',   'Materiallarni tashish',      27),
      (p1, me,         w1, 12000000,          'ishhaqi', 'usta',        'Ish haqi',                   20),
      (p1, me,         w1, 3000000,           'send',    'usta',        'Avans',                      18),
      (p1, me,         w2, 6000000,           'ishhaqi', 'usta',        'Ish haqi',                   15),
      (p1, me,         w2, 2500000,           'send',    'usta',        'Avans',                      10),
      -- Yunusobod
      (p2, null,       me, 150000000,         'income',  'Mijoz',       'Oldindan to''lov',           98),
      (p2, null,       me, 50000000,          'income',  'Investitsiya','Qo''shimcha mablag''',       30),
      (p2, me,         null, 45000000,        'spend',   'Materiallar', 'G''isht, 12 000 dona',       90),
      (p2, me,         null, 28000000,        'spend',   'Materiallar', 'Sement va armatura',         75),
      (p2, me,         null, 2400000,         'spend',   'Transport',   'Kran va yuk mashinasi',      74),
      (p2, me,         w1, 20000000,          'ishhaqi', 'usta',        'Ish haqi',                   45),
      (p2, me,         w1, 15000000,          'send',    'usta',        'Avans',                      40),
      (p2, me,         w3, 9000000,           'ishhaqi', 'usta',        'Ish haqi',                   25),
      (p2, me,         w3, 4000000,           'send',    'usta',        'Avans',                       5),
      -- Mirobod (finished)
      (p3, null,       me, 35000000,          'income',  'Mijoz',       'Birinchi to''lov',          148),
      (p3, null,       me, 10000000,          'income',  'Mijoz',       'Yakuniy to''lov',            92),
      (p3, me,         null, 14000000,        'spend',   'Materiallar', 'Bo''yoq, shpaklyovka, kabel',140),
      (p3, me,         null, 600000,          'spend',   'Transport',   'Yetkazib berish',           139),
      (p3, me,         w2, 8000000,           'ishhaqi', 'usta',        'Ish haqi',                  100),
      (p3, me,         w2, 8000000,           'send',    'usta',        'To''liq hisob-kitob',        93)
    ) v(ob, fu, tu, s, t, k, i, d);

  ---------------------------------------------------------------- totals (same rules as the app)
  -- Project and owner: kirim = income, chiqim = spend + send (advances).
  update public.obyektlar o set
    kirim  = coalesce((select sum(summa_uzs) from public.transactions where ob_id = o.id and tur = 'income'), 0),
    chiqim = coalesce((select sum(summa_uzs) from public.transactions where ob_id = o.id and tur in ('spend', 'send')), 0)
  where o.owner_id = me;

  update public.ob_members m set kirim = o.kirim, chiqim = o.chiqim
    from public.obyektlar o
   where m.ob_id = o.id and o.owner_id = me and m.role = 'owner';

  -- Workers: ishaqi = salary earned, olingan = money received.
  update public.ob_members m set
    ishaqi  = coalesce((select sum(summa_uzs) from public.transactions t
                         where t.ob_id = m.ob_id and t.to_user = m.user_id and t.tur = 'ishhaqi'), 0),
    olingan = coalesce((select sum(summa_uzs) from public.transactions t
                         where t.ob_id = m.ob_id and t.to_user = m.user_id and t.tur in ('send', 'spend')), 0)
   where m.ob_id in (p1, p2, p3) and m.role <> 'owner';

  ---------------------------------------------------------------- custom expense categories
  insert into public.categories (user_id, name) values
    (me, 'proj:' || p1 || ':exp:Materiallar'), (me, 'proj:' || p1 || ':exp:Transport'),
    (me, 'proj:' || p2 || ':exp:Materiallar'), (me, 'proj:' || p2 || ':exp:Transport'),
    (me, 'proj:' || p3 || ':exp:Materiallar'), (me, 'proj:' || p3 || ':exp:Transport');

  ---------------------------------------------------------------- materials
  insert into public.materials (ob_id, nomi, miqdor, birlik, narx, holat) values
    (p1, 'Kafel 60x60',      48,  'm²',    185000, 'yetkazildi'),
    (p1, 'Laminat 33-sinf',  62,  'm²',    140000, 'yetkazildi'),
    (p1, 'Gipsokarton',      40,  'dona',   65000, 'buyurtma'),
    (p1, 'Bo''yoq (oq)',     12,  'chelak',210000, 'kerak'),
    (p2, 'G''isht',       12000,  'dona',    3750, 'yetkazildi'),
    (p2, 'Sement M400',     180,  'qop',    68000, 'yetkazildi'),
    (p2, 'Armatura 12mm',   2.5,  'tonna',9800000, 'buyurtma'),
    (p2, 'Tom yopish profnastil', 220, 'm²', 95000, 'kerak'),
    (p3, 'Kabel 3x2.5',     300,  'metr',   12000, 'yetkazildi'),
    (p3, 'Shpaklyovka',      25,  'qop',    85000, 'yetkazildi');

  ---------------------------------------------------------------- tasks
  insert into public.tasks (ob_id, nomi, holat, muddat, assignee, created_by) values
    (p1, 'Hammom kafelini terish',      'done',     current_date - 10, w1, me),
    (p1, 'Elektr simlarini almashtirish','done',    current_date - 8,  w2, me),
    (p1, 'Shiftga gipsokarton',         'progress', current_date + 5,  w1, me),
    (p1, 'Devorlarni bo''yash',         'todo',     current_date + 14, w1, me),
    (p1, 'Rozetka va chiroqlar',        'todo',     current_date + 18, w2, me),
    (p2, 'Poydevor quyish',             'done',     current_date - 80, w1, me),
    (p2, 'Devor terish',                'progress', current_date + 10, w1, me),
    (p2, 'Suv quvurlarini o''tkazish',  'progress', current_date + 12, w3, me),
    (p2, 'Tom yopish',                  'todo',     current_date + 40, null, me),
    (p3, 'Ofisni topshirish',           'done',     current_date - 90, null, me);

  ---------------------------------------------------------------- notifications
  insert into public.notifications (user_id, title, body, read, created_at) values
    (me, 'Kirim',  '+ 40 000 000 so''m (Chilonzor kvartira ta''miri)', false, now() - interval '12 days'),
    (me, 'Loyiha', 'Jasur Toshmatov ''Yunusobod hovli uyi'' loyihasiga qo''shildi', true, now() - interval '60 days'),
    (me, 'Risq',   'Risq ilovasiga xush kelibsiz!', true, now() - interval '150 days');
end $$;
