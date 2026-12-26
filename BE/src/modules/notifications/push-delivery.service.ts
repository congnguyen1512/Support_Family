import type { BatchResponse } from 'firebase-admin/messaging';
import { firebaseMessaging } from '../../config/firebase';
import { PushTokensService } from '../push-tokens/push-tokens.service';

const pushTokensService = new PushTokensService();

export class PushDeliveryService {
  async sendToUser(params: {
    uid: string;
    title: string;
    body: string;
    data?: Record<string, string>;
    /** Tag Android: thong bao cung tag se thay the nhau thay vi hien trung. */
    androidTag?: string;
  }) {
    if (!firebaseMessaging) {
      return;
    }

    const tokens = await pushTokensService.getTokensByUid(params.uid);
    if (tokens.length === 0) {
      return;
    }

    const response = await firebaseMessaging.sendEachForMulticast({
      tokens,
      notification: {
        title: params.title,
        body: params.body,
      },
      data: params.data,
      android: {
        priority: 'high',
        notification: {
          channelId: 'family_guard_high_importance',
          ...(params.androidTag ? { tag: params.androidTag } : {}),
        },
      },
      apns: {
        headers: {
          'apns-priority': '10',
        },
      },
    });

    await this.removeInvalidTokens(tokens, response);
  }

  /**
   * Bao cho may cua thanh vien tai lai lich nhac va dat lai chuong bao.
   * Chi gui data (khong hien thong bao) va khong lam hong thao tac luu neu loi.
   */
  async notifyRemindersChanged(uid: string) {
    await this.sendDataOnly(uid, 'reminders_changed');
  }

  /** Bao cho may cua be tai lai luat quan ly ung dung. */
  async notifyAppControlChanged(uid: string) {
    await this.sendDataOnly(uid, 'app_control_changed');
  }

  private async sendDataOnly(uid: string, type: string) {
    if (!firebaseMessaging) {
      return;
    }

    try {
      const tokens = await pushTokensService.getTokensByUid(uid);
      if (tokens.length === 0) {
        return;
      }

      const response = await firebaseMessaging.sendEachForMulticast({
        tokens,
        data: { type },
        android: { priority: 'high' },
        apns: {
          headers: { 'apns-priority': '5', 'apns-push-type': 'background' },
          payload: { aps: { contentAvailable: true } },
        },
      });
      await this.removeInvalidTokens(tokens, response);
    } catch (error) {
      console.error(`[push] ${type} failed`, error);
    }
  }

  private async removeInvalidTokens(tokens: string[], response: BatchResponse) {
    const invalidTokens: string[] = [];
    response.responses.forEach((item, index) => {
      if (item.success) {
        return;
      }

      const errorCode = item.error?.code ?? '';
      if (
        errorCode.includes('registration-token-not-registered') ||
        errorCode.includes('invalid-registration-token')
      ) {
        invalidTokens.push(tokens[index]!);
      }
    });

    if (invalidTokens.length > 0) {
      await pushTokensService.deleteTokens(invalidTokens);
    }
  }
}
