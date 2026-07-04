-- ============================================================
-- مقيم — سكيما قاعدة البيانات الكاملة (Supabase / PostgreSQL)
-- نفّذها من: Supabase Dashboard → SQL Editor → New query → Run
-- ============================================================

create extension if not exists "uuid-ossp";

-- ---------- المستخدمون (يمتد على auth.users الخاص بسوبابيس) ----------
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text,
  phone text unique,
  role text check (role in ('guest','property_owner','staff')) default 'guest',
  rating numeric(3,2) default 5.0,
  total_stays int default 0,
  created_at timestamptz default now()
);

-- ---------- المنشآت ----------
create table if not exists public.properties (
  id uuid primary key default uuid_generate_v4(),
  owner_id uuid references public.profiles(id),
  name text not null,
  type text check (type in ('hotel','apartment','monthly','resort','chalet','other')),
  city text,
  neighborhood text,
  latitude numeric(10,8),
  longitude numeric(11,8),
  rating numeric(3,2) default 0,
  total_reviews int default 0,
  phone text,
  created_at timestamptz default now()
);

-- ---------- الغرف ----------
create table if not exists public.rooms (
  id uuid primary key default uuid_generate_v4(),
  property_id uuid references public.properties(id) on delete cascade,
  room_number text,
  type text,
  capacity int default 2,
  price_per_night numeric(10,2) not null,
  status text check (status in ('available','occupied','cleaning','maintenance')) default 'available',
  features jsonb default '[]',
  created_at timestamptz default now()
);

-- ---------- الحجوزات ----------
create table if not exists public.bookings (
  id uuid primary key default uuid_generate_v4(),
  guest_id uuid references public.profiles(id),
  property_id uuid references public.properties(id),
  room_id uuid references public.rooms(id),
  check_in_date date not null,
  check_out_date date not null,
  number_of_guests int default 1,
  special_requests text,
  total_price numeric(10,2),
  vat_amount numeric(10,2),
  status text check (status in ('pending','confirmed','checked_in','checked_out','cancelled')) default 'pending',
  qr_code text unique default substr(md5(random()::text), 1, 10),
  created_at timestamptz default now()
);

-- ---------- الفواتير ----------
create table if not exists public.invoices (
  id uuid primary key default uuid_generate_v4(),
  booking_id uuid references public.bookings(id),
  subtotal numeric(10,2),
  vat numeric(10,2),
  total numeric(10,2),
  status text check (status in ('pending','paid','overdue')) default 'pending',
  paid_at timestamptz,
  created_at timestamptz default now()
);

-- ---------- التقييمات (ثنائية الاتجاه) ----------
create table if not exists public.reviews (
  id uuid primary key default uuid_generate_v4(),
  booking_id uuid references public.bookings(id),
  reviewer_type text check (reviewer_type in ('guest','property')),
  rating int check (rating between 1 and 5),
  comment text,
  reply text,
  flagged boolean default false,
  created_at timestamptz default now()
);

-- ---------- المهام (كانبان) ----------
create table if not exists public.tasks (
  id uuid primary key default uuid_generate_v4(),
  property_id uuid references public.properties(id),
  booking_id uuid references public.bookings(id),
  title text not null,
  type text check (type in ('food','cleaning','maintenance','other')),
  status text check (status in ('new','in_progress','completed')) default 'new',
  assigned_to text,
  due_at timestamptz,
  created_at timestamptz default now()
);

-- ---------- الرسائل (المحادثة المباشرة) ----------
create table if not exists public.messages (
  id uuid primary key default uuid_generate_v4(),
  booking_id uuid references public.bookings(id),
  sender_type text check (sender_type in ('guest','property')),
  content text not null,
  created_at timestamptz default now()
);

-- ============================================================
-- تفعيل أمان مستوى الصف (RLS) على كل الجداول
-- ============================================================
alter table public.profiles enable row level security;
alter table public.properties enable row level security;
alter table public.rooms enable row level security;
alter table public.bookings enable row level security;
alter table public.invoices enable row level security;
alter table public.reviews enable row level security;
alter table public.tasks enable row level security;
alter table public.messages enable row level security;

-- قراءة عامة للمنشآت والغرف (يحتاجها أي زائر قبل تسجيل الدخول)
create policy "properties are publicly readable" on public.properties for select using (true);
create policy "rooms are publicly readable" on public.rooms for select using (true);
create policy "reviews are publicly readable" on public.reviews for select using (true);

-- الملف الشخصي: كل مستخدم يشوف ويعدّل ملفه فقط
create policy "users manage own profile" on public.profiles
  for all using (auth.uid() = id) with check (auth.uid() = id);

-- الحجوزات: الضيف يشوف حجوزاته فقط، ومالك المنشأة يشوف حجوزات منشأته
create policy "guests see own bookings" on public.bookings
  for select using (auth.uid() = guest_id);
create policy "guests create own bookings" on public.bookings
  for insert with check (auth.uid() = guest_id);
create policy "property owners see their bookings" on public.bookings
  for select using (
    exists (select 1 from public.properties p where p.id = property_id and p.owner_id = auth.uid())
  );

-- الرسائل والمهام: مرتبطة بالحجز - يشوفها طرفا الحجز فقط
create policy "booking parties see messages" on public.messages
  for select using (
    exists (
      select 1 from public.bookings b
      join public.properties p on p.id = b.property_id
      where b.id = booking_id and (b.guest_id = auth.uid() or p.owner_id = auth.uid())
    )
  );
create policy "booking parties send messages" on public.messages
  for insert with check (
    exists (
      select 1 from public.bookings b
      join public.properties p on p.id = b.property_id
      where b.id = booking_id and (b.guest_id = auth.uid() or p.owner_id = auth.uid())
    )
  );

-- ============================================================
-- بيانات تجريبية (Seed) — يمكن حذفها لاحقاً
-- ============================================================
insert into public.properties (id, name, type, city, neighborhood, latitude, longitude, rating, total_reviews)
values
  ('11111111-1111-1111-1111-111111111111','فندق النخيل الملكي','hotel','الرياض','العليا',24.7136,46.6753,4.8,312)
on conflict (id) do nothing;

insert into public.rooms (property_id, room_number, type, price_per_night, status)
values
  ('11111111-1111-1111-1111-111111111111','101','مفردة',450,'available'),
  ('11111111-1111-1111-1111-111111111111','102','ديلوكس',750,'occupied'),
  ('11111111-1111-1111-1111-111111111111','201','جناح',1200,'available')
on conflict do nothing;
