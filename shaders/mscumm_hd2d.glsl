// ============================================================================
// mSCUMM Portable Shader — Gouache HDR + HD-2D Lumière Vivante (v2)
// Aligné sur mDOSBOX v2 :
//   - Gouache HDR : Kuwahara 4 quadrants (rayon 2 px) + contours encre Sobel
//                   + protection micro-textes + vibrance gouache (+42 %)
//   - HD-2D       : Tilt-Shift Diorama (8-tap hors UI) + Bloom 2 anneaux 0.78
//                   + Rim-Light chaud/froid sur normales Sobel + ACES + vignette
// Compatible : OpenGL 2.1/3.2 (macOS), OpenGL ES 2.0/3.0 (Android Huion Note E)
//
// Modes (u_mode):
//   0.0 = Classique (passthrough)
//   1.0 = Gouache HDR
//   2.0 = HD-2D Lumière Vivante
//   3.0 = Gouache + HD-2D
// ============================================================================

varying vec2 texCoord;
varying vec4 blendColor;

uniform sampler2D shaderTexture;
uniform sampler2D depthTexture;
uniform float u_mode;
uniform float u_time;
uniform float u_hasDepth;
uniform vec2 u_pointer;
uniform vec2 u_texSize;
uniform vec2 u_texFullSize;
uniform vec2 u_uvScale;

float luma(vec3 c) {
    return dot(c, vec3(0.2126, 0.7152, 0.0722));
}

vec3 toLinear(vec3 c) {
    return pow(max(c, vec3(0.0)), vec3(2.2));
}

vec3 toSRGB(vec3 c) {
    return pow(max(c, vec3(0.0)), vec3(1.0 / 2.2));
}

vec2 clampUV(vec2 uv) {
    vec2 halfPx = 0.5 / max(u_texFullSize, vec2(1.0));
    return clamp(uv, halfPx, max(u_uvScale - halfPx, halfPx));
}

// ----------------------------------------------------------------------------
// 1. Gouache HDR v2 : Kuwahara 4 quadrants (rayon 2 px) + encre Sobel + micro-textes
// ----------------------------------------------------------------------------
vec3 sampleGouache(vec2 uv) {
    vec2 px = 1.0 / max(u_texFullSize, vec2(1.0));
    vec3 orig = texture2D(shaderTexture, clampUV(uv)).rgb;

    vec3 m0 = vec3(0.0), s0 = vec3(0.0);
    vec3 m1 = vec3(0.0), s1 = vec3(0.0);
    vec3 m2 = vec3(0.0), s2 = vec3(0.0);
    vec3 m3 = vec3(0.0), s3 = vec3(0.0);

    for (int j = -2; j <= 0; ++j) {
        for (int i = -2; i <= 0; ++i) {
            vec3 c0 = texture2D(shaderTexture, clampUV(uv + vec2(float(i), float(j)) * px)).rgb;
            m0 += c0; s0 += c0 * c0;
            vec3 c1 = texture2D(shaderTexture, clampUV(uv + vec2(float(-i), float(j)) * px)).rgb;
            m1 += c1; s1 += c1 * c1;
            vec3 c2 = texture2D(shaderTexture, clampUV(uv + vec2(float(i), float(-j)) * px)).rgb;
            m2 += c2; s2 += c2 * c2;
            vec3 c3 = texture2D(shaderTexture, clampUV(uv + vec2(float(-i), float(-j)) * px)).rgb;
            m3 += c3; s3 += c3 * c3;
        }
    }

    float minVar = 1e6;
    vec3 kuwahara = orig;

    vec3 mean0 = m0 / 9.0; vec3 var0 = abs(s0 / 9.0 - mean0 * mean0); float v0 = var0.r + var0.g + var0.b;
    if (v0 < minVar) { minVar = v0; kuwahara = mean0; }
    vec3 mean1 = m1 / 9.0; vec3 var1 = abs(s1 / 9.0 - mean1 * mean1); float v1 = var1.r + var1.g + var1.b;
    if (v1 < minVar) { minVar = v1; kuwahara = mean1; }
    vec3 mean2 = m2 / 9.0; vec3 var2 = abs(s2 / 9.0 - mean2 * mean2); float v2 = var2.r + var2.g + var2.b;
    if (v2 < minVar) { minVar = v2; kuwahara = mean2; }
    vec3 mean3 = m3 / 9.0; vec3 var3 = abs(s3 / 9.0 - mean3 * mean3); float v3 = var3.r + var3.g + var3.b;
    if (v3 < minVar) { minVar = v3; kuwahara = mean3; }

    float lL = luma(texture2D(shaderTexture, clampUV(uv + vec2(-px.x, 0.0))).rgb);
    float lR = luma(texture2D(shaderTexture, clampUV(uv + vec2( px.x, 0.0))).rgb);
    float lU = luma(texture2D(shaderTexture, clampUV(uv + vec2(0.0, -px.y))).rgb);
    float lD = luma(texture2D(shaderTexture, clampUV(uv + vec2(0.0,  px.y))).rgb);
    float edge = clamp(length(vec2(lL - lR, lU - lD)) * 2.2, 0.0, 1.0);
    float ink = smoothstep(0.32, 0.85, edge) * 0.34;

    // Protection des micro-textes (fort contraste 1 px)
    float textSharp = smoothstep(0.65, 0.92, max(abs(luma(orig) - lL), abs(luma(orig) - lU)));
    vec3 painted = mix(kuwahara, orig, textSharp * 0.55);
    painted *= (1.0 - ink * (1.0 - textSharp * 0.7));

    // Vibrance gouache (+42 %) + chaleur papier
    float lum = luma(painted);
    float maxC = max(painted.r, max(painted.g, painted.b));
    float minC = min(painted.r, min(painted.g, painted.b));
    float sat = (maxC - minC) / (maxC + 0.001);
    float vibrance = (1.0 - sat) * 0.42 + 0.14;
    painted = mix(vec3(lum), painted, 1.0 + vibrance);
    painted = pow(clamp(painted, 0.0, 1.0), vec3(0.94));
    painted *= vec3(1.02, 1.00, 0.96);

    vec2 gPos = uv * u_texFullSize * 1.15;
    float grain = fract(sin(dot(floor(gPos), vec2(12.9898, 78.233))) * 43758.5453) - 0.5;
    painted += grain * 0.018 * smoothstep(0.04, 0.25, lum);
    return clamp(painted, 0.0, 1.0);
}

// ----------------------------------------------------------------------------
// 2. HD-2D Lumière Vivante v2 : Tilt-Shift Diorama + Bloom 0.78 + Rim-Light
// ----------------------------------------------------------------------------
vec3 applyHD2D(vec2 uv, bool useGouache) {
    vec2 px = 1.0 / max(u_texFullSize, vec2(1.0));
    vec2 uvNorm = clamp(uv / max(u_uvScale, vec2(0.0001)), vec2(0.0), vec2(1.0));

    // En OpenGL/GLES ScummVM, uvNorm.y = 0 en haut, 1 en bas :
    // protège la bande UI basse (verbes / inventaire)
    float yFromTop = uvNorm.y;
    float sceneMask = 1.0 - smoothstep(0.76, 0.86, yFromTop);

    vec3 col = useGouache ? sampleGouache(uv) : texture2D(shaderTexture, clampUV(uv)).rgb;

    // Vrai Tilt-Shift / Bokeh Diorama (bande nette centrale, bokeh 8-tap haut/bas hors UI)
    float focusDist = abs(yFromTop - 0.52);
    float tiltBlur = smoothstep(0.16, 0.48, focusDist) * sceneMask * 0.78;
    if (tiltBlur > 0.02) {
        vec3 bokeh = vec3(0.0);
        float rad = 2.6 * tiltBlur + 0.8;
        for (int i = 0; i < 8; ++i) {
            float a = float(i) * 0.78539816;
            bokeh += texture2D(shaderTexture, clampUV(uv + vec2(cos(a), sin(a)) * px * rad)).rgb;
        }
        col = mix(col, bokeh / 8.0, tiltBlur);
    }

    // Normales Sobel
    float lL = luma(texture2D(shaderTexture, clampUV(uv + vec2(-px.x, 0.0))).rgb);
    float lR = luma(texture2D(shaderTexture, clampUV(uv + vec2( px.x, 0.0))).rgb);
    float lU = luma(texture2D(shaderTexture, clampUV(uv + vec2(0.0, -px.y))).rgb);
    float lD = luma(texture2D(shaderTexture, clampUV(uv + vec2(0.0,  px.y))).rgb);
    vec3 normal = normalize(vec3((lL - lR) * 2.8, (lU - lD) * 2.8, 0.52));

    // Bloom cinématique sur 2 anneaux (5 px et 14 px, seuil 0.42)
    vec3 bloomAccum = vec3(0.0);
    vec2 lightVec = vec2(0.0);
    vec3 lightCol = vec3(0.0);
    float lightWeight = 0.0;

    for (int i = 0; i < 8; ++i) {
        float ang = float(i) * 0.78539816;
        vec2 dir = vec2(cos(ang), sin(ang));
        vec3 s1 = texture2D(shaderTexture, clampUV(uv + dir * px * 5.0)).rgb;
        vec3 s2 = texture2D(shaderTexture, clampUV(uv + dir * px * 14.0)).rgb;
        float em1 = smoothstep(0.42, 0.90, max(luma(s1), max(s1.r, s1.g) * 0.95));
        float em2 = smoothstep(0.46, 0.92, max(luma(s2), max(s2.r, s2.g) * 0.95));
        bloomAccum += s1 * em1 * 0.65 + s2 * em2 * 0.35;
        float w = em1 * 0.7 + em2 * 0.3;
        lightVec += dir * w;
        lightCol += (s1 * em1 + s2 * em2 * 0.5);
        lightWeight += w;
    }
    bloomAccum /= 8.0;

    // Scintillement organique subtil sur sources chaudes
    float warmth = clamp((bloomAccum.r - bloomAccum.b) * 1.8, 0.0, 1.0);
    float flicker = 1.0 + warmth * (0.045 * sin(u_time * 6.3 + uvNorm.x * 7.0)
                                  + 0.030 * sin(u_time * 13.7 + uvNorm.y * 5.0));

    vec3 linCol = toLinear(col);
    if (lightWeight > 0.01) {
        vec3 normLightDir = normalize(vec3(lightVec, 0.40 * lightWeight + 0.25));
        float ndotl = max(dot(normal, normLightDir), 0.0);
        vec3 avgLight = lightCol / max(lightWeight, 0.001);
        linCol += linCol * avgLight * (0.45 + 1.15 * ndotl) * min(lightWeight * 0.34, 0.58) * sceneMask * flicker;
    }

    // Rim-Light directionnel chaud/froid + bloom 0.78
    float sunRim = max(dot(normal, normalize(vec3(0.6, 0.6, 0.45))), 0.0);
    linCol += linCol * vec3(1.18, 0.96, 0.74) * pow(sunRim, 2.0) * 0.26 * sceneMask;
    linCol += toLinear(bloomAccum) * (0.78 * flicker) * (0.45 + 0.55 * sceneMask);

    // Brume bleutée atmosphérique en haut de scène
    float atmo = smoothstep(0.32, 0.04, yFromTop) * sceneMask * 0.16;
    linCol = mix(linCol, linCol * vec3(0.86, 0.94, 1.14) + vec3(0.015, 0.024, 0.045), atmo);

    // ACES contrasté (0.72) + vignette douce
    vec3 mapped = (linCol * (2.51 * linCol + 0.03)) / (linCol * (2.43 * linCol + 0.59) + 0.14);
    vec3 finalCol = mix(toSRGB(linCol), toSRGB(mapped), 0.72 * sceneMask);

    vec2 vPos = uvNorm - vec2(0.5);
    float vig = 1.0 - dot(vPos, vPos) * 0.38 * sceneMask;
    finalCol *= clamp(vig, 0.72, 1.0);
    return clamp(finalCol, 0.0, 1.0);
}

void main() {
    vec2 uv = clampUV(texCoord);
    vec3 outCol;
    if (u_mode < 0.5) {
        outCol = texture2D(shaderTexture, uv).rgb;
    } else if (u_mode < 1.5) {
        outCol = sampleGouache(uv);
    } else if (u_mode < 2.5) {
        outCol = applyHD2D(uv, false);
    } else {
        outCol = applyHD2D(uv, true);
    }
    gl_FragColor = vec4(outCol, 1.0) * blendColor;
}
