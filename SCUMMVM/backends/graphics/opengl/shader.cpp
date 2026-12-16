/* ScummVM - Graphic Adventure Engine
 *
 * ScummVM is the legal property of its developers, whose names
 * are too numerous to list here. Please refer to the COPYRIGHT
 * file distributed with this source distribution.
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program.  If not, see <http://www.gnu.org/licenses/>.
 *
 */

#include "backends/graphics/opengl/shader.h"
#include "graphics/opengl/debug.h"

#if !USE_FORCED_GLES

namespace Common {
DECLARE_SINGLETON(OpenGL::ShaderManager);
}

namespace OpenGL {

namespace {

#pragma mark - Builtin Shader Sources -

const char *const g_defaultShaderAttributes[] = {
	"position", "texCoordIn", "blendColorIn", nullptr
};

const char *const g_defaultVertexShader =
	"attribute vec4 position;\n"
	"attribute vec2 texCoordIn;\n"
	"attribute vec4 blendColorIn;\n"
	"\n"
	"uniform mat4 projection;\n"
	"\n"
	"varying vec2 texCoord;\n"
	"varying vec4 blendColor;\n"
	"\n"
	"void main(void) {\n"
	"\ttexCoord    = texCoordIn;\n"
	"\tblendColor  = blendColorIn;\n"
	"\tgl_Position = projection * position;\n"
	"}\n";

const char *const g_defaultFragmentShader =
	"varying vec2 texCoord;\n"
	"varying vec4 blendColor;\n"
	"\n"
	"uniform sampler2D shaderTexture;\n"
	"\n"
	"void main(void) {\n"
	"\tgl_FragColor = blendColor * texture2D(shaderTexture, texCoord);\n"
	"}\n";

const char *const g_lookUpFragmentShader =
	"varying vec2 texCoord;\n"
	"varying vec4 blendColor;\n"
	"\n"
	"uniform sampler2D shaderTexture;\n"
	"uniform sampler2D palette;\n"
	"\n"
	"const float scaleFactor = 255.0 / 256.0;\n"
	"const float offsetFactor = 1.0 / (2.0 * 256.0);\n"
	"\n"
	"void main(void) {\n"
	"\tvec4 index = texture2D(shaderTexture, texCoord);\n"
	"\tgl_FragColor = blendColor * texture2D(palette, vec2(index.a * scaleFactor + offsetFactor, 0.0));\n"
	"}\n";

// Copie de shaders/mscumm_hd2d.glsl (commentaires retirés).
const char *const g_mscummHD2DFragmentShader =
	"varying vec2 texCoord;\n"
	"varying vec4 blendColor;\n"
	"uniform sampler2D shaderTexture;\n"
	"uniform float u_mode;\n"
	"uniform float u_time;\n"
	"uniform vec2 u_texSize;      // image du jeu, en texels\n"
	"uniform vec2 u_texFullSize;  // texture complète\n"
	"uniform vec2 u_uvScale;      // part de la texture occupée par l'image\n"
	"float luma(vec3 c) { return dot(c, vec3(0.2126, 0.7152, 0.0722)); }\n"
	"vec3 texel(vec2 i) {\n"
	"    return texture2D(shaderTexture, (clamp(i, vec2(0.0), u_texSize - 1.0) + 0.5) / u_texFullSize).rgb;\n"
	"}\n"
	"vec3 flatTexel(vec2 i) {\n"
	"    vec3 c = texel(i);\n"
	"    vec3 sum = c;\n"
	"    float total = 1.0;\n"
	"    for (int y = -2; y <= 2; ++y) {\n"
	"        for (int x = -2; x <= 2; ++x) {\n"
	"            float d = abs(float(x)) + abs(float(y));\n"
	"            if (d < 0.5 || d > 2.5) continue;\n"
	"            vec3 n = texel(i + vec2(float(x), float(y)));\n"
	"            float w = (1.0 - smoothstep(0.08, 0.24, distance(n, c))) / d;\n"
	"            sum += n * w;\n"
	"            total += w;\n"
	"        }\n"
	"    }\n"
	"    return sum / total;\n"
	"}\n"
	"bool sim(vec3 a, vec3 b) { return distance(a, b) < 0.22; }\n"
	"vec3 smoothUpscale(vec2 p, bool paint) {\n"
	"    vec2 i = floor(p);\n"
	"    vec2 f = p - i - 0.5;\n"
	"    vec2 s = vec2(f.x < 0.0 ? -1.0 : 1.0, f.y < 0.0 ? -1.0 : 1.0);\n"
	"    float aa = clamp(u_texSize.x / 1600.0, 0.1, 0.6);\n"
	"    vec3 C = paint ? flatTexel(i) : texel(i);\n"
	"    vec3 H = paint ? flatTexel(i + vec2(s.x, 0.0)) : texel(i + vec2(s.x, 0.0));\n"
	"    vec3 V = paint ? flatTexel(i + vec2(0.0, s.y)) : texel(i + vec2(0.0, s.y));\n"
	"    if (sim(H, V) && !sim(C, H)\n"
	"        && !sim(H, texel(i - vec2(0.0, s.y))) && !sim(V, texel(i - vec2(s.x, 0.0)))) {\n"
	"        float d = abs(f.x) + abs(f.y);\n"
	"        float e = 1.4 * aa;\n"
	"        return mix(C, 0.5 * (H + V), smoothstep(0.5 - e, 0.5 + e, d));\n"
	"    }\n"
	"    vec2 a = clamp((abs(f) - 0.5) / aa + 0.5, 0.0, 1.0);\n"
	"    return mix(mix(C, H, a.x), V, a.y);\n"
	"}\n"
	"float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }\n"
	"float noise(vec2 p) {\n"
	"    vec2 i = floor(p);\n"
	"    vec2 f = fract(p);\n"
	"    f = f * f * (3.0 - 2.0 * f);\n"
	"    return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),\n"
	"               mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);\n"
	"}\n"
	"vec3 gouacheBase(vec2 p, float yTop) {\n"
	"    vec2 wobble = vec2(noise(p * 0.38), noise(p * 0.38 + 17.0)) - 0.5;\n"
	"    return smoothUpscale(p + wobble * (yTop < 0.72 ? 0.6 : 0.0), true);\n"
	"}\n"
	"vec3 gouacheFinish(vec3 col, vec2 p, float yTop) {\n"
	"    if (yTop >= 0.72) return col;\n"
	"    float lum = luma(col);\n"
	"    col = clamp(mix(vec3(lum), col, 1.14), 0.0, 1.0);\n"
	"    float grain = noise(p * 2.6) * 0.65 + noise(vec2(p.x * 0.7, p.y * 3.5)) * 0.35 - 0.5;\n"
	"    return clamp(col + grain * 0.11 * (1.0 - lum * 0.6) * smoothstep(0.03, 0.2, lum), 0.0, 1.0);\n"
	"}\n"
	"vec3 softTexel(vec2 p) {\n"
	"    vec2 q = p - 0.5;\n"
	"    vec2 i = floor(q);\n"
	"    vec2 f = q - i;\n"
	"    return mix(mix(texel(i), texel(i + vec2(1.0, 0.0)), f.x),\n"
	"               mix(texel(i + vec2(0.0, 1.0)), texel(i + vec2(1.0, 1.0)), f.x), f.y);\n"
	"}\n"
	"vec3 hd2dLight(vec3 col, vec2 p, vec2 uv, float flicker) {\n"
	"    if (uv.y >= 0.72) return col;\n"
	"    vec3 base = col;\n"
	"    vec3 glow = vec3(0.0);\n"
	"    vec3 haze = vec3(0.0);\n"
	"    float total = 0.0;\n"
	"    for (int i = 0; i < 32; ++i) {\n"
	"        float r = 1.0 + 8.0 * sqrt((float(i) + 0.5) / 32.0);\n"
	"        float a = float(i) * 2.399963;\n"
	"        vec3 s = softTexel(p + vec2(cos(a), sin(a)) * r);\n"
	"        float w = exp(-r * r / 34.0);\n"
	"        glow += s * smoothstep(0.55, 0.92, luma(s)) * w;\n"
	"        haze += s * w;\n"
	"        total += w;\n"
	"    }\n"
	"    glow /= total;\n"
	"    haze /= total;\n"
	"    col += (1.0 - col) * glow * vec3(0.55, 0.47, 0.34) * flicker;\n"
	"    col += haze * (1.0 - col) * (1.0 - luma(col)) * 0.22;\n"
	"    col = mix(col, col * col * (3.0 - 2.0 * col), 0.30);\n"
	"    col *= mix(vec3(0.90, 0.95, 1.10), vec3(1.05, 1.01, 0.95), smoothstep(0.15, 0.75, luma(col)));\n"
	"    vec2 v = vec2(uv.x - 0.5, (uv.y - 0.36) * 1.35);\n"
	"    col *= 1.0 - 0.45 * smoothstep(0.12, 0.45, dot(v, v));\n"
	"    return mix(clamp(col, 0.0, 1.0), base, smoothstep(0.58, 0.72, uv.y));\n"
	"}\n"
	"void main() {\n"
	"    vec2 p = texCoord * u_texFullSize;\n"
	"    vec2 uv = texCoord / u_uvScale;\n"
	"    float flicker = 1.0 + 0.04 * sin(u_time * 6.3 + uv.x * 7.0);\n"
	"    vec3 rgb;\n"
	"    if (u_mode < 0.5) {\n"
	"        rgb = texture2D(shaderTexture, texCoord).rgb;\n"
	"    } else if (u_mode < 1.5) {\n"
	"        rgb = gouacheFinish(gouacheBase(p, uv.y), p, uv.y);\n"
	"    } else if (u_mode < 2.5) {\n"
	"        rgb = hd2dLight(smoothUpscale(p, false), p, uv, flicker);\n"
	"    } else {\n"
	"        rgb = gouacheFinish(hd2dLight(gouacheBase(p, uv.y), p, uv, flicker), p, uv.y);\n"
	"    }\n"
	"    gl_FragColor = blendColor * vec4(rgb, 1.0);\n"
	"}\n";

} // End of anonymous namespace

ShaderManager::ShaderManager() {
	for (int i = 0; i < ARRAYSIZE(_builtIn); ++i) {
		_builtIn[i] = nullptr;
	}
}

ShaderManager::~ShaderManager() {
	for (int i = 0; i < ARRAYSIZE(_builtIn); ++i) {
		delete _builtIn[i];
	}
}

void ShaderManager::notifyDestroy() {
	for (int i = 0; i < ARRAYSIZE(_builtIn); ++i) {
		delete _builtIn[i];
		_builtIn[i] = nullptr;
	}
}

void ShaderManager::notifyCreate() {
	// Ensure everything is destroyed
	notifyDestroy();

	_builtIn[kDefault] = Shader::fromStrings("default", g_defaultVertexShader, g_defaultFragmentShader, g_defaultShaderAttributes, 110);
	_builtIn[kCLUT8LookUp] = Shader::fromStrings("clut8lookup", g_defaultVertexShader, g_lookUpFragmentShader, g_defaultShaderAttributes, 110);
	_builtIn[kCLUT8LookUp]->setUniform("palette", 1);
	_builtIn[kMSCUMMHD2D] = Shader::fromStrings("mscumm_hd2d", g_defaultVertexShader, g_mscummHD2DFragmentShader, g_defaultShaderAttributes, 110);
	_builtIn[kMSCUMMHD2D]->setUniform("depthTexture", 1);

	for (uint i = 0; i < kMaxUsages; ++i) {
		_builtIn[i]->setUniform("shaderTexture", 0);
	}
}

Shader *ShaderManager::query(ShaderUsage shader) const {
	if (shader == kMaxUsages) {
		warning("OpenGL: ShaderManager::query used with kMaxUsages");
		return nullptr;
	}

	assert(_builtIn[shader]);
	return _builtIn[shader]->clone();
}

} // End of namespace OpenGL

#endif // !USE_FORCED_GLES
