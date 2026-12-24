/* The "Séries" part of the page: several movements in a row by several players. Its list, its steps
   (a step tapped plays its link in a loop) and what the camera follows. index.html does the 3D and calls
   Series.load / draw. Data: series.json (tests/series_lab.tscn, pack_series.py). */
const Series = (() => {
  const GROUPS = [
    ["Séries d'animation", [
      ["series_cross", "Passe, course et centre", "Le 7 passe au 8. Le 8 contrôle, court le long du côté et centre. Le 10 arrive et contrôle le centre.", ["A", "B", "C"], 0, 1],
      ["series_turn", "Demi-tour, profondeur et tir", "Le 8 reçoit dos au but, contrôle et fait demi-tour. Il lance le 10 dans l'espace, qui prend le ballon et tire.", ["A", "B", "C", "K"], 0, 1],
      ["series_roulette", "Roulette et passe longue", "Le 10 court vers le défenseur, le passe avec une roulette, puis donne une passe longue au 8, qui contrôle.", ["A", "B", "D"], 0, 1]]]];
  const CAMS = [["side", "Côté", 0, .2, 7.5], ["front", "Face", 1.45, .16, 7.5], ["back", "Arrière", -1.35, .24, 7.5], ["top", "Match", 0, .76, 14], ["head", "Tête", .5, .06, 1.6]];
  const WORDS = {pass: "passe", control: "contrôle", run: "court", cross: "centre", turn: "se retourne", through: "lance en profondeur", shot: "tire", roulette: "fait une roulette", long: "passe longue", goal: "marque"};
  const KICKS = ["pass", "cross", "through", "shot", "long"];
  /* Seconds shown around a step: the end of the movement before, and the start of the next. */
  const BEFORE = .7, AFTER = .8;
  const box = document.getElementById("steps"), hint = document.getElementById("linkHint");
  let play = null, chosen = -1, now = -1;

  /* Who has the ball, or gets it: the one the head camera shows. */
  function active(c, t) {
    let k = c.events[0][2];
    for (const e of c.events) if (e[0] <= t + (e[1] == "control" ? .5 : 0)) k = e[2];
    return k;
  }

  /* Taps on a step play that link again and again; a second tap gives the whole series back. */
  function load(c, lab, onLink) {
    play = c; chosen = now = -1;
    box.replaceChildren(...c.events.map(([t, kind, who], i) => {
      const b = document.createElement("button");
      b.textContent = "Le " + lab.looks[c.cast[who].who].number + " " + WORDS[kind];
      b.onclick = () => { chosen = chosen == i ? -1 : i; mark(); onLink(chosen < 0 ? null : [Math.max(0, t - BEFORE), t + AFTER]) };
      return b;
    }));
    box.hidden = hint.hidden = false; mark();
  }
  function mark() {
    [...box.children].forEach((b, i) => { b.setAttribute("aria-pressed", i == chosen); b.classList.toggle("now", i == now) });
    hint.textContent = chosen < 0 ? "Touche une étape pour revoir sa liaison en boucle." : "Cette liaison tourne en boucle. Touche encore l'étape pour revoir toute la série.";
  }
  /* The same link again in the other version (Avant / Nouveau). */
  const picked = () => play ? chosen : -1, pick = i => { if (play && i >= 0) box.children[i].click() };
  function release() { chosen = -1; mark() }
  function clear() { if (play) { play = null; box.hidden = hint.hidden = true } }
  function draw(t) {
    if (!play) return;
    let i = -1; play.events.forEach((e, k) => { if (e[0] <= t + .02) i = k });
    if (i == now) return;
    now = i; mark();
    const b = box.children[Math.max(0, i)];
    box.scrollTo({left: b.offsetLeft - box.offsetLeft - 60, behavior: "smooth"});
  }

  /* The camera: on the one who has the ball, on the ball while it goes from one to the other. The third
     number raises it for a ball in the air, the fourth steps back for a long way between two players. */
  function focus(c, fps, bones) {
    const width = 10 + bones * 4, n = c.live.length / 7, raw = [];
    for (let f = 0; f < n; f++) {
      const t = f / fps, last = c.events.filter(e => e[0] <= t).pop(), o = c.cast[active(c, t)].live;
      const x = c.live[f * 7] / 1000, y = c.live[f * 7 + 1] / 1000, z = c.live[f * 7 + 2] / 1000, own = last && KICKS.includes(last[1]) ? .25 : .65;
      const kick = last && KICKS.includes(last[1]) && last[1] != "shot" ? c.cast[last[2]].live : null, next = kick && c.events.find(e => e[0] > t);
      const to = next && c.cast[next[2]].live, far = to ? Math.hypot(kick[f * width] - to[f * width], kick[f * width + 2] - to[f * width + 2]) / 1000 : 0;
      raw.push([x + (o[f * width] / 1000 - x) * own, z + (o[f * width + 2] / 1000 - z) * own, Math.max(0, y - .8) * .5, Math.max(0, far - 5) * .085]);
    }
    return raw.map((_, f) => {
      const at = [0, 0, 0, 0]; let w = 0;
      for (let k = -fps; k <= fps; k++) { const s = raw[Math.min(n - 1, Math.max(0, f + k))], g = Math.exp(-k * k / (fps * fps * .16)); s.forEach((v, j) => at[j] += v * g); w += g }
      return at.map(v => v / w);
    });
  }
  return {GROUPS, CAMS, load, clear, release, picked, pick, draw, focus, active};
})();
