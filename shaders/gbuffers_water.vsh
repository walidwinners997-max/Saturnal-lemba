#version 120

varying vec2 texcoord;
varying vec2 lmcoord;
varying vec4 glcolor;
varying vec3 worldPos;
varying float waterDist;

uniform float frameTimeCounter;
uniform mat4 gbufferModelViewInverse;

#define WATER_WAVES // [true false] Smooth animated water ripples

void main() {
    texcoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    lmcoord  = (gl_TextureMatrix[1] * gl_MultiTexCoord1).xy;
    glcolor  = gl_Color;

    vec4 viewPos = gl_ModelViewMatrix * gl_Vertex;
    vec4 wPos = gbufferModelViewInverse * viewPos;
    waterDist = length(viewPos.xyz);

    #ifdef WATER_WAVES
    if (waterDist < 64.0) {
        float w1 = sin(frameTimeCounter * 2.4 + wPos.x * 2.5 + wPos.z * 2.0) * 0.035;
        float w2 = cos(frameTimeCounter * 1.9 - wPos.x * 1.8 + wPos.z * 2.7) * 0.025;
        wPos.y += (w1 + w2);
        viewPos = gl_ModelViewMatrix * (gl_ModelViewMatrixInverse * viewPos + vec4(0.0, w1 + w2, 0.0, 0.0));
    }
    #endif

    worldPos = wPos.xyz;
    gl_Position = gl_ProjectionMatrix * viewPos;
}
