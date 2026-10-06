import {DocumentReference, FieldValue} from "firebase-admin/firestore";
import {getMessaging} from "firebase-admin/messaging";
import * as logger from "firebase-functions/logger";

export interface PushMessage {
  title: string;
  body: string;
  data?: Record<string, string>;
}

const STALE_TOKEN_CODES = new Set([
  "messaging/registration-token-not-registered",
  "messaging/invalid-registration-token",
]);

/**
 * Sends a push to every device token in the `fcmTokens` array of a user or
 * delivery-partner document, and removes tokens FCM reports as dead.
 *
 * A failed push never fails the operation that triggered it.
 */
export async function notify(
  recipient: DocumentReference,
  message: PushMessage,
): Promise<void> {
  try {
    const tokens: unknown = (await recipient.get()).get("fcmTokens");
    if (!Array.isArray(tokens) || tokens.length === 0) return;

    // FCM has no emulator, so local runs record the message in an outbox
    // collection instead of sending it. Tests read it from there.
    if (process.env.FUNCTIONS_EMULATOR === "true") {
      await recipient.firestore
        .collection("_emulatorPushOutbox")
        .add({to: recipient.path, ...message});
      return;
    }

    const result = await getMessaging().sendEachForMulticast({
      tokens: tokens as string[],
      notification: {title: message.title, body: message.body},
      data: message.data,
    });
    const stale = (tokens as string[]).filter((_, index) =>
      STALE_TOKEN_CODES.has(result.responses[index].error?.code ?? ""),
    );
    if (stale.length > 0) {
      await recipient.update({fcmTokens: FieldValue.arrayRemove(...stale)});
    }
  } catch (error) {
    logger.error("Push failed", {to: recipient.path, error});
  }
}
