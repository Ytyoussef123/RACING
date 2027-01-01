# Method: join the work and make the APK

Feature file: `../features/testing-and-ci.md`. Signing: `../android-export.md`.

**An APK is built only when the user asks for it** ("Generate the APK", "go"). On 2026-12-25 a build was started
without a request and could not be stopped. If the user then says "Wait", stop.

**Any push that touches `street-football/` starts a build**, even for documents. Until the user asks,
every pushed commit has `[skip ci]` in its message (the last commit of the push is the one that counts).

## Steps

### 1. While the work is done

1. One branch per thread, made from the latest **joined** branch, not from an old one.
2. Say to the other threads which files you change. Commit with `[skip ci]`.
3. A new test needs its own step in `../../../.github/workflows/street-football-apk.yml`.

### 2. Join

4. List all the branches and ask: which finished work is **not** in the joined branch?
5. Merge them one by one into the joined branch. `JOURNAL.md`, `testing-and-ci.md` and the workflow
   conflict most often: keep **both** sides.
6. Import, then run **all** the suites of the workflow once (65 today, and the two scene runs), then `balance_lab` (24 matches). Each part
   can be fine alone and wrong together: the goals went from 3.2 to about 2.2 like this.

   Before that, compare the joined branch with each branch (all of it found nothing on 2026-12-28, and once a real fault):
   - the joints, picture by picture: `kick_film -- dump=` on the same cases, several strides (`press=`), his three men and the
     detailed one (`man=man_0_real`): 0.00 mm. Give both the same list of cases: what is left of the case before moves a foot by 0.3 mm.
   - which movement plays, and the ball: `which_kick_lab` on both, `diff`.
   - whole matches, on one core and on several: `speed_lab` with `dump=` and `tools/speed/same.py`, `warm=1 falls=0.7` (2026-12-29: each
     new movement was right in its own staged moments; a fall in the middle of a pass was not).
   - moves that never met: ask each new one just before, during and after the others, every 4 to 10 pictures, and look at how much a
     joint changes its speed in one picture beside the branch (more than about 17 m/s is seen as a jump). On 2026-12-28 this found a
     body that jumped 1 m (a tackle 0.4 s after the shot at a jog) and a foot that jumped (a side pass while getting up).
   - `motions.glb` changed on two branches: take one and add what the other has with `tools/players/join_moves.py` (number for
     number, the user's files are not needed).

### 3. Build, after the user's yes

7. The number: `export_presets.cfg` (`version/code` + 1, `version/name`), `project.godot`
   (`config/version`), `README.md` (Status), `JOURNAL.md`. After 0.9.24 (code 33) comes 0.9.25 (code 34).
8. Commit **without** `[skip ci]` and push. It takes about 11 to 18 minutes with 26 suites, 22 with 35, longer with 43, 26 with 55, 33 with 63 (the job may last 60). The step of the screenshots stops after 6 minutes and never blocks the build: with 0.9.23 only the 15 menus came out, look at the match here.
9. Read the run: every suite "0 failure", no script error. Look at the screenshots:
   `python3 ../.github/scripts/decode_screenshots.py <log> <folder>`.
10. Send to the user: the link of the artifact, what is new, **what to try first**, and what was not
    tested on a phone.

### Run the suites as GitHub does, before the build (2027-01-01)

"ubuntu-latest" is now Ubuntu 26.04: its mathematics library (glibc 2.43) gives other last digits than the one of 24.04, so a long simulated match goes
another way there. 0.9.24 passed 63 of 63 here and failed on GitHub in `replay_test` (another match, a goal stopped, a keeper who crouches). To see the
same matches here, without changing the machine:

- Take `libc6` of Ubuntu 26.04 from `archive.ubuntu.com` (`dists/resolute-updates/main/binary-amd64/Packages.gz` gives the file and its SHA-256), unpack it in
  a folder of its own (`dpkg-deb -x`), never install it.
- A small `godot` script first in the PATH: `exec <folder>/usr/lib/x86_64-linux-gnu/ld-linux-x86-64.so.2 --library-path <that folder>:/lib/x86_64-linux-gnu /usr/local/bin/godot "$@"`.
- Run all the suites with both. A suite that plays a whole match must hold for more than one match: look for what must be true, not for what this match did.

### When GitHub's machines do not start (2026-12-30)

The run stays "queued" with no step for more than a few minutes: look for an incident, do not push again, do not cancel. The same
APK can be made here in a minute, once all the suites have passed on that commit:

- Godot 4.7.2 and its export templates from `godotengine/godot-builds` (compare with `SHA512-SUMS.txt`); only `android_release.apk`
  and `version.txt` are needed in `~/.local/share/godot/export_templates/4.7.2.stable/`.
- `apt-get install apksigner zipalign aapt`; a folder that looks like the Android SDK: `build-tools/34.0.0/apksigner` (a link) and
  `platform-tools/adb` (an empty script is enough). Its path and the one of Java go in `~/.config/godot/editor_settings-4.7.tres`, as in the workflow.
- The three `GODOT_ANDROID_KEYSTORE_RELEASE_*` of the workflow, then `--export-release "Android"`.
- **Sent through the Claude app the file arrives as `.bin`** (the user, 2026-12-30: "But thèse wons is only à. Bin?"): say in the same message to rename it to `street-football-X.Y.Z.apk` before opening it, or give the GitHub link once the run is done (that one stays an `.apk`: the server names it `street-football-X.Y.Z.apk` itself; `https://github.com/Ytyoussef123/RACING/actions/runs/<run>/artifacts/<artifact>`, signed in to GitHub, 14 days). A GitHub release would give a link without signing in, but everybody could take the game: only on his own word. Not a zip (his phone cut it at 0.9.21).
- Check: `apksigner verify --print-certs` gives the same certificate as the last APK (f0452b23...), `aapt dump badging` the new number,
  `unzip -tq` no error, and the size goes in the message.

## Problems we had, and what fixed them

| What was seen | Cause | Fix |
|---|---|---|
| "Why you have started building?" | A push without `[skip ci]` | Only after a clear yes |
| The APK can't be downloaded in the Claude app | File too big for the app | The GitHub link, opened in Chrome, signed in to GitHub; it gives the APK itself (no zip since 0.9.22), install over the old one. The link lives 14 days |
| "Un probleme est survenu lors de l'analyse du package" (0.9.21) | The phone's file app cut the APK while it took it out of the zip: 172 MB instead of 173 | No zip any more (`archive: false`); say the exact size in the message |
| Finished work missing in the APK | It stayed on its own branch | Step 4 |
| Two movements joined by hand: git merged both without a conflict and one still changed (2026-12-27) | Lines from both branches one after the other: the second one put back to 0 what the first had set (`knee_ahead`, `stand_comes`), or a rule made for one now touched both | After the join, `dump=` the joints of the same films (`kick_film`, `cross_film`) on each branch and on the joined one, and compare: they must be the same to the millimeter |
| A kick lost when two moves meet for the first time (2026-12-27) | Each branch was tested alone | Film the moves one after the other: `tests/moves_film.tscn` |
| Green here, red on GitHub (0.9.15) | A fresh copy has nothing imported yet | Try from a fresh copy when an autoload changed |
| Movements "failed loading" after a merge | Old import | Delete `.godot/imported/mouvements*`, import again |
| `clothes_test`, `shoulders_test`, `back_joints_test` fail after a merge that changed the bodies | The import was stopped before its end | Run `--import` again until it has nothing left to do, then the suites |
| Unwanted files in the commit | Godot writes `.uid`, `.import` and extracted pictures | Read `git status` before the commit |
| Import crashed (signal 11, `propagate_notification`), then many suites failed for missing files | Import after a merge in a folder already imported | Import and test in a fresh worktree (that worked) |
| A suite with no DONE line locally | `night_test` needs `--fixed-fps 60 --quit-after 6000` | Use the exact flags of the workflow |

## Check before sending

- [ ] The user asked for this build.
- [ ] Version and code are new, and the same everywhere.
- [ ] All suites 0 failure **on GitHub**, screenshots looked at.
- [ ] The link opens the right artifact.
- [ ] The message says what is not tested on a phone.
