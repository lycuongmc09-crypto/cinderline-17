// Cinderline 17 world shader: textured, sun + hemisphere ambient, 16 nearest point lights, flashlight cone, fog, emissive, tint.
#ifdef VERTEX
uniform mat4 projectionMatrix;
uniform mat4 viewMatrix;
uniform mat4 modelMatrix;
uniform bool isCanvasEnabled;
attribute vec3 VertexNormal;
varying vec4 worldPosition;
varying vec4 viewPosition;
varying vec4 screenPosition;
varying vec3 vertexNormal;
varying vec4 vertexColor;

vec4 position(mat4 transform_projection, vec4 vertexPosition) {
    worldPosition = modelMatrix * vertexPosition;
    viewPosition = viewMatrix * worldPosition;
    screenPosition = projectionMatrix * viewPosition;
    vertexNormal = VertexNormal;
    vertexColor = VertexColor;
    if (isCanvasEnabled) {
        screenPosition.y *= -1.0;
    }
    return screenPosition;
}
#endif

#ifdef PIXEL
#define LIGHT_N 16
uniform vec4 tint;
uniform float emissive;
uniform vec3 fogColor;
uniform float fogDensity;
uniform float fogStart;
uniform vec3 ambient;
uniform vec3 sunDir;
uniform vec3 sunColor;
uniform vec3 camPos;
uniform vec3 flashPos;
uniform vec3 flashDir;
uniform float flashOn;
uniform vec3 flashColor;
uniform vec3 lightPos[LIGHT_N];
uniform vec3 lightColor[LIGHT_N];
uniform vec3 lightExtra[LIGHT_N];
uniform int lightCount;
varying vec4 worldPosition;
varying vec4 viewPosition;
varying vec4 screenPosition;
varying vec3 vertexNormal;
varying vec4 vertexColor;

vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
    vec4 texcolor = Texel(tex, tc);
    vec3 n = normalize(vertexNormal);
    vec3 base = texcolor.rgb * vertexColor.rgb * tint.rgb;
    float ndl = max(dot(n, normalize(sunDir)), 0.0);
    float hemi = 0.5 + 0.5 * n.z;
    vec3 diffuse = ambient * (0.95 + 0.45 * hemi) + sunColor * ndl * 1.25;
    for (int i = 0; i < LIGHT_N; i++) {
        if (i >= lightCount) break;
        vec3 toLight = lightPos[i] - worldPosition.xyz;
        float dl = length(toLight);
        float att = clamp(1.0 - dl / max(lightExtra[i].x, 0.1), 0.0, 1.0);
        att = att * att;
        float nd = max(dot(n, toLight / max(dl, 0.001)), 0.0) * 0.72 + 0.28;
        diffuse += lightColor[i] * (att * nd);
    }
    vec3 lit = base * diffuse;
    vec3 toFrag = worldPosition.xyz - flashPos;
    float fd = length(toFrag);
    vec3 fdN = toFrag / max(fd, 0.001);
    float cone = smoothstep(0.50, 0.90, dot(-fdN, normalize(flashDir)));
    float atten = clamp(1.0 - fd / 26.0, 0.0, 1.0);
    lit += base * flashColor * cone * atten * flashOn * 2.4;
    lit += base * emissive;
    float dist = length(camPos - worldPosition.xyz);
    float fog = 1.0 - exp(-pow(max(dist - fogStart, 0.0) * fogDensity, 1.35));
    fog = clamp(fog, 0.0, 1.0);
    vec3 finalColor = mix(lit, fogColor, fog);
    float alpha = texcolor.a * vertexColor.a * tint.a;
    if (alpha < 0.01) discard;
    return vec4(finalColor, alpha);
}
#endif
