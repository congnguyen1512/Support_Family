import { Request, Response } from 'express';
import { HealthTrackingService } from './health-tracking.service';
import {
  completeReminderSchema,
  createHealthLogSchema,
  monthQuerySchema,
} from './health-tracking.validation';

const healthService = new HealthTrackingService();

export class HealthTrackingController {
  async getReport(req: Request, res: Response) {
    try {
      const rawMemberUid = req.query.member_uid ?? req.query.memberUid;
      const memberUid = rawMemberUid ? String(rawMemberUid).trim() : undefined;
      const periodParam = req.query.period ? String(req.query.period).trim().toLowerCase() : 'month';
      const period = ['today', 'week', 'month'].includes(periodParam)
        ? (periodParam as 'today' | 'week' | 'month')
        : 'month';

      const data = await healthService.getReport(req.userId!, memberUid, period);
      return res.status(200).json({ data });
    } catch (error: any) {
      return res.status(400).json({
        message: error.message || 'Không thể lấy báo cáo sức khỏe',
        error,
      });
    }
  }

  async getMonth(req: Request, res: Response) {
    const parsed = monthQuerySchema.safeParse(req.query);
    if (!parsed.success) {
      return res.status(400).json({ message: 'Tháng không hợp lệ' });
    }
    try {
      const { member_uid, year, month } = parsed.data;
      const data = await healthService.getMonth(req.userId!, member_uid, year, month);
      return res.json({ data });
    } catch (error: any) {
      return res.status(400).json({ message: error.message || 'Không thể lấy thống kê' });
    }
  }

  async complete(req: Request, res: Response) {
    const parsed = completeReminderSchema.safeParse(req.body);
    if (!parsed.success) {
      return res.status(400).json({ message: 'Lịch nhắc không hợp lệ' });
    }
    try {
      const data = await healthService.completeReminder(
        req.userId!,
        parsed.data.source,
        parsed.data.id,
      );
      return res.status(201).json({ data });
    } catch (error: any) {
      return res.status(400).json({ message: error.message || 'Không lưu được' });
    }
  }

  async listLogs(req: Request, res: Response) {
    try {
      const rawMemberUid = req.query.member_uid ?? req.query.memberUid;
      const memberUid = rawMemberUid ? String(rawMemberUid).trim() : undefined;
      const data = await healthService.listLogs(req.userId!, memberUid);
      return res.status(200).json({ data });
    } catch (error: any) {
      return res.status(400).json({
        message: error.message || 'Không thể lấy lịch sử hoạt động',
        error,
      });
    }
  }

  async createLog(req: Request, res: Response) {
    try {
      const parsed = createHealthLogSchema.safeParse(req.body);
      if (!parsed.success) {
        return res.status(400).json({
          message: 'Dữ liệu không hợp lệ',
          errors: parsed.error.flatten(),
        });
      }

      const data = await healthService.createLog(req.userId!, parsed.data);
      return res.status(201).json({
        message: 'Ghi nhận hoạt động thành công',
        data,
      });
    } catch (error: any) {
      return res.status(400).json({
        message: error.message || 'Không thể ghi nhận hoạt động',
        error,
      });
    }
  }

  async deleteLog(req: Request, res: Response) {
    try {
      const id = Number(req.params.id);
      if (Number.isNaN(id)) {
        return res.status(400).json({ message: 'id không hợp lệ' });
      }

      await healthService.deleteLog(req.userId!, id);
      return res.status(200).json({
        message: 'Xóa bản ghi thành công',
      });
    } catch (error: any) {
      return res.status(400).json({
        message: error.message || 'Không thể xóa bản ghi',
        error,
      });
    }
  }
}
