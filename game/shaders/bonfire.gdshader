// The Walpurgis fire (festivals.gd): tongues of flame, sparks, smoke, embers at the foot and flakes of ash, each a billboard born in the pile.
// Drawn like chimney smoke (smoke.gdshader), dithered and not blended; the glow in the air round it is the post pass's.
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled;
global uniform vec3 g_amb;
global uniform float g_pxk;
uniform vec2 wind = vec2(0.);
uniform float burn = 1.;  // 0..1: down to embers late at night
const int BAYER[16]=int[](0,8,2,10,12,4,14,6,3,11,1,9,15,7,13,5);
const int FLAME=0,SPARK=1,SMOKE=2,EMBER=3,ASH=4;
varying vec3 k;  // kind, age, fade

vec3 path(int kind, float age, float r, float h, float turn) {  // where it is, from the pile's foot
	float a = turn + r * 6.;
	if (kind == EMBER) return vec3(cos(a) * 2.5 * sqrt(r), .1 + .35 * h, sin(a) * 2.5 * sqrt(r));
	float up = kind == FLAME ? (2.2 + 2.6 * r) * burn : kind == SPARK ? 7. + 13. * r : kind == SMOKE ? 26. : 11. + 6. * r;
	float wide = kind == FLAME ? 1.7 * sqrt(r) * (1. - age * .75) : kind == SPARK ? .7 + 3.2 * age * h : .8 + (kind == ASH ? 4. : 1.5) * age;
	vec3 p = vec3(cos(a) * wide, .3 + (kind == FLAME ? 1.2 * (1. - r) : 1.4) + age * up, sin(a) * wide);
	if (kind == SPARK) p.y -= 5. * age * age * h;  // the heavy ones fall back
	if (kind == ASH) p.y -= 8. * age * age;
	p.xz += wind * age * (kind == FLAME ? .12 : kind == SMOKE ? 4. * age : 1.4);
	float w = kind == SPARK ? age * 13. + turn : TIME * 3. + turn;
	p.xz += vec2(sin(w), cos(w * .87)) * age * (kind == FLAME ? .15 : .8);
	return p;
}

void vertex() {
	float h = INSTANCE_CUSTOM.x, turn = INSTANCE_CUSTOM.y * 6.283;
	int kind = int(INSTANCE_CUSTOM.z + .5);
	float speed = kind == FLAME ? .75 + .5 * h : kind == SPARK ? .24 + .26 * h : kind == SMOKE ? .07 + .03 * h : kind == EMBER ? .3 : .06 + .03 * h;
	float n = TIME * speed + INSTANCE_CUSTOM.w, age = fract(n);
	float r = fract(sin(floor(n) * 12.9 + h * 78.2) * 43758.5);
	vec3 o = MODEL_MATRIX[3].xyz;
	vec4 vc = VIEW_MATRIX * vec4(o + path(kind, age, r, h, turn), 1.);
	float px = g_pxk * -vc.z;
	vec2 v = VERTEX.xy;
	float fade = 1.;
	if (kind == FLAME) { v *= vec2(1.1, 2.1) * (1. - age * .8) * (.4 + .6 * burn); fade = smoothstep(0., .12, age) * (1.15 - age); }
	else if (kind == SPARK) {  // drawn along its way: a short streak
		vec4 vb = VIEW_MATRIX * vec4(o + path(kind, min(age + .02, 1.), r, h, turn), 1.);
		vec2 d = vb.xy - vc.xy;
		float l = max(length(d), .001);
		d /= l;
		v = d * v.y * max(l, 1.2 * px) + vec2(-d.y, d.x) * v.x * max(.035, 1.05 * px);
		fade = step(r, .25 + .75 * burn) * step(age, .55 + .4 * r) * step(.2, fract(sin(floor(TIME * 9.) * 3.7 + h * 91.) * 17.3)) * 2.;
	}
	else if (kind == SMOKE) { v *= 2. + age * 8.; fade = smoothstep(0., .1, age) * (1. - age) * .42; }
	else if (kind == EMBER) { v *= max(.09 + .08 * h, px); fade = 2.; }
	else { v *= max(.05, 1.05 * px); fade = step(r, .15 + .85 * burn) * step(age, .9) * 2.; }
	k = vec3(float(kind), age, fade);
	vc.xy += v;
	POSITION = PROJECTION_MATRIX * vc;
}

void fragment() {
	ivec2 f = ivec2(FRAGCOORD.xy) % 4;
	vec2 q = (UV - .5) * 2.;
	int kind = int(k.x + .5);
	float r = kind == FLAME ? length(vec2(q.x * (1.25 - .75 * q.y), q.y)) : length(q);  // a flame is wide at its foot and pointed at the top
	float a = kind == FLAME || kind == SMOKE ? k.z * (1. - r * r) * (kind == FLAME ? 1.5 : 1.) : k.z;
	if ((float(BAYER[f.y * 4 + f.x]) + .5) / 16. > a) discard;
	float heat = (1. - r) * .7 + (1. - k.y) * .55;
	if (kind == FLAME) ALBEDO = mix(mix(vec3(.85, .16, .03), vec3(1., .5, .08), smoothstep(.15, .6, heat)), vec3(1.25, .95, .5), smoothstep(.6, 1.05, heat));
	else if (kind == SPARK) ALBEDO = mix(vec3(1.35, .95, .4), vec3(1., .3, .06), k.y);
	else if (kind == SMOKE) ALBEDO = mix(vec3(.5, .22, .1), g_amb * .5 + .05, smoothstep(0., .3, k.y));
	else if (kind == EMBER) ALBEDO = mix(vec3(.6, .1, .03), vec3(1.2, .5, .12), .5 + .5 * sin(k.y * 6.283)) * (.5 + .5 * burn);
	else ALBEDO = mix(vec3(.8, .4, .2), g_amb * .7 + .12, smoothstep(.05, .35, k.y));
}
