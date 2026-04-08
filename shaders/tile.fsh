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

varying vec4 v_color;
varying vec4 v_shadowPosition;
varying vec2 v_texCoord;

void main()
{
    vec4 color = v_color;
    color.rgb *= u_colorMul.rgb;

    vec2 repeatTexCoord = vec2( mod( v_texCoord.x + u_highlightUVScroll.x, 1.0 ), mod( v_texCoord.y + u_highlightUVScroll.y, 1.0 ) );
    vec4 highlightTex = texture2D( diffuseTex, repeatTexCoord );
    float hasValue = step( 0.01, ( u_colorAdd.r + u_colorAdd.g + u_colorAdd.b ) * ( highlightTex.r + highlightTex.g + highlightTex.b ) );

    highlightTex.rgb = hasValue * u_colorAdd.rgb;
    color.rgb = clamp( mix( color.rgb, highlightTex.rgb, hasValue ), 0.0, 1.0 );

    #ifndef GL_ES
    float shadowSample = shadow2D(shadowmap, v_shadowPosition.xyz).r;
    #else
    #ifdef SUPPORTED_GL_EXT_shadow_samplers
    float shadowSample = shadow2DEXT(shadowmap, v_shadowPosition.xyz);
    #else
    float shadowSample = step(v_shadowPosition.z, texture2D(shadowmap, v_shadowPosition.xy).x);
    #endif
    #endif
    color.rgb *= mix( vec3( 0.8, 0.8, 0.8 ), vec3(1.0), shadowSample );

    gl_FragColor = color;
}
