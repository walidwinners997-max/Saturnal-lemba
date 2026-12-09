#version 120

varying vec4 starData;
varying vec3 worldDir;

uniform float frameTimeCounter;
uniform float rainStrength;
uniform vec3 sunPosition;
uniform mat4 gbufferModelViewInverse;
uniform vec3 cameraPosition;

#define VOLUMETRIC_CLOUDS // [true false] Giant volumetric clouds below Saturn & Milky Way
#define CLOUD_STEPS 8 // [4 6 8 12]
#define SATURNAL_SKY // [true false] Photorealistic Cassini-style Saturn & orbiting moons
#define MILKY_WAY // [true false] Realistic Milky Way core with dark dust lanes
#define SATURN_SIZE 1.0 // [0.7 1.0 1.3 1.6]

float hash13(vec3 p3) {
    p3 = fract(p3 * 0.1031);
    p3 += dot(p3, p3.zyx + 31.32);
    return fract((p3.x + p3.y) * p3.z);
}

float noise3D(vec3 p) {
    vec3 i = floor(p);
    vec3 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    float n000 = hash13(i);
    float n100 = hash13(i + vec3(1.0, 0.0, 0.0));
    float n010 = hash13(i + vec3(0.0, 1.0, 0.0));
    float n110 = hash13(i + vec3(1.0, 1.0, 0.0));
    float n001 = hash13(i + vec3(0.0, 0.0, 1.0));
    float n101 = hash13(i + vec3(1.0, 0.0, 1.0));
    float n011 = hash13(i + vec3(0.0, 1.0, 1.0));
    float n111 = hash13(i + vec3(1.0, 1.0, 1.0));
    return mix(
        mix(mix(n000, n100, f.x), mix(n010, n110, f.x), f.y),
        mix(mix(n001, n101, f.x), mix(n011, n111, f.x), f.y),
        f.z
    );
}

float fbm3D(vec3 p) {
    float v = 0.0;
    float a = 0.5;
    for (int i = 0; i < 4; i++) {
        v += a * noise3D(p);
        p = p * 2.12 + vec3(1.3, 2.7, 1.9);
        a *= 0.5;
    }
    return v;
}

float cloudDensity(vec3 p) {
    vec3 wind = vec3(frameTimeCounter * 1.4, 0.0, frameTimeCounter * 0.6);
    float base = fbm3D((p + wind) * 0.0042);
    float detail = fbm3D((p + wind * 1.3) * 0.014) * 0.35;

    // Dynamic sky weather: shifts between clear sky, scattered clouds, and dense overcast
    float weatherCycle = 0.5 + 0.5 * sin(frameTimeCounter * 0.008);
    float dynamicCoverage = mix(0.28, 0.04, weatherCycle);
    dynamicCoverage = mix(dynamicCoverage, -0.18, rainStrength);

    return smoothstep(0.52, 0.82, base + detail - dynamicCoverage);
}

void main() {
    vec3 dir = normalize(worldDir);
    vec3 sunDir = normalize(mat3(gbufferModelViewInverse) * sunPosition);
    float sunHeight = sunDir.y;
    float dayFactor = clamp(sunHeight * 2.6 + 0.32, 0.0, 1.0);
    float nightFactor = 1.0 - dayFactor;
    float sunsetFactor = clamp(1.0 - abs(sunHeight) * 4.2, 0.0, 1.0);

    vec3 zenithDay = vec3(0.10, 0.35, 0.84);
    vec3 horizonDay = vec3(0.55, 0.78, 0.98);
    vec3 zenithNight = vec3(0.006, 0.009, 0.024);
    vec3 horizonNight = vec3(0.022, 0.032, 0.068);
    vec3 sunsetGlow = vec3(1.0, 0.42, 0.12);

    float upDot = clamp(dir.y, 0.0, 1.0);
    vec3 daySky = mix(horizonDay, zenithDay, pow(upDot, 0.52));
    vec3 nightSky = mix(horizonNight, zenithNight, pow(upDot, 0.65));
    vec3 col = mix(nightSky, daySky, dayFactor);

    float sunDot = max(dot(dir, sunDir), 0.0);
    col += sunsetGlow * pow(sunDot, 3.8) * sunsetFactor * 0.72;
    col += vec3(1.0, 0.94, 0.80) * pow(sunDot, 96.0) * dayFactor * 0.55;
    if (nightFactor > 0.05 && dir.y > 0.005) {
        float horizonFade = smoothstep(0.005, 0.25, dir.y);

        #ifdef MILKY_WAY
        vec3 galNormal = normalize(vec3(0.58, 0.42, 0.69));
        float distFromPlane = dot(dir, galNormal);
        float bandProfile = exp(-distFromPlane * distFromPlane * 22.0);

        vec3 warpedDir = dir * 4.2 + vec3(fbm3D(dir * 3.0) * 0.55);
        float cloudBase = fbm3D(warpedDir);
        float fineDust = fbm3D(dir * 9.5 + vec3(2.4));

        float darkRift = smoothstep(0.42, 0.66, fineDust) * exp(-distFromPlane * distFromPlane * 65.0);
        float coreGlow = exp(-distFromPlane * distFromPlane * 45.0) * smoothstep(0.32, 0.78, cloudBase);

        vec3 outerNebula = vec3(0.18, 0.24, 0.42) * bandProfile * cloudBase;
        vec3 innerCore = vec3(0.95, 0.76, 0.52) * coreGlow * 1.35;
        vec3 blueClumps = vec3(0.35, 0.52, 0.92) * pow(cloudBase, 2.5) * bandProfile * 0.65;

        vec3 milkyWayCol = (outerNebula + innerCore + blueClumps) * (1.0 - darkRift * 0.82);
        col += milkyWayCol * nightFactor * horizonFade * 0.95;
        #endif

        vec3 starGrid1 = floor(dir * 260.0);
        float s1 = hash13(starGrid1);
        if (s1 > 0.993) {
            vec3 cellCenter = normalize(starGrid1 + 0.5);
            float d = length(dir - cellCenter) * 260.0;
            float starSpot = smoothstep(0.45, 0.05, d);
            float twinkle = 0.7 + 0.3 * sin(frameTimeCounter * 2.8 + s1 * 100.0);
            vec3 sTint = mix(vec3(0.75, 0.86, 1.0), vec3(1.0, 0.88, 0.68), fract(s1 * 91.0));
            col += sTint * starSpot * twinkle * nightFactor * horizonFade * 1.4;
        }

        vec3 starGrid2 = floor(dir * 480.0);
        float s2 = hash13(starGrid2);
        if (s2 > 0.994) {
            float twinkle2 = 0.75 + 0.25 * sin(frameTimeCounter * 3.5 + s2 * 80.0);
            col += vec3(0.92, 0.90, 0.88) * twinkle2 * nightFactor * horizonFade * 0.65;
        }

        #ifdef SATURNAL_SKY
        vec3 saturnCenter = normalize(vec3(-sunDir.x * 0.85 + 0.25, max(0.16, -sunDir.y * 0.92), -sunDir.z * 0.85 - 0.35));
        vec3 rightAxis = normalize(cross(saturnCenter, vec3(0.0, 1.0, 0.0)));
        vec3 upAxis = cross(rightAxis, saturnCenter);

        vec3 diff = dir - saturnCenter;
        float px = dot(diff, rightAxis) / SATURN_SIZE;
        float py = dot(diff, upAxis) / SATURN_SIZE;

        float tilt = 0.36;
        float rx = px * cos(tilt) - py * sin(tilt);
        float ry = px * sin(tilt) + py * cos(tilt);

        float planetRadius = 0.024;
        float planetDist = length(vec2(px, py));
        float ringRadius = length(vec2(rx * 0.42, ry * 1.85));

        for (int m = 0; m < 4; m++) {
            float fm = float(m);
            float orbitR = 0.044 + fm * 0.011;
            float orbitAng = (0.32 - fm * 0.05) * frameTimeCounter + fm * 1.7;
            vec2 mPos = vec2(cos(orbitAng) * orbitR, sin(orbitAng) * orbitR * 0.34);
            vec2 rotM = vec2(mPos.x * cos(-tilt) - mPos.y * sin(-tilt), mPos.x * sin(-tilt) + mPos.y * cos(-tilt));
            float mDist = length(vec2(px, py) - rotM);
            float mRad = (m == 0) ? 0.0024 : 0.0015;
            if (mDist < mRad && planetDist > planetRadius) {
                float mEdge = smoothstep(mRad, mRad * 0.4, mDist);
                vec3 mCol = (m == 0) ? vec3(1.0, 0.82, 0.48) : vec3(0.95, 0.96, 1.0);
                col = mix(col, mCol, mEdge * nightFactor);
            }
        }

        bool ringInFront = (ry <= 0.0);
        if (ringRadius > 0.0155 && ringRadius < 0.034 && (planetDist > planetRadius || ringInFront)) {
            float fineGrooves = 0.65 + 0.35 * sin(ringRadius * 2800.0) * cos(ringRadius * 1450.0);
            float cassiniDiv = 1.0 - 0.88 * smoothstep(0.0248, 0.0253, ringRadius) * (1.0 - smoothstep(0.0259, 0.0264, ringRadius));
            float enckeGap = 1.0 - 0.65 * smoothstep(0.0308, 0.0311, ringRadius) * (1.0 - smoothstep(0.0314, 0.0317, ringRadius));
            float innerFade = smoothstep(0.0155, 0.0175, ringRadius);
            float outerFade = 1.0 - smoothstep(0.0325, 0.034, ringRadius);

            float shadowMask = 1.0;
            if (ry > 0.0 && px < 0.004 && abs(py) < planetRadius * 0.92) {
                shadowMask = smoothstep(-0.006, 0.004, px) * 0.88 + 0.12;
            }

            float ringOpacity = innerFade * outerFade * cassiniDiv * enckeGap * (0.55 + 0.45 * fineGrooves) * 0.88;
            vec3 ringTint = mix(vec3(0.76, 0.68, 0.54), vec3(0.96, 0.88, 0.72), fineGrooves) * shadowMask;
            col = mix(col, ringTint, ringOpacity * nightFactor);
        }

        if (planetDist < planetRadius) {
            float zNorm = sqrt(max(0.0, 1.0 - (planetDist * planetDist) / (planetRadius * planetRadius)));
            vec3 sphereNorm = normalize(vec3(px / planetRadius, py / planetRadius, zNorm));
            vec3 localSun = normalize(vec3(0.78, 0.18, 0.25));

            float crescent = smoothstep(-0.12, 0.45, dot(sphereNorm, localSun));
            float rimLight = pow(1.0 - zNorm, 4.0) * 0.22;
            float latBands = 0.90 + 0.10 * sin((ry / planetRadius) * 26.0);

            vec3 litSurface = vec3(0.94, 0.83, 0.60) * latBands * (0.25 + 0.95 * crescent);
            vec3 darkSide = vec3(0.02, 0.02, 0.03) + vec3(0.55, 0.48, 0.36) * rimLight;
            vec3 finalSaturn = mix(darkSide, litSurface, crescent);

            float eqShadow = exp(-abs(ry + 0.0015) * 950.0) * 0.55 * crescent;
            finalSaturn *= (1.0 - eqShadow);

            float aaEdge = smoothstep(planetRadius, planetRadius * 0.95, planetDist);
            col = mix(col, finalSaturn, aaEdge * nightFactor);
        }
        #endif
    }

    // Atmospheric Volumetric Clouds (pass BELOW Saturn & Milky Way, covering them naturally)
    #ifdef VOLUMETRIC_CLOUDS
    if (dir.y > 0.03) {
        float cloudBottom = 160.0;
        float cloudTop = 260.0;
        float tStart = cloudBottom / dir.y;
        float tEnd = cloudTop / dir.y;
        float stepSize = (tEnd - tStart) / float(CLOUD_STEPS);

        float alphaAccum = 0.0;
        vec3 lightAccum = vec3(0.0);

        vec3 cloudLitColor = mix(vec3(0.14, 0.18, 0.28), vec3(1.05, 1.0, 0.95), dayFactor);
        cloudLitColor = mix(cloudLitColor, vec3(1.15, 0.58, 0.28), sunsetFactor * 0.85);
        vec3 cloudShadowColor = mix(vec3(0.03, 0.04, 0.08), vec3(0.42, 0.52, 0.68), dayFactor);

        for (int s = 0; s < CLOUD_STEPS; s++) {
            if (alphaAccum > 0.96) break;
            float t = tStart + (float(s) + 0.5) * stepSize;
            vec3 samplePos = cameraPosition + dir * t;
            float d = cloudDensity(samplePos);

            if (d > 0.01) {
                float heightFrac = float(s) / float(CLOUD_STEPS);
                float silverLining = pow(sunDot, 6.0) * 0.45 * dayFactor;
                vec3 sampleCol = mix(cloudShadowColor, cloudLitColor, clamp(heightFrac * 0.85 + 0.25 + silverLining, 0.0, 1.2));

                float stepAlpha = d * 0.34;
                lightAccum += sampleCol * stepAlpha * (1.0 - alphaAccum);
                alphaAccum += stepAlpha * (1.0 - alphaAccum);
            }
        }

        float horizonBlend = smoothstep(0.03, 0.18, dir.y);
        col = mix(col, lightAccum + col * (1.0 - alphaAccum), horizonBlend * 0.92);
    }
    #endif

    gl_FragData[0] = vec4(col, 1.0);
}
