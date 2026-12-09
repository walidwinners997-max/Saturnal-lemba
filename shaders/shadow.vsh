#version 120

attribute vec4 mc_Entity;
varying vec2 texcoord;
varying vec4 glcolor;

uniform float frameTimeCounter;
uniform mat4 shadowModelView;
uniform mat4 shadowModelViewInverse;

void main() {
    texcoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    glcolor = gl_Color;

    vec4 viewPos = gl_ModelViewMatrix * gl_Vertex;
    vec4 worldPos = shadowModelViewInverse * viewPos;

    if (mc_Entity.x == 18.0 || mc_Entity.x == 161.0 || mc_Entity.x == 31.0 || mc_Entity.x == 175.0) {
        worldPos.x += sin(frameTimeCounter * 2.4 + worldPos.x * 1.5 + worldPos.z * 1.3) * 0.05;
    }

    vec4 shadowClip = gl_ProjectionMatrix * (shadowModelView * worldPos);
    float dist = length(shadowClip.xy);
    float distort = 0.85 * dist + 0.15;
    shadowClip.xy /= distort;
    shadowClip.z *= 0.5;
    gl_Position = shadowClip;
}
