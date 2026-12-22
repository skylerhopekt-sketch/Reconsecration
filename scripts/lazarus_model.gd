extends Node3D
## Dimidium-Lazarus. Front is +Z. Profile sections and pattern pieces are
## in millimetres. Bones use metres, with soles at the origin.
const HEIGHT := 2.26
const EYES := Vector3(0,2.125,.112)
const INK := Color("15242b")
const BLACK := Color("100f16")
const SKIN := Color("ceb09b")
const BONE := Color("dfc7ac")
const HOLLOW := Color("8c6d62")
const BRUISE := Color("543c40")
const WOOL := Color("253241")
const LAPEL := Color("162331")
const EDGE := Color("53606a")
const SHIRT := Color("f3e7ce")
const VEST := Color("414955")
const WINE := Color("7c2639")
const GOLD := Color("dea65c")
const CALF := Color("36262b")
enum { MATTE, STRIPE, SATIN, METAL, GAZE }

# A separate uniform for each eye lets the entire head share one draw.
# On the eyes UV2.x increases from the tear duct toward the temple.
const FINISH := """
shader_type spatial;
render_mode cull_disabled;
uniform vec2 freed;
uniform float shut;
void vertex() {
	if (UV.x > 3.5) {
		VERTEX.y *= 1.0 - 0.98*shut;
	}
}
void fragment() {
	vec3 cloth = COLOR.rgb;
	float rim = pow(1.0 - clamp(abs(dot(NORMAL,VIEW)),0.0,1.0), 3.0);
	ROUGHNESS = 0.75;
	METALLIC = 0.0;
	SPECULAR = 0.5;
	EMISSION = cloth * 0.21;
	if (UV.x > 3.5) {
		float pale = mix(freed.x,freed.y,UV.y);
		float inner = (1.0-smoothstep(0.48,0.51,UV2.x))*(1.0-pale);
		float pupil = 1.0-smoothstep(0.055,0.10,length(vec2(UV2.x-0.5,UV2.y*0.24)));
		float glint = 1.0-smoothstep(0.02,0.048,length(vec2(UV2.x-0.55,(UV2.y-0.25)*0.24)));
		cloth = mix(vec3(0.75,0.85,0.78),vec3(1.0,0.006,0.001),inner);
		cloth = (cloth * (1.0 - pupil*0.92) + vec3(glint)) * (1.0 - shut);
		// Hold the two halves at a fixed radiance. Exposure and reflections
		// from the lantern can otherwise bleach the scarlet to white.
		EMISSION = cloth * (1.45 - 0.49*inner);
		cloth = vec3(0.0);
		SPECULAR = 0.0;
	} else if (UV.x > 2.5) {
		ROUGHNESS = 0.25;
		METALLIC = 0.82;
		EMISSION += rim*cloth*0.46;
	} else if (UV.x > 1.5) {
		ROUGHNESS = 0.29;
		EMISSION += rim*cloth*0.86;
	} else if (UV.x > 0.5) {
		float thread = UV2.x * 6.2831853;
		float fine = 1.0-smoothstep(0.64,2.6,fwidth(thread));
		cloth += vec3(0.038,0.042,0.046)*smoothstep(0.91,1.0,cos(thread))*fine;
		EMISSION += vec3(0.019,0.031,0.048)*rim;
	}
	ALBEDO = cloth;
}
"""

const HEAD := [
	[-139,57,5,7,HOLLOW],[-136,54,25,30,SKIN],[-120,38,43,63,BONE],
	[-104,17,58,82,SKIN],[-85,5,67,92,HOLLOW],[-66,-4,71,103,SKIN],
	[-50,-8,73,105,HOLLOW],[-29,-7,86,111,BONE],[-16,-7,87,110,SKIN],
	[0,-10,83,106,HOLLOW],[14,-8,83,115,SKIN],[25,-8,86,118,BONE],
	[51,-11,91,114,SKIN],[78,-14,88,106,SKIN],[100,-14,77,94,BONE],
	[119,-14,58,67,SKIN],[131,-14,31,37,SKIN],[135,-14,1,1,SKIN]
]
const NECK := [
	[1780,0,81,73,HOLLOW],[1860,0,64,69,SKIN],[1912,0,54,61,BONE],
	[1985,0,55,66,SKIN],[2043,-13,68,74,HOLLOW]
]

var _material := ShaderMaterial.new()
var _st := SurfaceTool.new()
var _count := 0
var _hinge := Vector3.ZERO
var _figure := Node3D.new()
var _body: MeshInstance3D
var _face: MeshInstance3D
var _grin: MeshInstance3D
var _upper: Array[MeshInstance3D] = []
var _lower: Array[MeshInstance3D] = []
var _hands: Array[MeshInstance3D] = []


func _start(hinge := Vector3.ZERO) -> void:
	_count = 0
	_hinge = hinge
	_st.clear()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)


func _finish(parent: Node3D, label: String) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = _st.commit()
	part.material_override = _material
	parent.add_child(part)
	return part


func _point(p: Vector3, n: Vector3, dye: Color, finish: int, pattern: Vector2,
		column: int, row: int, width: int, flip := false, side := 0.) -> void:
	_st.set_normal(n)
	_st.set_color(dye.srgb_to_linear())
	_st.set_uv(Vector2(finish,side))
	_st.set_uv2(pattern)
	_st.add_vertex((p-_hinge)*.001)
	if column and row:
		var a := _count-width-1
		if flip:
			for j in [a,a+1,_count,a,_count,_count-1]:
				_st.add_index(j)
		else:
			for j in [a,_count,a+1,a,_count-1,_count]:
				_st.add_index(j)
	_count += 1


# Horizontal sections from hem to collar. Rows are height, centre depth,
# two radii and colour. Pinstripes follow each cut of the fabric.
func _loft(rows: Array, finish := MATTE, sides := 24, at := Vector3.ZERO,
		frame := Basis.IDENTITY, stripes := 0) -> void:
	for i in rows.size():
		var r: Array = rows[i]
		var low: Array = rows[maxi(i-1,0)]
		var high: Array = rows[mini(i+1,rows.size()-1)]
		for j in sides+1:
			var u := float(j)/sides
			var x := sin(TAU*u)
			var z := cos(TAU*u)
			var rise := Vector3(x*(high[2]-low[2]),high[0]-low[0],high[1]-low[1]+z*(high[3]-low[3]))
			var normal := Vector3(z*r[2],0,-x*r[3]).cross(rise).normalized()
			var p := Vector3(x*r[2],r[0],r[1]+z*r[3])
			_point(at+frame*p,frame*normal,r[4],finish,Vector2(u*stripes,0),j,i,sides+1)


func _oval(p: Vector3, size: Vector3, tint: Color, finish := MATTE, angle := 0.) -> void:
	var rows := []
	for i in 9:
		var a := lerpf(-1.56,1.56,i/8.)
		rows.append([size.y*sin(a),0,size.x*cos(a),size.z*cos(a),tint])
	_loft(rows,finish,14,p,Basis(Vector3.BACK,angle))


func _rod(a: Vector3, b: Vector3, wide: float, narrow: float, tint: Color, finish := MATTE) -> void:
	var frame := Basis(Quaternion(Vector3.UP,a.direction_to(b)))
	var length := a.distance_to(b)
	_loft([[-wide*.35,0,.1,.1,tint],[0,0,wide,wide,tint],[length,0,narrow,narrow,tint],
		[length+narrow*.35,0,.1,.1,tint]],finish,9,a,frame)


# Pairs of left and right edges from bottom to top for tailored panels.
func _panel(pairs: Array, side: int, color: Color, finish := SATIN) -> void:
	for i in pairs.size():
		var row: Array = pairs[i]
		var dx := Vector3(side*(row[2]-row[0]),0,row[3]-row[1])
		var normal := dx.cross(Vector3.UP).normalized()*side
		for j in 2:
			var p := Vector3(row[2*j]*side,row[4],row[2*j+1])
			_point(p,normal,color,finish,Vector2.ZERO,j,i,2,side<0)


# Ink is laid on the same surface profiles as the skin. Long strokes are
# subdivided along the curve, so the pattern wraps around the skull.
func _skin_point(rows: Array, p: Vector2, scale_x: float) -> Vector3:
	var segment := 1
	while segment < rows.size()-1 and rows[segment][0] < p.y:
		segment += 1
	var a: Array = rows[segment-1]
	var b: Array = rows[segment]
	var t := inverse_lerp(float(a[0]),float(b[0]),p.y)
	var angle := p.x/scale_x
	var rx := lerpf(a[2],b[2],t)+1.18
	var rz := lerpf(a[3],b[3],t)+1.18
	return Vector3(rx*sin(angle),p.y,lerpf(a[1],b[1],t)+rz*cos(angle))


func _ink(path: Array, width: float, side: int, throat := false, color := INK) -> void:
	var points := PackedVector2Array()
	var rows := NECK if throat else HEAD
	var radius := 57. if throat else 89.
	for k in path.size():
		var p := Vector2(side*path[k][0],path[k][1])
		if k:
			var prev := points[-1]
			var count := ceili(prev.distance_to(p)/4.)
			for j in range(1,count):
				points.append(prev.lerp(p,float(j)/count))
		points.append(p)
	for i in points.size():
		var p := points[i]
		var tangent := points[mini(i+1,points.size()-1)]-points[maxi(0,i-1)]
		var across := tangent.normalized().orthogonal()
		var flare := .23 if i == 0 or i == points.size()-1 else 1.
		for j in 2:
			var mark := p+across*(j-.5)*width*flare
			var n := Vector3(sin(mark.x/radius),0,cos(mark.x/radius))
			_point(_skin_point(rows,mark,radius),n,color,MATTE,Vector2.ZERO,j,i,2)


func _blackwork() -> void:
	# Thorned aureole around the brow, open diamonds and falling ink.
	for s: int in [-1,1]:
		_ink([[0,31],[14,53],[6,73],[0,78]],6,s)
		_ink([[1,41],[5,54],[1,66]],4,s,false,WINE)
		_ink([[10,29],[25,47],[43,51],[53,40],[76,44],[87,73],[67,92],[49,91]],6,s)
		_ink([[21,37],[34,43],[44,41],[53,32],[68,35],[79,26],[104,48]],3,s)
		_ink([[14,63],[29,61],[39,70],[32,79],[23,76],[23,70],[28,68]],6,s)
		_ink([[18,82],[44,91],[60,70],[55,61],[48,59],[46,67],[51,70]],5,s)
		_ink([[64,50],[72,59],[64,75]],7,s)
		_ink([[48,-16],[62,-11],[72,6],[75,18],[100,32],[115,64],[160,76],[207,69],[256,38],[279,27]],7,s)
		_ink([[27,-22],[41,-27],[62,-20],[80,-4],[102,2]],4,s)
		_ink([[38,-31],[49,-33],[65,-28],[88,-11]],2.8,s)
		_ink([[61,-24],[55,-44],[62,-61],[76,-70],[92,-66],[99,-50]],7.5,s)
		_ink([[70,-27],[79,-20],[87,-26],[78,-44],[80,-53],[90,-46]],5,s)
		_ink([[49,-49],[43,-65],[50,-85],[68,-102],[85,-104]],3.5,s)
		_ink([[10,-119],[26,-107],[34,-109],[40,-122]],3.5,s)
		_ink([[1,-110],[8,-120],[1,-131]],4,s)
		for k in 7:
			var x := 12+24*k
			_ink([[x-8,116],[x,93-4*(k%2)],[x+9,114]],6,s)
		for k in 5:
			var x := 115+34*k
			_ink([[x-16,8],[x,37],[x-10,56],[x+14,39],[x,8],[x+3,-30]],9,s)
		# Throat moth, body beneath the chin, paired wings under the ears.
		_ink([[0,1882],[15,1912],[34,1935],[71,1951],[96,1977],[114,1964],[92,1941],[48,1924],[18,1899]],9,s,true)
		_ink([[12,1916],[49,1953],[72,1963],[67,1976],[45,1964],[20,1947],[12,1916]],7,s,true)
		_ink([[10,1894],[61,1917],[99,1938],[89,1921],[45,1900],[30,1884]],6,s,true)
		_ink([[0,1881],[6,1918],[0,1947]],7,s,true)
		_ink([[4,1937],[12,1961],[30,1977]],3,s,true)
		for i in 5:
			var x := 103+i*15
			_ink([[x-9,1901],[x+6,1922],[x+10,1951],[x,1984]],7,s,true)


func _gaze(s: int) -> void:
	# Two almond lenses in deep shadow. Medial and lateral edges meet
	# exactly at the pupil, independent of which side of his face is seen.
	_oval(Vector3(35*s,-1,86),Vector3(33,18,15),BRUISE,MATTE,.12*s)
	for i in 9:
		var v := i/4.-1.
		for j in 25:
			var u := j/24.
			var x := 14.+44.*u
			var y := (u-.5)*3.8+v*11.5*sin(PI*u)
			var z := 113.-12.*u+5.*sin(PI*u)*(1.-v*v)
			var n := Vector3(s*(u-.21),v*.43,1.).normalized()
			_point(Vector3(x*s,y,z),n,SHIRT,GAZE,Vector2(u,v),j,i,25,s<0,1. if s>0 else 0.)
	_rod(Vector3(13*s,16,105),Vector3(52*s,24,89),5.,4.,INK)
	_rod(Vector3(52*s,24,89),Vector3(68*s,14,65),4.,.4,INK)
	_rod(Vector3(19*s,-11,102),Vector3(49*s,-14,89),2.1,.6,BRUISE)


func _head() -> void:
	_start()
	_loft(HEAD,MATTE,64)
	for s: int in [-1,1]:
		_gaze(s)
		_oval(Vector3(s*86,-23,-7),Vector3(14,35,20),SKIN,MATTE,-s*.11)
		_oval(Vector3(s*93,-19,1),Vector3(6,24,13),HOLLOW)
		_oval(Vector3(s*88,-47,6),Vector3(5,5,5),GOLD,METAL)
		_oval(Vector3(12*s,-46,110),Vector3(9,6,10),HOLLOW)
		_oval(Vector3(12*s,-48,118),Vector3(6,2.9,3.2),BRUISE)
		_rod(Vector3(5*s,-78,105),Vector3(31*s,-82,92),4.5,.9,BRUISE)
		_rod(Vector3(0,-81,107),Vector3(31*s,-82,93),2.,1.,BLACK)
	_loft([[-54,112,6,6,HOLLOW],[-44,116,12,17,SKIN],[-39,117,11,18,BONE],
		[-9,105,8,14,SKIN],[14,100,12,11,SKIN],[26,92,15,10,BONE]])
	_oval(Vector3(0,-86,99),Vector3(23,5,7),Color("9e7268"))
	_blackwork()
	_face = _finish(_body,"The divided gaze")
	# The corners peel back towards the cheeks. Anchor the teeth to a
	# single curved gum line so they still fit the face on the lunge.
	_start(Vector3(0,-81,108))
	for row in 3:
		for j in 49:
			var u := j/24.-1.
			var half_open := 17.*(1.-u*u)
			var p := Vector3(51.*u,-81.+22.*u*u+half_open*(row-1),111.-27.*u*u)
			var n := Vector3(u,.23*(row-1),1.).normalized()
			_point(p,n,BLACK if row == 1 else BRUISE,MATTE,Vector2.ZERO,j,row,49)
	for tooth in range(-6,7):
		var u := tooth/7.
		var y := -81.+22.*u*u
		var z := 113.-27.*u*u
		var height := 1.-u*u
		for direction: int in [-1,1]:
			var root := Vector3(7.25*tooth,y+direction*13.*height,z)
			var tip := Vector3(7.0*tooth,y+direction*(3.2+sin(tooth*5.))*height,z+1.)
			_rod(root,tip,3.54,1.72,BONE if direction > 0 else SKIN)
	_grin = _finish(_face,"Rictus")
	_grin.position = Vector3(0,-.081,.108)


func face_frame() -> Transform3D:
	return _face.global_transform


func _shoes(s: int) -> void:
	var foot := Vector3(93*s,0,0)
	var turn := Basis(Vector3.UP,.095*s)
	_loft([[0,-63,45,47,BLACK],[23,-63,50,50,BLACK]],MATTE,22,foot,turn)
	_loft([[5,92,2,4,BLACK],[6,92,55,102,BLACK],[20,46,58,164,CALF],
		[27,46,58,164,BLACK],[31,46,57,162,CALF],[50,46,54,159,CALF],
		[66,37,53,144,LAPEL],[80,12,53,115,CALF],[104,-22,52,90,CALF],
		[131,-28,49,76,BLACK],[136,-29,4,4,BLACK]],SATIN,34,foot,turn)
	for j in 4:
		var p := Vector3(0,84+j*6,111-j*14)
		for k: int in [-1,1]:
			_rod(foot+turn*(p+Vector3(-22*k,-5,5)),foot+turn*(p+Vector3(22*k,1,-8)),2,2,BLACK)
	for side: int in [-1,1]:
		for j in 10:
			var a := j*.126
			var p := Vector3(53*sin(a)*side,68.-8.*sin(2.5*a),39.+144.*cos(a))
			_oval(foot+turn*p,Vector3(2.3,2.3,2.3),BLACK)
		_rod(foot+turn*Vector3(0,66,184),foot+turn*Vector3(side*31,71,154),2.,1.6,BLACK)


func _base() -> void:
	_start()
	for s: int in [-1,1]:
		_shoes(s)
		var hip := Vector3(88*s,0,0)
		_loft([[89,-3,62,68,LAPEL],[103,1,66,81,WOOL],[111,1,67,82,EDGE],
			[124,1,67,82,WOOL],[128,-2,61,76,LAPEL],[153,1,68,79,WOOL],
			[188,-6,59,66,WOOL],[414,-11,58,65,WOOL],[548,-5,56,64,WOOL],
			[567,-4,59,67,WOOL],[581,1,60,67,LAPEL],[602,5,61,72,WOOL],
			[680,4,63,73,WOOL],[846,0,70,81,WOOL],[1020,-4,79,92,WOOL],
			[1150,-5,82,98,LAPEL],[1170,0,10,10,WOOL]],STRIPE,32,hip,Basis.IDENTITY,39)
		_rod(hip+Vector3(0,164,77),hip+Vector3(0,552,60),1.4,1.8,EDGE)
		_rod(hip+Vector3(0,600,78),hip+Vector3(0,1036,90),1.2,2.,EDGE)
	_finish(_figure,"Chalk stripe and brogues")


func _coat() -> void:
	_start(Vector3(0,1130,0))
	_loft([[987,0,2,2,BLACK],[990,-3,171,106,LAPEL],[1002,-4,173,109,WOOL],
		[1130,-4,166,111,WOOL],[1250,-4,146,102,WOOL],[1367,-7,125,93,WOOL],
		[1490,-3,147,101,WOOL],[1660,0,179,112,WOOL],[1769,-7,191,108,WOOL],
		[1830,-10,210,98,WOOL],[1852,-11,203,92,WOOL],[1872,-6,151,86,WOOL],
		[1883,0,66,72,WOOL]],STRIPE,48,Vector3.ZERO,Basis.IDENTITY,94)
	_loft(NECK,MATTE,56)
	_loft([[1840,0,79,74,SHIRT],[1887,0,72,74,SHIRT],[1901,-2,68,69,SHIRT]])
	# Waistcoat, shirt and oxblood silk tie, set flush in the opening.
	_panel([[-52,115,52,115,1150],[-63,115,63,115,1301],
		[-90,116,90,116,1646],[-72,106,72,106,1800]],1,VEST,MATTE)
	_panel([[-2,120,2,120,1565],[-84,120,84,120,1784],[-51,100,51,100,1852]],1,SHIRT,MATTE)
	_panel([[-1,122,1,122,1561],[-27,127,27,127,1648],
		[-13,126,13,126,1797],[-9,116,9,116,1824]],1,WINE)
	_loft([[1794,121,13,9,WINE],[1829,109,28,21,WINE],[1842,102,23,19,WINE]],SATIN)
	_rod(Vector3(-23,1686,129),Vector3(23,1686,129),3.,3.,GOLD,METAL)
	_oval(Vector3(0,1686,133),Vector3(5,5,4),SHIRT,SATIN)
	for s: int in [-1,1]:
		# Open quarters, covered hip pockets and long peaked satin revers.
		_panel([[26,112,135,73,995],[8,120,135,72,1120],[0,121,112,71,1320],
			[13,121,107,74,1420],[72,121,129,81,1620],[106,115,161,60,1780]],s,WOOL,MATTE)
		_panel([[4,123,5,123,1325],[15,125,74,117,1460],[71,126,165,83,1768],
			[84,118,175,76,1808],[107,110,154,85,1772],[74,98,102,88,1850]],s,LAPEL)
		_rod(Vector3(4*s,1327,125),Vector3(84*s,1809,120),1.7,2.,EDGE)
		_panel([[82,125,163,92,1769],[29,122,81,99,1864]],s,WOOL)
		_panel([[48,129,49,129,1778],[16,131,74,117,1847],[43,99,62,93,1883]],s,SHIRT,MATTE)
		_panel([[61,111,146,64,1179],[59,113,146,70,1227]],s,LAPEL)
		_rod(Vector3(59*s,1228,114),Vector3(146*s,1228,71),2.,2.,EDGE)
	# Three linen points, a worked buttonhole and chain from the fob.
	for k in 3:
		var x := 123.+k*13.
		var z := 108.-k*7.
		_panel([[x-13,z+8,x+12,z-4,1641],[x-2,z,x+3,z,1681.-8*k]],1,SHIRT)
	_rod(Vector3(107,1641,124),Vector3(160,1648,86),5.,5.,LAPEL)
	_rod(Vector3(101,1746,116),Vector3(124,1757,113),1.8,1.8,GOLD,METAL)
	for i in 5:
		_oval(Vector3(0,1299+i*58,125),Vector3(8,8,5),GOLD,METAL)
	for i in 19:
		var u := i/18.
		_oval(Vector3(137*u,1299.-67*sin(PI*u)-48*u,131.-46*u*u),Vector3(5,4,3),GOLD,METAL)
	_body = _finish(_figure,"Midnight wool and silk")


func _arm(s: int) -> void:
	_start()
	_loft([[-424,0,6,6,LAPEL],[-402,0,52,54,WOOL],[-371,0,55,58,LAPEL],
		[-353,0,58,62,WOOL],[-181,0,62,66,WOOL],[-44,0,69,75,WOOL],
		[20,0,67,71,WOOL],[56,0,46,53,WOOL],[62,0,1,1,WOOL]],STRIPE,24,Vector3.ZERO,Basis.IDENTITY,35)
	_upper.append(_finish(_body,"Shoulder%d" % s))
	_start()
	_loft([[-367,0,26,22,SKIN],[-328,0,33,32,SKIN],[-300,0,39,34,INK],
		[-287,0,39,36,SKIN],[-278,0,41,36,INK],[-210,0,43,36,INK]])
	_loft([[-300,0,43,42,SHIRT],[-296,0,46,45,SHIRT],[-255,0,48,47,SHIRT]])
	_loft([[-273,0,49,48,LAPEL],[-264,0,50,49,EDGE],[-260,0,50,49,WOOL],
		[-105,0,57,56,WOOL],[-65,0,60,55,LAPEL],[-46,0,62,62,WOOL],
		[-17,0,57,55,LAPEL],[12,0,57,59,WOOL],[41,0,43,48,WOOL]],STRIPE,24,Vector3.ZERO,Basis.IDENTITY,32)
	for i in 4:
		_oval(Vector3(35*s,-243+18*i,36+i),Vector3(8,8,6),BLACK,SATIN)
	_oval(Vector3(32*s,-285,33),Vector3(8,8,6),GOLD,METAL)
	for i in 3:
		_rod(Vector3(0,-346,28),Vector3((i-1)*21,-303,35-absf(i-1)*9),3,5,INK)
	_lower.append(_finish(_body,"French cuff%d" % s))

	_start()
	_loft([[-122,0,31,12,HOLLOW],[-107,0,47,19,SKIN],[-70,0,49,21,BONE],
		[-31,0,39,23,SKIN],[-12,0,32,24,INK],[-7,0,32,24,INK],[10,0,30,22,SKIN]])
	# The sun on the back of the hand, with ink running down every finger.
	for j in 12:
		var a := TAU*j/12
		var end := Vector3(37*sin(a),-63+38*cos(a),21.-8*sin(a)*sin(a))
		_rod(Vector3(0,-63,23),end,3.8,1.,INK)
	_oval(Vector3(0,-63,24),Vector3(19,20,2),INK)
	_oval(Vector3(0,-63,26),Vector3(11,12,2),SKIN)
	_oval(Vector3(0,-63,28),Vector3(6,10,1.6),INK)
	for k in 4:
		var x := (k-1.5)*21.*s
		var a := Vector3(x,-107+absf(x)*.17,3)
		var b := a+Vector3(x*.25,-53.+absf(k-1)*6.,-7)
		var c := b+Vector3(-.5,-25.,-13.)
		var tip := c+Vector3(-s,-14.,-18.)
		_oval(a,Vector3(11,15,14),SKIN)
		_rod(a,b,11.,9.,SKIN)
		_rod(b,c,9.,8.,BONE)
		_rod(c,tip,8.,7.,SKIN)
		_oval(tip,Vector3(7,7,8),HOLLOW)
		var ring := k==2 and s>0
		_rod(a.lerp(b,.24),a.lerp(b,.48),11.4,11.,GOLD if ring else INK,METAL if ring else MATTE)
		_rod(b.lerp(c,.23),b.lerp(c,.46),9.6,9.4,INK)
		_rod(a+Vector3(0,11,14),a+Vector3(0,-9,14),2.1,1.,INK)
	_rod(Vector3(-28*s,-51,0),Vector3(-71*s,-90,-8),18,14,SKIN)
	_rod(Vector3(-71*s,-90,-8),Vector3(-78*s,-129,-24),14,10,SKIN)
	_oval(Vector3(-78*s,-129,-24),Vector3(11,12,11),SKIN)
	_rod(Vector3(-73*s,-99,-12),Vector3(-75*s,-109,-16),14.,13.,INK)
	_hands.append(_finish(_body,"Blackwork%d" % s))


func setup() -> void:
	if _body:
		return
	var shader := Shader.new()
	shader.code = FINISH
	_material.shader = shader
	add_child(_figure)
	_base()
	_coat()
	_head()
	_arm(-1)
	_arm(1)
	_st.clear()
	pose(0.,false,false,0.,0.)


func _link(part: Node3D, start: Vector3, end: Vector3, length: float) -> void:
	part.position = start
	part.quaternion = Quaternion(Vector3.DOWN,start.direction_to(end))
	part.scale.y = start.distance_to(end)/length


func pose(time: float, left_clear: bool, right_clear: bool, attack: float, rest: float) -> void:
	if not _body:
		return
	var still := smoothstep(.0,.62,rest)
	var recline := smoothstep(.14,1.,rest)
	var lunge := smoothstep(.04,.89,attack)
	var idle := (1.-lunge)*(1.-still)
	var breath := sin(time*1.84)*idle
	_material.set_shader_parameter("freed",Vector2(float(left_clear),float(right_clear)))
	_material.set_shader_parameter("shut",smoothstep(.03,.32,rest))
	_figure.rotation.x = -PI*.5*recline
	_figure.position.y = .121*sin(PI*.5*recline)
	_body.position = Vector3(0,1.13+breath*.004,0)
	_body.rotation = Vector3(.013*breath+.33*lunge,.032*idle*sin(time*.62),.011*idle*sin(time*1.15))
	_face.position = Vector3(0,.995,0)
	_face.rotation = Vector3(.088*idle+.026*breath-.21*lunge,.061*idle*sin(time*.77),
		.04*idle*cos(time*.61)+.024*recline)
	_grin.visible = attack > .1
	_grin.scale.y = .01+.99*smoothstep(.1,.96,attack)
	for i in 2:
		var s := 2.*i-1.
		var reach := smoothstep(.09+i*.13,.9,attack)
		var fold := smoothstep(.0,.52+i*.12,rest)
		var shoulder := Vector3(.208*s,.671,0.)
		var elbow := Vector3((.242+.004*breath)*s,.272,-.022)
		var wrist := Vector3(.232*s,-.073,.058)
		elbow = elbow.lerp(Vector3(.371*s,.64,.237),reach)
		wrist = wrist.lerp(_face.transform*Vector3(.155*s,-.116,.135),reach)
		elbow = elbow.lerp(Vector3(.272*s,.275,-.017),fold)
		wrist = wrist.lerp(Vector3(.092*s,.119+i*.067,.186+i*.029),fold)
		_link(_upper[i],shoulder,elbow,.397)
		_link(_lower[i],elbow,wrist,.35)
		var fingers := _hands[i]
		fingers.position = wrist
		fingers.rotation = Vector3(-.064*idle-3.28*reach-.14*fold,
			.48*s*idle-.1*s*reach,-s*(.075-.35*reach+1.26*fold))
