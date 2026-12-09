#version 120

varying vec2 texcoord;
uniform sampler2D colortex0;

#define SATURATION 1.15 // [0.9 1.0 1.15 1.25 1.4]

void main() {
    vec3 color = texture2D(colortex0, texcoord).rgb;

    float luma = dot(color, vec3(0.2126, 0.7152, 0.0722));
    color = mix(vec3(luma), color, SATURATION);
    color = clamp((color * (2.51 * color + 0.03)) / (color * (2.43 * color + 0.59) + 0.14), 0.0, 1.0);

    gl_FragData[0] = vec4(color, 1.0);
}
