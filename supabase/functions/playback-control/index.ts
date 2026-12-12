// Edge Function: Proxy playback command to streaming SDK
// POST /functions/v1/playback/control
// Body: { action: "play"|"pause"|"next"|"prev"|"seek", track_id?, position_ms? }
// Note: Most playback control happens on-device via MusicKit/Spotify SDK.
// This function is for cross-device sync and remote control scenarios.

import { serve } from "https://deno.land/std@0.177.0/http/server.ts";
import { getSupabaseClient, handleCors, corsHeaders } from "../_shared/supabase.ts";

interface PlaybackControlRequest {
  action: "play" | "pause" | "next" | "prev" | "seek";
  track_id?: string;
  position_ms?: number;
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

    const { action, track_id, position_ms } = (await req.json()) as PlaybackControlRequest;

    if (!action) {
      return new Response(
        JSON.stringify({ error: "action required" }),
        { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // Get user's preferred service
    const { data: userProfile } = await supabase
      .from("users")
      .select("preferred_service")
      .eq("id", user.id)
      .single();

    const service = userProfile?.preferred_service || "apple_music";

    // In production, this would:
    // 1. For Apple Music: Use MusicKit JS on server (limited) or send push to device
    // 2. For Spotify: Use Spotify Web API to control playback
    // 3. For Roon: Use Roon API to control zone

    // For now, return success with mock position
    let positionMs = position_ms || 0;

    if (action === "seek" && position_ms !== undefined) {
      positionMs = position_ms;
    }

    // Log playback action for analytics/sync
    await supabase.from("analytics_events").insert({
      user_id: user.id,
      event_name: `playback_${action}`,
      properties: {
        track_id: track_id || "",
        position_ms: positionMs.toString(),
        service,
      },
    });

    return new Response(
      JSON.stringify({
        success: true,
        position_ms: positionMs,
        action,
      }),
      { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  } catch (error) {
    console.error("Playback control error:", error);
    return new Response(
      JSON.stringify({ error: "Internal server error" }),
      { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  }
});