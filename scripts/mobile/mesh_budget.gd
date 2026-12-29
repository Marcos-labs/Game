class_name MobileMeshBudget
extends RefCounted
## Phone-sized vegetation and rocks: simplifies the shared meshes once at load.
## Added by the unofficial mobile port (Marcos-labs, December 2026). GPL-3.0.

const TRIANGLES := {
	"pine": 1200, "normal": 1000, "birch": 800, "dead": 900, "dead_char": 900, "dead_pale": 900,
	"log": 600, "stump": 700, "boulder": 500, "rock_set": 400, "low_shrub": 360, "bush": 320,
	"branch": 250, "quiver": 700, "fern": 160, "grass": 120, "pebble": 100, "moss": 100,
}
## Share of instances kept and draw distance for small ground clutter.
const KEEP := {"grass": 0.5, "fern": 0.6, "pebble": 0.5, "branch": 0.6, "moss": 0.6, "low_shrub": 0.8}
const NEAR := {"grass": 34.0, "fern": 40.0, "pebble": 30.0, "branch": 36.0, "moss": 30.0,
	"low_shrub": 55.0, "bush": 70.0, "log": 90.0, "stump": 90.0, "boulder": 120.0, "rock_set": 120.0}


static func simplify(src: Mesh, budget: int) -> Mesh:
	if src == null:
		return src
	var total := 0
	for s in src.get_surface_count():
		var a := src.surface_get_arrays(s)
		var idx: Variant = a[Mesh.ARRAY_INDEX]
		total += (idx.size() if idx != null else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
	if total <= budget:
		return src
	var share := float(budget) / float(total)
	var out := ArrayMesh.new()
	for s in src.get_surface_count():
		var st := SurfaceTool.new()
		st.create_from(src, s)
		st.index()
		var arrays := st.commit_to_arrays()
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var want := maxi(24, int(indices.size() / 3 * share))
		indices = _reduce(arrays, indices, want)
		_compact(arrays, indices)
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		out.surface_set_material(out.get_surface_count() - 1, src.surface_get_material(s))
	return out


static func _reduce(arrays: Array, indices: PackedInt32Array, want: int) -> PackedInt32Array:
	if indices.size() / 3 <= want:
		return indices
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
	im.generate_lods(60.0, 60.0, [])
	for l in im.get_surface_lod_count(0):
		var lod := im.get_surface_lod_indices(0, l)
		if lod.size() < indices.size():
			indices = lod
		if indices.size() / 3 <= want:
			break
	var tris := indices.size() / 3
	if tris <= want * 3 / 2:
		return indices
	# leaf cards cannot be collapsed: keep an even spread of them (two triangles each)
	var kept := PackedInt32Array()
	var step := float(tris) / float(want)
	var at := 0.0
	while int(at) * 2 + 1 < tris:
		var t := int(at) * 2
		kept.append_array(indices.slice(t * 3, t * 3 + 6))
		at += maxf(1.0, step)
	return kept


## Drops the vertices the reduced index list no longer uses.
static func _compact(arrays: Array, indices: PackedInt32Array) -> void:
	var remap := {}
	var order := PackedInt32Array()
	var fresh := PackedInt32Array()
	fresh.resize(indices.size())
	for i in indices.size():
		var v := indices[i]
		if not remap.has(v):
			remap[v] = order.size()
			order.append(v)
		fresh[i] = remap[v]
	var count: int = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	for c in Mesh.ARRAY_MAX:
		if c == Mesh.ARRAY_INDEX or arrays[c] == null or arrays[c].size() == 0:
			continue
		var old: Variant = arrays[c]
		var per: int = old.size() / count
		var new: Variant = old.duplicate()
		new.resize(order.size() * per)
		for i in order.size():
			for k in per:
				new[i * per + k] = old[order[i] * per + k]
		arrays[c] = new
	arrays[Mesh.ARRAY_INDEX] = fresh
