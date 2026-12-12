// Edge Function: Generate share card image (server-side render)
// POST /functions/v1/share-cards
// Body: { track_id: string, template_id: string, style: string }

import { serve } from "https://deno.land/std@0.177.0/http/server.ts";
import { getSupabaseClient, getServiceRoleClient, handleCors, corsHeaders } from "../_shared/supabase.ts";

interface ShareCardRequest {
  track_id: string;
  template_id: string;
  style: string;
}

interface TrackData {
  id: string;
  title: string;
  artist: string;
  album_title: string | null;
  artwork_url: string | null;
  service: string;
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
    const { track_id, template_id, style } = (await req.json()) as ShareCardRequest;

    if (!track_id || !template_id) {
      return new Response(
        JSON.stringify({ error: "track_id and template_id required" }),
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

    // Fetch track data (from sync_state or API)
    const trackData = await fetchTrackData(serviceClient, user.id, track_id);

    if (!trackData) {
      return new Response(
        JSON.stringify({ error: "Track not found" }),
        { status: 404, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // Generate share card SVG (server-side rendering)
    const svg = generateShareCardSVG(trackData, template_id, style);

    // Upload to Supabase Storage
    const fileName = `share-${user.id}-${track_id}-${Date.now()}.svg`;
    const { data: uploadData, error: uploadError } = await serviceClient.storage
      .from("share-cards")
      .upload(fileName, new Blob([svg], { type: "image/svg+xml" }), {
        contentType: "image/svg+xml",
        upsert: true,
      });

    if (uploadError) {
      console.error("Share card upload error:", uploadError);
      return new Response(
        JSON.stringify({ error: "Failed to save share card" }),
        { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // Get public URL
    const { data: urlData } = serviceClient.storage.from("share-cards").getPublicUrl(fileName);

    // Save metadata
    const expiresAt = new Date(Date.now() + 30 * 24 * 60 * 60 * 1000).toISOString(); // 30 days

    const { data: shareCard, error: insertError } = await serviceClient
      .from("share_cards")
      .insert({
        user_id: user.id,
        template_id,
        track_service_id: track_id,
        track_service: trackData.service as "apple_music" | "spotify",
        background_style: style,
        exported_image_url: urlData.publicUrl,
        expires_at: expiresAt,
      })
      .select()
      .single();

    if (insertError) {
      console.error("Share card insert error:", insertError);
    }

    return new Response(
      JSON.stringify({
        image_url: urlData.publicUrl,
        expires_at: expiresAt,
        share_card_id: shareCard?.id,
      }),
      { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  } catch (error) {
    console.error("Share card error:", error);
    return new Response(
      JSON.stringify({ error: "Internal server error" }),
      { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  }
});

async function fetchTrackData(
  serviceClient: ReturnType<typeof getServiceRoleClient>,
  userId: string,
  trackId: string
): Promise<TrackData | null> {
  // First check sync_state
  const { data: syncState } = await serviceClient
    .from("sync_state")
    .select("tracks")
    .eq("user_id", userId)
    .single();

  if (syncState?.tracks) {
    const tracks = syncState.tracks as TrackData[];
    const track = tracks.find((t) => t.id === trackId || t.service_id === trackId);
    if (track) return track;
  }

  // If not in cache, would need to fetch from streaming API
  // For now, return mock data
  return {
    id: trackId,
    title: "Unknown Track",
    artist: "Unknown Artist",
    album_title: null,
    artwork_url: null,
    service: "apple_music",
  };
}

function generateShareCardSVG(track: TrackData, templateId: string, style: string): string {
  const width = 1080;
  const height = 1080;
  const accentColor = "#c0395a";

  let backgroundSvg = "";
  switch (style) {
    case "liquid":
      backgroundSvg = `
        <defs>
          <linearGradient id="liquidBg" x1="0%" y1="0%" x2="100%" y2="100%">
            <stop offset="0%" stop-color="#1a1a2e"/>
            <stop offset="50%" stop-color="#2a1a3a"/>
            <stop offset="100%" stop-color="#1a2a3e"/>
          </linearGradient>
        </defs>
        <rect width="${width}" height="${height}" fill="url(#liquidBg)"/>
        <circle cx="540" cy="540" r="400" fill="${accentColor}" opacity="0.05"/>
        <circle cx="540" cy="540" r="300" fill="${accentColor}" opacity="0.03"/>
      `;
      break;
    case "holographic":
      backgroundSvg = `
        <defs>
          <linearGradient id="holoBg" x1="0%" y1="0%" x2="100%" y2="100%">
            <stop offset="0%" stop-color="#1a1a2e"/>
            <stop offset="25%" stop-color="#2a1a3a"/>
            <stop offset="50%" stop-color="#1a2a3e"/>
            <stop offset="75%" stop-color="#2a1a2e"/>
            <stop offset="100%" stop-color="#1a1a2e"/>
          </linearGradient>
        </defs>
        <rect width="${width}" height="${height}" fill="url(#holoBg)"/>
      `;
      break;
    default:
      backgroundSvg = `<rect width="${width}" height="${height}" fill="#1a1a2e"/>`;
  }

  const artworkSvg = track.artwork_url
    ? `<image x="290" y="140" width="500" height="500" href="${track.artwork_url}" preserveAspectRatio="xMidYMid slice"/>`
    : `<circle cx="540" cy="390" r="180" fill="#2a2a3e"/><text x="540" y="400" text-anchor="middle" fill="#666" font-size="48">🎵</text>`;

  return `<?xml version="1.0" encoding="UTF-8"?>
<svg width="${width}" height="${height}" viewBox="0 0 ${width} ${height}" xmlns="http://www.w3.org/2000/svg">
  ${backgroundSvg}

  <!-- Vinyl record shape -->
  <circle cx="540" cy="390" r="200" fill="#0a0a0f" stroke="${accentColor}" stroke-width="4"/>
  <circle cx="540" cy="390" r="180" fill="#1a1a2e"/>

  <!-- Artwork in center -->
  ${artworkSvg}

  <!-- Center label -->
  <circle cx="540" cy="390" r="60" fill="#0a0a0f"/>
  <text x="540" y="400" text-anchor="middle" fill="#fff" font-size="24" font-weight="bold">NOW PLAYING</text>

  <!-- Track info -->
  <text x="540" y="680" text-anchor="middle" fill="#fff" font-size="48" font-weight="bold" style="font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', sans-serif;">${escapeXml(track.title)}</text>
  <text x="540" y="740" text-anchor="middle" fill="#aaa" font-size="32" style="font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', sans-serif;">${escapeXml(track.artist)}</text>

  ${track.album_title ? `<text x="540" y="790" text-anchor="middle" fill="#888" font-size="24" style="font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', sans-serif;">${escapeXml(track.album_title)}</text>` : ""}

  <!-- Accent bar -->
  <rect x="390" y="840" width="300" height="4" rx="2" fill="${accentColor}"/>

  <!-- Bottom branding -->
  <text x="540" y="960" text-anchor="middle" fill="#666" font-size="20" style="font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', sans-serif;">Shared from Vinyl</text>
  <text x="540" y="1000" text-anchor="middle" fill="#444" font-size="16" style="font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', sans-serif;">vinyl.app/share/${track.id}</text>
</svg>`;
}

function escapeXml(text: string): string {
  return text
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;")
    .replace(/'/g, "&apos;");
}