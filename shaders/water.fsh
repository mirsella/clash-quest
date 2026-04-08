#ifdef GL_ES
precision highp float;
#else
#define highp 
#define mediump 
#define lowp 
#endif

varying vec2 v_texCoord0;
uniform sampler2D diffuseTex; // <-- this is actually the normal tex, just skip extra texture binds
//uniform sampler2D normalTex;
uniform sampler2D shoreTex;
uniform float u_time;
uniform vec2 u_uvScale;
uniform vec2 u_uvOffset;

void main (void)
{
	float time = 0.035 * u_time;

	vec3 shore = vec3( 0.0, 0.0, 0.075 ); // removed shore texture completely, shores will be in island graphics
	vec2 rippleScale = vec2( 0.55 * u_uvScale.x, 2.05 * u_uvScale.y );

	vec3 ripple1 = texture2D( diffuseTex, u_uvOffset + v_texCoord0 * rippleScale + time * vec2( 0.061, 0.11 ) ).xyz;
	vec3 ripple2 = texture2D( diffuseTex, u_uvOffset + v_texCoord0 * rippleScale + time * vec2( -0.13, 0.21 ) + vec2( 0.5, 0.5 ) ).xyz;
//	vec3 ripple3 = texture2D( diffuseTex, u_uvOffset + v_texCoord0 * 1.5 * rippleScale + time * vec2( 0.1, -0.05 ) ).xyz;
//	vec3 total = ripple1 + mix( ripple2, ripple3, shore.r*shore.r * 0.75 );
	vec3 total = ripple1 + ripple2;

	float shoreFoamOfs = min( shore.b + 0.05, 1.0 );
	float foam = 1.0 - smoothstep( 1.35 + shoreFoamOfs*shoreFoamOfs*shoreFoamOfs * 0.6499, 2.0, total.z );

	vec3 waterN = normalize( total );

	float li = clamp( dot( waterN, normalize( vec3( -0.25, 1.5, 0.25 ) ) ),0.0,1.0);

//	float foamNoise = 2.0 * texture2D( diffuseTex, u_uvOffset + v_texCoord0 * u_uvScale * vec2( 3.0, 2.0 ) + v_time.y * vec2( 0.45, 0.25 ) ).x;
//	foam *= foamNoise;

	float li2 = li*li*li*li * 2.25;
	float foamSqr = foam*foam;

// lit sea is here

	vec3 foamCol = vec3( 0.6, 0.7, 0.9 );
	vec3 seaCol = 0.95 * vec3( 0.02, 0.4, 0.93 );

	vec3 seaColDeep = 0.9 * vec3( 0.2, 0.55, 0.90 );
	vec3 seaColShal = 0.85 * vec3( 0.5, 0.94, 0.96 );
	vec3 seaColR = mix( seaColDeep, seaColShal, shore.g );

	vec3 litSea = mix( seaColR, foamCol, li2 ) + foamSqr * foamCol;
//	gl_FragColor = vec4( w.x, w.y, w.z, 1.0 );

// toon shading sea is here

	vec3 shoreFoamCol = vec3( 0.6, 0.7, 0.9 );
	float liQ = step( 0.4, li2 );
	float liQ2 = step( 0.3, li2 );
	float liQ4 = step( 0.1, li2 );
	float liQR = liQ2 * 0.4 + liQ * 0.5 + liQ4 * 0.1;

	float foamQ = smoothstep( 0.2, 0.4, foamSqr );

	vec3 toonSea = mix( seaCol, foamCol, liQR ) + foamQ * shoreFoamCol;

// mix together

	vec3 w = mix( litSea, toonSea, 0.5 );
	gl_FragColor = vec4( w.x, w.y, w.z, 1.0 );
}
