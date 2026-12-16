shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;

uniform vec4 skin : source_color;
uniform vec4 hair : source_color;
uniform vec4 shirt : source_color;
uniform vec4 trousers : source_color;
uniform vec4 shoes : source_color;
uniform vec4 accent : source_color;
uniform int style;
uniform bool shorts;
uniform bool beard;
uniform sampler2D face : source_color, filter_linear_mipmap;

// UV2 stores the undistorted rest position so seams move with the rig.
// Added hair and hat geometry uses negative heights as material slots.
void fragment() {
	float x = abs(UV2.x);
	float y = UV2.y;
	float z = COLOR.b - 0.5;
	vec3 cloth = shirt.rgb;
	vec3 trim = accent.rgb;
	vec3 c = skin.rgb;
	// Panel IDs are constant across each triangle.
	bool front = z > .04;
	float shade = COLOR.g;
	if (COLOR.r < .3) {
		c = trousers.rgb * shade;
		if (y > .977) c *= .48;
	} else if (COLOR.r < .5) {
		c = cloth * shade;
		if (style == 1 && y > 1.24 && y < 1.325) c = trim;
		if (style == 2 && front) {
			float opening = .044 + max(0., y-1.32)*.43;
			if (x < opening+.01) c = cloth*.36;
			if (x < opening) c = trim;
		}
		if (style == 3 && front) {
			if (x < .012) c *= .82;
			if (length(vec2(x, mod(y,.079)-.039)) < .006) c *= .32;
			if (UV2.x > .054 && UV2.x < .145 && abs(y-1.318)<.006) c *= .65;
		}
		if ((style == 4 || style == 5) && front) {
			float lapel = max(0., (y-1.137)*.327);
			if (x < lapel+.046 && y > 1.145) c *= .58;
			if (x < lapel) c = style == 4 ? vec3(.91,.89,.82) : trim;
			if (style == 5 && x < lapel && UV2.x < (y-1.36)*.55) c *= .72;
			if (style == 4 && x < .017 && x < lapel) c = vec3(.26,.036,.034);
			if (y < 1.149 && x < .005) c *= .32;
			if (y < 1.155 && length(vec2(x-.018,mod(y,.096)-.048)) < .009) c *= .22;
		}
		if ((style == 3 || style == 4) && z > .015 && y > 1.401 + abs(x-.063)*1.48 && x < .094) {
			c = style == 4 ? vec3(.73,.71,.67) : cloth*.78;
		}
		if (style >= 2 && style <= 5 && style != 3 && front && abs(y-1.04-x*.33)<.009 && x>.078 && x<.176) c *= .5;
		if (style >= 6) {
			if (abs(y-1.10)<.026) c = trim;
			if (style == 6 && y < .622) c = trim;
			if (style == 7 && y < .738) c *= .63;
		}
	} else if (COLOR.r < .8) {
		c = cloth * shade;
		if (style == 1 && abs(y-1.28) < .043) c = trim;
	} else if (y < 0.) {
		c = y < -2.5 ? trim : (y < -1.5 ? cloth : hair.rgb);
	} else if (y > 1.523) {
		// Retain the original eyes, eyebrows and mouth on every skin tone.
		vec3 tex = texture(face, UV).rgb;
		float detail = smoothstep(.055, .38, tex.r);
		c *= mix(.13, 1.05, detail);
		if (beard && z > -.013 && y < 1.58 + x*.64 && y < 1.63 && !(x < .028 && y > 1.56)) {
			c = hair.rgb;
		}
	} else if (y > 1.455) {
		if (x > .079 || z < -.118) c = cloth;
	} else if (y > .99 && (x < .23 || y > (style == 0 || style == 6 ? 1.25 : 1.01))) {
		c = cloth;
	} else if (y < .138) {
		c = y < .033 ? vec3(.73,.71,.64) : shoes.rgb;
		if (y > .116 || (z > .026 && y > .065 && y < .081)) c = trim;
		if (style == 4 || style == 5) c = vec3(.045,.033,.031) * (y < .033 ? .38 : 1.);
	} else if (style < 6 && (!shorts || y > .605) && x < .31) {
		c = trousers.rgb;
		if (y < .183 || (shorts && y < .636) || y > .974) c *= .68;
	} else if (y < .185) {
		c = trim;
	}
	ALBEDO = c;
	ROUGHNESS = 1.;
}
