// Edge Function: Discover Roon servers on LAN (v2+)
// POST /functions/v1/roon/discover

import { serve } from "https://deno.land/std@0.177.0/http/server.ts";
import { getSupabaseClient, handleCors, corsHeaders } from "../_shared/supabase.ts";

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

    // Check user's premium tier (Roon requires Premium or Pro)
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

    // In production, this would use Roon's discovery protocol (RACP/RAAT)
    // For now, return mock data
    const mockServers = [
      {
        id: crypto.randomUUID(),
        name: "Roon Core - Living Room",
        host: "192.168.1.100",
        port: 9100,
        is_active: false,
        discovered_at: new Date().toISOString(),
      },
    ];

    // Save discovered servers
    const { data: savedServers, error } = await supabase
      .from("roon_servers")
      .upsert(
        mockServers.map((s) => ({
          ...s,
          user_id: user.id,
        })),
        { onConflict: "user_id,host,port" }
      )
      .select();

    if (error) {
      console.error("Roon server save error:", error);
    }

    return new Response(
      JSON.stringify({ servers: savedServers || mockServers }),
      { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  } catch (error) {
    console.error("Roon discover error:", error);
    return new Response(
      JSON.stringify({ error: "Internal server error" }),
      { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  }
});