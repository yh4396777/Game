extends SceneTree
## Godot --path game --audio-driver Dummy --script ../tools/bake_keeper_atlas.gd -- <导出目录> <减面目录>
## 在第二个目录写入配套的网格库和 2K 底色。原版裁片、彩稿和角色库不改写。
const SIDE:=2048
const CHANNELS:=Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
const SOURCES:={"finish":preload("res://art/wardrobe.png"),"surface":preload("res://art/keeper_study.png"),"complexion":preload("res://art/vic.png")}
const BAKE:="""
shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never;
uniform sampler2D paper : source_color, filter_linear, repeat_disable;
uniform sampler2D portrait : source_color, filter_linear, repeat_disable;
varying vec2 tag;
varying vec3 local;
vec3 swatch(vec2 uv){
	vec3 rgb=textureLod(portrait,uv,0.).rgb;
	return OUTPUT_IS_SRGB?rgb:pow(max(vec3(.0),rgb),vec3(.45455));
}
vec3 painted_face(vec2 chart,float opacity){
	float z=abs(local.z);
	float h=local.y;
	// 上下睑分取眉弓下方和卧蚕上方的皮肤，眼睛只画在真实眼球上。
	vec2 face=vec2(.5+abs(chart.x-.5),chart.y);
	float e=(z-8.27)/4.85;
	float lid=(1.-smoothstep(.79,1.29,abs(e)))*(1.-smoothstep(2.36,4.38,abs(h-35.24)));
	float top=smoothstep(34.87,35.17,h);
	float upper=.376-.007*(h-36.72)-.004*e*e;
	float lower=.425-.007*(h-33.48);
	face.y=mix(face.y,mix(max(.425,lower),min(.375,upper),top),lid);
	float lips=(1.-smoothstep(7.,9.5,z))*(1.-smoothstep(2.1,5.1,abs(h-15.35)));
	face.y=mix(face.y,.659-.012*(h-15.23)+.003*smoothstep(4.,7.5,z),lips);
	vec3 skin=swatch(face);
	float crease=1.-smoothstep(.18,.56,abs(h-36.44+.055*(z-8.27)*(z-8.27)));
	skin*=1.-.28*lid*crease;
	skin=mix(skin,skin*vec3(.77,.64,.65),lips);
	skin*=1.-lips*.4*(1.-smoothstep(.09,.47,abs(h-15.22)));
	float mouth=smoothstep(-30.8,-29.87,local.x-.032*z*z)*(1.-smoothstep(7.1,8.6,z));
	skin=mix(skin,vec3(.13,.063,.056),mouth*(1.-smoothstep(.57,1.15,abs(h-15.21-.009*z*z))));
	// 在颊侧收束胡茬，不把正脸的鬓角拉成一直通向耳朵的直线。
	float side=smoothstep(-23.,-9.,local.x)*smoothstep(13.,17.,z)*(1.-smoothstep(-14.,-5.,local.x));
	vec3 temple=vec3(.67,.435,.31);
	temple=mix(temple,vec3(.235,.179,.151),smoothstep(30.,39.,h)*smoothstep(-19.,-14.,local.x));
	skin=mix(skin,temple,side);
	vec3 neck=vec3(.63,.414,.304)*(.88+.12*smoothstep(-13.,13.,h));
	float jaw=smoothstep(-18.,-9.,local.x)*(1.-smoothstep(13.,24.,h));
	skin=mix(neck,skin,max(opacity,side*smoothstep(-5.,9.,h))*(1.-jaw));
	// 胡须根部的暗色跟随真实面片覆盖区，避免侧脸从空隙中露出一块亮肤色。
	float high=15.9+.72*(z-8.)+.21*max(0.,local.x+23.);
	float low=3.+.55*max(0.,local.x+26.);
	float cheek=smoothstep(6.1,10.,z)*(1.-smoothstep(high-2.,high+2.,h));
	float burn=smoothstep(-19.,-12.,local.x)*(1.-smoothstep(-10.,-5.,local.x))*(1.-smoothstep(37.,41.,h))*smoothstep(15.,18.,z);
	float coat=max(cheek,burn)*smoothstep(low-2.,low+1.,h)*(1.-smoothstep(-9.,-4.,local.x));
	return mix(skin,vec3(.235,.177,.144),coat*.75);
}
void vertex(){
	tag=CUSTOM0.xy;
	local=VERTEX;
	POSITION=vec4(UV*2.-1.,.5,1.);
}
void fragment(){
	vec3 sheet=textureLod(paper,clamp(tag,vec2(0.),vec2(1.)),0.).rgb;
	if(!OUTPUT_IS_SRGB) sheet=pow(sheet,vec3(.45455));
	vec3 dye=sheet*pow(COLOR.rgb,vec3(.70));
	float wear=UV2.y;
	if(tag.x<0.){
		dye=pow(COLOR.rgb,vec3(.72))*(.93+.025*sin(local.y*1.7+local.x*.39));
		if(abs(UV2.x-8.)<.25){
			vec2 ear=vec2(.831+.009*(local.x+2.),.486-.0107*(local.y-29.5));
			dye=mix(vec3(.69,.434,.315),swatch(ear),.23)*(.91+.09*smoothstep(22.,36.,local.y));
		}
		if(abs(UV2.x-6.)<.25){
			float flow=atan(local.z,local.x);
			float curl=cos(4.5*flow+.13*local.y);
			vec2 lock=vec2(.48+.15*sin(flow*2.+.015*local.y),.093+.048*curl);
			dye=mix(dye,swatch(lock),.13)*vec3(.77,.72,.69)+vec3(.038,.029,.023);
		}
	}else if(abs(tag.x-4.)<.1){
		dye=painted_face(UV2,COLOR.a);
	}else if(abs(tag.x-5.)<.1){
		vec2 iris=vec2(local.z-sign(local.z)*8.13,local.y-35.37)/5.18;
		float r=length(iris);
		vec3 eye=mix(vec3(.075,.046,.038),vec3(.395,.249,.145),smoothstep(.12,.175,r));
		eye*=1.-.62*smoothstep(.285,.35,r);
		dye=mix(eye,vec3(.70,.62,.55),smoothstep(.34,.379,r));
		dye*=1.-.38*smoothstep(-.16,.26,iris.y);
		dye+=vec3(.78,.73,.64)*(1.-smoothstep(.018,.085,length(iris-vec2(-.094,.067))));
	}else if(abs(tag.x-8.)<.1){
		// 细束与皮肤各自拥有厚度，色相从原画取，发根暗、发梢偏银。
		float silver=smoothstep(10.,18.,abs(local.z))+.62*(1.-smoothstep(3.,11.,local.y));
		vec3 fiber=mix(vec3(.206,.146,.112),vec3(.397,.359,.328),clamp(silver,0.,1.));
		vec3 beard=swatch(vec2(.5+abs(UV2.x-.5),UV2.y));
		beard=clamp(beard,fiber*.46,fiber*1.69);
		dye=mix(fiber,beard,.35)*(.78+.44*tag.y)*(.39+.78*COLOR.rgb);
	}else if(tag.x>5.5){
		dye=tag.x<6.5?vec3(.23,.276,.293):vec3(.61,.38,.254);
		dye*=.76+.24*smoothstep(-36.,0.,local.y);
	}
	if(tag.x<3.5){
		float material=floor(UV2.x+.5);
		if(material==1. || material==2. || material==3. || material==7.){
			dye*=.75+.46*wear;
			if(material==1.) dye+=vec3(.096,.045,.025)*smoothstep(.52,.94,wear);
		}
		// 只分组明度，线迹、划痕和金属件仍沿用原稿的色相。
		float value=dot(dye,vec3(.26,.66,.08));
		dye*=mix(1.,(floor(value*35.)+.5)/(35.*max(.02,value)),.48);
	}
	dye=clamp(dye,0.,1.);
	ALBEDO=OUTPUT_IS_SRGB?dye:pow(dye,vec3(2.2));
}
"""

func _initialize() -> void:
	build.call_deferred()

func _read(src:FileAccess,n:int,count:int,label:String) -> ArrayMesh:
	var a:=[]
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX]=src.get_buffer(n*12).to_vector3_array()
	a[Mesh.ARRAY_NORMAL]=src.get_buffer(n*12).to_vector3_array()
	var tag:=src.get_buffer(n*8).to_vector2_array()
	var rgba:=src.get_buffer(n*16).to_float32_array()
	var colors:=PackedColorArray()
	var slots:=PackedFloat32Array()
	colors.resize(n)
	slots.resize(n*4)
	for i in n:
		colors[i]=Color(rgba[i*4],rgba[i*4+1],rgba[i*4+2],rgba[i*4+3])
		slots[i*4]=tag[i].x
		slots[i*4+1]=tag[i].y
		slots[i*4+2]=2.
		# 只有下摆及夹克下缘随移动滞后，腕表、皮带扣与手套保持刚性。
		if label=="Pelvis.surface2":
			slots[i*4+3]=1.-smoothstep(-24.,6.,a[Mesh.ARRAY_VERTEX][i].y)
		elif label=="Spine.surface1":
			slots[i*4+3]=.32*(1.-smoothstep(-18.,29.,a[Mesh.ARRAY_VERTEX][i].y))
	a[Mesh.ARRAY_COLOR]=colors
	a[Mesh.ARRAY_CUSTOM0]=slots
	a[Mesh.ARRAY_TEX_UV2]=src.get_buffer(n*8).to_vector2_array()
	a[Mesh.ARRAY_TEX_UV]=src.get_buffer(n*8).to_vector2_array()
	a[Mesh.ARRAY_INDEX]=src.get_buffer(count*4).to_int32_array()
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,[],{},CHANNELS)
	return mesh

# 把色块延伸到岛外的空隙中。缩小和三线性采样时不能把底色混进衣缝。
func _pad(image:Image) -> Image:
	image.convert(Image.FORMAT_RGBA8)
	var pixels:=image.get_data()
	var edge:=PackedInt32Array()
	var stride:=SIDE*4
	var offsets:=[-4,4,-stride,stride]
	for p in range(0,pixels.size(),4):
		if pixels[p+3]<128: continue
		for d:int in offsets:
			if p+d>=0 and p+d<pixels.size() and pixels[p+d+3]<128:
				edge.append(p)
				break
	for pass_id in 7:
		var next:=PackedInt32Array()
		for p in edge:
			for d:int in offsets:
				var q:=p+d
				if q<0 or q>=pixels.size() or pixels[q+3]>=128: continue
				if absi(d)==4 and p/stride!=q/stride: continue
				for c in 3: pixels[q+c]=pixels[p+c]
				pixels[q+3]=255
				next.append(q)
		edge=next
	var out:=Image.create_from_data(SIDE,SIDE,false,Image.FORMAT_RGBA8,pixels)
	out.convert(Image.FORMAT_RGB8)
	return out

func build() -> void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=2 or DisplayServer.get_name()=="headless":
		push_error("需要图形渲染、成品导出目录和减面目录")
		quit(1)
		return
	var nodes:Array=JSON.parse_string(FileAccess.get_file_as_string(args[0].path_join("standing.json"))).actors[0].nodes
	var file:=FileAccess.open(args[1].path_join("keeper.bin"),FileAccess.READ)
	var portrait:=Image.load_from_file(ProjectSettings.globalize_path("res://../tools/art/lei_paint.png"))
	if file==null or portrait==null or portrait.is_empty():
		quit(1)
		return
	var face:=ImageTexture.create_from_image(portrait)
	var materials:={}
	var shader:=Shader.new()
	shader.code=BAKE
	for key in SOURCES:
		var mat:=ShaderMaterial.new()
		mat.shader=shader
		mat.set_shader_parameter("paper",SOURCES[key])
		mat.set_shader_parameter("portrait",face)
		materials[key]=mat
	var view:=SubViewport.new()
	view.size=Vector2i(SIDE,SIDE)
	view.own_world_3d=true
	view.transparent_bg=true
	root.add_child(view)
	var cam:=Camera3D.new()
	cam.position.z=2.
	view.add_child(cam)
	var parts:=MeshLibrary.new()
	var triangles:=0
	var names:={}
	for entry in file.get_32():
		var id:=file.get_32()
		var row:Dictionary=nodes[id]
		var n:=file.get_32()
		var count:=file.get_32()
		var part:=_read(file,n,count,row.name)
		triangles+=count/3
		var parent:String=nodes[row.parent].name
		var label:String=row.name
		if label.contains(".surface"): label="Panel"+label.get_slice(".surface",1)
		var route:String=names.get(int(row.parent),parent)+"/"+label
		names[id]=route
		part.resource_name=label
		part.set_meta("dye",row.material)
		parts.create_item(id)
		parts.set_item_name(id,route)
		parts.set_item_mesh(id,part)
		var obj:=MeshInstance3D.new()
		obj.mesh=part
		obj.material_override=materials[row.material]
		obj.ignore_occlusion_culling=true
		obj.custom_aabb=AABB(-Vector3.ONE,Vector3.ONE*2.)
		view.add_child(obj)
	if file.get_position()!=file.get_length() or triangles>225000 or triangles<6000 or names.size()!=31:
		push_error("网格不完整或超出预算 %s / %s"%[names.size(),triangles])
		quit(1)
		return
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	for i in 3: await RenderingServer.frame_post_draw
	var image:=view.get_texture().get_image()
	if image.get_used_rect().size.x<SIDE*.75:
		push_error("图集未覆盖预期区域")
		quit(1)
		return
	var err:=_pad(image).save_png(args[1].path_join("lei_2k.png"))
	if err==OK: err=ResourceSaver.save(parts,args[1].path_join("lei_field.res"),ResourceSaver.FLAG_COMPRESS)
	print("Lei · ",triangles," triangles · ",names.size()," parts · ",error_string(err))
	quit(int(err!=OK))
