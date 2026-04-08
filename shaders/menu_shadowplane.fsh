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


#ifndef GL_ES
uniform sampler2DShadow shadowmap;
#else
#ifdef SUPPORTED_GL_EXT_shadow_samplers
uniform sampler2DShadow shadowmap;
#else
uniform highp sampler2D shadowmap;
#endif
#endif

varying vec4 v_shadowPosition;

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
    vec4 color = vec4( 0.0 );

#ifdef SHADOWMAP
    float shadowSample = sampleShadow( v_shadowPosition.xyz );
    float invShadow = ( 1.0 - clamp( shadowSample, 0.0, 1.0 ) );
    color.a = invShadow * ( 1.0 - u_shadowDepthInverse.r ); // NOTE this only works because menu render is drawn through a render texture with a blend mode!!
#endif

    gl_FragColor = color;
}
