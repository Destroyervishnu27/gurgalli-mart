import {onDocumentUpdated} from "firebase-functions/v2/firestore";

import {isDocId, userRef} from "./lib/firestore";
import {notify, PushMessage} from "./lib/notify";

const STATUS_MESSAGES: Record<string, Omit<PushMessage, "data">> = {
  confirmed: {
    title: "Order confirmed",
    body: "We've got your order and are getting it ready.",
  },
  packed: {
    title: "Order packed",
    body: "Your order is packed and waiting for pickup.",
  },
  outForDelivery: {
    title: "Out for delivery",
    body: "Your order is on its way.",
  },
  delivered: {
    title: "Order delivered",
    body: "Your order has been delivered. Enjoy!",
  },
  cancelled: {
    title: "Order cancelled",
    body: "Your order was cancelled.",
  },
  refunded: {
    title: "Refund processed",
    body: "Your refund is on its way.",
  },
};

/**
 * Runs on every change to orders/{orderId}; when the status changes, pushes
 * the matching notification to the buyer's devices.
 */
export const onOrderStatusUpdate = onDocumentUpdated(
  "orders/{orderId}",
  async (event) => {
    const before = event.data?.before.data();
    const after = event.data?.after.data();
    if (!before || !after || before.status === after.status) return;

    const message = STATUS_MESSAGES[after.status as string];
    if (!message || !isDocId(after.userId)) return;

    const body =
      after.status === "cancelled" && typeof after.cancelMessage === "string"
        ? after.cancelMessage
        : message.body;
    await notify(userRef(after.userId), {
      title: message.title,
      body,
      data: {
        type: "orderStatus",
        orderId: event.params.orderId,
        status: after.status,
      },
    });
  },
);
