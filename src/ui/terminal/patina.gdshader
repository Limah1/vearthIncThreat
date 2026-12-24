shader_type spatial;
uniform vec3 enamel : source_color = vec3(0.6);
uniform float wear : hint_range(0.0,1.0) = 0.77;
uniform float metal = 0.28;
varying vec3 p;
varying vec3 n;

float hash(vec2 v) {
	vec3 a = fract(vec3(v.xyx)*vec3(.1031,.1030,.0973));
	a += dot(a, a.yzx+33.33);
	return fract((a.x+a.y)*a.z);
}
float noise(vec2 v) {
	vec2 i = floor(v), f = fract(v);
	f = f*f*(3.0-2.0*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);
}
void vertex(){
	p = VERTEX;
	n = NORMAL;
}
void fragment() {
	vec2 uv = p.xy + vec2(p.z*.57,p.z*.82);
	float grit = noise(uv*82.0);
	float pits = noise(uv*24.0);
	float smudge = noise(uv*3.7)*0.52 + pits*0.3 + grit*0.18;
	float streak = noise(uv*vec2(43.0,1.5));
	float seam = smoothstep(.08,.30,1.0-max(max(abs(n.x),abs(n.y)),abs(n.z)));
	float rust = smoothstep(.54,.79,smudge+streak*.12);
	float scar = smoothstep(.83,.98,noise(vec2(uv.x+uv.y*.34,uv.y)*vec2(5.0,240.0)));
	float chip = clamp(seam*smoothstep(.28,.68,grit)+scar*pits+smoothstep(.82,.93,smudge),0.,1.);
	vec3 paint = enamel * (.82 + .22*grit - .17*streak);
	paint = mix(paint,vec3(.073,.029,.013),rust*.81);
	paint = mix(paint,vec3(.17,.145,.12)+grit*.16,chip);
	ALBEDO = mix(enamel,paint,wear);
	METALLIC = mix(metal,.78,chip*wear);
	ROUGHNESS = clamp(.53+.28*grit-.36*chip-.17*streak,.22,.96);
}
