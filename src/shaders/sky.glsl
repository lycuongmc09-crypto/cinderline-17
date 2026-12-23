// Cinderline 17 sky: equirectangular panorama sampled through the camera orientation.
#ifdef PIXEL
uniform float camYaw;
uniform float camPitch;
uniform float fovTan;
uniform float aspect;
uniform float time;
uniform vec3 fogColor;
uniform float exposure;
const float PI = 3.14159265359;

vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
    vec2 ndc = vec2(tc.x * 2.0 - 1.0, 1.0 - tc.y * 2.0);
    vec3 v = normalize(vec3(ndc.x * fovTan * aspect, ndc.y * fovTan, 1.0));
    float cp = cos(camPitch), sp = sin(camPitch), cy = cos(camYaw), sy = sin(camYaw);
    vec3 fwd = vec3(cy * cp, sy * cp, sp);
    vec3 right = vec3(sy, -cy, 0.0);
    vec3 up = vec3(-cy * sp, -sy * sp, cp);
    vec3 dir = normalize(right * v.x + up * v.y + fwd * v.z);
    float u = atan(dir.y, dir.x) / (2.0 * PI) + 0.5 + time * 0.0006;
    float vv = 0.5 - asin(clamp(dir.z, -1.0, 1.0)) / PI;
    vec3 col = Texel(tex, vec2(u, vv)).rgb * exposure;
    if (dir.z < 0.0) {
        col = mix(col, fogColor, clamp(-dir.z * 8.0, 0.0, 1.0));
    }
    return vec4(col, 1.0);
}
#endif
