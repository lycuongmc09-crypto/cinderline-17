#ifdef PIXEL
uniform Image bloomTex;
uniform float bloomStrength;
uniform float time;
uniform float damage;
uniform float fade;
uniform float grain;
uniform float vignette;
uniform float scanline;
uniform float letterbox;
uniform float exposure;
uniform float saturation;
uniform vec3 gradeShadow;
uniform vec3 gradeHigh;
uniform vec3 flash;
vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
    vec2 cen = tc - 0.5;
    float r2 = dot(cen, cen);
    float ca = 0.0012 + damage * 0.004;
    vec2 off = cen * r2 * ca * 4.0;
    vec3 c;
    c.r = Texel(tex, tc + off).r;
    c.g = Texel(tex, tc).g;
    c.b = Texel(tex, tc - off).b;
    vec3 bloom = Texel(bloomTex, tc).rgb;
    c += bloom * bloomStrength;
    c *= exposure;
    float lum = dot(c, vec3(0.2126, 0.7152, 0.0722));
    // teal shadows / amber highlights
    c = mix(c, c * gradeShadow, smoothstep(0.42, 0.0, lum));
    c = mix(c, c * gradeHigh, smoothstep(0.32, 0.95, lum));
    c = mix(vec3(lum), c, saturation);
    c = (c - 0.5) * 1.02 + 0.5;
    c = pow(max(c, vec3(0.0)), vec3(0.86));
    // damage/heal edge pulse
    float edge = smoothstep(0.12, 0.55, r2);
    c = mix(c, vec3(0.60, 0.035, 0.02) + c * 0.35, edge * clamp(damage, 0.0, 1.0) * 0.85);
    c = mix(c, vec3(lum) * vec3(1.06, 0.96, 0.90), clamp(damage * 0.40, 0.0, 0.40));
    // white flash (explosions / teleport)
    c += flash;
    // scanlines
    float sl = 0.5 + 0.5 * sin(tc.y * 720.0 * 3.14159);
    c *= 1.0 - scanline * (0.5 + 0.5 * sl) * 0.20;
    // vignette
    float vg = smoothstep(0.92, 0.18, r2 * 2.0);
    c *= mix(1.0, vg, vignette);
    // film grain
    float n = fract(sin(dot(tc * vec2(1920.0, 1080.0) + fract(time) * 173.0, vec2(12.9898, 78.233))) * 43758.5453);
    c += (n - 0.5) * grain;
    // letterbox
    // letterbox is a 0..1 cinematic amount; bars are ~11.5% of the screen at full
    float barH = clamp(letterbox, 0.0, 1.0) * 0.115;
    float bars = step(tc.y, barH) + step(1.0 - barH, tc.y);
    c *= 1.0 - clamp(bars, 0.0, 1.0);
    c *= (1.0 - clamp(fade, 0.0, 1.0));
    return vec4(max(c, vec3(0.0)), 1.0);
}
#endif
