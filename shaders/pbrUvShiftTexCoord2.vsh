#ifdef GL_ES
precision highp float;
#else
#define highp
#define mediump
#define lowp
#endif

attribute vec4 a_pos;
attribute vec2 a_uv0;
attribute vec2 a_uv1;
attribute vec3 a_normal;

#ifdef NORMAL
attribute vec4 a_tangent;
#endif

#ifdef SUPPORTED_GL_OES_30
attribute mat4 a_model;
#ifdef COLORTRANSFORM_MUL
attribute vec4 a_colorMul;
#endif
#ifdef COLORTRANSFORM_ADD
attribute vec4 a_colorAdd;
#endif
#else
uniform mat4 u_model;
#define a_model u_model
#endif

uniform mat4 u_view;
uniform mat4 u_projectionView;
uniform vec2 u_uvShift;

varying mediump vec2 v_texCoord;
varying mediump vec3 v_normal;

#ifdef NORMAL
varying mediump vec3 v_tangent;
varying mediump vec3 v_binormal;
#endif

varying mediump vec3 v_viewDir;

#ifdef SUPPORTED_GL_OES_30
#ifdef COLORTRANSFORM_MUL
varying mediump vec4 v_colorMul;
#endif
#ifdef COLORTRANSFORM_ADD
varying mediump vec4 v_colorAdd;
#endif
#endif

void main(void)
{
    vec4 pos = a_model * a_pos;

    v_texCoord.xy = a_uv1 + u_uvShift;

    // rotate to view space
    v_normal = normalize(vec3(u_view * (a_model * vec4(a_normal, 0.0))));
    #ifdef NORMAL
    v_tangent = normalize(vec3(u_view * (a_model * vec4(a_tangent.xyz, 0.0))));
    v_binormal = normalize(cross(v_normal, v_tangent) * a_tangent.w);
    #endif

    //	This is the correct way to calculate view direction, below is a hack that works with orthogrpahic camera and our menu camera
    //	v_viewDir = normalize(-vec3(u_view * pos));

    //	v_viewDir = vec3(0,0,1);
    //	Removed the static view diretion from here and forcing a static one in the fragment shader

#ifdef SUPPORTED_GL_OES_30
#ifdef COLORTRANSFORM_MUL
	v_colorMul = a_colorMul;
#endif
#ifdef COLORTRANSFORM_ADD
	v_colorAdd = a_colorAdd;
#endif
#endif

    gl_Position = u_projectionView * pos;
}
