// Edge Function: Exchange Spotify auth code for tokens and Supabase session
// POST /functions/v1/auth/spotify
// Body: { code: string, code_verifier: string }

import { serve } from "https://deno.land/std@0.177.0/http/server.ts";
import { getSupabaseClient, getServiceRoleClient, handleCors, corsHeaders } from "../_shared/supabase.ts";

interface SpotifyAuthRequest {
  code: string;
  code_verifier: string;
}

interface SpotifyTokenResponse {
  access_token: string;
  token_type: string;
  expires_in: number;
  refresh_token: string;
  scope: string;
}

interface SpotifyProfileResponse {
  id: string;
  display_name: string | null;
  email: string | null;
  images: Array<{ url: string; height: number | null; width: number | null }>;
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
    const { code, code_verifier } = (await req.json()) as SpotifyAuthRequest;

    if (!code || !code_verifier) {
      return new Response(
        JSON.stringify({ error: "code and code_verifier are required" }),
        { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // Exchange code for tokens
    const clientId = Deno.env.get("SPOTIFY_CLIENT_ID");
    const clientSecret = Deno.env.get("SPOTIFY_CLIENT_SECRET");
    const redirectUri = Deno.env.get("SPOTIFY_REDIRECT_URI") || "vinyl://spotify-callback";

    if (!clientId || !clientSecret) {
      console.error("Spotify credentials not configured");
      return new Response(
        JSON.stringify({ error: "Spotify not configured" }),
        { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    const tokenParams = new URLSearchParams({
      grant_type: "authorization_code",
      code,
      redirect_uri: redirectUri,
      client_id: clientId,
      client_secret: clientSecret,
      code_verifier,
    });

    const tokenResponse = await fetch("https://accounts.spotify.com/api/token", {
      method: "POST",
      headers: {
        "Content-Type": "application/x-www-form-urlencoded",
      },
      body: tokenParams.toString(),
    });

    if (!tokenResponse.ok) {
      const errorText = await tokenResponse.text();
      console.error("Spotify token exchange failed:", errorText);
      return new Response(
        JSON.stringify({ error: "Invalid authorization code" }),
        { status: 401, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    const tokens = (await tokenResponse.json()) as SpotifyTokenResponse;

    // Get user profile
    const profileResponse = await fetch("https://api.spotify.com/v1/me", {
      headers: {
        Authorization: `Bearer ${tokens.access_token}`,
      },
    });

    if (!profileResponse.ok) {
      const errorText = await profileResponse.text();
      console.error("Spotify profile fetch failed:", errorText);
      return new Response(
        JSON.stringify({ error: "Failed to fetch Spotify profile" }),
        { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    const profile = (await profileResponse.json()) as SpotifyProfileResponse;
    const spotifyUserId = profile.id;

    // Create Supabase client with service role
    const supabase = getServiceRoleClient();

    // Check if user exists with this Spotify ID
    const { data: existingUser, error: userError } = await supabase
      .from("users")
      .select("*")
      .eq("spotify_access_token", tokens.access_token)
      .single();

    let user = existingUser;
    if (userError && userError.code !== "PGRST116") {
      console.error("User fetch error:", userError);
    }

    if (!user) {
      // Create user with magic link for Spotify
      const { data: authData, error: authError } = await supabase.auth.admin.generateLink({
        type: "magiclink",
        email: `${spotifyUserId}@spotify.local`,
        options: {
          data: {
            provider: "spotify",
            spotify_user_id: spotifyUserId,
          },
        },
      });

      if (authError) {
        console.error("Supabase auth error:", authError);
        return new Response(
          JSON.stringify({ error: "Authentication failed" }),
          { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } }
        );
      }

      // Create user profile
      const { data: newUser, error: createError } = await supabase
        .from("users")
        .insert({
          id: authData.user?.id,
          spotify_access_token: tokens.access_token,
          spotify_refresh_token: tokens.refresh_token,
          spotify_token_expires_at: new Date(Date.now() + tokens.expires_in * 1000).toISOString(),
          preferred_service: "spotify",
          premium_tier: "free",
          vinyl_style_id: "liquid",
          theme_color: "#1a1a2e",
          label_color: "#ffffff",
          color_scheme: "dark",
          has_seen_onboarding: false,
          demo_mode: false,
        })
        .select()
        .single();

      if (createError) {
        console.error("User create error:", createError);
        return new Response(
          JSON.stringify({ error: "Failed to create user profile" }),
          { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } }
        );
      }
      user = newUser;
    } else {
      // Update tokens
      const { error: updateError } = await supabase
        .from("users")
        .update({
          spotify_access_token: tokens.access_token,
          spotify_refresh_token: tokens.refresh_token,
          spotify_token_expires_at: new Date(Date.now() + tokens.expires_in * 1000).toISOString(),
          preferred_service: "spotify",
          updated_at: new Date().toISOString(),
        })
        .eq("id", user.id);

      if (updateError) {
        console.error("User update error:", updateError);
      }
    }

    // Grant default vinyl styles
    await supabase.from("user_vinyl_styles").upsert(
      [
        { user_id: user.id, style_id: "liquid", source: "free" },
        { user_id: user.id, style_id: "pearl", source: "free" },
      ],
      { onConflict: "user_id,style_id" }
    );

    // Create default widget config
    await supabase.from("widget_configs").upsert(
      {
        user_id: user.id,
        size: "medium",
        style: "classic",
        show_controls: true,
        show_artwork: true,
        background_type: "blur",
        vinyl_style_id: "liquid",
        sort_order: 0,
      },
      { onConflict: "user_id,size" }
    );

    return new Response(
      JSON.stringify({
        user: {
          id: user.id,
          premium_tier: user.premium_tier,
          preferred_service: user.preferred_service,
          vinyl_style_id: user.vinyl_style_id,
          theme_color: user.theme_color,
          label_color: user.label_color,
          color_scheme: user.color_scheme,
          has_seen_onboarding: user.has_seen_onboarding,
        },
        spotify_user: {
          id: spotifyUserId,
          display_name: profile.display_name,
          email: profile.email,
        },
      }),
      { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  } catch (error) {
    console.error("Spotify auth error:", error);
    return new Response(
      JSON.stringify({ error: "Internal server error" }),
      { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  }
});