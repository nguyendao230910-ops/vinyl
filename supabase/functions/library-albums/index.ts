// Edge Function: Fetch cached albums (with optional refresh)
// GET /functions/v1/library/albums?refresh=true&service=apple_music

import { serve } from "https://deno.land/std@0.177.0/http/server.ts";
import { getSupabaseClient, handleCors, corsHeaders } from "../_shared/supabase.ts";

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
    const supabase = getSupabaseClient(req);

    // Get authenticated user
    const { data: { user }, error: authError } = await supabase.auth.getUser();
    if (authError || !user) {
      return new Response(
        JSON.stringify({ error: "Unauthorized" }),
        { status: 401, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    const url = new URL(req.url);
    const refresh = url.searchParams.get("refresh") === "true";
    const service = url.searchParams.get("service") || "apple_music";

    // Get user's preferred service
    const { data: userProfile } = await supabase
      .from("users")
      .select("preferred_service, apple_music_token, spotify_access_token, spotify_refresh_token, spotify_token_expires_at")
      .eq("id", user.id)
      .single();

    const activeService = (userProfile?.preferred_service as string) || service;

    // Check sync state for cached data
    const { data: syncState } = await supabase
      .from("sync_state")
      .select("albums, last_full_sync_at, last_incremental_sync_at")
      .eq("user_id", user.id)
      .single();

    const cachedAlbums = syncState?.albums || [];
    const lastSync = syncState?.last_full_sync_at;

    // If not forcing refresh and we have recent cache (< 1 hour), return cached
    if (!refresh && lastSync) {
      const lastSyncTime = new Date(lastSync).getTime();
      const now = Date.now();
      if (now - lastSyncTime < 60 * 60 * 1000) { // 1 hour
        return new Response(
          JSON.stringify({
            albums: cachedAlbums,
            synced_at: lastSync,
            from_cache: true,
          }),
          { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
        );
      }
    }

    // Need to refresh from streaming API
    let albums: unknown[] = [];

    if (activeService === "apple_music") {
      const musicToken = userProfile?.apple_music_token;
      if (musicToken) {
        albums = await fetchAppleMusicAlbums(musicToken);
      }
    } else if (activeService === "spotify") {
      const accessToken = await getValidSpotifyToken(supabase, user.id, userProfile);
      if (accessToken) {
        albums = await fetchSpotifyAlbums(accessToken);
      }
    }

    // Update sync state
    await supabase.from("sync_state").upsert({
      user_id: user.id,
      service: activeService,
      albums,
      last_full_sync_at: new Date().toISOString(),
      sync_status: "idle",
      sync_error: null,
      updated_at: new Date().toISOString(),
    });

    return new Response(
      JSON.stringify({
        albums,
        synced_at: new Date().toISOString(),
        from_cache: false,
      }),
      { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  } catch (error) {
    console.error("Library albums error:", error);
    return new Response(
      JSON.stringify({ error: "Internal server error" }),
      { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  }
});

async function fetchAppleMusicAlbums(musicToken: string): Promise<unknown[]> {
  const response = await fetch("https://api.music.apple.com/v1/me/library/albums?limit=100&include=artists", {
    headers: {
      Authorization: `Bearer ${musicToken}`,
      "Music-User-Token": musicToken,
    },
  });

  if (!response.ok) {
    console.error("Apple Music albums fetch failed:", await response.text());
    return [];
  }

  const data = await response.json();
  return data.data?.map((item: Record<string, unknown>) => ({
    id: item.id,
    service_id: item.id,
    title: item.attributes?.name,
    artist: item.attributes?.artistName,
    artwork_url: item.attributes?.artwork?.url?.replace("{w}", "300").replace("{h}", "300"),
    release_date: item.attributes?.releaseDate,
    track_count: item.attributes?.trackCount,
    genre: item.attributes?.genreNames?.[0],
    is_compilation: item.attributes?.isCompilation,
    service: "apple_music",
  })) || [];
}

async function fetchSpotifyAlbums(accessToken: string): Promise<unknown[]> {
  const response = await fetch("https://api.spotify.com/v1/me/albums?limit=50", {
    headers: {
      Authorization: `Bearer ${accessToken}`,
    },
  });

  if (!response.ok) {
    console.error("Spotify albums fetch failed:", await response.text());
    return [];
  }

  const data = await response.json();
  return data.items?.map((item: Record<string, unknown>) => ({
    id: `spotify_${item.album?.id}`,
    service_id: item.album?.id,
    title: item.album?.name,
    artist: item.album?.artists?.[0]?.name,
    artwork_url: item.album?.images?.[0]?.url,
    release_date: item.album?.release_date,
    track_count: item.album?.total_tracks,
    genre: undefined,
    is_compilation: false,
    service: "spotify",
  })) || [];
}

async function getValidSpotifyToken(
  supabase: ReturnType<typeof getSupabaseClient>,
  userId: string,
  userProfile: Record<string, unknown> | null
): Promise<string | null> {
  const expiresAt = userProfile?.spotify_token_expires_at
    ? new Date(userProfile.spotify_token_expires_at as string).getTime()
    : 0;

  // Token still valid (with 5 min buffer)
  if (expiresAt > Date.now() + 5 * 60 * 1000) {
    return userProfile?.spotify_access_token as string;
  }

  // Refresh token
  const refreshToken = userProfile?.spotify_refresh_token as string;
  if (!refreshToken) return null;

  const clientId = Deno.env.get("SPOTIFY_CLIENT_ID");
  const clientSecret = Deno.env.get("SPOTIFY_CLIENT_SECRET");

  if (!clientId || !clientSecret) return null;

  const tokenParams = new URLSearchParams({
    grant_type: "refresh_token",
    refresh_token: refreshToken,
    client_id: clientId,
    client_secret: clientSecret,
  });

  const response = await fetch("https://accounts.spotify.com/api/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: tokenParams.toString(),
  });

  if (!response.ok) {
    console.error("Spotify token refresh failed:", await response.text());
    return null;
  }

  const tokens = await response.json();
  const newAccessToken = tokens.access_token;
  const newExpiresAt = new Date(Date.now() + tokens.expires_in * 1000).toISOString();

  // Update user with new tokens
  await supabase
    .from("users")
    .update({
      spotify_access_token: newAccessToken,
      spotify_refresh_token: tokens.refresh_token || refreshToken,
      spotify_token_expires_at: newExpiresAt,
      updated_at: new Date().toISOString(),
    })
    .eq("id", userId);

  return newAccessToken;
}