## Живые движения зверя поверх клипов (волк, паук, кролик): голова следит за целью и качается в
## такт шагу, бока дышат (после бега — чаще и глубже), хвост живёт сам, тело отдёргивается от удара,
## пасть/клыки раскрываются при угрозе. Повороты задаются в осях модели зверя (X — влево, Y — вверх,
## Z — вперёд) и накладываются на позу клипа каждый кадр.
class_name BeastPose
extends SkeletonModifier3D

## Кости по моделям: шея и голова (поворот головы делится между ними), грудь/брюшко (дыхание),
## основание хвоста, челюсть/клыки
const RIGS := {
	"wolf": {"neck": "Bone_021", "head": "Bone_020", "chest": "Bone_002", "tail": "Bone_018", "jaw": ["Bone_043"], "spine": "Bone_003"},
	"spider": {"neck": "Bone_012", "head": "Bone_011", "chest": "Bone_004", "tail": "", "jaw": ["Bone_044", "Bone_046"], "spine": "Bone_005"},
	"rabbit": {"neck": "mixamorig_Neck", "head": "mixamorig_Head", "chest": "mixamorig_Spine2", "tail": "", "jaw": [], "spine": "mixamorig_Spine1"},
}

var look := Vector2.ZERO        # голова: (поворот влево-вправо, кивок вниз-вверх), радианы
var flinch := Vector3.ZERO      # отдёргивание: ось·угол в осях модели
var breath := 0.0               # глубина вдоха 0…1 (меняется по кругу)
var jaw := 0.0                  # пасть/клыки 0…1
var tail := Vector2.ZERO        # хвост: (вверх-вниз, вбок), радианы
var model_root: Node3D          # модель зверя — по ней оси

var _b := {}

func setup(kind: String, root: Node3D) -> bool:
	model_root = root
	var sk := get_skeleton()
	if sk == null or not RIGS.has(kind):
		return false
	var r: Dictionary = RIGS[kind]
	for k in ["neck", "head", "chest", "tail", "spine"]:
		_b[k] = sk.find_bone(r[k]) if r[k] != "" else -1
	_b["jaw"] = []
	for j in r["jaw"]:
		var i := sk.find_bone(j)
		if i >= 0:
			_b["jaw"].append(i)
	return _b["head"] >= 0

## Повернуть кость на rot (в осях модели) поверх текущей позы
func _turn(sk: Skeleton3D, bone: int, rot: Basis) -> void:
	if bone < 0 or rot.is_equal_approx(Basis()):
		return
	var to_sk: Basis = (model_root.global_transform.affine_inverse() * sk.global_transform).basis.orthonormalized()
	var r_sk: Basis = to_sk.inverse() * rot * to_sk
	var par := sk.get_bone_parent(bone)
	var pg: Basis = sk.get_bone_global_pose(par).basis.orthonormalized() if par >= 0 else Basis()
	var local: Basis = sk.get_bone_pose_rotation(bone)
	var g: Basis = pg * local
	var ng: Basis = r_sk * g
	sk.set_bone_pose_rotation(bone, (pg.inverse() * ng).orthonormalized().get_rotation_quaternion())

func _process_modification_with_delta(_delta: float) -> void:
	var sk := get_skeleton()
	if sk == null or model_root == null or _b.is_empty():
		return
	# Отдёргивание: грудь и шея уходят от удара
	if flinch.length() > 0.001:
		_turn(sk, _b["spine"], Basis(flinch.normalized(), flinch.length() * 0.4))
		_turn(sk, _b["chest"], Basis(flinch.normalized(), flinch.length() * 0.6))
	# Дыхание: грудь/брюшко чуть поднимается на вдохе
	_turn(sk, _b["chest"], Basis(Vector3(1, 0, 0), -0.05 * breath))
	# Голова: поворот к цели делится между шеей и головой
	var yaw := Basis(Vector3.UP, look.x)
	var pitch := Basis(Vector3(1, 0, 0), look.y)
	if _b["neck"] >= 0:
		_turn(sk, _b["neck"], Basis(Vector3.UP, look.x * 0.45) * Basis(Vector3(1, 0, 0), look.y * 0.45))
		_turn(sk, _b["head"], Basis(Vector3.UP, look.x * 0.55) * Basis(Vector3(1, 0, 0), look.y * 0.55))
	else:
		_turn(sk, _b["head"], yaw * pitch)
	# Хвост
	if _b["tail"] >= 0:
		_turn(sk, _b["tail"], Basis(Vector3.UP, tail.y) * Basis(Vector3(1, 0, 0), tail.x))
	# Пасть / клыки
	if jaw > 0.01:
		var n: int = (_b["jaw"] as Array).size()
		for i in n:
			var side := 0.0 if n == 1 else (1.0 if i == 0 else -1.0)
			_turn(sk, _b["jaw"][i], Basis(Vector3(1, 0, 0), 0.6 * jaw) if side == 0.0 else Basis(Vector3.UP, 0.4 * jaw * side))
