#!/bin/bash
# The user's full model of a player, from his own files to the game: every point, triangle and pixel is kept
# (the points only move where the sleeves were cut free and under the maker's sign on the shoes).
#   bash tools/players/real_player/make.sh <with_skeleton.fbx> <original.glb> <work folder>
# Made for man_0 (Kandere): the heights of the cut, the signs and the stains are his. About 3 minutes.
# Needs: pip install numpy scipy pillow matplotlib bpy (Python 3.13). Then open the project once (import).
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
BODIES="$HERE/../../../assets/art/players/bodies"
FBX="$(realpath "$1")"; GLB="$(realpath "$2")"
mkdir -p "$3"; cd "$3"
python3 "$HERE/a_read_files.py" "$FBX" "$GLB"
for step in b_arms_down c_normals d_creases e_find_cut f_cut_sleeves g_from_todays_body h_wall_cloth i_even_edge j_pictures k_weights; do
	echo "== $step"
	python3 "$HERE/$step.py"
done
python3 "$HERE/l_pack.py" 4096 2048 8
python3 "$HERE/m_write.py" "${OUT:-$BODIES}/man_0_real.glb"
cp photo.png "${OUT:-$BODIES}/man_0_real_photo.png"
cp relief.png "${OUT:-$BODIES}/man_0_real_relief.png"
