shader_type canvas_item;
render_mode unshaded;
uniform sampler2D scene_tex : hint_screen_texture, repeat_disable, filter_linear;
uniform float speed_amount : hint_range(0.0,1.0)=0.0;
uniform float boost_amount : hint_range(0.0,1.0)=0.0;
uniform float impact : hint_range(0.0,1.0)=0.0;
uniform float enabled : hint_range(0.0,1.0)=1.0;
float hash(vec2 a){ return fract(sin(dot(a,vec2(127.1,311.7)))*43758.5453); }
void fragment(){
	vec2 uv=SCREEN_UV;
	vec2 v=uv-vec2(0.5,0.48);
	float speed=(speed_amount*0.45+boost_amount*0.55)*enabled;
	float edge=smoothstep(0.16,0.73,length(v));
	vec3 c=texture(scene_tex,uv).rgb;
	vec3 smear=c*0.33;
	for(int i=1;i<5;i++){
		smear+=texture(scene_tex,uv-v*float(i)*0.012*speed).rgb*0.1675;
	}
	c=mix(c,smear,edge*speed);
	float ray=hash(vec2(floor(atan(v.y,v.x)*108.0),floor(TIME*22.0)));
	float lines=step(0.982,ray)*edge*speed*smoothstep(0.28,0.58,length(v));
	c+=vec3(0.10,0.53,0.78)*lines*1.5;
	// Wind-driven, flickering rain in screen space, no costly particle sprites.
	vec2 r=uv*vec2(160.0,48.0);
	r.x+=r.y*0.22;
	r.y+=TIME*(15.0+speed*16.0);
	vec2 cell=floor(r);
	float n=hash(cell);
	float drop=step(0.964,n)*(1.0-smoothstep(0.02,0.46,abs(fract(r.x)-0.5)))*smoothstep(0.0,0.45,fract(r.y));
	c+=vec3(0.14,0.28,0.45)*drop*0.23*enabled;
	c*=1.0-edge*0.20;
	c=mix(c,vec3(0.7,0.08,0.18),impact*edge*0.34);
	COLOR=vec4(c,1.0);
}
