#ifdef GL_ES
precision highp float;
#else
#define highp
#define mediump
#define lowp
#endif

void main (void)
{
	gl_FragColor = vec4(0.0, 0.0, 0.0, 0.0);
}
