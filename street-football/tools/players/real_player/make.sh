#!/bin/bash
# The user's full model of a player, from his own files to the game: every point, triangle and pixel is kept
# (the points only move where the sleeves were cut free and under the maker's sign on the shoes).
#   REAL_MAN=0 bash tools/players/real_player/make.sh <with_skeleton.fbx> <original.glb> <work folder>
# What is only one man's (heights of the cut, signs, stains) is in men.py: 0 Kandere, 1 Benzerrak, 2 Achterbosch.
# Men 1 and 2: the FBX comes from 0_skeleton.py (209,000 triangles, like the file the user has of man_0); n_fbx.py then
# writes the one he gets for Mixamo, sleeves free. About 3 minutes.
# The light body it reads must be the one from before shoulders.py (git); then run shoulders.py on both, its header says how.
# Needs: pip install numpy scipy pillow matplotlib bpy (Python 3.13). Then open the project once (import).
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
BODIES="$HERE/../../../assets/art/players/bodies"
FBX="$(realpath "$1")"; GLB="$(realpath "$2")"
mkdir -p "$3"; cd "$3"
python3 "$HERE/a_read_files.py" "$FBX" "$GLB"
WHO="${REAL_MAN:-0}"; SLIVERS=""; PICTURES=j_pictures; WIDE=4096
if [ "$WHO" != 0 ]; then SLIVERS=a2_slivers; PICTURES=j_stains; WIDE=3072; fi
for step in $SLIVERS b_arms_down c_normals d_creases e_find_cut f_cut_sleeves g_from_todays_body h_wall_cloth i_even_edge $PICTURES k_weights; do
	echo "== $step"
	python3 "$HERE/$step.py"
done
python3 "$HERE/l_pack.py" $WIDE 2048 8
python3 "$HERE/m_write.py" "${OUT:-$BODIES}/man_${WHO}_real.glb"
# The five joints of his back, last: the shares of the light body bring them along, evened with the rest; here they are made again.
python3 -B "$HERE/../back_joints.py" "${OUT:-$BODIES}/man_${WHO}_real.glb" "${OUT:-$BODIES}/man_${WHO}_real.glb"
cp photo.png "${OUT:-$BODIES}/man_${WHO}_real_photo.png"
cp relief.png "${OUT:-$BODIES}/man_${WHO}_real_relief.png"
