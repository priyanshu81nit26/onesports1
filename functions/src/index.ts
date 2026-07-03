import {initializeApp} from "firebase-admin/app";
import {FieldValue, getFirestore} from "firebase-admin/firestore";
import {logger} from "firebase-functions";
import {defineSecret} from "firebase-functions/params";
import {HttpsError, onCall, onRequest} from "firebase-functions/v2/https";
import Stripe from "stripe";

initializeApp();

const db = getFirestore();
const stripeSecretKey = defineSecret("STRIPE_SECRET_KEY");
const stripeWebhookSecret = defineSecret("STRIPE_WEBHOOK_SECRET");
const region = "asia-south1";

type EventData = {
  title?: string;
  venueName?: string;
  entryFeePaise?: number;
  capacity?: number;
  registeredCount?: number;
  pendingCount?: number;
  status?: string;
};

type RegistrationData = {
  quantity?: number;
  status?: string;
};

function stripeClient(): Stripe {
  return new Stripe(stripeSecretKey.value());
}

function assertString(value: unknown, message: string): string {
  if (typeof value !== "string" || value.trim().length === 0) {
    throw new HttpsError("invalid-argument", message);
  }
  return value.trim();
}

function parseQuantity(value: unknown): number {
  const quantity = Number(value ?? 1);
  if (!Number.isInteger(quantity) || quantity < 1 || quantity > 20) {
    throw new HttpsError("invalid-argument", "Quantity must be between 1 and 20.");
  }
  return quantity;
}

function safeUrl(value: unknown, fallback: string): string {
  if (typeof value !== "string" || value.trim().length === 0) {
    return fallback;
  }

  try {
    const url = new URL(value);
    return url.protocol === "https:" ? url.toString() : fallback;
  } catch {
    return fallback;
  }
}

export const createPaymentLink = onCall(
  {
    region,
    secrets: [stripeSecretKey],
    timeoutSeconds: 30,
  },
  async (request) => {
    const userId = request.auth?.uid;
    if (!userId) {
      throw new HttpsError("unauthenticated", "Sign in before registering.");
    }

    const eventId = assertString(request.data?.eventId, "Missing event ID.");
    const quantity = parseQuantity(request.data?.quantity);
    const successUrl = safeUrl(
      request.data?.successUrl,
      "https://onesports.app/payments/success",
    );
    const cancelUrl = safeUrl(
      request.data?.cancelUrl,
      "https://onesports.app/payments/cancelled",
    );

    const eventRef = db.collection("events").doc(eventId);
    const registrationRef = eventRef.collection("registrations").doc();

    let ticketAmountPaise = 0;
    let eventTitle = "OneSports Event";
    let venueName = "Local venue";

    await db.runTransaction(async (transaction) => {
      const eventSnapshot = await transaction.get(eventRef);
      if (!eventSnapshot.exists) {
        throw new HttpsError("not-found", "Event not found.");
      }

      const event = eventSnapshot.data() as EventData;
      if (event.status !== "published") {
        throw new HttpsError("failed-precondition", "This event is not open.");
      }

      const capacity = Number(event.capacity ?? 0);
      const registeredCount = Number(event.registeredCount ?? 0);
      const pendingCount = Number(event.pendingCount ?? 0);
      const available = capacity - registeredCount - pendingCount;

      if (capacity > 0 && available < quantity) {
        throw new HttpsError("failed-precondition", "Not enough spots left.");
      }

      ticketAmountPaise = Number(event.entryFeePaise ?? 0);
      eventTitle = event.title ?? eventTitle;
      venueName = event.venueName ?? venueName;

      const registration = {
        userId,
        quantity,
        amountPaise: ticketAmountPaise * quantity,
        status: ticketAmountPaise > 0 ? "pending" : "paid",
        stripeSessionId: null,
        stripeCheckoutUrl: null,
        createdAt: FieldValue.serverTimestamp(),
        updatedAt: FieldValue.serverTimestamp(),
      };

      transaction.set(registrationRef, registration);

      transaction.update(eventRef, {
        pendingCount:
          ticketAmountPaise > 0 ? FieldValue.increment(quantity) : FieldValue.increment(0),
        registeredCount:
          ticketAmountPaise > 0 ? FieldValue.increment(0) : FieldValue.increment(quantity),
        updatedAt: FieldValue.serverTimestamp(),
      });
    });

    if (ticketAmountPaise <= 0) {
      return {
        registrationId: registrationRef.id,
        checkoutUrl: null,
        isFree: true,
      };
    }

    try {
      const stripe = stripeClient();
      const session = await stripe.checkout.sessions.create({
        mode: "payment",
        success_url: `${successUrl}?registrationId=${registrationRef.id}`,
        cancel_url: `${cancelUrl}?registrationId=${registrationRef.id}`,
        line_items: [
          {
            quantity,
            price_data: {
              currency: "inr",
              unit_amount: ticketAmountPaise,
              product_data: {
                name: eventTitle,
                description: venueName,
              },
            },
          },
        ],
        metadata: {
          eventId,
          registrationId: registrationRef.id,
          userId,
          quantity: String(quantity),
        },
      });

      if (!session.url) {
        throw new Error("Stripe did not return a checkout URL.");
      }

      await registrationRef.update({
        stripeSessionId: session.id,
        stripeCheckoutUrl: session.url,
        updatedAt: FieldValue.serverTimestamp(),
      });

      return {
        registrationId: registrationRef.id,
        checkoutUrl: session.url,
        isFree: false,
      };
    } catch (error) {
      logger.error("Stripe checkout session creation failed", error);
      await Promise.all([
        registrationRef.update({
          status: "failed",
          updatedAt: FieldValue.serverTimestamp(),
        }),
        eventRef.update({
          pendingCount: FieldValue.increment(-quantity),
          updatedAt: FieldValue.serverTimestamp(),
        }),
      ]);
      throw new HttpsError("internal", "Payment checkout could not be created.");
    }
  },
);

export const stripeWebhook = onRequest(
  {
    region,
    secrets: [stripeSecretKey, stripeWebhookSecret],
    timeoutSeconds: 30,
  },
  async (request, response) => {
    if (request.method !== "POST") {
      response.status(405).send("Method not allowed");
      return;
    }

    const signature = request.header("stripe-signature");
    if (!signature) {
      response.status(400).send("Missing Stripe signature");
      return;
    }

    let event: Stripe.Event;
    try {
      event = stripeClient().webhooks.constructEvent(
        request.rawBody,
        signature,
        stripeWebhookSecret.value(),
      );
    } catch (error) {
      logger.warn("Invalid Stripe webhook signature", error);
      response.status(400).send("Invalid signature");
      return;
    }

    if (event.type === "checkout.session.completed") {
      await markRegistrationPaid(event.data.object as Stripe.Checkout.Session);
    }

    if (
      event.type === "checkout.session.expired" ||
      event.type === "checkout.session.async_payment_failed"
    ) {
      await markRegistrationFailed(event.data.object as Stripe.Checkout.Session);
    }

    response.status(200).send({received: true});
  },
);

async function markRegistrationPaid(session: Stripe.Checkout.Session): Promise<void> {
  const metadata = session.metadata ?? {};
  const eventId = metadata.eventId;
  const registrationId = metadata.registrationId;

  if (!eventId || !registrationId) {
    logger.warn("Stripe session missing metadata", {sessionId: session.id});
    return;
  }

  const eventRef = db.collection("events").doc(eventId);
  const registrationRef = eventRef.collection("registrations").doc(registrationId);

  await db.runTransaction(async (transaction) => {
    const registrationSnapshot = await transaction.get(registrationRef);
    if (!registrationSnapshot.exists) {
      return;
    }

    const registration = registrationSnapshot.data() as RegistrationData;
    if (registration.status === "paid") {
      return;
    }

    const quantity = Number(registration.quantity ?? metadata.quantity ?? 1);

    transaction.update(registrationRef, {
      status: "paid",
      stripePaymentIntentId: paymentIntentId(session),
      updatedAt: FieldValue.serverTimestamp(),
    });
    transaction.update(eventRef, {
      pendingCount: FieldValue.increment(-quantity),
      registeredCount: FieldValue.increment(quantity),
      updatedAt: FieldValue.serverTimestamp(),
    });
  });
}

async function markRegistrationFailed(session: Stripe.Checkout.Session): Promise<void> {
  const metadata = session.metadata ?? {};
  const eventId = metadata.eventId;
  const registrationId = metadata.registrationId;

  if (!eventId || !registrationId) {
    logger.warn("Stripe failed session missing metadata", {sessionId: session.id});
    return;
  }

  const eventRef = db.collection("events").doc(eventId);
  const registrationRef = eventRef.collection("registrations").doc(registrationId);

  await db.runTransaction(async (transaction) => {
    const registrationSnapshot = await transaction.get(registrationRef);
    if (!registrationSnapshot.exists) {
      return;
    }

    const registration = registrationSnapshot.data() as RegistrationData;
    if (registration.status !== "pending") {
      return;
    }

    const quantity = Number(registration.quantity ?? metadata.quantity ?? 1);

    transaction.update(registrationRef, {
      status: "failed",
      updatedAt: FieldValue.serverTimestamp(),
    });
    transaction.update(eventRef, {
      pendingCount: FieldValue.increment(-quantity),
      updatedAt: FieldValue.serverTimestamp(),
    });
  });
}

function paymentIntentId(session: Stripe.Checkout.Session): string | null {
  if (typeof session.payment_intent === "string") {
    return session.payment_intent;
  }
  return session.payment_intent?.id ?? null;
}
