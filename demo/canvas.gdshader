shader_type spatial;
render_mode unshaded;
uniform vec3 head;
uniform vec3 pearl;
uniform vec3 pigment : source_color;
uniform vec3 sources[3];
uniform vec3 centres[3];
uniform int mask;
uniform bool white_beam;
varying vec3 world;
void vertex(){
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
float ball(vec3 start, vec3 ray, vec3 centre, float radius){
	float u = dot(centre-start,ray)/dot(ray,ray);
	return smoothstep(radius-0.04,radius+0.04,length(start+clamp(u,0.0,1.0)*ray-centre));
}
void fragment(){
	vec3 energy = vec3(0.0);
	for(int i=0;i<3;i++){
		if((mask & (1<<i))==0) continue;
		vec3 d = world - sources[i];
		vec3 axis = normalize(centres[i] - sources[i]);
		float beam = smoothstep(0.936,0.953,dot(normalize(d),axis));
		float amount = beam * (-normalize(d).z) * 150.0 / dot(d,d);
		amount *= ball(sources[i],d,pearl,0.93);
		amount *= ball(sources[i],d,head,0.29);
		float t = clamp((head.z-sources[i].z)/d.z,0.,1.);
		vec3 q = sources[i]+t*d;
		amount *= max(smoothstep(0.44,0.51,abs(q.x-head.x)),smoothstep(1.34,1.49,q.y));
		energy[i] = amount;
	}
	if(white_beam) energy = vec3(energy.g);
	float grain = fract(sin(dot(floor(world.xy*480.0),vec2(12.9898,78.233)))*43758.5453);
	ALBEDO = (0.028 + energy*1.45) * pigment * (0.95+grain*.09);
}
