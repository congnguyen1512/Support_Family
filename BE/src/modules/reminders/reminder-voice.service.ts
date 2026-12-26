import { randomUUID } from 'crypto';
import { supabaseAdmin } from '../../config/supabase';

const bucket = 'reminder-voices';
const maxBytes = 5 * 1024 * 1024;

/** File ghi am nam trong kho rieng tu; nguoi nghe nhan duong dan tam thoi. */
export class ReminderVoiceService {
  async upload(ownerUid: string, base64Data: string): Promise<{ path: string }> {
    const audio = Buffer.from(base64Data, 'base64');
    if (audio.length === 0) throw new Error('Bản ghi âm đang rỗng');
    if (audio.length > maxBytes) throw new Error('Bản ghi âm phải nhỏ hơn 5MB');

    const path = `${ownerUid}/${randomUUID()}.m4a`;
    const send = () =>
      supabaseAdmin.storage.from(bucket).upload(path, audio, { contentType: 'audio/mp4' });
    let { error } = await send();
    if (error && /bucket not found/i.test(error.message)) {
      const created = await supabaseAdmin.storage.createBucket(bucket, {
        public: false,
        fileSizeLimit: maxBytes,
      });
      if (created.error && !/exist/i.test(created.error.message)) throw created.error;
      ({ error } = await send());
    }
    if (error) throw error;
    return { path };
  }

  /** Chan viec gan file ghi am cua nguoi khac vao lich nhac cua minh. */
  assertOwned(ownerUid: string, path?: string | null) {
    if (path && !path.startsWith(`${ownerUid}/`)) {
      throw new Error('Bản ghi âm không hợp lệ');
    }
  }

  async signedUrl(path: string): Promise<{ url: string }> {
    const { data, error } = await supabaseAdmin.storage
      .from(bucket)
      .createSignedUrl(path, 60 * 10);
    if (error) throw error;
    return { url: data.signedUrl };
  }
}
