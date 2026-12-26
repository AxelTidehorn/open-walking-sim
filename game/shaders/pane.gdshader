// The player's own car's windows from inside (world/cabin.gd), over the finished picture (post.gdshader): a sheen that slides as the head turns, the dash and
// the dust in the glass against the sun, a shaded strip along the top, dirt where no wiper comes, flies, scratches and stone chips, and rain that gathers until the wiper comes past.
// UV: metres on the pane, from the middle of its foot; COLOR: r 1 the windscreen, g 1 the back window.
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled, depth_draw_never;

global uniform vec3 g_sky_hor;
global uniform vec3 g_sky_top;
global uniform vec3 g_amb;
global uniform vec3 g_sun;
global uniform vec3 g_sun_dir;
global uniform float g_snow;
uniform float wet;  // rain on the glass, 0..1
uniform vec3 wipe = vec3(9., 9., 1.);  // seconds into this round, seconds between two, seconds one sweep takes
uniform vec3 arm = vec3(.55, .02, 1.47);  // the wipers (cabin.gd): the two pivots' x and how far they turn
uniform vec2 reach = vec2(.72, .7);  // how far out their blades go
const float COWL = .05;  // how far below the glass the pivots lie, and how far beside the line from them the blades do (cabin.gd)
const vec2 BESIDE = vec2(.072, .05);
uniform vec3 grime = vec3(.6, .7, .4);  // dirt, how clean the wipers keep their part, and flies, 0..1
varying vec3 wp;
varying vec3 n;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
	n = mat3(MODEL_MATRIX) * NORMAL;
}

float h1(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

float vn(vec2 p) {
	vec2 i = floor(p), f = smoothstep(0., 1., p - i);
	return mix(mix(h1(i), h1(i + vec2(1, 0)), f.x), mix(h1(i + vec2(0, 1)), h1(i + vec2(1, 1)), f.x), f.y);
}

float line(vec2 p, vec2 a, vec2 b, float w) {  // 1 on the line from a to b, thinning out towards its ends
	float t = clamp(dot(p - a, b - a) / dot(b - a, b - a), 0., 1.);
	return (1. - smoothstep(w * .5, w, length(p - mix(a, b, t)))) * smoothstep(0., .2, t) * smoothstep(1., .8, t);
}

float reached(vec2 p, out float ring) {  // 1 where a wiper goes; ring: 1 where it turns or ends, and leaves what it pushed there
	float in_ = 0.;
	ring = 0.;
	for (int i = 0; i < 2; i++) {
		vec2 q = p - vec2(arm[i], -COWL);
		float r = length(q);
		if (r < .13) continue;
		float a = (atan(q.y, -q.x) - asin(BESIDE[i] / r)) * r, end = arm.z * r - a;
		if (a < -.1) continue;
		float edge = min(reach[i] - r, end);  // metres in from its border
		in_ = max(in_, smoothstep(-.004, .004, edge));
		ring = max(ring, smoothstep(.022, .0, abs(edge + .008)));
	}
	ring *= 1. - in_;
	return in_;
}

float since(vec2 p) {  // seconds since a wiper went over this spot, 9 where none does
	float s = 9.;
	for (int i = 0; i < 2; i++) {
		vec2 q = p - vec2(arm[i], -COWL);
		float r = length(q);
		if (r < .13 || r > reach[i]) continue;
		float a = (atan(q.y, -q.x) - asin(BESIDE[i] / r)) / arm.z;
		if (a < 0. || a > 1.) continue;
		float up = acos(1. - 2. * a) / PI * wipe.z, down = 2. * wipe.z - up;  // when it passes, on its way there and back
		s = min(s, wipe.x < up ? wipe.x + wipe.y - down : wipe.x < down ? wipe.x - up : wipe.x - down);
	}
	return s;
}

void fragment() {
	vec3 V = normalize(wp - CAMERA_POSITION_WORLD), N = normalize(n);
	vec3 R = reflect(V, N);
	float f = pow(1. - abs(dot(V, N)), 3.);
	float front = COLOR.r;
	vec3 sky = mix(g_sky_hor, g_sky_top, .4);
	// the sheen: two slanting bands of sky, fixed in the glass's reflection and not on the pane
	float s = R.x * .8 + R.y * 1.7 + R.z * .5;
	float a = .015 + .1 * f + .035 * (smoothstep(.2, .26, fract(s)) - smoothstep(.42, .48, fract(s))) + .02 * (smoothstep(.52, .56, fract(s)) - smoothstep(.6, .64, fract(s)));
	vec3 c = sky;
	// the dash lies mirrored in the foot of the windscreen, slots and all
	float dash = front * smoothstep(.3, .0, UV.y) * (.75 + .25 * step(.35, fract(UV.x * 9.)) * step(.1, UV.y));
	c = mix(c, g_amb * .8 + g_sun * max(g_sun_dir.y, 0.) * .3, dash);
	a += .12 * dash;
	// dust lights up against the sun
	float to = max(dot(V, g_sun_dir), 0.) * step(0., g_sun_dir.y);
	float dust = (pow(to, 5.) * .16 + pow(to, 40.) * .2) * (.6 + .4 * h1(floor(UV * 220.)) + .4 * step(.96, h1(floor(UV * vec2(40., 160.)))));
	c = mix(c, g_sun, clamp(dust / (a + dust), 0., 1.));
	a += dust;
	// what has settled on the glass and stays: thick in the corners the wipers never reach, thin where they go
	float ring = 0., in_reach = front > .5 ? reached(UV, ring) : 0.;
	float low = front > .5 ? 0. : smoothstep(.3, 0., UV.y);  // the side and back windows are dirtiest at the foot
	float blot = vn(UV * 9.) * .6 + vn(UV * 31.) * .4;
	float film = grime.x * (.35 + .9 * blot) * (front > .5 ? 1. : .3 + .7 * low) * mix(1., .3 * (1. - grime.y) + .04, in_reach) + grime.x * ring * (.5 + .5 * vn(UV * 60.));
	float speck = step(1. - .1 * grime.x * (1. - .85 * in_reach) * (.4 + low + front), h1(floor(UV * 260.)));
	float dirt = clamp(film * .5 + speck * .32, 0., .65);
	vec3 mud = (g_amb * .75 + g_sun * (.12 + .5 * pow(to, 6.))) * vec3(.74, .66, .54);
	c = mix(c, mud, dirt / (a + dirt));
	a += dirt * (1. - a);
	if (front > .5) {
		float glint = .10 + .5 * pow(to, 4.);  // scratches show most against the light
		float mark = 0.;
		for (int i = 0; i < 2; i++) {  // the arcs grit has drawn under the blades
			vec2 q = UV - vec2(arm[i], -COWL);
			float r = length(q), k = floor(r * 420.), way = atan(q.y, -q.x);
			mark = max(mark, step(.955, h1(vec2(k, 3.))) * in_reach * step(r, reach[i]) * smoothstep(.45, .6, vn(vec2(way * 3. + k, k))) * .7);
		}
		for (int i = 0; i < 7; i++) {
			vec2 at = vec2(h1(vec2(float(i), 1.)) - .5, h1(vec2(float(i), 2.))) * vec2(1.2, .62);
			float way = h1(vec2(float(i), 4.)) * 6.28;
			mark = max(mark, line(UV, at, at + vec2(cos(way), sin(way)) * (.03 + .1 * h1(vec2(float(i), 5.))), .0016));
		}
		c = mix(c, g_amb + g_sun * .5, mark * glint / (a + mark * glint + 1e-4));
		a += mark * glint * (1. - a);
		const vec3 CHIPS[4] = vec3[](vec3(.17, .43, .006), vec3(-.19, .2, .0045), vec3(.52, .5, .005), vec3(-.47, .39, .007));  // where stones have hit
		for (int i = 0; i < 4; i++) {
			vec2 q = UV - CHIPS[i].xy;
			float r = length(q) / CHIPS[i].z, way = atan(q.y, q.x);
			float star = step(r, .45) + step(r, 1.6) * step(.55, cos(way * 5. + float(i) * 2.)) * .7;
			if (i == 3) star = max(star, line(UV, CHIPS[3].xy, CHIPS[3].xy + vec2(.075, -.03), .002) + line(UV, CHIPS[3].xy + vec2(.06, -.024), CHIPS[3].xy + vec2(.12, -.07), .002));  // this one has begun to run
			c = mix(c, r < .3 ? g_amb * .15 : (g_amb + g_sun * .4) * 1.05, min(star, 1.));
			a = mix(a, .75, min(star, 1.));
		}
		for (int k = 0; k < 2; k++) {  // flies: a dark spot and a pale smear the wind has drawn upwards
			vec2 g = UV * (k == 0 ? 11. : 19.) + float(k) * 7.3, i = floor(g);
			float h = h1(i + 17.);
			if (h > grime.z * (1. - .85 * grime.y * in_reach) * (1. - g_snow) * .42) continue;
			float size = (.35 + .65 * h1(i + 5.)) * (k == 0 ? .0075 : .0045);
			vec2 q = (g - i - .5 - (vec2(h1(i + 1.), h1(i + 2.)) - .5) * .6) / (k == 0 ? 11. : 19.) / size;
			float way = atan(q.y, q.x), body = length(q) * (1. + .35 * sin(way * 3. + h * 90.) + .2 * sin(way * 7. + h * 50.));
			float smear = step(abs(q.x + .5 * sin(q.y * 1.4 + h * 40.)), .55 - .14 * q.y) * step(0., q.y) * step(q.y, 3.4);
			vec3 pale = (g_amb + g_sun * .25) * mix(vec3(.72, .68, .38), vec3(.8, .74, .6), h1(i + 9.));
			if (smear > 0. || body < 1.25) { c = body < .6 ? g_amb * vec3(.2, .13, .1) : pale; a = body < .6 ? .85 : body < 1.25 ? .62 : .32; }
		}
	}
	float strip = front * smoothstep(.60, .72, UV.y) * .4;
	c = mix(c, vec3(.05, .16, .17), strip / (a + strip));
	a += strip * (1. - a);
	float wire = COLOR.g * step(fract(UV.y / .035), .06) * .45;  // the back window's heating
	c = mix(c, vec3(.2, .09, .04), wire / (a + wire + 1e-4));
	a += wire;
	if (wet > .01) {
		float t = front > .5 ? since(UV) : 9.;
		for (int k = 0; k < 2; k++) {
			vec2 g = UV * (k == 0 ? 48. : 105.);
			g.y += h1(vec2(floor(g.x), 5.)) * 7.;  // no rows
			vec2 i = floor(g);
			float h = h1(i + float(k) * 37.);
			if (h > (1. - exp(-t * wet * .5)) * (k == 0 ? .16 : .3)) continue;
			float r = .12 + .3 * h1(i + 11.);
			vec2 q = (g - i - .5 - (vec2(h1(i + 3.1), h1(i + 7.7)) - .5) * (1. - 2. * r)) / r;
			float in_ = 1. - smoothstep(.8, 1.05, length(q));
			c = mix(c, sky * mix(1.25, .3, smoothstep(-.7, .6, q.y)), in_);  // a drop turns the world upside down: bright at its foot
			a = mix(a, .5, in_);
		}
	}
	ALBEDO = pow(clamp(c, 0., 1.), vec3(2.2));
	ALPHA = clamp(a, 0., .9);
}
