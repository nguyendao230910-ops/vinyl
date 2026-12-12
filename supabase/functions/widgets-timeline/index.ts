// Edge Function: WidgetKit timeline entries (called by iOS via service role)
// GET /functions/v1/widgets/timeline?user_id=&size=medium

import { serve } from "https://deno.land/std@0.177.0/http/server.ts";
import { getServiceRoleClient, handleCors, corsHeaders } from "../_shared/supabase.ts";

interface WidgetTimelineEntry {
  date: string;
  track: TrackData | null;
  is_playing: boolean;
  progress: number;
  vinyl_style_id: string;
  size: string;
  style: string;
  background_type: string;
  background_color: string | null;
  show_artwork: boolean;
  show_controls: boolean;
}

interface TrackData {
  id: string;
  service_id: string;
  service: string;
  title: string;
  artist: string;
  album_title: string | null;
  artwork_url: string | null;
  duration_ms: number;
}

serve(async (req: Request) => {
  const corsResponse = handleCors(req);
  if (corsResponse) return corsResponse;

  if (req.method !== "GET") {
    return new Response(JSON.stringify({ error: "Method not allowed" }), {
      status: 405,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }

  try {
    const serviceClient = getServiceRoleClient();

    const url = new URL(req.url);
    const userId = url.searchParams.get("user_id");
    const size = url.searchParams.get("size") || "medium";

    if (!userId) {
      return new Response(
        JSON.stringify({ error: "user_id required" }),
        { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // Fetch widget config
    const { data: widgetConfig } = await serviceClient
      .from("widget_configs")
      .select("*")
      .eq("user_id", userId)
      .eq("size", size)
      .single();

    // Fetch user's current playback state (from sync_state or real-time)
    // In production, this would read from a real-time playback state table
    const playbackState = await getCurrentPlaybackState(serviceClient, userId);

    // Fetch user's preferred vinyl style
    const { data: userProfile } = await serviceClient
      .from("users")
      .select("vinyl_style_id, premium_tier")
      .eq("id", userId)
      .single();

    // Determine available vinyl style
    const vinylStyle = widgetConfig?.vinyl_style_id || userProfile?.vinyl_style_id || "liquid";

    // Generate timeline entries for next 8 hours (WidgetKit budget: 40-60 refreshes/day)
    // We generate entries every 30 minutes = 16 entries per 8 hours
    const entries: WidgetTimelineEntry[] = [];
    const now = new Date();
    const baseProgress = playbackState?.progress || 0;
    const isPlaying = playbackState?.is_playing || false;

    for (let i = 0; i < 16; i++) {
      const date = new Date(now.getTime() + i * 30 * 60 * 1000); // Every 30 minutes

      // Progress advances if playing
      let progress = baseProgress;
      if (isPlaying) {
        progress = Math.min(1, baseProgress + i * 0.03125); // ~3.2% per 30 min
      }

      entries.push({
        date: date.toISOString(),
        track: playbackState?.track || null,
        is_playing: isPlaying,
        progress,
        vinyl_style_id: vinylStyle,
        size,
        style: widgetConfig?.style || "classic",
        background_type: widgetConfig?.background_type || "blur",
        background_color: widgetConfig?.background_color || null,
        show_artwork: widgetConfig?.show_artwork ?? true,
        show_controls: widgetConfig?.show_controls ?? true,
      });
    }

    return new Response(
      JSON.stringify({ entries }),
      { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  } catch (error) {
    console.error("Widget timeline error:", error);
    return new Response(
      JSON.stringify({ error: "Internal server error" }),
      { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  }
});

async function getCurrentPlaybackState(
  serviceClient: ReturnType<typeof getServiceRoleClient>,
  userId: string
): Promise<{ track: TrackData | null; is_playing: boolean; progress: number } | null> {
  // In production, this would read from a real-time playback state table
  // For now, fetch latest track from sync_state as fallback

  const { data: syncState } = await serviceClient
    .from("sync_state")
    .select("tracks")
    .eq("user_id", userId)
    .single();

  if (syncState?.tracks) {
    const tracks = syncState.tracks as TrackData[];
    if (tracks.length > 0) {
      // Return first track as placeholder
      return {
        track: tracks[0],
        is_playing: false,
        progress: 0,
      };
    }
  }

  return null;
}