"""Follows the body of the one person in a video, image by image, and writes the joints to a json
file that video_moves.py turns into a movement of the players.

Runs on this computer only, the video is sent nowhere: MediaPipe Pose Landmarker (Google, Apache 2.0).
    pip install mediapipe opencv-python-headless
    curl -O https://storage.googleapis.com/mediapipe-models/pose_landmarker/pose_landmarker_heavy/float16/latest/pose_landmarker_heavy.task
    python tools/players/track_video.py pose_landmarker_heavy.task video.mp4 tools/players/video/<name>.json 1.4 6.6
The video: one person, whole body always in the image, fixed camera, seen from the side or a little in
front. The two last numbers are the seconds to keep.

Per image and joint: x, y in the image (pixels), then x, y, z in meters around the hips
(x right, y up, z toward the camera)."""
import json
import os
import sys

import cv2
import mediapipe as mp
from mediapipe.tasks.python import BaseOptions, vision

JOINTS = {"Nose": 0, "LeftEar": 7, "RightEar": 8, "LeftArm": 11, "RightArm": 12, "LeftForeArm": 13, "RightForeArm": 14, "LeftHand": 15,
          "RightHand": 16, "LeftUpLeg": 23, "RightUpLeg": 24, "LeftLeg": 25, "RightLeg": 26, "LeftFoot": 27, "RightFoot": 28,
          "LeftHeel": 29, "RightHeel": 30, "LeftToeBase": 31, "RightToeBase": 32}


def main(model, source, target, first, last):
    video = cv2.VideoCapture(source)
    fps = video.get(cv2.CAP_PROP_FPS)
    options = vision.PoseLandmarkerOptions(base_options=BaseOptions(model_asset_path=model), running_mode=vision.RunningMode.VIDEO)
    images, n, lost = [], 0, 0
    with vision.PoseLandmarker.create_from_options(options) as tracker:
        while True:
            more, image = video.read()
            if not more or n / fps > last:
                break
            seen = mp.Image(image_format=mp.ImageFormat.SRGB, data=cv2.cvtColor(image, cv2.COLOR_BGR2RGB))
            found = tracker.detect_for_video(seen, int(n * 1000 / fps))
            n += 1
            if (n - 1) / fps < first:
                continue
            if not found.pose_landmarks:
                lost += 1
                images.append(images[-1])
                continue
            flat, deep = found.pose_landmarks[0], found.pose_world_landmarks[0]
            images.append([[round(flat[i].x * image.shape[1], 1), round(flat[i].y * image.shape[0], 1),
                            round(deep[i].x, 3), round(-deep[i].y, 3), round(-deep[i].z, 3)] for i in JOINTS.values()])
    os.makedirs(os.path.dirname(target) or ".", exist_ok=True)
    with open(target, "w", encoding="utf-8") as f:
        json.dump({"fps": fps, "first": first, "joints": list(JOINTS), "images": images}, f, separators=(",", ":"))
    print("%d images, %d without a person" % (len(images), lost))


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2], sys.argv[3], float(sys.argv[4]), float(sys.argv[5]))
