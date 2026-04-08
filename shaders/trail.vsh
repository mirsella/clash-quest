#ifdef GL_ES
precision highp float;
#else
#define highp 
#define mediump 
#define lowp 
#endif

attribute vec4 a_pos;
attribute vec4 a_color;
varying vec4 v_color;

#ifdef SUPPORTED_GL_OES_30
attribute mat4 a_model;
#else
uniform mat4 u_model;
#define a_model u_model
#endif

uniform mat4 u_projectionView;
uniform mat4 u_view;

void main(void)
{
	vec4 pos = a_model * a_pos;

	v_color = a_color;
	gl_Position = u_projectionView * pos;
}
