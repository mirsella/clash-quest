
#ifdef GL_ES
#ifdef SUPPORTED_GL_EXT_shadow_samplers
#extension GL_EXT_shadow_samplers : require
#endif
precision mediump float;

#else
#define highp 
#define mediump
#define lowp 
#endif

#define RGBM_MULTIPLIER_SPECULAR 16.0
#define RGBM_MULTIPLIER_DIFFUSE 2.0

#define METALLIC r
#define ROUGHNESS g
#define AO b

#ifdef SSS
#define INVTHICKNESS a
#endif

#ifdef USE_MIPMAPS
#define MAX_SPECULAR_LOD 5.0
// make sure we find a suitable method for showing filtered specular
#extension GL_EXT_shader_texture_lod: enable

#ifdef GL_EXT_shader_texture_lod

#ifdef GL_ES
#define scTextureLod(s,c,lod) texture2DLodEXT(s,c,lod * MAX_SPECULAR_LOD)
#else
#define scTextureLod(s,c,lod) texture2DLod(s,c,lod * MAX_SPECULAR_LOD)
#endif

#else // GL_ES

#ifndef GL_ES
#extension GL_ARB_shader_texture_lod: enable
#endif

#ifdef GL_ARB_shader_texture_lod
#define scTextureLod(s,c,lod) texture2DLod(s,c,lod * MAX_SPECULAR_LOD)
#else
#define scTextureLod(s,c,lod) mix(texture2D(s,c,lod * MAX_SPECULAR_LOD), vec4(1.0, 1.0, 1.0, 0.046), lod)
#endif

#endif // GL_ES

#else // USE_MIPMAPS

#define TEXTURE_HEIGHT 144.0
#define BORDER_SIZE (4.0 / TEXTURE_HEIGHT)
#define MIP1 ((64.0 / TEXTURE_HEIGHT) + BORDER_SIZE)
#define MIP2 ((32.0 / TEXTURE_HEIGHT) + BORDER_SIZE)
#define MIP3 ((16.0 / TEXTURE_HEIGHT) + BORDER_SIZE)
#define MIP4 ((8.0 / TEXTURE_HEIGHT) + BORDER_SIZE)
#define MIP5 ((4.0 / TEXTURE_HEIGHT) + BORDER_SIZE)

#define MAX_SPECULAR_LOD 4.0
vec4 scTextureLod(sampler2D s, vec2 c, float lod)
{
	lod = clamp(lod * MAX_SPECULAR_LOD, 0.0, MAX_SPECULAR_LOD - 0.0001);
	float lodF = fract(lod);
	float level = floor(lod);
	
	vec2 mip = exp2((MAX_SPECULAR_LOD + 1.0) - level) / vec2(32.0, TEXTURE_HEIGHT * 0.5);
	
	float y = 
		MIP1 * step(1.0, level) +
		MIP2 * step(2.0, level) +
		MIP3 * step(3.0, level);
	
	vec4 s0 = texture2D(s, c * mip + vec2(0.0, y));
	vec4 s1 = texture2D(s, c * mip * 0.5 + vec2(0.0, y + mip.y + BORDER_SIZE));
	return mix(s0, s1, lodF);
}

#endif // USE_MIPMAPS

varying mediump vec2 v_texCoord;
varying mediump vec3 v_normal;

#ifdef NORMAL
varying mediump vec3 v_tangent;
varying mediump float v_binormalSign;
#endif

#ifdef DIFFUSE_TEX
uniform mediump sampler2D diffuseTex;
#endif
#ifdef SPECULAR_TEX
uniform mediump sampler2D specularTex;
#endif
#ifdef NORMAL
uniform mediump sampler2D normalTex;
#endif
#ifdef EMISSION_TEX
uniform mediump sampler2D emissionTex;
#endif
#ifdef EMISSION_COLOR
uniform mediump vec4 u_emission;
#endif

uniform mediump sampler2D lightmapDiffuse;
uniform mediump sampler2D lightmapSpecular;

#define materialTex specularTex
varying mediump vec3 v_viewDir;

#ifdef OPACITY_TEX
uniform mediump sampler2D opacityTex;
#endif
#ifdef OPACITY_VALUE
uniform mediump float u_opacity;
#endif
#ifdef COLORIZE_COLOR
uniform mediump vec4 u_colorize;
#endif

#ifndef SUPPORTED_GL_OES_30
#ifdef COLORTRANSFORM_MUL
uniform mediump vec4 u_colorMul;
#endif
#ifdef COLORTRANSFORM_ADD
uniform mediump vec4 u_colorAdd;
#endif
#else
#ifdef COLORTRANSFORM_MUL
varying mediump vec4 v_colorMul;
#define u_colorMul v_colorMul
#endif
#ifdef COLORTRANSFORM_ADD
varying mediump vec4 v_colorAdd;
#define u_colorAdd v_colorAdd
#endif
#endif

#ifdef SHADOWMAP
varying vec4 v_shadowPosition;
#ifndef GL_ES
uniform sampler2DShadow shadowmap;
#else
#ifdef SUPPORTED_GL_EXT_shadow_samplers
uniform sampler2DShadow shadowmap;
#else
uniform highp sampler2D shadowmap;
#endif
#endif
#endif

#ifdef SHADOWMAP
uniform mediump vec3 u_shadowDepthInverse;
#ifdef BETTER_SHADOW
uniform mediump float u_shadowMapInvRes;
#endif
#endif

#ifdef SHADOWMAP
float sampleShadow(vec3 shadowUV)
{
	float shadow = 0.0;

	#ifdef BETTER_SHADOW
	for (int x = -1; x <= 1; x = x + 1)
	{
		for (int y = -1; y < 1; y = y + 1)
		{
			//vec3 newShadowUV = shadowUV.xyz + vec3((float(x) + 0.5) * u_shadowmapInvRes.x, (float(y) + 0.5) * u_shadowmapInvRes.y, 0.0);
			vec3 newShadowUV = shadowUV + vec3(float(x) * u_shadowMapInvRes, (float(y) + 0.5) * u_shadowMapInvRes, 0.0);
			#ifndef GL_ES
			float shadowSample = shadow2D(shadowmap, newShadowUV).r;
			#else
			#ifdef SUPPORTED_GL_EXT_shadow_samplers
			float shadowSample = shadow2DEXT(shadowmap, newShadowUV);
			#else
			float shadowSample = step(v_shadowPosition.z, texture2D(shadowmap, newShadowUV.xy).x);
			#endif
			#endif
			shadow += shadowSample;
		}
	}
	shadow = shadow * 0.167;
	#else

	#ifndef GL_ES
	float shadowSample = shadow2D(shadowmap, shadowUV).r;
	#else
	#ifdef SUPPORTED_GL_EXT_shadow_samplers
	float shadowSample = shadow2DEXT(shadowmap, shadowUV);
	#else
	float shadowSample = step(v_shadowPosition.z, texture2D(shadowmap, shadowUV.xy).x);
	#endif
	#endif

	shadow = shadowSample;
	#endif

	return shadow;
}
#endif

#ifdef SSS
uniform mediump float u_sssWrapDiffuse;
uniform mediump float u_sssWrapOffset;
uniform mediump vec3 u_sssTint;
#endif

#define SRGB_TO_LINEAR(v) pow(v, vec3(2.2))
#define LINEAR_TO_SRGB(v) pow(v, vec3(0.4545))

// Environment BRDF approximation based on: https://www.unrealengine.com/en-US/blog/physically-based-shading-on-mobile
vec3 envBRDFApprox(vec3 specularColor, float roughness, float ndv)
{
	vec4 c0 = vec4(-1, -0.0275, -0.572, 0.022);
	vec4 c1 = vec4( 1,  0.0425,  1.04, -0.04);
	vec4 r = roughness * c0 + c1;
	float a004 = min(r.x * r.x, exp2(-9.28 * ndv)) * r.x + r.y;
	vec2 AB = vec2(-1.04, 1.04) * a004 + r.zw;
	return specularColor * AB.x + AB.y;
}

float computeSpecularAO(float NoV, float ao, float roughness) {
	return clamp(pow(NoV + ao, exp2(-16.0 * roughness - 1.0)) - 1.0 + ao, 0.0, 1.0);
}

#ifdef SSS
vec3 sampleDiffWrapped( vec2 n, float scl, float stepSize )
{
	vec2 nS = n * scl;
	float overOne = length( nS ) - 1.0;
	vec2 nWrap = mix( nS, -n.xy * ( 1.0 - overOne ), smoothstep( -stepSize, stepSize, overOne ) );
	vec2 ibl_uv = vec2( nWrap.x, -nWrap.y ) * 0.5 + 0.5;
	vec4 diffuse = texture2D( lightmapDiffuse, ibl_uv );
	return RGBM_MULTIPLIER_DIFFUSE * diffuse.rgb * diffuse.a;
}
#endif

void main (void)
{
#ifdef NORMAL
	vec3 normalSample = texture2D(normalTex, v_texCoord).rgb * 2.0 - 1.0;
	vec3 binormal = v_binormalSign * cross(v_normal, v_tangent);
	vec3 n = normalize(v_tangent * normalSample.x + binormal * normalSample.y + v_normal * normalSample.z);
#else
	vec3 n = normalize(v_normal);
#endif

	vec2 ibl_uv = vec2(n.x, -n.y) * 0.5 + 0.5;
	vec4 diffuse = texture2D(lightmapDiffuse, ibl_uv);
	diffuse.rgb *= (RGBM_MULTIPLIER_DIFFUSE * diffuse.a);

#ifdef SSS
	float sssStep = u_sssWrapDiffuse * 0.5;
	vec3 ssss1 = sampleDiffWrapped( n.xy, 1.0 + u_sssWrapOffset - u_sssWrapDiffuse, sssStep );
	vec3 ssss2 = sampleDiffWrapped( n.xy, 1.0 + u_sssWrapOffset, sssStep );
	vec3 ssss3 = sampleDiffWrapped( n.xy, 1.0 + u_sssWrapOffset + u_sssWrapDiffuse, sssStep );

	vec3 sss = vec3( ssss1 * 0.27901 );
	sss +=( ssss2 * 0.44198 );
	sss +=( ssss3 * 0.27901);
	sss *= u_sssTint;
#endif

#ifdef DIFFUSE_TEX
	vec4 albedo = texture2D(diffuseTex, v_texCoord.xy);
	albedo.rgb = SRGB_TO_LINEAR(albedo.rgb);
#else
	vec4 albedo = vec4(1.0);
#endif

#ifdef COLORIZE_COLOR
	albedo *= u_colorize;
#endif

	// r = metallic, g = roughness, b = ao, a = sss
	vec4 material = texture2D(materialTex, v_texCoord.xy);
	float roughness = material.ROUGHNESS;

	//	vec3 normalizedView = normalize(v_viewDir);
	//	float ndv = max(dot(n, normalizedView), 0.0);

	// Use static viewdirection to make it work in-game as well.
	float ndv = max(dot(n, vec3(0, 0, 1)), 0.0);

	// read specular map as RGBM
	vec4 specular = scTextureLod(lightmapSpecular, ibl_uv, roughness);
	specular.rgb *= (RGBM_MULTIPLIER_SPECULAR * specular.a);

	specular.rgb *= computeSpecularAO(ndv, material.AO, roughness);

	vec3 F0 = mix(vec3(0.04), albedo.rgb, material.METALLIC);
	vec3 brdf = envBRDFApprox(F0, roughness, ndv);
	//albedo.rgb *= (1.0 - material.METALLIC) * (vec3(1.0) - brdf);

#ifdef SSS
	vec4 color = vec4((material.AO * (1.0 - material.METALLIC)) * (1.0 - brdf) * diffuse.rgb * albedo.rgb + specular.rgb * brdf + sss * material.INVTHICKNESS, albedo.a);
#else
	vec4 color = vec4((material.AO * (1.0 - material.METALLIC)) * (1.0 - brdf) * diffuse.rgb * albedo.rgb + specular.rgb * brdf, albedo.a);
#endif

#ifdef EMISSION_TEX
	vec3 emission = SRGB_TO_LINEAR(texture2D(emissionTex, v_texCoord).rgb);
	color.rgb += emission;
#endif
#ifdef EMISSION_COLOR
	color.rgb += u_emission.rgb;
#endif

#ifdef COLORTRANSFORM_MUL
	color *= u_colorMul;
#endif
#ifdef COLORTRANSFORM_ADD
	color += u_colorAdd * color.a;
#endif

#ifdef SHADOWMAP
	float shadowSample = sampleShadow( v_shadowPosition.xyz );
	color.rgb *= mix( u_shadowDepthInverse, vec3( 1.0 ), shadowSample );
#endif

	// debug stuff
#ifdef DEBUG

#ifdef DEBUG_ALBEDO
	color = albedo;
#endif

#ifdef DEBUG_TANGENTS
#ifdef NORMAL
	color.rgb = v_tangent.xyz;
#endif
#endif


#ifdef DEBUG_NORMALS
	color.rgb = abs(n);
#endif

#ifdef DEBUG_NORMAL_MAP
#ifdef NORMAL
	color.rgb = texture2D(normalTex, v_texCoord).rgb;
#endif
#endif

#ifdef DEBUG_SSS
#ifdef SSS
	color.rgb = sss * material.INVTHICKNESS;
#else
	color.rgb = vec3(1.0,0.0,1.0);
#endif
#endif

#ifdef DEBUG_VERTEX_NORMALS
	color.rgb = abs(normalize(v_normal));
#endif

#ifdef DEBUG_MATERIAL_METALLIC
	color.rgb = material.rrr;
#endif

#ifdef DEBUG_MATERIAL_ROUGHNESS
	color.rgb = material.ggg;
#endif

#ifdef DEBUG_MATERIAL_AO
	color.rgb = material.bbb;
#endif

#ifdef DEBUG_MATERIAL_SCATTERING
	color.rgb = material.aaa;
#endif

#ifdef DEBUG_LIGHTMAP_DIFFUSE
#ifdef LIGHTMAP
	color.rgb = diffuse.rgb;
#endif
#endif

#ifdef DEBUG_LIGHTMAP_SPECULAR
#ifdef LIGHTMAP
#ifdef SPECULAR
	color.rgb = specular.rgb;
#endif
#endif
#endif

#ifdef DEBUG_LIGHTMAP_SPECULAR_MIP0
	vec4 t = scTextureLod(lightmapSpecular, ibl_uv, 0.0);
	color.rgb = t.rgb * (RGBM_MULTIPLIER_SPECULAR * t.a);
#endif

#ifdef DEBUG_LIGHTMAP_SPECULAR_MIP1
	vec4 t = scTextureLod(lightmapSpecular, ibl_uv, 1.0 / MAX_SPECULAR_LOD);
	color.rgb = t.rgb * (RGBM_MULTIPLIER_SPECULAR * t.a);
#endif

#ifdef DEBUG_LIGHTMAP_SPECULAR_MIP2
	vec4 t = scTextureLod(lightmapSpecular, ibl_uv, 2.0 / MAX_SPECULAR_LOD);
	color.rgb = t.rgb * (RGBM_MULTIPLIER_SPECULAR * t.a);
#endif

#ifdef DEBUG_LIGHTMAP_SPECULAR_MIP3
	vec4 t = scTextureLod(lightmapSpecular, ibl_uv, 3.0 / MAX_SPECULAR_LOD);
	color.rgb = t.rgb * (RGBM_MULTIPLIER_SPECULAR * t.a);
#endif

#ifdef DEBUG_LIGHTMAP_SPECULAR_MIP4
	vec4 t = scTextureLod(lightmapSpecular, ibl_uv, 4.0 / MAX_SPECULAR_LOD);
	color.rgb = t.rgb * (RGBM_MULTIPLIER_SPECULAR * t.a);
#endif

#ifdef DEBUG_PBR_DIFFUSE_TERM
	color.rgb = (material.AO * (1.0 - material.METALLIC)) * (1.0 - F) * diffuse.rgb * albedo.rgb;
#endif

#ifdef DEBUG_PBR_SPECULAR_TERM
	color.rgb = specular.rgb * brdf;
#endif

#ifdef DEBUG_EMISSION
#ifdef EMISSION_TEX
	color.rgb = emission;
#endif
#endif

#ifdef DEBUG_OPACITY
#ifdef OPACITY_TEX
	color.rgb = texture2D(opacityTex, v_texCoord).rrr;
#else
#ifdef OPACITY_VALUE
	color.rgb = vec3(u_opacity);
#else
	color.rgb = vec3(1.0);
#endif
#endif
#endif

#endif

#ifdef DEBUG_SHADOW
#ifdef SHADOWMAP
	color.rgb = vec3(shadowSample);
#endif
#endif

	gl_FragColor = vec4(LINEAR_TO_SRGB(color.rgb), color.a);
}
