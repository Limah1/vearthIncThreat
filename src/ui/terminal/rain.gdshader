shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform bool steady = false;

float hash(vec2 v){
	return fract(sin(dot(v,vec2(41.17,72.82)))*23452.27);
}
void fragment(){
	vec2 uv = UV;
	float drops = 0.;
	for(int i=0;i<2;i++){
		float k = float(i)+1.;
		vec2 p = vec2(uv.x*180.0*k+uv.y*2.4,uv.y*6.0*k);
		float seed = hash(vec2(floor(p.x),k));
		p.y -= (steady ? 0. : TIME)*(.46+seed*.78);
		float h = fract(p.y+seed*42.);
		float bead = (1.-smoothstep(.01,.08,abs(fract(p.x)-seed))) * smoothstep(.62,1.,h);
		drops += bead*seed;
	}
	uv.x += drops*.005;
	vec3 col = vec3(.005,.013,.022);
	float fog = 1.-smoothstep(.1,.65,abs(uv.y-.51));
	col += mix(vec3(.014,.064,.11),vec3(.15,.042,.008),uv.x)*fog;
	vec2 block = uv*vec2(72.,32.);
	vec2 id = floor(block);
	float on = step(.8,hash(id))*step(.12,fract(block.x))*step(.46,fract(block.y));
	col += on * mix(vec3(.016,.13,.19),vec3(.38,.095,.022),step(.5,hash(id+11.)));
	float neon = exp(-160.*abs(uv.x-.276))+exp(-120.*abs(uv.x-.722));
	col += neon*fog*mix(vec3(.03,.44,.56),vec3(.9,.22,.035),step(.5,uv.x));
	ALBEDO = col*(.52+drops)+drops*vec3(.05,.09,.12);
}
