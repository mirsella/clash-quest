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


uniform sampler2D diffuseTex;
uniform sampler2D colorizeTex;

#ifndef GL_ES
uniform sampler2DShadow shadowmap;
#else
#ifdef SUPPORTED_GL_EXT_shadow_samplers
uniform sampler2DShadow shadowmap;
#else
uniform highp sampler2D shadowmap;
#endif
#endif

uniform vec2 u_highlightUVScroll;

#ifdef SUPPORTED_GL_OES_30
varying mediump vec4 v_colorMul;
varying mediump vec4 v_colorAdd;
#define u_colorMul v_colorMul
#define u_colorAdd v_colorAdd
#else
uniform mediump vec4 u_colorMul;
uniform mediump vec4 u_colorAdd;
#endif

uniform mediump vec3 u_colorEnvAdd;

varying vec4 v_shadowPosition;
varying vec4 v_texCoord;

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

void main()
{
    vec4 color = texture2D( colorizeTex, v_texCoord.zw );
    color.rgb *= u_colorMul.rgb;
    color.rgb += u_colorEnvAdd.rgb;

    vec2 repeatTexCoord = vec2( mod( v_texCoord.x + u_highlightUVScroll.x, 1.0 ), mod( v_texCoord.y + u_highlightUVScroll.y, 1.0 ) );
    vec4 highlightTex = texture2D( diffuseTex, repeatTexCoord );
    float hasValue = step( 0.01, ( highlightTex.r + highlightTex.g + highlightTex.b ) );

    highlightTex.rgb = hasValue * u_colorAdd.rgb;

    float blend = hasValue * u_colorMul.a;
    color.rgb = clamp( mix( color.rgb, highlightTex.rgb, blend ), 0.0, 1.0 );

#ifdef SHADOWMAP
    float shadowSample = sampleShadow( v_shadowPosition.xyz );
    color.rgb *= mix( u_shadowDepthInverse, vec3( 1.0 ), shadowSample );
#endif

    gl_FragColor = color;
}
