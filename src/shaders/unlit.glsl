// Cinderline 17 unlit shader: emissive signs, sprites, weapon viewmodel, additive glows.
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
uniform vec4 tint;
uniform float glow;
uniform float useFog;
uniform float alphaCut;
uniform vec3 fogColor;
uniform float fogDensity;
uniform float fogStart;
uniform vec3 camPos;
varying vec4 worldPosition;
varying vec4 viewPosition;
varying vec4 screenPosition;
varying vec3 vertexNormal;
varying vec4 vertexColor;

vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
    vec4 texcolor = Texel(tex, tc);
    vec3 base = texcolor.rgb * vertexColor.rgb * tint.rgb * (0.34 + 0.36 * glow);
    float alpha = texcolor.a * vertexColor.a * tint.a;
    if (alphaCut > 0.5 && alpha < 0.35) discard;
    float dist = length(camPos - worldPosition.xyz);
    float fog = clamp(1.0 - exp(-pow(max(dist - fogStart, 0.0) * fogDensity, 1.35)), 0.0, 1.0);
    base = mix(base, fogColor, fog * useFog);
    if (alpha < 0.008) discard;
    return vec4(base, alpha);
}
#endif
