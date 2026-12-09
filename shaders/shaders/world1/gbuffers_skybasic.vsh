#version 120

varying vec3 worldDir;
uniform mat4 gbufferModelViewInverse;

void main() {
    gl_Position = ftransform();
    vec4 viewPos = gl_ModelViewMatrix * gl_Vertex;
    worldDir = mat3(gbufferModelViewInverse) * viewPos.xyz;
}
