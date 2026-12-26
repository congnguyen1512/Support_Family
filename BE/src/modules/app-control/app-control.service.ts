import { supabaseAdmin } from '../../config/supabase';
import { PushDeliveryService } from '../notifications/push-delivery.service';
import { ReportAppsInput, UpdateAppRuleInput } from './app-control.validation';

export class ForbiddenError extends Error {}

export class AppControlService {
  private readonly pushDeliveryService = new PushDeliveryService();

  /**
   * Chi nguoi cham soc da lien ket moi duoc quan ly may cua be. Danh sach quan
   * he co hai chieu, nen phai xet ca vai tro: neu khong, be cung dat duoc luat
   * cho may cua bo me hoac anh chi em.
   */
  private async ensureCaregiverOf(requesterUid: string, memberUid: string) {
    const [relationship, users] = await Promise.all([
      supabaseAdmin
        .from('relationship')
        .select('id')
        .eq('uid', requesterUid)
        .eq('relation_id', memberUid)
        .eq('processing', 'xacnhan')
        .limit(1),
      supabaseAdmin
        .from('user_info')
        .select('uid, role')
        .in('uid', [requesterUid, memberUid]),
    ]);
    if (relationship.error) throw relationship.error;
    if (users.error) throw users.error;

    const roleOf = (uid: string) =>
      users.data?.find((user) => user.uid === uid)?.role;
    if (
      !relationship.data?.length ||
      roleOf(requesterUid) !== 'nguoichamsoc' ||
      roleOf(memberUid) !== 'nguoiduocchamsoc'
    ) {
      throw new ForbiddenError('Bạn không có quyền quản lý máy của người này');
    }
  }

  private async load(memberUid: string) {
    const [device, apps] = await Promise.all([
      supabaseAdmin
        .from('app_control_device')
        .select('*')
        .eq('member_uid', memberUid)
        .maybeSingle(),
      supabaseAdmin
        .from('app_control_app')
        .select('*')
        .eq('member_uid', memberUid)
        .eq('installed', true)
        .order('label'),
    ]);
    if (device.error) throw device.error;
    if (apps.error) throw apps.error;
    return { device: device.data, apps: apps.data ?? [] };
  }

  async get(requesterUid: string, memberUid: string) {
    if (requesterUid !== memberUid) {
      await this.ensureCaregiverOf(requesterUid, memberUid);
    }
    return this.load(memberUid);
  }

  /** May cua be gui thoi gian dung len va nhan lai luat moi nhat. */
  async report(memberUid: string, input: ReportAppsInput) {
    const now = new Date().toISOString();
    // Khong gui kem cot luat, nen upsert giu nguyen luat phu huynh da dat.
    const { error: deviceError } = await supabaseAdmin
      .from('app_control_device')
      .upsert(
        {
          member_uid: memberUid,
          device_name: input.device_name,
          os_version: input.os_version,
          usage_access: input.usage_access,
          overlay_access: input.overlay_access,
          last_seen_at: now,
        },
        { onConflict: 'member_uid' },
      );
    if (deviceError) throw deviceError;

    if (input.apps.length > 0) {
      const { error: appsError } = await supabaseAdmin
        .from('app_control_app')
        .upsert(
          input.apps.map((app) => ({
            member_uid: memberUid,
            package_name: app.package_name,
            label: app.label,
            usage_date: input.usage_date,
            minutes_today: app.minutes_today,
            installed: true,
            updated_at: now,
          })),
          { onConflict: 'member_uid,package_name' },
        );
      if (appsError) throw appsError;

      // Ung dung da go: an di nhung giu luat, phong khi be cai lai.
      const { error: removedError } = await supabaseAdmin
        .from('app_control_app')
        .update({ installed: false })
        .eq('member_uid', memberUid)
        .lt('updated_at', now);
      if (removedError) throw removedError;
    }
    return this.load(memberUid);
  }

  async updateRule(
    requesterUid: string,
    memberUid: string,
    input: UpdateAppRuleInput,
  ) {
    await this.ensureCaregiverOf(requesterUid, memberUid);
    const { package_name, ...changes } = input;
    const { data, error } = await supabaseAdmin
      .from('app_control_app')
      .update(changes)
      .eq('member_uid', memberUid)
      .eq('package_name', package_name)
      .select('*')
      .maybeSingle();
    if (error) throw error;
    if (!data) throw new Error('Không tìm thấy ứng dụng này trên máy của bé');

    void this.pushDeliveryService.notifyAppControlChanged(memberUid);
    return data;
  }

  async setPaused(requesterUid: string, memberUid: string, paused: boolean) {
    await this.ensureCaregiverOf(requesterUid, memberUid);
    const { data, error } = await supabaseAdmin
      .from('app_control_device')
      .update({ paused })
      .eq('member_uid', memberUid)
      .select('*')
      .maybeSingle();
    if (error) throw error;
    if (!data) throw new Error('Máy của bé chưa kết nối lần nào');

    void this.pushDeliveryService.notifyAppControlChanged(memberUid);
    return data;
  }
}
