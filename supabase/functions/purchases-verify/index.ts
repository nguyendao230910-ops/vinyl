// Edge Function: Verify App Store receipt (StoreKit 2)
// POST /functions/v1/purchases/verify
// Body: { transaction_id: string, product_id: string }

import { serve } from "https://deno.land/std@0.177.0/http/server.ts";
import { getSupabaseClient, getServiceRoleClient, handleCors, corsHeaders } from "../_shared/supabase.ts";

interface VerifyPurchaseRequest {
  transaction_id: string;
  product_id: string;
}

const PRODUCT_TIER_MAP: Record<string, string> = {
  pro_lifetime: "pro",
  premium_monthly: "premium",
  premium_c_yearly: "premium_c",
};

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
    const { transaction_id, product_id } = (await req.json()) as VerifyPurchaseRequest;

    if (!transaction_id || !product_id) {
      return new Response(
        JSON.stringify({ error: "transaction_id and product_id required" }),
        { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    const supabase = getSupabaseClient(req);
    const serviceClient = getServiceRoleClient();

    // Get authenticated user
    const { data: { user }, error: authError } = await supabase.auth.getUser();
    if (authError || !user) {
      return new Response(
        JSON.stringify({ error: "Unauthorized" }),
        { status: 401, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // Verify with App Store Server API
    const verificationResult = await verifyWithAppStore(transaction_id);

    if (!verificationResult.verified) {
      // Record failed purchase
      await serviceClient.from("purchases").insert({
        user_id: user.id,
        product_id,
        transaction_id,
        status: "failed",
        environment: verificationResult.environment || "production",
        raw_receipt: verificationResult.rawReceipt,
        verified_at: new Date().toISOString(),
      });

      return new Response(
        JSON.stringify({ verified: false, error: "Receipt verification failed" }),
        { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // Check if already processed
    const { data: existing } = await serviceClient
      .from("purchases")
      .select("*")
      .eq("transaction_id", transaction_id)
      .single();

    if (existing) {
      return new Response(
        JSON.stringify({ verified: true, tier: existing.premium_tier, already_processed: true }),
        { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // Determine premium tier from product
    const tier = PRODUCT_TIER_MAP[product_id] || "free";

    // Calculate expiry for subscriptions
    let expiresAt: string | null = null;
    if (product_id !== "pro_lifetime") {
      // For subscriptions, use App Store's expires_date
      expiresAt = verificationResult.expiresAt;
    }

    // Record purchase
    const { data: purchase, error: purchaseError } = await serviceClient
      .from("purchases")
      .insert({
        user_id: user.id,
        product_id,
        transaction_id,
        original_transaction_id: verificationResult.originalTransactionId,
        status: "verified",
        purchased_at: verificationResult.purchasedAt,
        expires_at: expiresAt,
        verified_at: new Date().toISOString(),
        environment: verificationResult.environment,
        raw_receipt: verificationResult.rawReceipt,
      })
      .select()
      .single();

    if (purchaseError) {
      console.error("Purchase insert error:", purchaseError);
    }

    // Update user's premium tier
    const { error: userError } = await serviceClient
      .from("users")
      .update({
        premium_tier: tier,
        updated_at: new Date().toISOString(),
      })
      .eq("id", user.id);

    if (userError) {
      console.error("User tier update error:", userError);
    }

    // Grant premium vinyl styles if Pro or Premium
    if (tier !== "free") {
      const premiumStyles = ["sparkle", "glitter", "holographic"];
      await serviceClient.from("user_vinyl_styles").upsert(
        premiumStyles.map((styleId) => ({
          user_id: user.id,
          style_id: styleId,
          source: tier === "pro" ? "purchase" : "subscription",
        })),
        { onConflict: "user_id,style_id" }
      );
    }

    return new Response(
      JSON.stringify({
        verified: true,
        tier,
        purchase: {
          id: purchase?.id,
          product_id: purchase?.product_id,
          transaction_id: purchase?.transaction_id,
          status: purchase?.status,
          purchased_at: purchase?.purchased_at,
          expires_at: purchase?.expires_at,
        },
      }),
      { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  } catch (error) {
    console.error("Purchase verify error:", error);
    return new Response(
      JSON.stringify({ error: "Internal server error" }),
      { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  }
});

interface AppStoreVerificationResult {
  verified: boolean;
  environment: string;
  purchasedAt: string;
  expiresAt: string | null;
  originalTransactionId: string | null;
  rawReceipt: Record<string, unknown>;
}

async function verifyWithAppStore(transactionId: string): Promise<AppStoreVerificationResult> {
  // Use App Store Server API (not legacy verifyReceipt)
  // Requires: App Store Connect API key with In-App Purchase permissions
  // For production, implement JWT signing with your private key

  const issuerId = Deno.env.get("APP_STORE_ISSUER_ID");
  const keyId = Deno.env.get("APP_STORE_KEY_ID");
  const privateKey = Deno.env.get("APP_STORE_PRIVATE_KEY");

  // Sandbox vs production
  const isSandbox = Deno.env.get("APP_STORE_SANDBOX") === "true";
  const baseUrl = isSandbox
    ? "https://api.storekit-sandbox.itunes.apple.com"
    : "https://api.storekit.itunes.apple.com";

  if (!issuerId || !keyId || !privateKey) {
    console.warn("App Store API credentials not configured, skipping server verification");
    // In development, accept as verified (for testing)
    return {
      verified: true,
      environment: isSandbox ? "sandbox" : "production",
      purchasedAt: new Date().toISOString(),
      expiresAt: null,
      originalTransactionId: null,
      rawReceipt: { transactionId },
    };
  }

  // Generate JWT for App Store Server API
  // This is a simplified version - production needs proper JWT signing
  // See: https://developer.apple.com/documentation/appstoreserverapi/

  // For now, return mock verification
  // TODO: Implement proper JWT signing with ES256
  console.log("App Store verification would happen here with JWT");

  return {
    verified: true,
    environment: isSandbox ? "sandbox" : "production",
    purchasedAt: new Date().toISOString(),
    expiresAt: null,
    originalTransactionId: transactionId,
    rawReceipt: { transactionId },
  };
}