#version 120

varying vec2 texcoord;
uniform sampler2D colortex0;
uniform sampler2D depthtex0;

uniform float frameTimeCounter;
uniform mat4 gbufferProjectionInverse;
uniform mat4 gbufferModelViewInverse;

#define END_BLACK_HOLE // [true false]

float hash(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

void main() {
    vec3 color = texture2D(colortex0, texcoord).rgb;
    float depth = texture2D(depthtex0, texcoord).r;

    // Draw Gargantua Black Hole directly onto the End sky background (depth >= 0.9999)
    #ifdef END_BLACK_HOLE
    if (depth >= 0.9999) {
        vec4 clipPos = vec4(texcoord * 2.0 - 1.0, 1.0, 1.0);
        vec4 viewPos = gbufferProjectionInverse * clipPos;
        vec3 worldDir = normalize(mat3(gbufferModelViewInverse) * viewPos.xyz);

        vec3 skyCol = vec3(0.015, 0.008, 0.03);
        vec2 starUV = floor(worldDir.xz / (abs(worldDir.y) + 0.35) * 150.0);
        if (hash(starUV) > 0.992) {
            skyCol += vec3(0.85, 0.75, 1.0) * 0.85;
        }

        vec3 bhCenter = normalize(vec3(0.0, 0.58, -0.81));
        vec3 rightAxis = normalize(cross(bhCenter, vec3(0.0, 1.0, 0.0)));
        vec3 upAxis = cross(rightAxis, bhCenter);

        vec3 diff = worldDir - bhCenter;
        float px = dot(diff, rightAxis);
        float py = dot(diff, upAxis);

        float tilt = 0.25;
        float rx = px * cos(tilt) - py * sin(tilt);
        float ry = px * sin(tilt) + py * cos(tilt);

        float coreDist = length(vec2(px, py));
        float diskDist = length(vec2(rx * 0.26, ry * 2.5));
        float haloDist = length(vec2(rx * 0.85, ry * 0.92));

        float diskGlow = exp(-abs(diskDist - 0.062) * 46.0) * smoothstep(0.038, 0.048, coreDist);
        float swirl = 0.75 + 0.25 * sin(atan(ry, rx) * 4.0 - frameTimeCounter * 2.5 + diskDist * 85.0);
        float lensHalo = exp(-abs(haloDist - 0.052) * 56.0) * 1.05;

        vec3 accretionColor = mix(vec3(0.75, 0.25, 1.0), vec3(1.0, 0.82, 0.45), clamp(diskGlow * 1.5, 0.0, 1.0));
        skyCol += accretionColor * (diskGlow * swirl * 1.9 + lensHalo);

        if (coreDist < 0.046) {
            float photonRing = smoothstep(0.041, 0.046, coreDist);
            skyCol = mix(vec3(0.0), vec3(1.0, 0.88, 0.58) * 1.8, photonRing);
        }
        color = skyCol;
    }
    #endif

    color = clamp((color * (2.51 * color + 0.03)) / (color * (2.43 * color + 0.59) + 0.14), 0.0, 1.0);
    gl_FragData[0] = vec4(color, 1.0);
}
