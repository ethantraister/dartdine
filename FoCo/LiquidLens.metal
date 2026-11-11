#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

// The bottom bar's lens, as SwiftUI layer effects: what's under the lens is redrawn as if seen through a drop of
// water. It's magnified in the middle and bent hard near the rim, where you see what lies just past the edge, and the
// colors split apart at the rim like a prism's. Outside the lens nothing changes.

// Distance from p to the edge of a capsule centered at 0 with the given half size: negative inside.
static float capsuleDistance(float2 p, float2 halfSize) {
    float r = min(halfSize.x, halfSize.y);
    float2 q = abs(p) - halfSize + r;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

// center, size: the lens, in the layer's points. strength: 0 (gone) to 1 (fully up), for growing in and out.
// depth: how much the middle is magnified (0.25 = 25% bigger). refraction: how far the rim bends, as a share of
// the lens's radius. dispersion: how far the colors split at the rim. splay: how quickly the bending falls off
// from the rim toward the middle (higher = a thinner band of bending at the edge).
[[ stitchable ]] half4 liquidLens(float2 position, SwiftUI::Layer layer, float2 center, float2 size, float strength,
                                  float depth, float refraction, float dispersion, float splay) {
    if (strength <= 0.0) { return layer.sample(position); }
    float2 halfSize = size * 0.5 * (0.75 + 0.25 * strength);
    float2 p = position - center;
    float d = capsuleDistance(p, halfSize);
    if (d >= 0.0) { return layer.sample(position); }

    float r = min(halfSize.x, halfSize.y);
    float inside = clamp(-d / r, 0.0, 1.0);          // 0 at the rim, 1 in the middle
    float rim = pow(1.0 - inside, splay);              // 1 at the rim, fading inward

    // Which way is "out" here: the distance's gradient.
    const float e = 0.5;
    float2 n = float2(capsuleDistance(p + float2(e, 0), halfSize) - capsuleDistance(p - float2(e, 0), halfSize),
                      capsuleDistance(p + float2(0, e), halfSize) - capsuleDistance(p - float2(0, e), halfSize));
    n = n / max(length(n), 1e-4);

    float2 magnified = center + p / (1.0 + depth * strength);
    float2 bent = magnified + n * (refraction * r * rim * strength);
    float2 split = n * (dispersion * r * rim * strength);

    half4 g = layer.sample(bent);
    half4 red = layer.sample(bent + split);
    half4 blue = layer.sample(bent - split);
    // Premultiplied colors: each channel stays within the alpha it's paired with.
    return half4(red.r, g.g, blue.b, max(max(red.a, g.a), blue.a));
}
