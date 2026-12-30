class_name Settings

# Terrain and late afternoon light
# DUNE_HEIGHT in tools/track/bake_track.py raises the dunes. Rebake after changing it or DAY.
const DAY := 16.45 # Larger hours move the sun closer to sunset.
const HAZE := .000026 # More haze hides distant peaks.
const SUN_SCATTER := .34 # More golden haze when looking into the sun.
const SUN_ENERGY := 2.32 # Higher values brighten sunlit faces.
const SKY_FILL := 1.09 # Higher values brighten clear weather shadows.
const ROCK_GROUPS := 18 # More groups per 256 m square give denser boulders.
const ROADSIDE_SPACING := 14 # Larger gaps give fewer stone groups along the road.
const ASPHALT_LIGHTNESS := 1.0 # Higher values lighten the worn asphalt.
const SAND_DRIFTS := 1.0 # More sand blows over the road.
const RIPPLE_STRENGTH := 1.0 # Higher values deepen the wind ripples.
const TYRE_STRENGTH := .34 # Higher values darken the rubber on bends.
const PAINT_STRENGTH := .43 # Higher values make the remaining paint brighter.
