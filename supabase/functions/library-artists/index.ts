// Edge Function: Fetch artist detail + top tracks
// GET /functions/v1/library/artists/:id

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

    // Extract artist ID from URL
    const url = new URL(req.url);
    const pathParts = url.pathname.split("/");
    const artistId = pathParts[pathParts.length - 1];

    if (!artistId) {
      return new Response(
        JSON.stringify({ error: "Artist ID required" }),
        { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // Get user's preferred service and tokens
    const { data: userProfile } = await supabase
      .from("users")
      .select("preferred_service, apple_music_token, spotify_access_token, spotify_refresh_token, spotify_token_expires_at")
      .eq("id", user.id)
      .single();

    const service = (userProfile?.preferred_service as string) || "apple_music";

    let artist: Record<string, unknown> | null = null;
    let tracks: unknown[] = [];
    let albums: unknown[] = [];

    if (service === "apple_music") {
      const musicToken = userProfile?.apple_music_token;
      if (musicToken) {
        const result = await fetchAppleMusicArtist(musicToken, artistId);
        artist = result.artist;
        tracks = result.tracks;
        albums = result.albums;
      }
    } else if (service === "spotify") {
      const accessToken = await getValidSpotifyToken(supabase, user.id, userProfile);
      if (accessToken) {
        const result = await fetchSpotifyArtist(accessToken, artistId);
        artist = result.artist;
        tracks = result.tracks;
        albums = result.albums;
      }
    }

    if (!artist) {
      return new Response(
        JSON.stringify({ error: "Artist not found" }),
        { status: 404, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    return new Response(
      JSON.stringify({ artist, tracks, albums }),
      { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  } catch (error) {
    console.error("Library artist error:", error);
    return new Response(
      JSON.stringify({ error: "Internal server error" }),
      { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  }
});

async function fetchAppleMusicArtist(
  musicToken: string,
  artistId: string
): Promise<{ artist: Record<string, unknown> | null; tracks: unknown[]; albums: unknown[] }> {
  // Fetch artist detail
  const artistResponse = await fetch(`https://api.music.apple.com/v1/catalog/us/artists/${artistId}`, {
    headers: {
      Authorization: `Bearer ${musicToken}`,
      "Music-User-Token": musicToken,
    },
  });

  if (!artistResponse.ok) {
    return { artist: null, tracks: [], albums: [] };
  }

  const artistData = await artistResponse.json();
  const artistItem = artistData.data?.[0];

  if (!artistItem) {
    return { artist: null, tracks: [], albums: [] };
  }

  const artist = {
    id: artistItem.id,
    service_id: artistItem.id,
    name: artistItem.attributes?.name,
    bio: artistItem.attributes?.genreNames?.join(", "),
    hero_image_url: artistItem.attributes?.artwork?.url?.replace("{w}", "600").replace("{h}", "600"),
    genre_names: artistItem.attributes?.genreNames,
    editorial_notes: artistItem.attributes?.editorialNotes,
    service: "apple_music",
  };

  // Fetch top tracks
  const tracksResponse = await fetch(
    `https://api.music.apple.com/v1/catalog/us/artists/${artistId}/songs?limit=10`,
    {
      headers: {
        Authorization: `Bearer ${musicToken}`,
        "Music-User-Token": musicToken,
      },
    }
  );

  let tracks: unknown[] = [];
  if (tracksResponse.ok) {
    const tracksData = await tracksResponse.json();
    tracks = tracksData.data?.map((item: Record<string, unknown>) => ({
      id: item.id,
      service_id: item.id,
      title: item.attributes?.name,
      artist: item.attributes?.artistName,
      album_title: item.attributes?.albumName,
      artwork_url: item.attributes?.artwork?.url?.replace("{w}", "300").replace("{h}", "300"),
      duration_ms: Math.round((item.attributes?.durationInMillis || 0)),
      track_number: item.attributes?.trackNumber,
      disc_number: item.attributes?.discNumber,
      is_explicit: item.attributes?.contentRating === "explicit",
      preview_url: item.attributes?.previews?.[0]?.url,
      service_url: `https://music.apple.com/track/${item.id}`,
      service: "apple_music",
    })) || [];
  }

  // Fetch albums
  const albumsResponse = await fetch(
    `https://api.music.apple.com/v1/catalog/us/artists/${artistId}/albums?limit=10`,
    {
      headers: {
        Authorization: `Bearer ${musicToken}`,
        "Music-User-Token": musicToken,
      },
    }
  );

  let albums: unknown[] = [];
  if (albumsResponse.ok) {
    const albumsData = await albumsResponse.json();
    albums = albumsData.data?.map((item: Record<string, unknown>) => ({
      id: item.id,
      service_id: item.id,
      title: item.attributes?.name,
      artist: item.attributes?.artistName,
      artwork_url: item.attributes?.artwork?.url?.replace("{w}", "300").replace("{h}", "300"),
      release_date: item.attributes?.releaseDate,
      track_count: item.attributes?.trackCount,
      service: "apple_music",
    })) || [];
  }

  return { artist, tracks, albums };
}

async function fetchSpotifyArtist(
  accessToken: string,
  artistId: string
): Promise<{ artist: Record<string, unknown> | null; tracks: unknown[]; albums: unknown[] }> {
  // Fetch artist detail
  const artistResponse = await fetch(`https://api.spotify.com/v1/artists/${artistId}`, {
    headers: { Authorization: `Bearer ${accessToken}` },
  });

  if (!artistResponse.ok) {
    return { artist: null, tracks: [], albums: [] };
  }

  const artistData = await artistResponse.json();

  const artist = {
    id: artistData.id,
    service_id: artistData.id,
    name: artistData.name,
    bio: artistData.genres?.join(", "),
    hero_image_url: artistData.images?.[0]?.url,
    genre_names: artistData.genres,
    service: "spotify",
  };

  // Fetch top tracks
  const tracksResponse = await fetch(
    `https://api.spotify.com/v1/artists/${artistId}/top-tracks?market=US`,
    { headers: { Authorization: `Bearer ${accessToken}` } }
  );

  let tracks: unknown[] = [];
  if (tracksResponse.ok) {
    const tracksData = await tracksResponse.json();
    tracks = tracksData.tracks?.map((item: Record<string, unknown>) => ({
      id: `spotify_${item.id}`,
      service_id: item.id,
      title: item.name,
      artist: artistData.name,
      album_title: item.album?.name,
      artwork_url: item.album?.images?.[0]?.url,
      duration_ms: item.duration_ms,
      track_number: item.track_number,
      disc_number: 1,
      is_explicit: item.explicit,
      preview_url: item.preview_url,
      service_url: item.external_urls?.spotify,
      service: "spotify",
    })) || [];
  }

  // Fetch albums
  const albumsResponse = await fetch(
    `https://api.spotify.com/v1/artists/${artistId}/albums?limit=10&include_groups=album,single`,
    { headers: { Authorization: `Bearer ${accessToken}` } }
  );

  let albums: unknown[] = [];
  if (albumsResponse.ok) {
    const albumsData = await albumsResponse.json();
    albums = albumsData.items?.map((item: Record<string, unknown>) => ({
      id: `spotify_${item.id}`,
      service_id: item.id,
      title: item.name,
      artist: artistData.name,
      artwork_url: item.images?.[0]?.url,
      release_date: item.release_date,
      track_count: item.total_tracks,
      service: "spotify",
    })) || [];
  }

  return { artist, tracks, albums };
}

async function getValidSpotifyToken(
  supabase: ReturnType<typeof getSupabaseClient>,
  userId: string,
  userProfile: Record<string, unknown> | null
): Promise<string | null> {
  const expiresAt = userProfile?.spotify_token_expires_at
    ? new Date(userProfile.spotify_token_expires_at as string).getTime()
    : 0;

  if (expiresAt > Date.now() + 5 * 60 * 1000) {
    return userProfile?.spotify_access_token as string;
  }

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

  if (!response.ok) return null;

  const tokens = await response.json();
  const newAccessToken = tokens.access_token;
  const newExpiresAt = new Date(Date.now() + tokens.expires_in * 1000).toISOString();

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