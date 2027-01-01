# Camera

Last change: 2026-12-30, a camera of its own for the goal replay (`ReplayCamera`, branch `claude/goal-replay`, in 0.9.24 on the user's word of 1 Jan 2027, [goal-replay.md](goal-replay.md)). Before that: 2026-12-28, the goal celebration seen from near (branch `claude/goal-celebration`). Before that: 2026-12-28, nearer while they warm up (branch `claude/warm-up`). Before that: 2026-12-28, a calmer camera: the ball may move a little before it follows (branch `claude/calmer-play`). Before that: 2026-12-24, 0.9.7: the three views are the same TV view from the side, only the size changes (branch `claude/project-thread-32454l`). Before that: 2026-12-23, 0.9.1: the camera follows on every picture (branch `claude/project-thread-pg22pv`, commit: see git log). Before that: 2026-12-22, close and normal views closer and lower (branch `claude/project-thread-pg22pv`, commit: see git log). Before that: 2026-11-14, three views Close / Normal / Wide, lower default, Camera row in Settings (branch `feature/broadcast-camera`, commits `a66b096`, `6a68f74`)

## What it does now
- The match camera sits above the near long side and follows the ball calmly (look-ahead along the ball's velocity, limited at the court ends): it stays still while the ball is within `free_room_share` x its distance of the middle (2 m in the normal view), then goes with it, starting and stopping softly, in about `follow_seconds` 0.45 s (`MatchCamera.glide`, since 2026-12-28). The scorer who is celebrated stays in the middle. It shakes briefly on goals and post hits.
- **After a goal (2026-12-28):** `CelebrationCamera` (`scripts/gameplay/celebration_camera.gd`) takes the view down from the side to about 3.6 m from the scorer, at the height of his chest, in front of him, in one move of 1.7 s; it turns with him, opens a little when teammates join, and goes back up for the kick-off. Its place is chosen once, before the group forms: no wall or fence in the way, the keepers out of the picture, the light rather on their faces. The other side and the keeper who conceded walk clear of it (`GoalCelebration`). Numbers: `camera.json` `party`.
- **Goal replay (2026-12-30):** `ReplayCamera` is another camera, current while a goal is shown again: low, near the goal, on the near side unless men hide everything there. `MatchCamera` stands still meanwhile. See [goal-replay.md](goal-replay.md).
- Before the first kick-off (`opening`, see `match-flow.md`) it is at `opening_distance` 0.62 of its distance and goes back to its place in `opening_seconds` 1.3; the same when the person cuts the warm-up short, while he plays already.
- Since 0.9.1 it is followed in `Match._process`, on every picture, and the drawn ball and players glide between game steps (see `player-movement.md`).
- Three views (`data/config/camera.json` -> `presets`):
  - All three: side view from the near touchline, narrow lens (32 degrees), so players look upright and their movements are seen from the side.
  - Close: 28 degrees down, 20 m away, 11.5 m of court from top to bottom at the ball.
  - Normal (default): 29 degrees, 27 m, 15.5 m of court.
  - Wide: 30 degrees, 33 m, 19 m of court: almost the whole pitch.
- The view is chosen in Settings (Camera row, English and French) and saved in `user://settings.cfg` (`display/camera`).
- Shake strength and duration come from `animation.json` (look only).

## Where it lives
- Code: `scripts/gameplay/match_camera.gd` (MatchCamera): `apply_preset()`, `preset()` (unknown name gives the default), `snap_to()`, `follow()`, `shake()`. `scripts/core/settings.gd` (Settings autoload): `camera_view`, `set_camera_view()`, save and load. The Camera row is in `scripts/ui/settings_screen.gd` (constant `CAMERA_VIEWS`, chips named `Camera_close`, `Camera_normal`, `Camera_wide`).
- Numbers: `data/config/camera.json` -> `presets`, `default_preset` "normal", `follow_seconds` 0.45, `free_room_share` 0.075, `look_ahead_seconds` 0.3, `x_limit_margin` 6.0. `data/config/animation.json` -> `goal_shake_*`, `hit_shake_*`.
- Tests: `tests/screenshot_tour.gd` renders the match with each view (`match_camera_close`, `match_camera_normal`, `match_camera_wide`); `tests/ui_flow_test.gd` presses the camera chips (`Camera_close`, `Camera_normal`) and checks `Settings.camera_view` ("settings: close camera").

## History (newest first)
- 2026-12-30: `ReplayCamera`. `MatchCamera` and `CelebrationCamera` unchanged. Branch `claude/goal-replay`.
- 2026-12-28: `opening`. Why: the warm-up could not be seen from 27 m. Apart from `close_up` (the goal celebration), so that one can change without the other. Branch `claude/warm-up`.
- 2026-12-28: `glide` with a little free room replaces the exponential follow (`follow_speed` 4). Why: the user sent a match video of another mobile game as the model for the feel ("notre jeu il est rapide... trop rapide", "smooth et logique", "comment les joueurs ils tournent, comment ils réagissent"); every picture of it was measured (see `testing-and-ci.md`, feel tools). The camera changed its way 27 times a minute (13 in the video), now 16; its hardest changes of speed (90 %) 34 -> 18 m/s2. The ball stays within 5 m of the middle 90 % of the time, 7 m at most (17 m of court on each side). Views, angles and distances unchanged.
- 2026-12-24: 0.9.7: Normal shows a third more court and is lower, Wide is no longer seen from above (it was 55 degrees). Court files: `apron` 40 m, so the ground fills the picture at the lower angle. Why: user's phone feedback, Normal too zoomed, Wide too different and not practical. Phone test pending. Branch `claude/project-thread-32454l`.
- 2026-12-23: 0.9.1: camera followed in `Match._process` (every picture); views and numbers unchanged. Why: user's phone feedback, movement not smooth. No APK yet, phone test pending. Branch `claude/project-thread-pg22pv`, commit: see git log.
- 2026-12-22: 0.9.0: close and normal closer and lower, following more across the court; wide unchanged. Why: the players looked small in the user's 0.8.0 screenshot. Phone test pending. Branch `claude/project-thread-pg22pv`, commit: see git log.
- 2026-11-14: three views Close / Normal / Wide, default lowered to Normal, `MatchCamera.apply_preset()`, Camera row in Settings, screenshot tour and menu test updated. Why: in the reference video (eFootball, the game the user showed) the camera is lower and closer, so the bodies and running are seen from the side; our steep Phase 2 view (55 degrees, 19 m) hid the new bodies. Balance unchanged (look only): 5.00 goals, 28.3 shots, 11.0 saves. Branch `feature/broadcast-camera`, commits `a66b096` (code), `6a68f74` (docs).
- 2026-11-14: camera shake on goals and post hits. Branch `feature/polish`, commit `cff05f4`.
- 2026-11-14: first camera: fixed angle 55 degrees, following the ball. Branch `main` (`feature/core-match`), commit `19add2a`.

## Do not undo
- The camera of a celebration never changes side in the middle of it: the group is formed for the side it is seen from (`seen_from`).
- No view from above: `wide` was the steep Phase 2 view (55 degrees) until 0.9.7, and the user found it not practical to play.
- The default is Normal (29 degrees, 27 m). Views differ by size only, never by angle: the user wants a usual football game view in every setting (2026-12-24). The default can be changed in `camera.json` -> `default_preset`.
- The near-side fence is not drawn (it would hide the play); the physics walls are still there.
- The camera is look only: it must not change balance.
- Drawing glides between game steps: do not place the camera or the ball directly in the physics step (0.9.1).

## How to check after a change
- CI green; screenshots `match_camera_close`, `match_camera_normal`, `match_camera_wide` and the settings screen (the Camera row must fit), decoded with `.github/scripts/decode_screenshots.py`.
- `tests/ui_flow_test.tscn` passes (camera chips).
- `MATCH BALANCE` unchanged (camera is look only).
- Phone test: pick each view in Settings and play.
