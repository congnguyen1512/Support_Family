import { Router } from 'express';
import { z } from 'zod';
import { supabaseAdmin } from '../../config/supabase';
import { authMiddleware } from '../../middlewares/auth.middleware';

const router = Router();

// Dia chi camera co the chua mat khau nen khong bao gio nhan len may chu.
const prefsSchema = z
  .record(z.string().min(1).max(60), z.unknown())
  .refine((value) => !('cameras' in value), { message: 'Không nhận dữ liệu camera' })
  .refine((value) => JSON.stringify(value).length <= 50_000, {
    message: 'Cài đặt quá lớn',
  });

async function read(uid: string): Promise<Record<string, unknown>> {
  const { data, error } = await supabaseAdmin
    .from('user_preferences')
    .select('prefs')
    .eq('user_uid', uid)
    .maybeSingle();
  if (error) throw error;
  return (data?.prefs as Record<string, unknown>) ?? {};
}

router.get('/me/preferences', authMiddleware, async (req, res) => {
  try {
    return res.json({ data: await read(req.userId!) });
  } catch (error: any) {
    return res.status(500).json({ message: error.message || 'Không lấy được cài đặt' });
  }
});

/** Chi ghi de cac khoa duoc gui len. */
router.patch('/me/preferences', authMiddleware, async (req, res) => {
  const parsed = prefsSchema.safeParse(req.body);
  if (!parsed.success) {
    return res.status(400).json({ message: 'Cài đặt không hợp lệ' });
  }
  try {
    const prefs = { ...(await read(req.userId!)), ...parsed.data };
    const { error } = await supabaseAdmin
      .from('user_preferences')
      .upsert(
        { user_uid: req.userId!, prefs, updated_at: new Date().toISOString() },
        { onConflict: 'user_uid' },
      );
    if (error) throw error;
    return res.json({ data: prefs });
  } catch (error: any) {
    return res.status(500).json({ message: error.message || 'Không lưu được cài đặt' });
  }
});

export default router;
