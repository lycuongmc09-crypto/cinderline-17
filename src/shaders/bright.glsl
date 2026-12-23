#ifdef PIXEL
uniform float threshold;
vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
    vec3 c = Texel(tex, tc).rgb;
    float l = max(c.r, max(c.g, c.b));
    float k = smoothstep(threshold, min(threshold + 0.4, 1.0), l);
    // keep some color even for saturated sources
    return vec4(c * k, 1.0);
}
#endif
