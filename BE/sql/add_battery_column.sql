-- Luu phan tram pin gui kem vi tri, de app hien pin that cua thanh vien.
alter table public.user_locations
add column if not exists battery_level smallint
check (battery_level between 0 and 100);

-- Bao cho Supabase API nhan cot moi ngay.
notify pgrst, 'reload schema';
