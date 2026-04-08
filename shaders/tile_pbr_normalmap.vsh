#ifdef GL_ES
precision highp float;
#else
#define highp
#define mediump
#define lowp
#endif

attribute vec4 a_pos;
attribute vec4 a_color;
attribute vec2 a_uv0;
attribute vec2 a_uv1;
attribute vec3 a_normal;

#ifdef NORMAL
attribute vec4 a_tangent;
#endif

#ifdef SUPPORTED_GL_OES_30
attribute mat4 a_model;
attribute vec4 a_colorMul;
attribute vec4 a_colorAdd;
#else
uniform mat4 u_model;
#define a_model u_model
#endif

uniform mat4 u_projectionView;
uniform mat4 u_view;
uniform mat4 u_shadowProjectionView;

varying vec4 v_color;
varying vec4 v_shadowPosition;
varying vec4 v_texCoord;

varying mediump vec3 v_normal;

#ifdef NORMAL
varying mediump vec3 v_tangent;
varying mediump float v_binormalSign;
#endif

varying mediump vec3 v_viewDir;

#ifdef SUPPORTED_GL_OES_30
varying mediump vec4 v_colorMul;
varying mediump vec4 v_colorAdd;
#endif

void main()
{
    vec4 pos = a_model * a_pos;

    v_texCoord.xy = a_uv0;
    v_texCoord.zw = a_uv1;
    v_color = a_color;
    v_shadowPosition = u_shadowProjectionView * pos;

    v_normal = normalize(vec3(u_view * (a_model * vec4(a_normal, 0.0))));
#ifdef NORMAL
    v_tangent = normalize(vec3(u_view * (a_model * vec4(a_tangent.xyz, 0.0))));
    v_binormalSign = a_tangent.w;
#endif

    v_viewDir = normalize(-vec3(u_view * pos));

    gl_Position = u_projectionView * pos;

#ifdef SUPPORTED_GL_OES_30
	v_colorMul = a_colorMul;
	v_colorAdd = a_colorAdd;
#endif
}
