// Edge Function: Restore all transactions for user
// POST /functions/v1/purchases/restore

import { serve } from "https://deno.land/std@0.177.0/http/server.ts";
import { getSupabaseClient, getServiceRoleClient, handleCors, corsHeaders } from "../_shared/supabase.ts";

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

    // In a real implementation, this would call App Store Server API
    // to get all transactions for the user's App Account Token
    // For now, return existing verified purchases

    const { data: purchases, error } = await serviceClient
      .from("purchases")
      .select("*")
      .eq("user_id", user.id)
      .eq("status", "verified")
      .order("purchased_at", { ascending: false });

    if (error) {
      console.error("Purchases fetch error:", error);
      return new Response(
        JSON.stringify({ error: "Failed to fetch purchases" }),
        { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // Determine highest tier from verified purchases
    let highestTier = "free";
    const activeSubscriptions: string[] = [];
    const now = Date.now();

    for (const purchase of purchases || []) {
      const tier = PRODUCT_TIER_MAP[purchase.product_id] || "free";

      // Check if subscription is still active
      if (purchase.expires_at) {
        const expiresAt = new Date(purchase.expires_at).getTime();
        if (expiresAt > now) {
          activeSubscriptions.push(purchase.product_id);
          if (tier === "pro" || tier === "premium_c") {
            highestTier = tier;
          } else if (tier === "premium" && highestTier === "free") {
            highestTier = tier;
          }
        }
      } else {
        // Lifetime purchase
        if (tier === "pro") {
          highestTier = tier;
        }
      }
    }

    // Update user tier
    await serviceClient
      .from("users")
      .update({
        premium_tier: highestTier,
        updated_at: new Date().toISOString(),
      })
      .eq("id", user.id);

    // Grant premium styles based on active tier
    if (highestTier !== "free") {
      const premiumStyles = ["sparkle", "glitter", "holographic"];
      await serviceClient.from("user_vinyl_styles").upsert(
        premiumStyles.map((styleId) => ({
          user_id: user.id,
          style_id: styleId,
          source: highestTier === "pro" ? "purchase" : "subscription",
        })),
        { onConflict: "user_id,style_id" }
      );
    }

    return new Response(
      JSON.stringify({
        restored: purchases || [],
        tier: highestTier,
        active_subscriptions: activeSubscriptions,
      }),
      { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  } catch (error) {
    console.error("Purchase restore error:", error);
    return new Response(
      JSON.stringify({ error: "Internal server error" }),
      { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  }
});