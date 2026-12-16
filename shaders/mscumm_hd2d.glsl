// ============================================================================
// mSCUMM — Gouache HDR + HD-2D Lumière Vivante (v3, porté de mDOSBOX)
// Compatible OpenGL 2.1 (macOS) et OpenGL ES 2.0 (Huion Note E).
// u_mode : 0 Classique, 1 Gouache HDR, 2 HD-2D, 3 Gouache + HD-2D.
// Source du shader compilé : SCUMMVM/backends/graphics/opengl/shader.cpp (copie).
// ============================================================================

varying vec2 texCoord;
varying vec4 blendColor;

uniform sampler2D shaderTexture;
uniform float u_mode;
uniform float u_time;
uniform vec2 u_texSize;      // image du jeu, en texels
uniform vec2 u_texFullSize;  // texture complète
uniform vec2 u_uvScale;      // part de la texture occupée par l'image

float luma(vec3 c) { return dot(c, vec3(0.2126, 0.7152, 0.0722)); }

vec3 texel(vec2 i) {
    return texture2D(shaderTexture, (clamp(i, vec2(0.0), u_texSize - 1.0) + 0.5) / u_texFullSize).rgb;
}

// Couleurs voisines (tramage, dégradés) fondues ; traits, texte et contours intacts.
vec3 flatTexel(vec2 i) {
    vec3 c = texel(i);
    vec3 sum = c;
    float total = 1.0;
    for (int y = -2; y <= 2; ++y) {
        for (int x = -2; x <= 2; ++x) {
            float d = abs(float(x)) + abs(float(y));
            if (d < 0.5 || d > 2.5) continue;
            vec3 n = texel(i + vec2(float(x), float(y)));
            float w = (1.0 - smoothstep(0.08, 0.24, distance(n, c))) / d;
            sum += n * w;
            total += w;
        }
    }
    return sum / total;
}

bool sim(vec3 a, vec3 b) { return distance(a, b) < 0.22; }

// Agrandissement lissé : les escaliers deviennent des courbes, sans mélanger les aplats.
vec3 smoothUpscale(vec2 p, bool paint) {
    vec2 i = floor(p);
    vec2 f = p - i - 0.5;
    vec2 s = vec2(f.x < 0.0 ? -1.0 : 1.0, f.y < 0.0 ? -1.0 : 1.0);
    // Taille d'un pixel écran en texels, pour un affichage d'environ 1600 px de large
    // (évite fwidth, absent d'OpenGL ES 2.0 sans extension).
    float aa = clamp(u_texSize.x / 1600.0, 0.1, 0.6);
    vec3 C = paint ? flatTexel(i) : texel(i);
    vec3 H = paint ? flatTexel(i + vec2(s.x, 0.0)) : texel(i + vec2(s.x, 0.0));
    vec3 V = paint ? flatTexel(i + vec2(0.0, s.y)) : texel(i + vec2(0.0, s.y));
    if (sim(H, V) && !sim(C, H)
        && !sim(H, texel(i - vec2(0.0, s.y))) && !sim(V, texel(i - vec2(s.x, 0.0)))) {
        float d = abs(f.x) + abs(f.y);
        float e = 1.4 * aa;
        return mix(C, 0.5 * (H + V), smoothstep(0.5 - e, 0.5 + e, d));
    }
    vec2 a = clamp((abs(f) - 0.5) / aa + 0.5, 0.0, 1.0);
    return mix(mix(C, H, a.x), V, a.y);
}

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

float noise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
               mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Trait de pinceau : bord légèrement irrégulier + grain de papier.
vec3 gouacheBase(vec2 p, float yTop) {
    vec2 wobble = vec2(noise(p * 0.38), noise(p * 0.38 + 17.0)) - 0.5;
    return smoothUpscale(p + wobble * (yTop < 0.72 ? 0.6 : 0.0), true);
}

vec3 gouacheFinish(vec3 col, vec2 p, float yTop) {
    if (yTop >= 0.72) return col;
    float lum = luma(col);
    col = clamp(mix(vec3(lum), col, 1.14), 0.0, 1.0);
    float grain = noise(p * 2.6) * 0.65 + noise(vec2(p.x * 0.7, p.y * 3.5)) * 0.35 - 0.5;
    return clamp(col + grain * 0.11 * (1.0 - lum * 0.6) * smoothstep(0.03, 0.2, lum), 0.0, 1.0);
}

vec3 softTexel(vec2 p) {
    vec2 q = p - 0.5;
    vec2 i = floor(q);
    vec2 f = q - i;
    return mix(mix(texel(i), texel(i + vec2(1.0, 0.0)), f.x),
               mix(texel(i + vec2(0.0, 1.0)), texel(i + vec2(1.0, 1.0)), f.x), f.y);
}

// yTop : 0 en haut de l'image, 1 en bas. La barre des verbes (y >= 0.72) n'est pas retouchée.
vec3 hd2dLight(vec3 col, vec2 p, vec2 uv, float flicker) {
    if (uv.y >= 0.72) return col;
    vec3 base = col;
    vec3 glow = vec3(0.0);
    vec3 haze = vec3(0.0);
    float total = 0.0;
    for (int i = 0; i < 32; ++i) {
        float r = 1.0 + 8.0 * sqrt((float(i) + 0.5) / 32.0);
        float a = float(i) * 2.399963;
        vec3 s = softTexel(p + vec2(cos(a), sin(a)) * r);
        float w = exp(-r * r / 34.0);
        glow += s * smoothstep(0.55, 0.92, luma(s)) * w;
        haze += s * w;
        total += w;
    }
    glow /= total;
    haze /= total;

    // Halo des sources claires (mode « écran » : jamais de blanc brûlé)
    col += (1.0 - col) * glow * vec3(0.55, 0.47, 0.34) * flicker;
    // Lumière ambiante colorée qui déborde sur les zones sombres voisines
    col += haze * (1.0 - col) * (1.0 - luma(col)) * 0.22;
    // Contraste doux, ombres froides et lumières chaudes
    col = mix(col, col * col * (3.0 - 2.0 * col), 0.30);
    col *= mix(vec3(0.90, 0.95, 1.10), vec3(1.05, 1.01, 0.95), smoothstep(0.15, 0.75, luma(col)));
    // Profondeur : vignette sur la seule zone de jeu
    vec2 v = vec2(uv.x - 0.5, (uv.y - 0.36) * 1.35);
    col *= 1.0 - 0.45 * smoothstep(0.12, 0.45, dot(v, v));
    return mix(clamp(col, 0.0, 1.0), base, smoothstep(0.58, 0.72, uv.y));
}

void main() {
    vec2 p = texCoord * u_texFullSize;
    vec2 uv = texCoord / u_uvScale;
    float flicker = 1.0 + 0.04 * sin(u_time * 6.3 + uv.x * 7.0);
    vec3 rgb;
    if (u_mode < 0.5) {
        rgb = texture2D(shaderTexture, texCoord).rgb;
    } else if (u_mode < 1.5) {
        rgb = gouacheFinish(gouacheBase(p, uv.y), p, uv.y);
    } else if (u_mode < 2.5) {
        rgb = hd2dLight(smoothUpscale(p, false), p, uv, flicker);
    } else {
        rgb = gouacheFinish(hd2dLight(gouacheBase(p, uv.y), p, uv, flicker), p, uv.y);
    }
    gl_FragColor = blendColor * vec4(rgb, 1.0);
}
