import { supabaseAdmin } from '../../config/supabase';
import { addDays, vietnamDate, vietnamTime, weekdayOf } from '../../utils/vietnam-time';
import { CreateHealthLogInput, UpdateHealthLogInput } from './health-tracking.validation';
import { HealthActivityLogRecord, HealthReportSummary } from './health-tracking.types';

// Truoc ngay nay nut "Da hoan thanh" khong luu gi, nen khong the coi la bo lo.
const trackingSince = new Date('2026-12-27T00:00:00+07:00');
const lateAfterMs = 30 * 60 * 1000;
const missedAfterMs = 2 * 60 * 60 * 1000;

function occursOn(
  reminder: { schedule_type: string; schedule_date?: string | null; weekdays?: number[] },
  date: string,
): boolean {
  switch (reminder.schedule_type) {
    case 'once':
      return reminder.schedule_date?.slice(0, 10) === date;
    case 'weekly':
    case 'custom':
      return (reminder.weekdays ?? []).some((day) => (day || 7) === weekdayOf(date));
    default:
      return true;
  }
}

function categoryOf(category?: string): HealthActivityLogRecord['category'] {
  if (category === 'medicine') return 'medicine';
  return category === 'health' ? 'vitals' : 'other';
}

export class HealthTrackingService {
  private async ensureLinkedMember(
    requesterUid: string,
    memberUid: string,
  ): Promise<void> {
    if (requesterUid === memberUid) {
      return;
    }

    const { data, error } = await supabaseAdmin
      .from('relationship')
      .select('id')
      .or(
        `and(uid.eq.${requesterUid},relation_id.eq.${memberUid}),and(uid.eq.${memberUid},relation_id.eq.${requesterUid})`,
      )
      .eq('processing', 'xacnhan')
      .limit(1);

    if (error) {
      throw error;
    }

    if (!data || data.length === 0) {
      throw new Error('Bạn chưa có quyền kết nối với thành viên này');
    }
  }

  async getReport(
    requesterUid: string,
    memberUid?: string,
    period: 'today' | 'week' | 'month' = 'month',
  ): Promise<HealthReportSummary> {
    const targetMemberUid = memberUid?.trim() || requesterUid;
    await this.ensureLinkedMember(requesterUid, targetMemberUid);

    // Fetch member user info
    const { data: userData, error: userError } = await supabaseAdmin
      .from('user_info')
      .select('uid, name')
      .eq('uid', targetMemberUid)
      .maybeSingle();

    if (userError || !userData) {
      throw new Error('Không tìm thấy thông tin thành viên');
    }

    const days = period === 'today' ? 1 : period === 'week' ? 7 : 30;
    const today = vietnamDate();
    const from = addDays(today, 1 - days);
    const entries = await this.entries(targetMemberUid, addDays(from, -days), today);
    const start = vietnamTime(from, '00:00').getTime();
    const isCurrent = (log: HealthActivityLogRecord) =>
      new Date(log.scheduled_at).getTime() >= start;
    const current = entries.filter(isCurrent);
    const rates = this.rates(current);
    const previous = this.rates(entries.filter((log) => !isCurrent(log)));
    const change = (key: 'onTime' | 'late' | 'missed') =>
      previous.total === 0 || rates.total === 0 ? null : rates[key] - previous[key];

    return {
      member: {
        uid: userData.uid,
        name: userData.name,
      },
      period,
      total_reminders: rates.total,
      completion_rate: rates.total === 0 ? 0 : 100 - rates.missed,
      on_time_rate: rates.onTime,
      late_rate: rates.late,
      missed_rate: rates.missed,
      on_time_change: change('onTime'),
      late_change: change('late'),
      missed_change: change('missed'),
      recent_logs: current.slice(0, 10),
    };
  }

  /** Moi lan nhac trong mot thang, ke ca lan bi bo lo. */
  async getMonth(
    requesterUid: string,
    memberUid: string | undefined,
    year: number,
    month: number,
  ): Promise<HealthActivityLogRecord[]> {
    const targetMemberUid = memberUid?.trim() || requesterUid;
    await this.ensureLinkedMember(requesterUid, targetMemberUid);
    const from = `${year}-${String(month).padStart(2, '0')}-01`;
    const lastDay = new Date(Date.UTC(year, month, 0)).toISOString().slice(0, 10);
    return this.entries(targetMemberUid, from, lastDay);
  }

  private rates(entries: HealthActivityLogRecord[]) {
    const count = (status: string) =>
      entries.filter((log) => log.status === status).length;
    const total = count('completed') + count('late') + count('missed');
    if (total === 0) return { total, onTime: 0, late: 0, missed: 0 };
    const late = Math.round((count('late') / total) * 100);
    const missed = Math.round((count('missed') / total) * 100);
    return { total, onTime: Math.max(0, 100 - late - missed), late, missed };
  }

  /**
   * Nhat ky da luu, cong voi cac lan nhac da qua gio ma khong ai bam hoan thanh.
   * Lan bo lo duoc suy ra tu lich nhac nen co id = 0. Sua hoac tat mot lich nhac
   * thi cac lan truoc luc sua khong con duoc suy ra nua.
   */
  private async entries(
    memberUid: string,
    fromDate: string,
    toDate: string,
  ): Promise<HealthActivityLogRecord[]> {
    const [logs, reminders, kidReminders] = await Promise.all([
      supabaseAdmin
        .from('health_activity_logs')
        .select('*')
        .eq('member_uid', memberUid)
        .gte('scheduled_at', vietnamTime(fromDate, '00:00').toISOString())
        .lt('scheduled_at', vietnamTime(addDays(toDate, 1), '00:00').toISOString()),
      supabaseAdmin
        .from('reminders')
        .select('*')
        .eq('member_uid', memberUid)
        .eq('is_active', true),
      supabaseAdmin
        .from('kid_reminder')
        .select('*')
        .eq('member_uid', memberUid)
        .eq('is_active', true),
    ]);
    if (logs.error) throw logs.error;
    if (reminders.error) throw reminders.error;
    if (kidReminders.error) throw kidReminders.error;

    const saved = logs.data as HealthActivityLogRecord[];
    const keyOf = (title: string, time: string | Date) =>
      `${title}|${new Date(time).getTime()}`;
    const done = new Set(saved.map((log) => keyOf(log.title, log.scheduled_at)));
    const now = Date.now();
    const missed: HealthActivityLogRecord[] = [];

    for (const reminder of [...reminders.data, ...kidReminders.data]) {
      const since = Math.max(
        new Date(reminder.updated_at ?? reminder.created_at).getTime(),
        trackingSince.getTime(),
      );
      for (let date = fromDate; date <= toDate; date = addDays(date, 1)) {
        if (!occursOn(reminder, date)) continue;
        const time = vietnamTime(date, reminder.reminder_time);
        if (
          time.getTime() < since ||
          now < time.getTime() + missedAfterMs ||
          done.has(keyOf(reminder.title, time))
        ) {
          continue;
        }
        missed.push({
          id: 0,
          member_uid: memberUid,
          title: reminder.title,
          category: categoryOf(reminder.category),
          status: 'missed',
          detail: '',
          scheduled_at: time.toISOString(),
          completed_at: null,
          created_at: time.toISOString(),
        });
      }
    }
    return [...saved, ...missed].sort(
      (a, b) => new Date(b.scheduled_at).getTime() - new Date(a.scheduled_at).getTime(),
    );
  }

  /** Nguoi duoc nhac bam "Da hoan thanh" cho lan nhac hom nay. */
  async completeReminder(
    memberUid: string,
    source: 'reminder' | 'kid_reminder',
    id: number,
  ): Promise<HealthActivityLogRecord> {
    const { data: reminder, error } = await supabaseAdmin
      .from(source === 'kid_reminder' ? 'kid_reminder' : 'reminders')
      .select('*')
      .eq('id', id)
      .eq('member_uid', memberUid)
      .maybeSingle();
    if (error) throw error;
    if (!reminder) throw new Error('Không tìm thấy lịch nhắc của bạn');

    const today = vietnamDate();
    if (!occursOn(reminder, today)) {
      throw new Error('Lịch nhắc này không diễn ra hôm nay');
    }
    const time = vietnamTime(today, reminder.reminder_time);

    const existing = await supabaseAdmin
      .from('health_activity_logs')
      .select('*')
      .eq('member_uid', memberUid)
      .eq('title', reminder.title)
      .eq('scheduled_at', time.toISOString())
      .limit(1);
    if (existing.error) throw existing.error;
    if (existing.data.length > 0) return existing.data[0] as HealthActivityLogRecord;

    const now = new Date();
    const { data, error: insertError } = await supabaseAdmin
      .from('health_activity_logs')
      .insert({
        member_uid: memberUid,
        title: reminder.title,
        category: categoryOf(reminder.category),
        status: now.getTime() > time.getTime() + lateAfterMs ? 'late' : 'completed',
        detail: '',
        scheduled_at: time.toISOString(),
        completed_at: now.toISOString(),
      })
      .select('*')
      .single();
    if (insertError) throw insertError;
    return data as HealthActivityLogRecord;
  }

  async listLogs(
    requesterUid: string,
    memberUid?: string,
  ): Promise<HealthActivityLogRecord[]> {
    const targetMemberUid = memberUid?.trim() || requesterUid;
    await this.ensureLinkedMember(requesterUid, targetMemberUid);

    const { data, error } = await supabaseAdmin
      .from('health_activity_logs')
      .select(`
        *,
        member_user:user_info!health_activity_logs_member_uid_fkey(
          uid,
          name,
          email,
          phone,
          avata,
          role
        )
      `)
      .eq('member_uid', targetMemberUid)
      .order('scheduled_at', { ascending: false });

    if (error) {
      throw error;
    }

    return (data || []) as HealthActivityLogRecord[];
  }

  async createLog(
    requesterUid: string,
    input: CreateHealthLogInput,
  ): Promise<HealthActivityLogRecord> {
    const targetMemberUid = input.member_uid?.trim() || requesterUid;
    await this.ensureLinkedMember(requesterUid, targetMemberUid);

    const payload = {
      member_uid: targetMemberUid,
      title: input.title.trim(),
      category: input.category || 'medicine',
      status: input.status || 'completed',
      detail: input.detail?.trim() || '',
      scheduled_at: input.scheduled_at?.trim() || new Date().toISOString(),
      completed_at: input.completed_at?.trim() || new Date().toISOString(),
    };

    const { data, error } = await supabaseAdmin
      .from('health_activity_logs')
      .insert(payload)
      .select(`
        *,
        member_user:user_info!health_activity_logs_member_uid_fkey(
          uid,
          name,
          email,
          phone,
          avata,
          role
        )
      `)
      .single();

    if (error) {
      throw error;
    }

    return data as HealthActivityLogRecord;
  }

  async deleteLog(requesterUid: string, id: number): Promise<void> {
    const { data, error: findError } = await supabaseAdmin
      .from('health_activity_logs')
      .select('id, member_uid')
      .eq('id', id)
      .maybeSingle();

    if (findError) throw findError;
    if (!data) throw new Error('Không tìm thấy bản ghi');

    await this.ensureLinkedMember(requesterUid, data.member_uid);

    const { error } = await supabaseAdmin
      .from('health_activity_logs')
      .delete()
      .eq('id', id);

    if (error) throw error;
  }
}
