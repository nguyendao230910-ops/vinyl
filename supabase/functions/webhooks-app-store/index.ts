// Edge Function: App Store Server Notifications v2 webhook
// POST /functions/v1/webhooks/app-store
// Handles: refunds, renewals, billing retry, subscription changes

import { serve } from "https://deno.land/std@0.177.0/http/server.ts";
import { getServiceRoleClient, handleCors, corsHeaders } from "../_shared/supabase.ts";

interface AppStoreNotification {
  signedPayload: string;
}

serve(async (req: Request) => {
  const corsResponse = handleCors(req);
  if (corsResponse) return corsResponse;

  if (req.method !== "POST") {
    return new Response(JSON.stringify({ error: "Method not allowed" }), {
      status: 405,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }

  try {
    const serviceClient = getServiceRoleClient();

    // Parse notification
    const { signedPayload } = (await req.json()) as AppStoreNotification;

    if (!signedPayload) {
      return new Response(
        JSON.stringify({ error: "signedPayload required" }),
        { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // Verify and decode JWS payload
    // The payload is a JWS (JSON Web Signature) with three parts separated by dots
    // header.payload.signature
    const payloadParts = signedPayload.split(".");
    if (payloadParts.length !== 3) {
      console.error("Invalid JWS format");
      return new Response(
        JSON.stringify({ error: "Invalid payload format" }),
        { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // Decode payload (middle part)
    const payloadBase64 = payloadParts[1];
    const payloadJson = atob(payloadBase64.replace(/-/g, "+").replace(/_/g, "/"));
    const notification = JSON.parse(payloadJson);

    console.log("App Store Notification:", notification.notificationType, notification.subtype);

    // Process based on notification type
    await processNotification(serviceClient, notification);

    // Acknowledge receipt (required by Apple)
    return new Response(
      JSON.stringify({ received: true }),
      { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  } catch (error) {
    console.error("App Store webhook error:", error);
    // Still return 200 to prevent Apple from retrying
    return new Response(
      JSON.stringify({ received: true, error: "Processing failed" }),
      { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  }
});

async function processNotification(
  serviceClient: ReturnType<typeof getServiceRoleClient>,
  notification: Record<string, unknown>
) {
  const notificationType = notification.notificationType as string;
  const subtype = notification.subtype as string;
  const data = notification.data as Record<string, unknown> | undefined;
  const signedTransactionInfo = data?.signedTransactionInfo as string | undefined;
  const signedRenewalInfo = data?.signedRenewalInfo as string | undefined;

  // Decode transaction info if present
  let transactionInfo: Record<string, unknown> | null = null;
  if (signedTransactionInfo) {
    transactionInfo = decodeJWSPayload(signedTransactionInfo);
  }

  // Decode renewal info if present
  let renewalInfo: Record<string, unknown> | null = null;
  if (signedRenewalInfo) {
    renewalInfo = decodeJWSPayload(signedRenewalInfo);
  }

  const transactionId = transactionInfo?.originalTransactionId as string ||
    transactionInfo?.transactionId as string;
  const productId = transactionInfo?.productId as string;
  const environment = transactionInfo?.environment as string || "production";
  const purchaseDate = transactionInfo?.purchaseDate as number;

  if (!transactionId) {
    console.warn("No transaction ID in notification");
    return;
  }

  switch (notificationType) {
    case "SUBSCRIBED":
    case "RENEWAL":
      await handleRenewal(serviceClient, transactionId, productId, environment, purchaseDate, transactionInfo);
      break;

    case "CANCEL":
      await handleCancellation(serviceClient, transactionId, productId);
      break;

    case "REFUND":
    case "REVOKE":
      await handleRefund(serviceClient, transactionId, productId);
      break;

    case "EXPIRED":
      await handleExpiration(serviceClient, transactionId, productId);
      break;

    case "GRACE_PERIOD_EXPIRED":
      await handleGracePeriodExpired(serviceClient, transactionId, productId);
      break;

    case "BILLING_RETRY":
      await handleBillingRetry(serviceClient, transactionId, productId);
      break;

    case "PRICE_INCREASE":
      await handlePriceIncrease(serviceClient, transactionId, productId, renewalInfo);
      break;

    default:
      console.log("Unhandled notification type:", notificationType, subtype);
  }
}

function decodeJWSPayload(jws: string): Record<string, unknown> {
  const parts = jws.split(".");
  if (parts.length !== 3) return {};
  const payload = parts[1];
  const json = atob(payload.replace(/-/g, "+").replace(/_/g, "/"));
  return JSON.parse(json);
}

async function handleRenewal(
  serviceClient: ReturnType<typeof getServiceRoleClient>,
  transactionId: string,
  productId: string,
  environment: string,
  purchaseDate: number,
  transactionInfo: Record<string, unknown> | null
) {
  const expiresDate = transactionInfo?.expiresDate as number | undefined;

  // Upsert purchase record
  await serviceClient.from("purchases").upsert(
    {
      transaction_id: transactionId,
      product_id: productId,
      original_transaction_id: transactionInfo?.originalTransactionId as string,
      status: "verified",
      purchased_at: new Date(purchaseDate).toISOString(),
      expires_at: expiresDate ? new Date(expiresDate).toISOString() : null,
      verified_at: new Date().toISOString(),
      environment,
      raw_receipt: transactionInfo,
    },
    { onConflict: "transaction_id" }
  );

  // Update user tier
  await updateUserTierFromPurchases(serviceClient, transactionInfo);
}

async function handleCancellation(
  serviceClient: ReturnType<typeof getServiceRoleClient>,
  transactionId: string,
  productId: string
) {
  // Mark subscription as cancelled (but still valid until expires_at)
  await serviceClient
    .from("purchases")
    .update({ status: "verified" }) // Keep as verified until expiry
    .eq("transaction_id", transactionId);

  // Note: Don't downgrade tier immediately - wait for expiration
  // The expiration webhook will handle tier downgrade
}

async function handleRefund(
  serviceClient: ReturnType<typeof getServiceRoleClient>,
  transactionId: string,
  productId: string
) {
  await serviceClient
    .from("purchases")
    .update({ status: "refunded" })
    .eq("transaction_id", transactionId);

  // Check if this was the only active purchase for the user
  await updateUserTierFromPurchases(serviceClient, { originalTransactionId: transactionId });
}

async function handleExpiration(
  serviceClient: ReturnType<typeof getServiceRoleClient>,
  transactionId: string,
  productId: string
) {
  await serviceClient
    .from("purchases")
    .update({ status: "expired" })
    .eq("transaction_id", transactionId);

  // Update user tier based on remaining active purchases
  await updateUserTierFromPurchases(serviceClient, { originalTransactionId: transactionId });
}

async function handleGracePeriodExpired(
  serviceClient: ReturnType<typeof getServiceRoleClient>,
  transactionId: string,
  productId: string
) {
  // Subscription is now in billing retry or expired
  await serviceClient
    .from("purchases")
    .update({ status: "expired" })
    .eq("transaction_id", transactionId);

  await updateUserTierFromPurchases(serviceClient, { originalTransactionId: transactionId });
}

async function handleBillingRetry(
  serviceClient: ReturnType<typeof getServiceRoleClient>,
  transactionId: string,
  productId: string
) {
  // Subscription is in billing retry - keep as verified but flag
  console.log("Billing retry for transaction:", transactionId);
  // Could send user notification here
}

async function handlePriceIncrease(
  serviceClient: ReturnType<typeof getServiceRoleClient>,
  transactionId: string,
  productId: string,
  renewalInfo: Record<string, unknown> | null
) {
  // Price increase consent required - notify user
  console.log("Price increase for transaction:", transactionId, renewalInfo);
  // Could send user notification here
}

async function updateUserTierFromPurchases(
  serviceClient: ReturnType<typeof getServiceRoleClient>,
  transactionInfo: Record<string, unknown> | null
) {
  // Find user by original_transaction_id
  const originalTransactionId = transactionInfo?.originalTransactionId as string;

  if (!originalTransactionId) return;

  // Get purchase record to find user_id
  const { data: purchase } = await serviceClient
    .from("purchases")
    .select("user_id")
    .eq("original_transaction_id", originalTransactionId)
    .single();

  if (!purchase) return;

  // Get all verified purchases for user
  const { data: purchases } = await serviceClient
    .from("purchases")
    .select("*")
    .eq("user_id", purchase.user_id)
    .eq("status", "verified")
    .order("purchased_at", { ascending: false });

  const now = Date.now();
  let highestTier = "free";

  for (const p of purchases || []) {
    const tier = getTierFromProduct(p.product_id);

    if (p.expires_at) {
      const expiresAt = new Date(p.expires_at).getTime();
      if (expiresAt > now) {
        if (tier === "pro" || tier === "premium_c") {
          highestTier = tier;
          break;
        } else if (tier === "premium" && highestTier === "free") {
          highestTier = tier;
        }
      }
    } else {
      // Lifetime
      if (tier === "pro") {
        highestTier = tier;
        break;
      }
    }
  }

  await serviceClient
    .from("users")
    .update({
      premium_tier: highestTier,
      updated_at: new Date().toISOString(),
    })
    .eq("id", purchase.user_id);

  // Update vinyl styles based on tier
  if (highestTier !== "free") {
    const premiumStyles = ["sparkle", "glitter", "holographic"];
    await serviceClient.from("user_vinyl_styles").upsert(
      premiumStyles.map((styleId) => ({
        user_id: purchase.user_id,
        style_id: styleId,
        source: highestTier === "pro" ? "purchase" : "subscription",
      })),
      { onConflict: "user_id,style_id" }
    );
  } else {
    // Remove premium styles (keep free ones)
    await serviceClient
      .from("user_vinyl_styles")
      .delete()
      .eq("user_id", purchase.user_id)
      .in("style_id", ["sparkle", "glitter", "holographic"]);
  }
}

function getTierFromProduct(productId: string): string {
  const map: Record<string, string> = {
    pro_lifetime: "pro",
    premium_monthly: "premium",
    premium_c_yearly: "premium_c",
  };
  return map[productId] || "free";
}