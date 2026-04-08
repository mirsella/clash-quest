#ifdef GL_ES
precision highp float;
#else
#define highp 
#define mediump 
#define lowp 
#endif

uniform mediump sampler2D diffuseTex;

uniform vec2 u_viewportOffset;
uniform vec2 u_viewportSizeInverse;

#ifdef SUPPORTED_GL_OES_30
varying mediump vec4 v_colorMul;
varying mediump vec4 v_colorAdd;
#define u_colorMul v_colorMul
#define u_colorAdd v_colorAdd
#else
uniform mediump vec4 u_colorMul;
uniform mediump vec4 u_colorAdd;
#endif

uniform mediump vec4 u_outlineColor;
uniform mediump vec2 u_outlineScale;

#define SRGB_TO_LINEAR(v) pow(v, vec3(2.2))
#define LINEAR_TO_SRGB(v) pow(v, vec3(0.4545))

void main (void)
{
	mediump vec2 uv = (gl_FragCoord.xy - u_viewportOffset) * u_viewportSizeInverse;
	mediump vec4 diffuseSample = texture2D( diffuseTex, uv );

	mediump vec3 diffuseColor = SRGB_TO_LINEAR( diffuseSample.rgb );

	diffuseColor *= u_colorMul.rgb;
	diffuseColor += u_colorAdd.rgb * diffuseSample.a;

	if(diffuseSample.a > 0.1)
	{
		gl_FragColor = vec4( LINEAR_TO_SRGB( diffuseColor ), diffuseSample.a );
	}
	else
	{
		mediump float a = texture2D(diffuseTex, uv + u_outlineScale * vec2(0.923880, 0.382683)).a;
		a += texture2D(diffuseTex, uv + u_outlineScale * vec2(0.382683, 0.923880)).a;
		a += texture2D(diffuseTex, uv + u_outlineScale * vec2(-0.382683, 0.923880)).a;
		a += texture2D(diffuseTex, uv + u_outlineScale * vec2(-0.923880, 0.382683)).a;
		a += texture2D(diffuseTex, uv + u_outlineScale * vec2(-0.923880, -0.382683)).a;
		a += texture2D(diffuseTex, uv + u_outlineScale * vec2(-0.382683, -0.923880)).a;
		a += texture2D(diffuseTex, uv + u_outlineScale * vec2(0.382683, -0.923880)).a;
		a += texture2D(diffuseTex, uv + u_outlineScale * vec2(0.923880, -0.382683)).a;

		mediump vec3 color = u_outlineColor.rgb * (1.0 - diffuseSample.a) + LINEAR_TO_SRGB( diffuseColor );
		mediump float alpha = u_outlineColor.a * step(0.1, a);
		gl_FragColor = vec4(color * alpha, alpha);
	}
}
