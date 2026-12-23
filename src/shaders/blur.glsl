#ifdef PIXEL
uniform vec2 dir;
vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
    vec3 sum = Texel(tex, tc).rgb * 0.227027;
    sum += (Texel(tex, tc + dir * 1.384615).rgb + Texel(tex, tc - dir * 1.384615).rgb) * 0.316216;
    sum += (Texel(tex, tc + dir * 3.230769).rgb + Texel(tex, tc - dir * 3.230769).rgb) * 0.070270;
    return vec4(sum, 1.0);
}
#endif
