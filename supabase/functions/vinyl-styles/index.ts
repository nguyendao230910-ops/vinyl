// Edge Function: List all vinyl styles with premium flags
// GET /functions/v1/vinyl-styles

import { serve } from "https://deno.land/std@0.177.0/http/server.ts";
import { getSupabaseClient, handleCors, corsHeaders } from "../_shared/supabase.ts";

interface VinylStyle {
  id: string;
  name: string;
  description: string | null;
  preview_asset_url: string;
  shader_params: Record<string, unknown>;
  is_premium: boolean;
  sort_order: number;
  owned?: boolean;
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
    const supabase = getSupabaseClient(req);

    // Get current user (if authenticated)
    const { data: { user } } = await supabase.auth.getUser();

    // Fetch all vinyl styles
    const { data: styles, error } = await supabase
      .from("vinyl_styles")
      .select("*")
      .order("sort_order", { ascending: true });

    if (error) {
      console.error("Vinyl styles fetch error:", error);
      return new Response(
        JSON.stringify({ error: "Failed to fetch vinyl styles" }),
        { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // If user is authenticated, check which styles they own
    let ownedStyles: Set<string> = new Set();
    if (user) {
      const { data: userStyles } = await supabase
        .from("user_vinyl_styles")
        .select("style_id")
        .eq("user_id", user.id);

      if (userStyles) {
        ownedStyles = new Set(userStyles.map((s) => s.style_id));
      }
    }

    // Add owned flag to each style
    const stylesWithOwned: VinylStyle[] = (styles || []).map((style) => ({
      ...style,
      owned: ownedStyles.has(style.id) || !style.is_premium,
    }));

    return new Response(
      JSON.stringify({ styles: stylesWithOwned }),
      { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  } catch (error) {
    console.error("Vinyl styles error:", error);
    return new Response(
      JSON.stringify({ error: "Internal server error" }),
      { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  }
});