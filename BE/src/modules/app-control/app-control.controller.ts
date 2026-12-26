import { Request, Response } from 'express';
import { z } from 'zod';
import { AppControlService, ForbiddenError } from './app-control.service';
import {
  reportAppsSchema,
  updateAppRuleSchema,
  updateDeviceSchema,
} from './app-control.validation';

const service = new AppControlService();
const uidSchema = z.string().uuid();

function fail(res: Response, error: any) {
  const status = error instanceof ForbiddenError ? 403 : 400;
  return res
    .status(status)
    .json({ message: error?.message || 'Không thể quản lý ứng dụng' });
}

function invalid(res: Response) {
  return res.status(400).json({ message: 'Dữ liệu không hợp lệ' });
}

export class AppControlController {
  async get(req: Request, res: Response) {
    try {
      const uid = uidSchema.safeParse(req.params.memberUid);
      if (!uid.success) return invalid(res);
      return res.json({ data: await service.get(req.userId!, uid.data) });
    } catch (error) {
      return fail(res, error);
    }
  }

  async report(req: Request, res: Response) {
    try {
      const body = reportAppsSchema.safeParse(req.body);
      if (!body.success) return invalid(res);
      return res.json({ data: await service.report(req.userId!, body.data) });
    } catch (error) {
      return fail(res, error);
    }
  }

  async updateRule(req: Request, res: Response) {
    try {
      const uid = uidSchema.safeParse(req.params.memberUid);
      const body = updateAppRuleSchema.safeParse(req.body);
      if (!uid.success || !body.success) return invalid(res);
      const data = await service.updateRule(req.userId!, uid.data, body.data);
      return res.json({ data });
    } catch (error) {
      return fail(res, error);
    }
  }

  async setPaused(req: Request, res: Response) {
    try {
      const uid = uidSchema.safeParse(req.params.memberUid);
      const body = updateDeviceSchema.safeParse(req.body);
      if (!uid.success || !body.success) return invalid(res);
      const data = await service.setPaused(
        req.userId!,
        uid.data,
        body.data.paused,
      );
      return res.json({ data });
    } catch (error) {
      return fail(res, error);
    }
  }
}
