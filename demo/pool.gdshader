shader_type spatial;
render_mode unshaded;
uniform vec4 waves[6];
uniform vec3 tones[6];
varying vec3 pos;
void vertex(){pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
	vec2 p=pos.xz;
	vec2 id=floor(p*2.5);
	vec2 tile=abs(fract(p*2.5)-0.5);
	float gap=1.-smoothstep(.445,.499,max(tile.x,tile.y));
	vec3 light=vec3(.004,.018,.027);
	for(int i=0;i<6;i++){
		float d=distance(p,waves[i].xy);
		float r=waves[i].z;
		float e=(d-r);
		light+=tones[i]*waves[i].w*(exp(-e*e*4.)+0.16*exp(-abs(e)))*(0.6+0.4*gap);
	}
	ALBEDO=light*(.62+.38*gap)*(0.85+.15*sin(id.x*12.7+id.y*21.4));
}
