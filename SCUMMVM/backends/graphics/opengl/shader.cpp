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

const char *const g_mscummHD2DFragmentShader =
	"varying vec2 texCoord;\n"
	"varying vec4 blendColor;\n"
	"\n"
	"uniform sampler2D shaderTexture;\n"
	"uniform sampler2D depthTexture;\n"
	"uniform float u_mode;\n"
	"uniform float u_time;\n"
	"uniform float u_hasDepth;\n"
	"uniform vec2 u_pointer;\n"
	"uniform vec2 u_texSize;\n"
	"uniform vec2 u_texFullSize;\n"
	"uniform vec2 u_uvScale;\n"
	"\n"
	"float luma(vec3 c) {\n"
	"\treturn dot(c, vec3(0.2126, 0.7152, 0.0722));\n"
	"}\n"
	"vec3 toLinear(vec3 c) {\n"
	"\treturn pow(max(c, vec3(0.0)), vec3(2.2));\n"
	"}\n"
	"vec3 toSRGB(vec3 c) {\n"
	"\treturn pow(max(c, vec3(0.0)), vec3(1.0 / 2.2));\n"
	"}\n"
	"vec2 clampUV(vec2 uv) {\n"
	"\tvec2 halfPx = 0.5 / max(u_texFullSize, vec2(1.0));\n"
	"\treturn clamp(uv, halfPx, max(u_uvScale - halfPx, halfPx));\n"
	"}\n"
	"vec3 sampleGouache(vec2 uv) {\n"
	"\tvec2 px = 1.0 / max(u_texFullSize, vec2(1.0));\n"
	"\tvec3 orig = texture2D(shaderTexture, clampUV(uv)).rgb;\n"
	"\tvec3 m0 = vec3(0.0), s0 = vec3(0.0);\n"
	"\tvec3 m1 = vec3(0.0), s1 = vec3(0.0);\n"
	"\tvec3 m2 = vec3(0.0), s2 = vec3(0.0);\n"
	"\tvec3 m3 = vec3(0.0), s3 = vec3(0.0);\n"
	"\tfor (int j = -2; j <= 0; ++j) {\n"
	"\t\tfor (int i = -2; i <= 0; ++i) {\n"
	"\t\t\tvec3 c0 = texture2D(shaderTexture, clampUV(uv + vec2(float(i), float(j)) * px)).rgb;\n"
	"\t\t\tm0 += c0; s0 += c0 * c0;\n"
	"\t\t\tvec3 c1 = texture2D(shaderTexture, clampUV(uv + vec2(float(-i), float(j)) * px)).rgb;\n"
	"\t\t\tm1 += c1; s1 += c1 * c1;\n"
	"\t\t\tvec3 c2 = texture2D(shaderTexture, clampUV(uv + vec2(float(i), float(-j)) * px)).rgb;\n"
	"\t\t\tm2 += c2; s2 += c2 * c2;\n"
	"\t\t\tvec3 c3 = texture2D(shaderTexture, clampUV(uv + vec2(float(-i), float(-j)) * px)).rgb;\n"
	"\t\t\tm3 += c3; s3 += c3 * c3;\n"
	"\t\t}\n"
	"\t}\n"
	"\tfloat minVar = 1e6;\n"
	"\tvec3 kuwahara = orig;\n"
	"\tvec3 mean0 = m0 / 9.0; vec3 var0 = abs(s0 / 9.0 - mean0 * mean0); float v0 = var0.r + var0.g + var0.b;\n"
	"\tif (v0 < minVar) { minVar = v0; kuwahara = mean0; }\n"
	"\tvec3 mean1 = m1 / 9.0; vec3 var1 = abs(s1 / 9.0 - mean1 * mean1); float v1 = var1.r + var1.g + var1.b;\n"
	"\tif (v1 < minVar) { minVar = v1; kuwahara = mean1; }\n"
	"\tvec3 mean2 = m2 / 9.0; vec3 var2 = abs(s2 / 9.0 - mean2 * mean2); float v2 = var2.r + var2.g + var2.b;\n"
	"\tif (v2 < minVar) { minVar = v2; kuwahara = mean2; }\n"
	"\tvec3 mean3 = m3 / 9.0; vec3 var3 = abs(s3 / 9.0 - mean3 * mean3); float v3 = var3.r + var3.g + var3.b;\n"
	"\tif (v3 < minVar) { minVar = v3; kuwahara = mean3; }\n"
	"\tfloat lL = luma(texture2D(shaderTexture, clampUV(uv + vec2(-px.x, 0.0))).rgb);\n"
	"\tfloat lR = luma(texture2D(shaderTexture, clampUV(uv + vec2( px.x, 0.0))).rgb);\n"
	"\tfloat lU = luma(texture2D(shaderTexture, clampUV(uv + vec2(0.0, -px.y))).rgb);\n"
	"\tfloat lD = luma(texture2D(shaderTexture, clampUV(uv + vec2(0.0,  px.y))).rgb);\n"
	"\tfloat edge = clamp(length(vec2(lL - lR, lU - lD)) * 2.2, 0.0, 1.0);\n"
	"\tfloat ink = smoothstep(0.32, 0.85, edge) * 0.34;\n"
	"\tfloat textSharp = smoothstep(0.65, 0.92, max(abs(luma(orig) - lL), abs(luma(orig) - lU)));\n"
	"\tvec3 painted = mix(kuwahara, orig, textSharp * 0.55);\n"
	"\tpainted *= (1.0 - ink * (1.0 - textSharp * 0.7));\n"
	"\tfloat lum = luma(painted);\n"
	"\tfloat maxC = max(painted.r, max(painted.g, painted.b));\n"
	"\tfloat minC = min(painted.r, min(painted.g, painted.b));\n"
	"\tfloat sat = (maxC - minC) / (maxC + 0.001);\n"
	"\tfloat vibrance = (1.0 - sat) * 0.42 + 0.14;\n"
	"\tpainted = mix(vec3(lum), painted, 1.0 + vibrance);\n"
	"\tpainted = pow(clamp(painted, 0.0, 1.0), vec3(0.94));\n"
	"\tpainted *= vec3(1.02, 1.00, 0.96);\n"
	"\tvec2 gPos = uv * u_texFullSize * 1.15;\n"
	"\tfloat grain = fract(sin(dot(floor(gPos), vec2(12.9898, 78.233))) * 43758.5453) - 0.5;\n"
	"\tpainted += grain * 0.018 * smoothstep(0.04, 0.25, lum);\n"
	"\treturn clamp(painted, 0.0, 1.0);\n"
	"}\n"
	"vec3 applyHD2D(vec2 uv, bool useGouache) {\n"
	"\tvec2 px = 1.0 / max(u_texFullSize, vec2(1.0));\n"
	"\tvec2 uvNorm = clamp(uv / max(u_uvScale, vec2(0.0001)), vec2(0.0), vec2(1.0));\n"
	"\tfloat yFromTop = uvNorm.y;\n"
	"\tfloat sceneMask = 1.0 - smoothstep(0.76, 0.86, yFromTop);\n"
	"\tvec3 col = useGouache ? sampleGouache(uv) : texture2D(shaderTexture, clampUV(uv)).rgb;\n"
	"\tfloat focusDist = abs(yFromTop - 0.52);\n"
	"\tfloat tiltBlur = smoothstep(0.16, 0.48, focusDist) * sceneMask * 0.78;\n"
	"\tif (tiltBlur > 0.02) {\n"
	"\t\tvec3 bokeh = vec3(0.0);\n"
	"\t\tfloat rad = 2.6 * tiltBlur + 0.8;\n"
	"\t\tfor (int i = 0; i < 8; ++i) {\n"
	"\t\t\tfloat a = float(i) * 0.78539816;\n"
	"\t\t\tbokeh += texture2D(shaderTexture, clampUV(uv + vec2(cos(a), sin(a)) * px * rad)).rgb;\n"
	"\t\t}\n"
	"\t\tcol = mix(col, bokeh / 8.0, tiltBlur);\n"
	"\t}\n"
	"\tfloat lL = luma(texture2D(shaderTexture, clampUV(uv + vec2(-px.x, 0.0))).rgb);\n"
	"\tfloat lR = luma(texture2D(shaderTexture, clampUV(uv + vec2( px.x, 0.0))).rgb);\n"
	"\tfloat lU = luma(texture2D(shaderTexture, clampUV(uv + vec2(0.0, -px.y))).rgb);\n"
	"\tfloat lD = luma(texture2D(shaderTexture, clampUV(uv + vec2(0.0,  px.y))).rgb);\n"
	"\tvec3 normal = normalize(vec3((lL - lR) * 2.8, (lU - lD) * 2.8, 0.52));\n"
	"\tvec3 bloomAccum = vec3(0.0);\n"
	"\tvec2 lightVec = vec2(0.0);\n"
	"\tvec3 lightCol = vec3(0.0);\n"
	"\tfloat lightWeight = 0.0;\n"
	"\tfor (int i = 0; i < 8; ++i) {\n"
	"\t\tfloat ang = float(i) * 0.78539816;\n"
	"\t\tvec2 dir = vec2(cos(ang), sin(ang));\n"
	"\t\tvec3 s1 = texture2D(shaderTexture, clampUV(uv + dir * px * 5.0)).rgb;\n"
	"\t\tvec3 s2 = texture2D(shaderTexture, clampUV(uv + dir * px * 14.0)).rgb;\n"
	"\t\tfloat em1 = smoothstep(0.42, 0.90, max(luma(s1), max(s1.r, s1.g) * 0.95));\n"
	"\t\tfloat em2 = smoothstep(0.46, 0.92, max(luma(s2), max(s2.r, s2.g) * 0.95));\n"
	"\t\tbloomAccum += s1 * em1 * 0.65 + s2 * em2 * 0.35;\n"
	"\t\tfloat w = em1 * 0.7 + em2 * 0.3;\n"
	"\t\tlightVec += dir * w;\n"
	"\t\tlightCol += (s1 * em1 + s2 * em2 * 0.5);\n"
	"\t\tlightWeight += w;\n"
	"\t}\n"
	"\tbloomAccum /= 8.0;\n"
	"\tfloat warmth = clamp((bloomAccum.r - bloomAccum.b) * 1.8, 0.0, 1.0);\n"
	"\tfloat flicker = 1.0 + warmth * (0.045 * sin(u_time * 6.3 + uvNorm.x * 7.0)\n"
	"\t                              + 0.030 * sin(u_time * 13.7 + uvNorm.y * 5.0));\n"
	"\tvec3 linCol = toLinear(col);\n"
	"\tif (lightWeight > 0.01) {\n"
	"\t\tvec3 normLightDir = normalize(vec3(lightVec, 0.40 * lightWeight + 0.25));\n"
	"\t\tfloat ndotl = max(dot(normal, normLightDir), 0.0);\n"
	"\t\tvec3 avgLight = lightCol / max(lightWeight, 0.001);\n"
	"\t\tlinCol += linCol * avgLight * (0.45 + 1.15 * ndotl) * min(lightWeight * 0.34, 0.58) * sceneMask * flicker;\n"
	"\t}\n"
	"\tfloat sunRim = max(dot(normal, normalize(vec3(0.6, 0.6, 0.45))), 0.0);\n"
	"\tlinCol += linCol * vec3(1.18, 0.96, 0.74) * pow(sunRim, 2.0) * 0.26 * sceneMask;\n"
	"\tlinCol += toLinear(bloomAccum) * (0.78 * flicker) * (0.45 + 0.55 * sceneMask);\n"
	"\tfloat atmo = smoothstep(0.32, 0.04, yFromTop) * sceneMask * 0.16;\n"
	"\tlinCol = mix(linCol, linCol * vec3(0.86, 0.94, 1.14) + vec3(0.015, 0.024, 0.045), atmo);\n"
	"\tvec3 mapped = (linCol * (2.51 * linCol + 0.03)) / (linCol * (2.43 * linCol + 0.59) + 0.14);\n"
	"\tvec3 finalCol = mix(toSRGB(linCol), toSRGB(mapped), 0.72 * sceneMask);\n"
	"\tvec2 vPos = uvNorm - vec2(0.5);\n"
	"\tfloat vig = 1.0 - dot(vPos, vPos) * 0.38 * sceneMask;\n"
	"\tfinalCol *= clamp(vig, 0.72, 1.0);\n"
	"\treturn clamp(finalCol, 0.0, 1.0);\n"
	"}\n"
	"void main(void) {\n"
	"\tvec3 rgb;\n"
	"\tif (u_mode < 0.5) {\n"
	"\t\trgb = texture2D(shaderTexture, texCoord).rgb;\n"
	"\t} else if (u_mode < 1.5) {\n"
	"\t\trgb = sampleGouache(texCoord);\n"
	"\t} else if (u_mode < 2.5) {\n"
	"\t\trgb = applyHD2D(texCoord, false);\n"
	"\t} else {\n"
	"\t\trgb = applyHD2D(texCoord, true);\n"
	"\t}\n"
	"\tgl_FragColor = blendColor * vec4(rgb, 1.0);\n"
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
