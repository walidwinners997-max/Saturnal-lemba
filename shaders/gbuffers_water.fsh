#version 120

varying vec2 texcoord;
varying vec2 lmcoord;
varying vec4 glcolor;
varying vec3 worldPos;
varying float waterDist;

uniform sampler2D texture;
uniform sampler2D lightmap;
uniform float frameTimeCounter;
uniform vec3 sunPosition;
uniform mat4 gbufferModelViewInverse;
uniform vec3 skyColor;

void main() {
    vec3 light = texture2D(lightmap, lmcoord).rgb;

    vec3 viewDir = normalize(-worldPos);
    float fresnel = pow(1.0 - max(dot(viewDir, vec3(0.0, 1.0, 0.0)), 0.0), 3.0);

    float nx = sin(frameTimeCounter * 2.8 + worldPos.x * 4.5 + worldPos.z * 3.2) * 0.08;
    float nz = cos(frameTimeCounter * 2.3 - worldPos.x * 3.6 + worldPos.z * 4.8) * 0.08;
    vec3 rippleNormal = normalize(vec3(nx, 1.0, nz));

    vec3 sunDir = normalize(mat3(gbufferModelViewInverse) * sunPosition);
    vec3 halfVec = normalize(sunDir + viewDir);
    float sunSpec = pow(max(dot(rippleNormal, halfVec), 0.0), 96.0) * clamp(sunDir.y * 3.0, 0.0, 1.0);

    vec3 waterTint = vec3(0.12, 0.42, 0.62) * light;
    vec3 reflectedSky = mix(skyColor, vec3(0.65, 0.85, 1.0), 0.35);
    vec3 finalWater = mix(waterTint, reflectedSky, clamp(fresnel * 0.65, 0.15, 0.75));
    finalWater += vec3(1.0, 0.95, 0.82) * sunSpec * 1.4;

    gl_FragData[0] = vec4(finalWater, clamp(0.62 + fresnel * 0.25, 0.62, 0.88));
}
