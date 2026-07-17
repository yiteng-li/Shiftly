/**
 * APNs (Apple Push Notification service) helper.
 * Uses HTTP/2 via fetch with a JWT signed by an APNs auth key (`.p8` file).
 *
 * Prerequisites:
 *   1. Create an APNs key in your Apple Developer account (Certificates > Keys).
 *   2. Store the key contents and key ID as Supabase secrets:
 *      - `APNS_KEY_ID`    (e.g. "ABC123DEFG")
 *      - `APNS_TEAM_ID`   (your Apple Team ID)
 *      - `APNS_AUTH_KEY`  (the raw `.p8` private key, including -----BEGIN and -----END lines)
 *      - `APNS_TOPIC`     (your app's bundle ID, e.g. "com.shiftly.app")
 */

const APNS_KEY_ID = Deno.env.get("APNS_KEY_ID")!;
const APNS_TEAM_ID = Deno.env.get("APNS_TEAM_ID")!;
const APNS_AUTH_KEY = Deno.env.get("APNS_AUTH_KEY")!;
const APNS_TOPIC = Deno.env.get("APNS_TOPIC")!;

// Use sandbox for development, production otherwise
const APNS_HOST = Deno.env.get("APNS_ENVIRONMENT") === "production"
  ? "https://api.push.apple.com"
  : "https://api.sandbox.push.apple.com";

interface ApnsPayload {
  aps: {
    alert: {
      title: string;
      body: string;
    };
    sound?: string;
    badge?: number;
    "content-available"?: 1;
  };
  data?: Record<string, string>;
}

/**
 * Signs a JWT for APNs using ES256.
 * Deno's built-in `crypto.subtle` does not natively support ES256 with a raw P-8 key,
 * so we use the `jose` library.
 */
async function createApnsJwt(): Promise<string> {
  const { SignJWT, importPKCS8 } = await import("https://deno.land/x/jose@v5.2.0/index.ts");

  const privateKey = await importPKCS8(APNS_AUTH_KEY, "ES256");

  return await new SignJWT({})
    .setProtectedHeader({ alg: "ES256", kid: APNS_KEY_ID })
    .setIssuer(APNS_TEAM_ID)
    .setIssuedAt()
    .setExpirationTime("1h")
    .sign(privateKey);
}

/**
 * Sends a push notification to a single device via APNs.
 */
export async function sendPushNotification(
  pushToken: string,
  title: string,
  body: string,
  data?: Record<string, string>,
): Promise<boolean> {
  const jwt = await createApnsJwt();

  const payload: ApnsPayload = {
    aps: {
      alert: { title, body },
      sound: "default",
    },
    data,
  };

  const response = await fetch(`${APNS_HOST}/3/device/${pushToken}`, {
    method: "POST",
    headers: {
      "authorization": `bearer ${jwt}`,
      "apns-topic": APNS_TOPIC,
      "apns-push-type": "alert",
      "content-type": "application/json",
    },
    body: JSON.stringify(payload),
  });

  if (!response.ok) {
    const errorBody = await response.text();
    console.error(`APNs error (${response.status}): ${errorBody}`);
    return false;
  }

  return true;
}

/**
 * Sends the same notification to multiple device tokens in parallel.
 */
export async function sendPushNotifications(
  pushTokens: string[],
  title: string,
  body: string,
  data?: Record<string, string>,
): Promise<number> {
  const results = await Promise.allSettled(
    pushTokens.map((token) => sendPushNotification(token, title, body, data)),
  );
  return results.filter((r) => r.status === "fulfilled" && r.value).length;
}
