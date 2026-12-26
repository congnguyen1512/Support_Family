import { Request, Response } from 'express';
import { NotificationsService } from './notifications.service';

const notificationsService = new NotificationsService();

export class NotificationsController {
  async createFall(req: Request, res: Response) {
    try {
      const location = req.body?.location ?? null;
      const data = await notificationsService.createEmergencyAlert(
        'fall',
        req.userId!,
        location,
      );
      return res.status(200).json({
        message: 'Đã tạo thông báo té ngã',
        data,
      });
    } catch (error: any) {
      return res.status(500).json({
        message: error.message || 'Không tạo được thông báo té ngã',
        error,
      });
    }
  }

  async createSos(req: Request, res: Response) {
    try {
      const data = await notificationsService.createEmergencyAlert(
        'sos',
        req.userId!,
        req.body?.location ?? undefined,
      );
      // Khong bao thanh cong khi khong co ai nhan duoc.
      if (data.length === 0) {
        return res.status(409).json({
          message: 'Chưa có người chăm sóc nào được liên kết để nhận SOS',
        });
      }
      return res.status(201).json({ data: { recipients: data.length } });
    } catch (error: any) {
      return res.status(500).json({ message: error.message || 'Không gửi được SOS' });
    }
  }

  async listMine(req: Request, res: Response) {
    try {
      const data = await notificationsService.listMine(req.userId!);
      return res.status(200).json({ data });
    } catch (error) {
      return res.status(500).json({
        message: 'Không lấy được notifications',
        error,
      });
    }
  }

  async respond(req: Request, res: Response) {
    try {
      const notificationId = Number(req.params.id);
      const action = req.body.action as 'xacnhan' | 'huy';

      if (Number.isNaN(notificationId)) {
        return res.status(400).json({
          message: 'notificationId không hợp lệ',
        });
      }

      if (!['xacnhan', 'huy'].includes(action)) {
        return res.status(400).json({
          message: 'action phải là xacnhan hoặc huy',
        });
      }

      const data = await notificationsService.respond(
        req.userId!,
        notificationId,
        action,
      );

      return res.status(200).json({
        message: 'Xử lý notification thành công',
        data,
      });
    } catch (error: any) {
      return res.status(400).json({
        message: error.message || 'Không xử lý được notification',
        error,
      });
    }
  }
}