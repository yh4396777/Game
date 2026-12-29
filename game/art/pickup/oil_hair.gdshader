shader_type spatial;
render_mode unshaded,cull_disabled;
// 各发束有自己的梳理方向。宽的高光带沿鬓角弯下，不做屏幕坐标的平铺花纹。
uniform float light=1.;
uniform float wind=0.;
varying vec3 strand;
void vertex(){
	VERTEX.x+=wind*.47*UV.y*UV.y*COLOR.r;
	VERTEX.z+=wind*.31*UV.y*UV.y*COLOR.b;
	strand=VERTEX;
}
void fragment(){
	vec3 n=normalize(NORMAL);
	if(dot(n,VIEW)<0.) n=-n;
	float edge=pow(1.-max(0.,dot(n,VIEW)),2.);
	float key=smoothstep(-.05,.94,dot(n,normalize(vec3(.44,.88,.31))));
	float wet=pow(max(0.,dot(n,normalize(vec3(-.18,.77,.45)+.53*VIEW))),10.);
	float roll=smoothstep(35.,69.,strand.y);
	vec3 value=vec3(.036,.041,.047)+vec3(.039,.034,.026)*key;
	value+=vec3(.046,.057,.068)*wet*(.2+.8*roll);
	value+=vec3(.065,.107,.13)*edge*max(.0,n.y)*(.4+.76*roll);
	value*=.64+COLOR.g*.76;
	ALBEDO=value*light;
}
