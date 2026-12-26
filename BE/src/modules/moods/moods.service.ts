import { supabaseAdmin } from '../../config/supabase';
import { addDays, vietnamDate } from '../../utils/vietnam-time';

export class ForbiddenError extends Error {}

type MoodRow = {
  member_uid: string;
  mood_date: string;
  mood: number;
  note: string | null;
  updated_at: string;
};

export class MoodsService {
  /** Nguoi than da lien ket; chi nguoi cham soc moi xem duoc cam xuc cua ho. */
  private async linkedMembers(caregiverUid: string) {
    const [me, links] = await Promise.all([
      supabaseAdmin
        .from('user_info')
        .select('role')
        .eq('uid', caregiverUid)
        .maybeSingle(),
      supabaseAdmin
        .from('relationship')
        .select(
          'relation_id, relation_user:user_info!relationship_relation_id_fkey(uid, name, avata)',
        )
        .eq('uid', caregiverUid)
        .eq('processing', 'xacnhan'),
    ]);
    if (me.error) throw me.error;
    if (links.error) throw links.error;
    if (me.data?.role !== 'nguoichamsoc') return [];
    return (links.data ?? [])
      .map((item: any) => item.relation_user)
      .filter(Boolean) as { uid: string; name: string; avata: string | null }[];
  }

  async saveToday(uid: string, mood: number, note?: string | null) {
    const { data, error } = await supabaseAdmin
      .from('mood_entries')
      .upsert(
        {
          member_uid: uid,
          mood_date: vietnamDate(),
          mood,
          note: note?.trim() || null,
          updated_at: new Date().toISOString(),
        },
        { onConflict: 'member_uid,mood_date' },
      )
      .select('*')
      .single();
    if (error) throw error;
    return data as MoodRow;
  }

  async history(requesterUid: string, memberUid: string, days: number) {
    if (requesterUid !== memberUid) {
      const members = await this.linkedMembers(requesterUid);
      if (!members.some((member) => member.uid === memberUid)) {
        throw new ForbiddenError('Bạn không có quyền xem cảm xúc của người này');
      }
    }
    const { data, error } = await supabaseAdmin
      .from('mood_entries')
      .select('*')
      .eq('member_uid', memberUid)
      .gte('mood_date', addDays(vietnamDate(), 1 - days))
      .order('mood_date');
    if (error) throw error;
    return data as MoodRow[];
  }

  /** Moi nguoi than kem lan ghi gan nhat (null neu chua ghi lan nao). */
  async family(requesterUid: string) {
    const members = await this.linkedMembers(requesterUid);
    if (members.length === 0) return [];
    const { data, error } = await supabaseAdmin
      .from('mood_entries')
      .select('*')
      .in(
        'member_uid',
        members.map((member) => member.uid),
      )
      .gte('mood_date', addDays(vietnamDate(), -29))
      .order('mood_date', { ascending: false });
    if (error) throw error;
    const rows = data as MoodRow[];
    return members.map((member) => ({
      ...member,
      latest: rows.find((row) => row.member_uid === member.uid) ?? null,
    }));
  }
}
