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
varying vec2 v_texCoord;

#ifdef SUPPORTED_GL_OES_30
varying mediump vec4 v_colorMul;
varying mediump vec4 v_colorAdd;
#endif

void main()
{
    vec4 pos = a_model * a_pos;

    v_texCoord.xy = a_uv0;
    v_color = a_color;
    v_shadowPosition = u_shadowProjectionView * pos;

    gl_Position = u_projectionView * pos;

#ifdef SUPPORTED_GL_OES_30
	v_colorMul = a_colorMul;
	v_colorAdd = a_colorAdd;
#endif
}
