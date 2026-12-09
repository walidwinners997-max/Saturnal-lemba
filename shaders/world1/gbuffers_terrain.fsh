#version 120

varying vec2 texcoord;
varying vec2 lmcoord;
varying vec4 glcolor;
varying vec3 worldNormal;

uniform sampler2D texture;
uniform sampler2D lightmap;

void main() {
    vec4 color = texture2D(texture, texcoord) * glcolor;
    if (color.a < 0.1) discard;

    vec3 light = texture2D(lightmap, lmcoord).rgb;
    vec3 bhDir = normalize(vec3(0.0, 0.65, -0.75));
    float bhBounce = max(dot(worldNormal, bhDir), 0.0);

    // Golden-violet accretion light reflecting on End Stone & Obsidian
    vec3 cosmicLight = mix(vec3(0.32, 0.20, 0.48), vec3(1.15, 0.88, 0.62), bhBounce);
    color.rgb *= (light + 0.25) * cosmicLight;

    gl_FragData[0] = color;
}
