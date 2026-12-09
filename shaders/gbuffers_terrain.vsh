#version 120

attribute vec4 mc_Entity;

varying vec2 texcoord;
varying vec2 lmcoord;
varying vec4 glcolor;
varying vec3 worldNormal;
varying float blockDist;

uniform float frameTimeCounter;
uniform mat4 gbufferModelViewInverse;

void main() {
    texcoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    lmcoord  = (gl_TextureMatrix[1] * gl_MultiTexCoord1).xy;
    glcolor  = gl_Color;

    vec4 viewPos = gl_ModelViewMatrix * gl_Vertex;
    blockDist = length(viewPos.xyz);

    if ((mc_Entity.x == 18.0 || mc_Entity.x == 161.0 || mc_Entity.x == 31.0) && blockDist < 48.0) {
        vec4 worldPos = gbufferModelViewInverse * viewPos;
        float wave = sin(frameTimeCounter * 2.2 + worldPos.x * 1.5 + worldPos.z * 1.3) * 0.045;
        viewPos.x += wave;
    }

    worldNormal = normalize(mat3(gbufferModelViewInverse) * (gl_NormalMatrix * gl_Normal));
    gl_Position = gl_ProjectionMatrix * viewPos;
}
