#ifdef GL_ES
precision highp float;
#else
#define highp
#define mediump
#define lowp
#endif

varying vec4 v_color;

void main (void)
{
	vec4 color = v_color;
	gl_FragColor = color;
}
