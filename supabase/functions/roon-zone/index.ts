// Edge Function: Set active Roon zone
// POST /functions/v1/roon/zone
// Body: { server_id: string, zone_id: string }

import { serve } from "https://deno.land/std@0.177.0/http/server.ts";
import { getSupabaseClient, handleCors, corsHeaders } from "../_shared/supabase.ts";

interface RoonZoneRequest {
  server_id: string;
  zone_id: string;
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
    const supabase = getSupabaseClient(req);

    // Get authenticated user
    const { data: { user }, error: authError } = await supabase.auth.getUser();
    if (authError || !user) {
      return new Response(
        JSON.stringify({ error: "Unauthorized" }),
        { status: 401, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    const { server_id, zone_id } = (await req.json()) as RoonZoneRequest;

    if (!server_id || !zone_id) {
      return new Response(
        JSON.stringify({ error: "server_id and zone_id required" }),
        { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // Verify server belongs to user
    const { data: server, error: serverError } = await supabase
      .from("roon_servers")
      .select("*")
      .eq("id", server_id)
      .eq("user_id", user.id)
      .single();

    if (serverError || !server) {
      return new Response(
        JSON.stringify({ error: "Server not found" }),
        { status: 404, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // Check premium tier
    const { data: userProfile } = await supabase
      .from("users")
      .select("premium_tier")
      .eq("id", user.id)
      .single();

    if (!userProfile || (userProfile.premium_tier !== "pro" && userProfile.premium_tier !== "premium_c")) {
      return new Response(
        JSON.stringify({ error: "Roon integration requires Pro or Premium C tier" }),
        { status: 403, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // In production, this would call Roon API to set active zone
    // For now, update local database

    // Clear previous selected zone for this server
    await supabase
      .from("roon_zones")
      .update({ status: "discovered", updated_at: new Date().toISOString() })
      .eq("server_id", server_id)
      .eq("status", "selected");

    // Set new zone as selected
    await supabase.from("roon_zones").upsert(
      {
        server_id,
        zone_id,
        name: `Zone ${zone_id}`,
        status: "selected",
        updated_at: new Date().toISOString(),
      },
      { onConflict: "server_id,zone_id" }
    );

    // Update user's active zone
    await supabase
      .from("users")
      .update({
        roon_server_id: server_id,
        roon_zone_id: zone_id,
        updated_at: new Date().toISOString(),
      })
      .eq("id", user.id);

    return new Response(
      JSON.stringify({ success: true }),
      { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  } catch (error) {
    console.error("Roon zone error:", error);
    return new Response(
      JSON.stringify({ error: "Internal server error" }),
      { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  }
});