shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, depth_test_disabled, fog_disabled;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 sources[3];
uniform vec3 centres[3];
uniform int mask;
uniform bool white_beam;
uniform vec3 pearl;
void vertex(){
	POSITION=vec4(VERTEX.xy,1.0,1.0);
}
void fragment(){
	float z=textureLod(depth_tex,SCREEN_UV,0.).r;
	vec4 view=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,z,1.);
	vec3 path=mat3(INV_VIEW_MATRIX)*(view.xyz/view.w);
	float extent=min(length(path),30.);
	vec3 ray=normalize(path);
	vec3 rgb=vec3(0.);
	// Integrate only between the near plane and the first visible surface.
	float jitter=fract(52.982*fract(dot(FRAGCOORD.xy,vec2(0.06711056,0.00583715))));
	for(int i=0;i<3;i++){
		if((mask & (1<<i))==0)continue;
		vec3 axis=normalize(centres[i]-sources[i]);
		vec3 start=CAMERA_POSITION_WORLD-sources[i];
		float front=dot(start,axis);
		float slope=dot(ray,axis);
		float intensity=0.;
		float ds=extent/32.;
		vec3 sphere=pearl-sources[i];
		for(int j=0;j<32;j++){
			float t=(float(j)+jitter)*ds;
			float h=front+t*slope;
			if(h<0.08||h>16.)continue;
			vec3 p=start+t*ray;
			float radius=0.245+0.373*h;
			float r2=dot(p,p)-h*h;
			if(r2>radius*radius)continue;
			float edge=1.-smoothstep(0.63,1.,r2/(radius*radius));
			vec3 b=sphere-p*clamp(dot(sphere,p)/dot(p,p),0.,1.);
			float visibility=smoothstep(0.73,0.95,dot(b,b));
			float u=dot(start,p)/dot(p,p);
			if(u>0. && u<1.){
				vec3 v=start-u*p;
				visibility*=smoothstep(0.06,0.105,dot(v,v));
			}
			float energy=0.085/(1.+h*h*0.055);
			intensity+=energy*visibility*edge*ds;
		}
		float facing=smoothstep(0.32,0.97,slope);
		float inside=smoothstep(0.88,0.96,dot(normalize(start),axis));
		rgb[i]=intensity*(1.-0.8*facing)*(1.-0.55*inside);
	}
	if(white_beam)rgb=vec3(rgb.g)*0.55;
	ALBEDO=rgb;
	ALPHA=1.;
}
