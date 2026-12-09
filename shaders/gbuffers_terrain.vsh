#version 120

attribute vec4 mc_Entity;

varying vec2 texcoord;
varying vec2 lmcoord;
varying vec4 glcolor;
varying vec3 worldNormal;
varying vec3 worldPos;
varying vec3 viewVector;
varying float blockDist;
varying float isFoliage;

uniform float frameTimeCounter;
uniform mat4 gbufferModelViewInverse;

#define FOLIAGE_WAVING // [true false]
#define RENDER_SCALE_OPT // [true false]

void main() {
    texcoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    lmcoord  = (gl_TextureMatrix[1] * gl_MultiTexCoord1).xy;
    glcolor  = gl_Color;

    vec4 viewPos = gl_ModelViewMatrix * gl_Vertex;
    blockDist = length(viewPos.xyz);
    vec4 wPos = gbufferModelViewInverse * viewPos;

    float id = mc_Entity.x;
    bool isLeaves = (id == 18.0 || id == 161.0);
    bool isPlant  = (id == 31.0 || id == 37.0 || id == 38.0 || id == 59.0 || id == 141.0 || id == 142.0 || id == 175.0);
    isFoliage = (isLeaves || isPlant) ? 1.0 : 0.0;

    #ifdef FOLIAGE_WAVING
    float maxWaveDist = 48.0;
    #ifdef RENDER_SCALE_OPT
    maxWaveDist = 36.0;
    #endif
    if (isFoliage > 0.5 && blockDist < maxWaveDist) {
        float speed = isLeaves ? 2.1 : 2.8;
        float amp   = isLeaves ? 0.042 : 0.072;
        float weight = isLeaves ? 1.0 : step(0.1, fract(wPos.y + 0.05));
        float waveX = sin(frameTimeCounter * speed + wPos.x * 1.7 + wPos.z * 1.4) * amp * weight;
        float waveZ = cos(frameTimeCounter * (speed * 0.85) - wPos.x * 1.3 + wPos.z * 1.8) * (amp * 0.75) * weight;
        viewPos = gl_ModelViewMatrix * (gl_ModelViewMatrixInverse * viewPos + vec4(waveX, 0.0, waveZ, 0.0));
    }
    #endif

    worldPos = wPos.xyz;
    worldNormal = normalize(mat3(gbufferModelViewInverse) * (gl_NormalMatrix * gl_Normal));
    viewVector = normalize(wPos.xyz);

    gl_Position = gl_ProjectionMatrix * viewPos;
}
