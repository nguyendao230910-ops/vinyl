// Edge Function: Exchange MusicKit user token for Supabase session
// POST /functions/v1/auth/apple-music
// Body: { music_user_token: string }

import { serve } from "https://deno.land/std@0.177.0/http/server.ts";
import { getSupabaseClient, handleCors, corsHeaders } from "../_shared/supabase.ts";

interface AppleMusicAuthRequest {
  music_user_token: string;
}

interface AppleMusicUserResponse {
  id: string;
  attributes: {
    playParams?: { id: string; isLibrary: boolean };
    url: string;
  };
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
    const { music_user_token } = (await req.json()) as AppleMusicAuthRequest;

    if (!music_user_token) {
      return new Response(
        JSON.stringify({ error: "music_user_token is required" }),
        { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // Verify token with Apple Music API
    const userResponse = await fetch(
      "https://api.music.apple.com/v1/me",
      {
        headers: {
          Authorization: `Bearer ${music_user_token}`,
          "Music-User-Token": music_user_token,
        },
      }
    );

    if (!userResponse.ok) {
      const errorText = await userResponse.text();
      console.error("Apple Music auth failed:", errorText);
      return new Response(
        JSON.stringify({ error: "Invalid MusicKit token" }),
        { status: 401, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    const userData = (await userResponse.json()) as AppleMusicUserResponse;
    const appleUserId = userData.id;

    // Create Supabase client with service role for user management
    const supabase = getServiceRoleClient();

    // Sign in or create user with Apple provider
    // We use the MusicKit token as the identity token for Supabase Auth
    const { data: authData, error: authError } = await supabase.auth.admin.generateLink({
      type: "magiclink",
      email: `${appleUserId}@applemusic.local`, // Synthetic email for linking
      options: {
        data: {
          provider: "apple_music",
          music_user_token: music_user_token,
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

    // Get or create user profile
    const { data: existingUser, error: userError } = await supabase
      .from("users")
      .select("*")
      .eq("id", authData.user?.id)
      .single();

    if (userError && userError.code !== "PGRST116") {
      console.error("User fetch error:", userError);
    }

    let user = existingUser;
    if (!user) {
      // Create new user profile
      const { data: newUser, error: createError } = await supabase
        .from("users")
        .insert({
          id: authData.user?.id,
          apple_music_token: music_user_token,
          preferred_service: "apple_music",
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
      // Update existing user with new token
      const { error: updateError } = await supabase
        .from("users")
        .update({
          apple_music_token: music_user_token,
          preferred_service: "apple_music",
          updated_at: new Date().toISOString(),
        })
        .eq("id", user.id);

      if (updateError) {
        console.error("User update error:", updateError);
      }
    }

    // Grant default vinyl styles (liquid + pearl)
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

    // Return session info (client will use magic link to complete sign in)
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
        magic_link: authData.properties?.action_link,
      }),
      { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  } catch (error) {
    console.error("Apple Music auth error:", error);
    return new Response(
      JSON.stringify({ error: "Internal server error" }),
      { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  }
});