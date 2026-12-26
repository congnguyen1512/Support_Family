import { supabaseAdmin } from '../../config/supabase';
import { safeZonesService } from '../safe-zones/safe-zones.service';
import { UpdateMyLocationInput, UserLocationRecord } from './locations.types';

export class LocationsService {
  private retryBatteryAt = 0;

  async updateMyLocation(uid: string, input: UpdateMyLocationInput) {
    const updatedAt = input.timestamp ?? new Date().toISOString();
    console.log('[locations] updateMyLocation request', {
      uid,
      latitude: input.latitude,
      longitude: input.longitude,
      accuracy: input.accuracy ?? null,
      speed: input.speed ?? null,
      address: input.address ?? null,
      updatedAt,
    });

    const row = {
      uid,
      latitude: input.latitude,
      longitude: input.longitude,
      accuracy: input.accuracy ?? null,
      speed: input.speed ?? null,
      address: input.address ?? null,
      street: input.street ?? null,
      ward: input.ward ?? null,
      district: input.district ?? null,
      city: input.city ?? null,
      country: input.country ?? null,
      place_name: input.place_name ?? null,
      updated_at: updatedAt,
    };
    const upsert = (values: Record<string, unknown>) =>
      supabaseAdmin
        .from('user_locations')
        .upsert(values, { onConflict: 'uid' })
        .select('*')
        .single();

    const sendBattery =
      input.battery_level != null && Date.now() >= this.retryBatteryAt;
    let { data, error } = await upsert(
      sendBattery ? { ...row, battery_level: input.battery_level } : row,
    );
    if (error && sendBattery && error.message.includes('battery_level')) {
      // Cot chua duoc tao: van luu vi tri, 10 phut sau moi thu lai voi pin.
      this.retryBatteryAt = Date.now() + 10 * 60 * 1000;
      console.warn(
        '[locations] Thieu cot battery_level, hay chay BE/sql/add_battery_column.sql',
      );
      ({ data, error } = await upsert(row));
    }

    if (error || !data) {
      throw new Error(error?.message || 'Khong cap nhat duoc vi tri');
    }

    console.log('[locations] user_locations upserted', {
      uid: data.uid,
      latitude: data.latitude,
      longitude: data.longitude,
      updated_at: data.updated_at,
      address: data.address ?? null,
    });

    if (input.save_history !== false) {
      await supabaseAdmin.from('location_history').insert({
        uid,
        latitude: input.latitude,
        longitude: input.longitude,
        accuracy: input.accuracy ?? null,
        speed: input.speed ?? null,
        address: input.address ?? null,
        street: input.street ?? null,
        ward: input.ward ?? null,
        district: input.district ?? null,
        city: input.city ?? null,
        country: input.country ?? null,
        place_name: input.place_name ?? null,
        created_at: updatedAt,
      });
    }

    await safeZonesService.checkLocationForUser(
      uid,
      input.latitude,
      input.longitude,
      input.address ?? input.place_name ?? null,
    );

    return data as UserLocationRecord;
  }

  async getMyLocation(uid: string) {
    const { data, error } = await supabaseAdmin
      .from('user_locations')
      .select('*')
      .eq('uid', uid)
      .maybeSingle();

    if (error) {
      throw new Error(error.message || 'Khong lay duoc vi tri hien tai');
    }

    return (data as UserLocationRecord | null) ?? null;
  }

  async getFamilyLocations(currentUid: string) {
    const { data: relationships, error: relationshipError } = await supabaseAdmin
      .from('relationship')
      .select('uid, relation_id, relation_type, reverse_relation_type, processing')
      .or(`uid.eq.${currentUid},relation_id.eq.${currentUid}`)
      .eq('processing', 'xacnhan');

    if (relationshipError) {
      throw new Error(relationshipError.message || 'Khong lay duoc danh sach gia dinh');
    }

    const familyIds = new Set<string>();
    for (const relationship of relationships ?? []) {
      if (relationship.uid === currentUid) {
        familyIds.add(relationship.relation_id);
      } else if (relationship.relation_id === currentUid) {
        familyIds.add(relationship.uid);
      }
    }

    if (familyIds.size === 0) {
      return [];
    }

    const ids = Array.from(familyIds);

    const { data: users, error: userError } = await supabaseAdmin
      .from('user_info')
      .select('uid, name, email, phone, role, user_type, avata')
      .in('uid', ids);

    if (userError) {
      throw new Error(userError.message || 'Khong lay duoc thong tin thanh vien');
    }

    const { data: locations, error: locationError } = await supabaseAdmin
      .from('user_locations')
      .select('*')
      .in('uid', ids);

    if (locationError) {
      throw new Error(locationError.message || 'Khong lay duoc vi tri thanh vien');
    }

    const locationMap = new Map<string, UserLocationRecord>();
    for (const location of locations ?? []) {
      locationMap.set(location.uid, location as UserLocationRecord);
    }

    return (users ?? []).map((user) => {
      const location = locationMap.get(user.uid);
      return {
        uid: user.uid,
        name: user.name ?? user.email ?? 'Thanh vien',
        role: user.role ?? null,
        user_type: user.user_type ?? null,
        avata: user.avata ?? null,
        phone: user.phone ?? null,
        email: user.email ?? null,
        latitude: location?.latitude ?? null,
        longitude: location?.longitude ?? null,
        accuracy: location?.accuracy ?? null,
        speed: location?.speed ?? null,
        address: location?.address ?? null,
        street: location?.street ?? null,
        ward: location?.ward ?? null,
        district: location?.district ?? null,
        city: location?.city ?? null,
        country: location?.country ?? null,
        place_name: location?.place_name ?? null,
        battery_level: location?.battery_level ?? null,
        updated_at: location?.updated_at ?? null,
      };
    });
  }

  /**
   * Lich su di chuyen cua mot thanh vien trong khoang thoi gian.
   * Chi cho phep xem cua chinh minh hoac thanh vien da xac nhan quan he.
   */
  async getLocationHistory(
    requesterUid: string,
    memberUid: string,
    from?: string,
    to?: string,
    limit = 1000,
  ) {
    const targetUid = memberUid.trim();
    if (targetUid !== requesterUid) {
      const { data: rel, error: relError } = await supabaseAdmin
        .from('relationship')
        .select('id')
        .or(
          `and(uid.eq.${requesterUid},relation_id.eq.${targetUid}),and(uid.eq.${targetUid},relation_id.eq.${requesterUid})`,
        )
        .eq('processing', 'xacnhan')
        .limit(1);

      if (relError) {
        throw new Error(relError.message || 'Khong kiem tra duoc quan he');
      }
      if (!rel || rel.length === 0) {
        throw new Error('Ban chua co quyen xem lich su cua thanh vien nay');
      }
    }

    const now = new Date();
    const fromIso = from && !Number.isNaN(Date.parse(from))
      ? new Date(from).toISOString()
      : new Date(now.getTime() - 24 * 60 * 60 * 1000).toISOString();
    const toIso = to && !Number.isNaN(Date.parse(to))
      ? new Date(to).toISOString()
      : now.toISOString();

    const { data, error } = await supabaseAdmin
      .from('location_history')
      .select('id, uid, latitude, longitude, accuracy, speed, address, place_name, created_at')
      .eq('uid', targetUid)
      .gte('created_at', fromIso)
      .lte('created_at', toIso)
      .order('created_at', { ascending: true })
      .limit(Math.min(Math.max(limit, 1), 5000));

    if (error) {
      throw new Error(error.message || 'Khong lay duoc lich su di chuyen');
    }

    return data ?? [];
  }
}
