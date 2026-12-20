@tool
extends RefCounted
## Pembangun mesh prosedural untuk karakter kucing (tanpa file eksternal).
## Semua permukaan dibangun sebagai grid (loft / blob) dengan normal halus tanpa jahitan,
## UV dalam meter (v = arah aliran bulu) dan tangent untuk normal map + anisotropi bulu.


static func _g(d: Vector3, c: Vector3, w: float) -> float:
	return exp(-(d - c).length_squared() / (w * w))


## Grid -> ArrayMesh. P/UV: Array baris berisi Array kolom. Kolom/baris terakhir boleh
## duplikat kolom/baris pertama (wrap) agar UV kontinu.
static func grid_mesh(P: Array, UV: Array, wrap_cols: bool, wrap_rows: bool, mat: Material) -> ArrayMesh:
	var rows := P.size()
	var cols := (P[0] as Array).size()
	var cw := cols - 1 if wrap_cols else cols
	var rw := rows - 1 if wrap_rows else rows
	var centroids: Array = []
	for i in range(rows):
		var c := Vector3.ZERO
		for j in range(cw):
			c += P[i][j]
		centroids.append(c / float(cw))
	var N: Array = []
	for i in range(rows):
		var ii := i % rw if wrap_rows else i
		var row_n: Array = []
		for j in range(cols):
			var jj := j % cw if wrap_cols else j
			var jp := (jj + 1) % cw if wrap_cols else mini(jj + 1, cols - 1)
			var jm := (jj - 1 + cw) % cw if wrap_cols else maxi(jj - 1, 0)
			var ip := (ii + 1) % rw if wrap_rows else mini(ii + 1, rows - 1)
			var im := (ii - 1 + rw) % rw if wrap_rows else maxi(ii - 1, 0)
			var p: Vector3 = P[ii][jj]
			var du: Vector3 = P[ii][jp] - P[ii][jm]
			var dv: Vector3 = P[ip][jj] - P[im][jj]
			var n := du.cross(dv)
			if n.length_squared() < 1e-14:
				var nb := 1 if ii == 0 else rows - 2
				n = p - (centroids[nb] as Vector3)
				if n.length_squared() < 1e-14:
					n = Vector3.UP
			elif n.dot(p - (centroids[ii] as Vector3)) < 0.0:
				n = -n
			row_n.append(n.normalized())
		N.append(row_n)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(rows - 1):
		for j in range(cols - 1):
			var q := [Vector2i(i, j), Vector2i(i, j + 1), Vector2i(i + 1, j + 1), Vector2i(i + 1, j)]
			for tri in [[0, 1, 2], [0, 2, 3]]:
				var a: Vector2i = q[tri[0]]
				var b: Vector2i = q[tri[1]]
				var c: Vector2i = q[tri[2]]
				var pa: Vector3 = P[a.x][a.y]
				var pb: Vector3 = P[b.x][b.y]
				var pc: Vector3 = P[c.x][c.y]
				var fn := (pb - pa).cross(pc - pa)
				if fn.length_squared() < 1e-16:
					continue
				var navg: Vector3 = N[a.x][a.y] + N[b.x][b.y] + N[c.x][c.y]
				# Godot: muka depan berurutan searah jarum jam -> cross berlawanan dgn normal
				var order := [a, b, c] if fn.dot(navg) < 0.0 else [a, c, b]
				for v in order:
					st.set_normal(N[v.x][v.y])
					st.set_uv(UV[v.x][v.y])
					st.add_vertex(P[v.x][v.y])
	st.generate_tangents()
	var mesh := st.commit()
	if mesh.get_surface_count() > 0:
		mesh.surface_set_material(0, mat)
	return mesh


## Catmull-Rom untuk titik & radius kontrol -> tulang belakang halus
static func smooth_spine(ctrl: Array, ctrl_r: Array, steps: int) -> Array:
	var pts: Array = []
	var rad: Array = []
	var n := ctrl.size()
	for i in range(n - 1):
		var p0: Vector3 = ctrl[maxi(i - 1, 0)]
		var p1: Vector3 = ctrl[i]
		var p2: Vector3 = ctrl[i + 1]
		var p3: Vector3 = ctrl[mini(i + 2, n - 1)]
		var r0: Vector2 = ctrl_r[maxi(i - 1, 0)]
		var r1: Vector2 = ctrl_r[i]
		var r2: Vector2 = ctrl_r[i + 1]
		var r3: Vector2 = ctrl_r[mini(i + 2, n - 1)]
		for s in range(steps):
			var t := float(s) / float(steps)
			pts.append(_cr3(p0, p1, p2, p3, t))
			var rr := _cr2(r0, r1, r2, r3, t)
			rad.append(Vector2(maxf(rr.x, 0.0005), maxf(rr.y, 0.0005)))
	pts.append(ctrl[n - 1])
	rad.append(ctrl_r[n - 1])
	return [pts, rad]


static func _cr3(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	var t2 := t * t
	var t3 := t2 * t
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)


static func _cr2(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, t: float) -> Vector2:
	var t2 := t * t
	var t3 := t2 * t
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)


## Loft penampang elips sepanjang tulang belakang. Jahitan UV di sisi bawah (tersembunyi).
static func loft(spine: Array, radii: Array, segs: int, mat: Material, u_len: float = -1.0) -> ArrayMesh:
	var P: Array = []
	var UV: Array = []
	var n := spine.size()
	var perim := 0.0
	for r in radii:
		perim += TAU * sqrt(((r as Vector2).x * (r as Vector2).x + (r as Vector2).y * (r as Vector2).y) * 0.5)
	perim /= float(n)
	if u_len > 0.0:
		perim = u_len
	var vacc := 0.0
	for i in range(n):
		var p: Vector3 = spine[i]
		var t: Vector3
		if i == 0:
			t = (spine[1] as Vector3) - (spine[0] as Vector3)
		elif i == n - 1:
			t = (spine[n - 1] as Vector3) - (spine[n - 2] as Vector3)
		else:
			t = (spine[i + 1] as Vector3) - (spine[i - 1] as Vector3)
		t = t.normalized()
		var hint := Vector3.UP if absf(t.dot(Vector3.UP)) < 0.9 else Vector3.FORWARD
		var right := hint.cross(t).normalized()
		var upv := t.cross(right).normalized()
		if i > 0:
			vacc += p.distance_to(spine[i - 1])
		var r: Vector2 = radii[i]
		var row: Array = []
		var urow: Array = []
		for j in range(segs + 1):
			var th := -PI * 0.5 + TAU * float(j) / float(segs)
			row.append(p + right * cos(th) * r.x + upv * sin(th) * r.y)
			urow.append(Vector2(float(j) / float(segs) * perim, vacc))
		P.append(row)
		UV.append(urow)
	return grid_mesh(P, UV, true, false, mat)


## Kapsul (tabung dengan ujung bulat) dari a ke b
static func capsule(a: Vector3, b: Vector3, ra: float, rb: float, segs: int, mat: Material, cap_rings: int = 4, mid_rings: int = 3) -> ArrayMesh:
	var t := (b - a).normalized()
	var spine: Array = []
	var radii: Array = []
	for k in range(cap_rings + 1):
		var beta := PI * 0.5 * (1.0 - float(k) / float(cap_rings))
		spine.append(a - t * ra * sin(beta))
		var r := maxf(ra * cos(beta), 0.0004)
		radii.append(Vector2(r, r))
	for k in range(1, mid_rings):
		var f := float(k) / float(mid_rings)
		spine.append(a.lerp(b, f))
		var r := lerpf(ra, rb, f)
		radii.append(Vector2(r, r))
	for k in range(cap_rings + 1):
		var beta := PI * 0.5 * float(k) / float(cap_rings)
		spine.append(b + t * rb * sin(beta))
		var r := maxf(rb * cos(beta), 0.0004)
		radii.append(Vector2(r, r))
	return loft(spine, radii, segs, mat)


## Blob ellipsoid dengan tonjolan gaussian. Kutub di -Z (depan) & +Z (belakang) sehingga
## aliran bulu (v) berjalan dari depan ke belakang. bumps: Array [arah, amplitudo, lebar].
static func blob(radii: Vector3, bumps: Array, rows: int, segs: int, mat: Material) -> ArrayMesh:
	var P: Array = []
	var UV: Array = []
	var rm := (radii.x + radii.y + radii.z) / 3.0
	for i in range(rows + 1):
		var phi := PI * float(i) / float(rows)
		var row: Array = []
		var urow: Array = []
		for j in range(segs + 1):
			var th := -PI * 0.5 + TAU * float(j) / float(segs)
			var d := Vector3(sin(phi) * cos(th), sin(phi) * sin(th), -cos(phi))
			row.append(blob_point(d, radii, bumps))
			urow.append(Vector2(float(j) / float(segs) * TAU * rm, phi * rm))
		P.append(row)
		UV.append(urow)
	return grid_mesh(P, UV, true, false, mat)


static func blob_point(d: Vector3, radii: Vector3, bumps: Array) -> Vector3:
	var p := Vector3(d.x * radii.x, d.y * radii.y, d.z * radii.z)
	var add := 0.0
	for b in bumps:
		add += float(b[1]) * _g(d, (b[0] as Vector3).normalized(), float(b[2]))
	return p + d * add


## Tali kalung pipih melingkar (sumbu = Y lokal). u = sepanjang tali (ulangan), v = lebar 0..1.
static func strap_ring(radius: float, half_width: float, half_thick: float, rows: int, segs: int, mat: Material, u_tile_m: float = 0.04) -> ArrayMesh:
	var P: Array = []
	var UV: Array = []
	for i in range(rows + 1):
		var th := TAU * float(i) / float(rows)
		var row: Array = []
		var urow: Array = []
		for j in range(segs + 1):
			var ph := TAU * float(j) / float(segs)
			var c := cos(ph)
			var s := sin(ph)
			var xr := half_thick * signf(c) * pow(absf(c), 0.45)
			var y := half_width * signf(s) * pow(absf(s), 0.35)
			var rr := radius + xr
			row.append(Vector3(cos(th) * rr, y, sin(th) * rr))
			urow.append(Vector2(th * radius / u_tile_m, 0.5 - 0.5 * y / half_width))
		P.append(row)
		UV.append(urow)
	return grid_mesh(P, UV, true, true, mat)
