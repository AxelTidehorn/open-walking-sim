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
uniform bool outdoors = false;
global uniform vec3 g_amb;
global uniform vec3 g_gnd;
global uniform vec3 g_sun;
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
		if (style == 1 && (y < 1.012 || y > 1.467)) c *= .73;
		if (style == 2) {
			if (y < .966 || y > 1.472) c *= .62;
			if (front && x < .036 + max(0., y-1.30)*.22) c = trim;
		}
		if (style == 3 && front) {
			if (x < .009) c *= .73;
			if (y > 1.387 + abs(x-.063)*1.48 && x < .1) c *= .68;
		}
		if (style == 4 && front) {
			float lapel = max(0., (y-1.175)*.32);
			if (x < lapel+.04 && y > 1.175) c *= .58;
			if (x < lapel) c = vec3(.91,.89,.82);
			if (x < .014 && x < lapel) c = vec3(.22,.044,.032);
		}
		if (style == 5 && front) {
			float edge = .061 + max(0., y-1.165)*-.52;
			if (UV2.x > edge && UV2.x < edge+.012) c *= .53;
			if (y > 1.165 && abs(UV2.x-edge) < .052) c *= .64;
			if (x < (y-1.32)*.56) c = trim;
		}
		if (style == 6) {
			if (front && y > 1.105) {
				float edge = (y-1.326)*.62;
				if (UV2.x < edge) c *= .78;
				if (x < edge || (y > 1.448 && x < .083)) c = skin.rgb;
			}
			if (y > 1.057 && y < 1.105) c *= .48;
		}
		if (style == 7 && (y < .682 || y > 1.48)) c *= .69;
	} else if (COLOR.r < .8) {
		c = cloth * shade;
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
		if (style >= 6) c = vec3(.043,.031,.029) * (y < .017 ? .48 : 1.);
		if (style == 4 || style == 5) c = vec3(.045,.033,.031) * (y < .033 ? .38 : 1.);
	} else if (style == 7 && y < .83 && x < .29) {
		c = vec3(.047,.042,.054);
	} else if (style == 5 && y > .556 && x < .29) {
		c = cloth;
	} else if (style < 6 && (!shorts || y > .605) && x < .26 && y < 1.01) {
		c = trousers.rgb;
		if (y < .183 || (shorts && y < .636) || y > .974) c *= .68;
	} else if (style < 6 && y < .185) {
		c = trim;
	}
	// Give the cloth broad planar facets while keeping skin and hair smooth.
	vec3 facet = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	if (COLOR.r < .8) {
		if (dot(facet, NORMAL) < 0.) facet = -facet;
		NORMAL = normalize(mix(NORMAL, facet, .66));
	}
	// World materials use the palette values directly as vertex colours.
	if (outdoors) c = sqrt(c);
	ALBEDO = c;
	if (outdoors) {
		float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.)).y;
		EMISSION = c * (g_amb*(.62+.38*up) + g_gnd*(.5-.5*up));
	}
	ROUGHNESS = 1.;
}

void light() {
	vec3 light_color = outdoors && LIGHT_IS_DIRECTIONAL ? g_sun : LIGHT_COLOR / PI;
	DIFFUSE_LIGHT += light_color * max(dot(NORMAL, LIGHT), 0.) * ATTENUATION;
}
