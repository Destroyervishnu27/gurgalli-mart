// Security check against a real project: signs in the way an outsider can,
// then tries the things the security rules and functions must refuse.
//
//   npm run attack-check -- <project-id> <web-api-key> [victim-uid] [order-id]
//
// It uses only the public web API key and the public REST endpoints, exactly
// what an attacker has. Two attackers are tried:
//
//  - "stranger": an email account created on the spot. Email sign-up is open
//    to anyone because the Admin panel signs in by email.
//  - "customer": a real buyer account, signed in with a test phone number
//    (+919999900001, code 123456). Skipped if the project has no such test
//    number.
//
// Every attempt should be REFUSED. The script exits with an error if any
// attack gets through. It changes nothing when the rules hold; the stranger
// account it creates is deleted at the end.

const [projectId, apiKey, victimUid = "someone-else", orderId = "any-order"] =
  process.argv.slice(2);

if (!projectId || !apiKey) {
  console.error(
    "Usage: npm run attack-check -- <project-id> <web-api-key> [victim-uid] [order-id]",
  );
  process.exit(1);
}

const REGION = "asia-south1";
const identity = "https://identitytoolkit.googleapis.com/v1";
const documents = `https://firestore.googleapis.com/v1/projects/${projectId}/databases/(default)/documents`;

interface Session {
  uid: string;
  idToken: string;
}

async function post(url: string, body: unknown, token?: string): Promise<Response> {
  return fetch(url, {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      ...(token ? {Authorization: `Bearer ${token}`} : {}),
    },
    body: JSON.stringify(body),
  });
}

/** Creates a throwaway email account, as anyone on the internet can. */
async function signUpStranger(): Promise<Session> {
  const email = `attack-check-${Date.now()}@example.com`;
  const password = `P-${Math.random().toString(36).slice(2)}-${Date.now()}`;
  const response = await post(`${identity}/accounts:signUp?key=${apiKey}`, {
    email,
    password,
    returnSecureToken: true,
  });
  const data = (await response.json()) as {localId?: string; idToken?: string};
  if (!data.localId || !data.idToken) {
    throw new Error(`Could not create the stranger account: ${JSON.stringify(data)}`);
  }
  return {uid: data.localId, idToken: data.idToken};
}

/** Signs in a real buyer with the project's test phone number, if it has one. */
async function signInTestCustomer(): Promise<Session | null> {
  const sent = await post(`${identity}/accounts:sendVerificationCode?key=${apiKey}`, {
    phoneNumber: "+919999900001",
  });
  const {sessionInfo} = (await sent.json()) as {sessionInfo?: string};
  if (!sessionInfo) return null;
  const verified = await post(`${identity}/accounts:signInWithPhoneNumber?key=${apiKey}`, {
    sessionInfo,
    code: "123456",
  });
  const data = (await verified.json()) as {localId?: string; idToken?: string};
  return data.localId && data.idToken
    ? {uid: data.localId, idToken: data.idToken}
    : null;
}

async function deleteAccount(session: Session): Promise<void> {
  await post(`${identity}/accounts:delete?key=${apiKey}`, {idToken: session.idToken});
}

type Attack = [what: string, attempt: (session: Session) => Promise<Response>];

const read = (path: string) => (session: Session) =>
  fetch(`${documents}/${path}`, {
    headers: {Authorization: `Bearer ${session.idToken}`},
  });

const write = (path: string, fields: Record<string, unknown>) => (session: Session) =>
  fetch(`${documents}/${path}`, {
    method: "PATCH",
    headers: {
      "Content-Type": "application/json",
      Authorization: `Bearer ${session.idToken}`,
    },
    body: JSON.stringify({fields}),
  });

const call = (name: string, data: unknown) => (session: Session) =>
  post(
    `https://${REGION}-${projectId}.cloudfunctions.net/${name}`,
    {data},
    session.idToken,
  );

const text = (value: string) => ({stringValue: value});
const number = (value: number) => ({doubleValue: value});

/** What nobody but an admin, or the document's owner, may do. */
const attacks: Attack[] = [
  ["read another user's profile", read(`users/${victimUid}`)],
  ["read another user's cart", read(`carts/${victimUid}`)],
  ["read another user's order", read(`orders/${orderId}`)],
  ["read that order's handover code", read(`orders/${orderId}/private/delivery`)],
  ["list everyone's orders", read("orders")],
  ["list every user", read("users")],
  ["read a product's raw pricing", read("products/apple-1-kg/private/pricing")],
  ["list payments", read("payments")],
  ["list delivery partners", read("deliveryPartners")],
  ["list payout requests", read("withdrawals")],
  [
    "change a product's stock",
    write("products/apple-1-kg?updateMask.fieldPaths=stock", {stock: number(9999)}),
  ],
  [
    "write a product's pricing",
    write("products/apple-1-kg/private/pricing", {mrp: number(1), wholesalePrice: number(1)}),
  ],
  [
    "rewrite an order's total",
    write(`orders/${orderId}?updateMask.fieldPaths=totals`, {
      totals: {mapValue: {fields: {grandTotal: number(1)}}},
    }),
  ],
  [
    "mark an order delivered",
    write(`orders/${orderId}?updateMask.fieldPaths=status`, {status: text("delivered")}),
  ],
  [
    "create a zone",
    write("zones/attack-check-zone", {
      name: text("Attack"),
      centerLat: number(26.9),
      centerLng: number(75.8),
      radiusKm: number(500),
      active: {booleanValue: true},
    }),
  ],
  [
    "resize a zone",
    write("zones/mahesh-nagar?updateMask.fieldPaths=radiusKm", {radiusKm: number(500)}),
  ],
  ["create a coupon", write("coupons/attack-check", {code: text("FREE"), value: number(100)})],
  ["change the delivery fee", write("settings/checkout", {deliveryFee: number(0)})],
  ["approve a wholesaler", call("approveWholesaler", {uid: victimUid})],
  ["approve a delivery partner", call("approveDeliveryPartner", {partnerId: victimUid})],
  ["cancel an order", call("cancelOrder", {orderId, reason: "attack"})],
  ["refund an order", call("processRefund", {orderId, reason: "attack"})],
  ["assign a delivery", call("assignDelivery", {orderId, partnerId: victimUid})],
  ["hand over a pickup", call("completePickup", {orderId, otp: "0000"})],
];

/** What only an outsider with no app account must also be kept from. */
const strangerOnly: Attack[] = [
  ["read the catalogue", read("products")],
  ["read the delivery zones", read("zones")],
  ["read the coupons", read("coupons")],
  ["read the settings", read("settings/checkout")],
];

/** Tries each attack; returns how many got through. */
async function run(who: string, session: Session, list: Attack[]): Promise<number> {
  let breaches = 0;
  for (const [what, attempt] of list) {
    const response = await attempt(session);
    // A callable answers 200 only when it ran; rules answer 403.
    const refused = response.status >= 400;
    if (!refused) breaches++;
    console.log(
      `${refused ? "refused" : "ALLOWED"}  ${who}: ${what}  (HTTP ${response.status})`,
    );
  }
  return breaches;
}

async function main(): Promise<void> {
  let breaches = 0;

  const stranger = await signUpStranger();
  try {
    breaches += await run("stranger", stranger, [...attacks, ...strangerOnly]);
    // An outsider must not be able to give themselves an app account either.
    breaches += await run("stranger", stranger, [
      [
        "create themselves an approved wholesaler profile",
        write(`users/${stranger.uid}`, {
          phone: text("+919000000000"),
          accountType: text("wholesaler"),
          wholesaleApprovalStatus: text("approved"),
        }),
      ],
      [
        "register themselves an approved delivery partner",
        write(`deliveryPartners/${stranger.uid}`, {
          name: text("Attack"),
          phone: text("+919000000000"),
          kycStatus: text("approved"),
        }),
      ],
    ]);
  } finally {
    await deleteAccount(stranger);
  }

  const customer = await signInTestCustomer();
  if (customer) {
    breaches += await run("customer", customer, attacks);
    breaches += await run("customer", customer, [
      [
        "make themselves an approved wholesaler",
        write(`users/${customer.uid}?updateMask.fieldPaths=accountType&updateMask.fieldPaths=wholesaleApprovalStatus`, {
          accountType: text("wholesaler"),
          wholesaleApprovalStatus: text("approved"),
        }),
      ],
    ]);
  } else {
    console.log("skipped  customer: no test phone number on this project");
  }

  if (breaches > 0) {
    throw new Error(`${breaches} attack(s) got through.`);
  }
  console.log("\nEvery attack was refused.");
}

main().catch((error) => {
  console.error(error instanceof Error ? error.message : error);
  process.exit(1);
});
