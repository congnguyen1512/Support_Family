import { Request, Response, Router } from 'express';
import { z } from 'zod';
import { authMiddleware } from '../../middlewares/auth.middleware';
import { ForbiddenError, MoodsService } from './moods.service';

const router = Router();
const service = new MoodsService();

const saveSchema = z.object({
  mood: z.number().int().min(1).max(5),
  note: z.string().trim().max(500).nullable().optional(),
});
const historySchema = z.object({
  member_uid: z.string().uuid().optional(),
  days: z.coerce.number().int().min(1).max(90).default(7),
});

function handle(action: (req: Request) => Promise<unknown>) {
  return async (req: Request, res: Response) => {
    try {
      return res.json({ data: await action(req) });
    } catch (error: any) {
      const status =
        error instanceof ForbiddenError ? 403 : error instanceof z.ZodError ? 400 : 500;
      return res.status(status).json({
        message:
          error instanceof z.ZodError
            ? 'Dữ liệu không hợp lệ'
            : error.message || 'Không xử lý được cảm xúc',
      });
    }
  };
}

router.put(
  '/moods/today',
  authMiddleware,
  handle((req) => {
    const input = saveSchema.parse(req.body);
    return service.saveToday(req.userId!, input.mood, input.note);
  }),
);
router.get('/moods/family', authMiddleware, handle((req) => service.family(req.userId!)));
router.get(
  '/moods',
  authMiddleware,
  handle((req) => {
    const query = historySchema.parse(req.query);
    return service.history(req.userId!, query.member_uid ?? req.userId!, query.days);
  }),
);

export default router;
