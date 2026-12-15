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
	"float colDist(vec3 a, vec3 b) {\n"
	"\tvec3 d = abs(a - b);\n"
	"\treturn dot(d, vec3(0.30, 0.59, 0.11)) + length(d) * 0.35;\n"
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
	"vec3 texAt(vec2 uv) {\n"
	"\treturn texture2D(shaderTexture, clampUV(uv)).rgb;\n"
	"}\n"
	"vec3 sampleEdgeCrisp(vec2 uv) {\n"
	"\tvec2 fullSz = max(u_texFullSize, vec2(1.0));\n"
	"\tvec2 px = 1.0 / fullSz;\n"
	"\tvec2 tPos = uv * fullSz;\n"
	"\tvec2 center = (floor(tPos) + 0.5) * px;\n"
	"\tvec2 f = fract(tPos) - 0.5;\n"
	"\tvec3 cC = texAt(center);\n"
	"\tvec3 cL = texAt(center + vec2(-px.x, 0.0));\n"
	"\tvec3 cR = texAt(center + vec2( px.x, 0.0));\n"
	"\tvec3 cT = texAt(center + vec2(0.0, -px.y));\n"
	"\tvec3 cB = texAt(center + vec2(0.0,  px.y));\n"
	"\tfloat minCard = min(min(colDist(cC, cL), colDist(cC, cR)), min(colDist(cC, cT), colDist(cC, cB)));\n"
	"\tif (minCard > 0.28) {\n"
	"\t\treturn cC;\n"
	"\t}\n"
	"\tvec3 hN = (f.x < 0.0) ? cL : cR;\n"
	"\tvec3 vN = (f.y < 0.0) ? cT : cB;\n"
	"\tvec2 dOff = vec2((f.x < 0.0) ? -px.x : px.x, (f.y < 0.0) ? -px.y : px.y);\n"
	"\tvec3 dN = texAt(center + dOff);\n"
	"\tfloat wH = exp(-colDist(cC, hN) * 14.0) * abs(f.x) * 0.65;\n"
	"\tfloat wV = exp(-colDist(cC, vN) * 14.0) * abs(f.y) * 0.65;\n"
	"\tvec3 res = (cC + hN * wH + vN * wV) / (1.0 + wH + wV);\n"
	"\tfloat diagMatch = 1.0 - smoothstep(0.06, 0.24, colDist(hN, vN));\n"
	"\tfloat edgeDiff = smoothstep(0.10, 0.30, colDist(cC, hN)) * smoothstep(0.08, 0.28, colDist(cC, dN));\n"
	"\tfloat corner = clamp((abs(f.x) + abs(f.y) - 0.45) * 3.2, 0.0, 1.0);\n"
	"\tfloat aa = diagMatch * edgeDiff * corner;\n"
	"\tres = mix(res, 0.5 * (hN + vN), aa * 0.85);\n"
	"\treturn clamp(res, 0.0, 1.0);\n"
	"}\n"
	"vec3 sampleGouache(vec2 uv) {\n"
	"\tvec2 px = 1.0 / max(u_texFullSize, vec2(1.0));\n"
	"\tvec3 crisp = sampleEdgeCrisp(uv);\n"
	"\tvec3 sL = sampleEdgeCrisp(uv + vec2(-px.x * 1.2, 0.0));\n"
	"\tvec3 sR = sampleEdgeCrisp(uv + vec2( px.x * 1.2, 0.0));\n"
	"\tvec3 sT = sampleEdgeCrisp(uv + vec2(0.0, -px.y * 1.2));\n"
	"\tvec3 sB = sampleEdgeCrisp(uv + vec2(0.0,  px.y * 1.2));\n"
	"\tfloat wL = exp(-colDist(crisp, sL) * 20.0);\n"
	"\tfloat wR = exp(-colDist(crisp, sR) * 20.0);\n"
	"\tfloat wT = exp(-colDist(crisp, sT) * 20.0);\n"
	"\tfloat wB = exp(-colDist(crisp, sB) * 20.0);\n"
	"\tvec3 painted = (crisp * 1.2 + sL * wL + sR * wR + sT * wT + sB * wB) / (1.2 + wL + wR + wT + wB);\n"
	"\tfloat lum = luma(painted);\n"
	"\tfloat maxC = max(painted.r, max(painted.g, painted.b));\n"
	"\tfloat minC = min(painted.r, min(painted.g, painted.b));\n"
	"\tfloat sat = (maxC - minC) / (maxC + 0.001);\n"
	"\tfloat vibrance = (1.0 - sat) * 0.34 + 0.10;\n"
	"\tpainted = mix(vec3(lum), painted, 1.0 + vibrance);\n"
	"\tpainted = pow(clamp(painted, 0.0, 1.0), vec3(0.95));\n"
	"\tpainted *= vec3(1.02, 1.00, 0.97);\n"
	"\tvec2 gPos = uv * u_texFullSize * 1.15;\n"
	"\tfloat grain = fract(sin(dot(floor(gPos), vec2(12.9898, 78.233))) * 43758.5453) - 0.5;\n"
	"\tpainted += grain * 0.014 * smoothstep(0.06, 0.25, lum);\n"
	"\treturn clamp(painted, 0.0, 1.0);\n"
	"}\n"
	"vec3 applyHD2D(vec2 uv, bool useGouache) {\n"
	"\tvec2 px = 1.0 / max(u_texFullSize, vec2(1.0));\n"
	"\tvec2 uvNorm = clamp(uv / max(u_uvScale, vec2(0.0001)), vec2(0.0), vec2(1.0));\n"
	"\tvec3 col = useGouache ? sampleGouache(uv) : sampleEdgeCrisp(uv);\n"
	"\tvec3 bloomAccum = vec3(0.0);\n"
	"\tfor (int i = 0; i < 8; ++i) {\n"
	"\t\tfloat ang = float(i) * 0.78539816;\n"
	"\t\tvec2 dir = vec2(cos(ang), sin(ang));\n"
	"\t\tvec3 s1 = texAt(uv + dir * px * 3.5);\n"
	"\t\tvec3 s2 = texAt(uv + dir * px * 9.0);\n"
	"\t\tfloat em1 = smoothstep(0.58, 0.94, luma(s1));\n"
	"\t\tfloat em2 = smoothstep(0.62, 0.96, luma(s2));\n"
	"\t\tbloomAccum += s1 * em1 * 0.65 + s2 * em2 * 0.35;\n"
	"\t}\n"
	"\tbloomAccum /= 8.0;\n"
	"\tfloat warmth = clamp((bloomAccum.r - bloomAccum.b) * 1.8, 0.0, 1.0);\n"
	"\tfloat flicker = 1.0 + warmth * (0.040 * sin(u_time * 6.3 + uvNorm.x * 7.0)\n"
	"\t                              + 0.025 * sin(u_time * 13.7 + uvNorm.y * 5.0));\n"
	"\tvec3 linCol = toLinear(col);\n"
	"\tlinCol += toLinear(bloomAccum) * (0.68 * flicker);\n"
	"\tvec3 mapped = (linCol * (2.51 * linCol + 0.03)) / (linCol * (2.43 * linCol + 0.59) + 0.14);\n"
	"\tvec3 finalCol = mix(toSRGB(linCol), toSRGB(mapped), 0.42);\n"
	"\tvec2 vPos = uvNorm - vec2(0.5);\n"
	"\tfloat vig = 1.0 - dot(vPos, vPos) * 0.22;\n"
	"\tfinalCol *= clamp(vig, 0.82, 1.0);\n"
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
