// Setzt die Zonenbilder zu einer Karte zusammen.
// Je Pixel gewinnt die Zone, in deren Gebiet er am tiefsten liegt (gemeinsame Nahtlinie fuer beide Seiten),
// mit weichem Uebergang. Der Pinsel verschiebt diese Bewertung je Zone.
"use strict";

const K = new URLSearchParams(location.search).get("k") || "kalimdor";   // Kontinent: kalimdor, azeroth, scherbenwelt, nordend
document.title = "Weltkarte: " + K;

const ZW = 1002, ZH = 668, PS = 4;               // Zonenbild; Pinselebene ist 4x groeber
const PW = Math.ceil(ZW / PS), PH = Math.ceil(ZH / PS);
const PAINT_YD = 600;                            // staerkste Pinselwirkung in Yard Gebietstiefe

const $ = id => document.getElementById(id);
const view = $("view"), vctx = view.getContext("2d");
const map = document.createElement("canvas");
let meta, zones = [], bg, mctx;
let cam = { x: 0, y: 0, s: 0.2 };
let tool = "move", selected = 0, outline = true, drag = null, mouse = null;
let undoStack = [];

const img = src => new Promise((ok, no) => { const i = new Image(); i.onload = () => ok(i); i.onerror = () => no(new Error(src)); i.src = src; });
function pixels(image, w, h) {
  const c = document.createElement("canvas"); c.width = w; c.height = h;
  const x = c.getContext("2d", { willReadFrequently: true });
  x.drawImage(image, 0, 0, w, h);
  return x.getImageData(0, 0, w, h).data;
}
const status = t => { $("status").textContent = t; };
const params = () => ({ soft: +$("soft").value, reach: +$("reach").value });

async function load() {
  meta = await (await fetch(`/data/${K}/meta.json`)).json();
  const cont = await img(`/data/${K}/kontinent.jpg`);
  map.width = meta.width; map.height = meta.height;
  mctx = map.getContext("2d");
  // Kontinentbild einmal in Kartengroesse als Untergrund
  const b = document.createElement("canvas"); b.width = meta.width; b.height = meta.height;
  const bx = b.getContext("2d", { willReadFrequently: true });
  const c = meta.continent;
  bx.drawImage(cont, c.x, c.y, c.w, c.h);
  bg = bx.getImageData(0, 0, meta.width, meta.height).data;

  for (const z of meta.zones) {
    const [art, sd] = await Promise.all([img(`/data/${K}/${z.name}.jpg`), img(`/data/${K}/${z.name}_sd.png`)]);
    const raw = pixels(sd, ZW, ZH), d = new Uint8Array(ZW * ZH);
    for (let i = 0; i < d.length; i++) d[i] = raw[i * 4];
    zones.push({ ...z, art: pixels(art, ZW, ZH), sd: d, paint: new Float32Array(PW * PH) });
  }
  zones.forEach((z, i) => $("zone").add(new Option(z.name, i)));

  const saved = await fetch(`/data/${K}/corrections.json`).then(r => r.ok ? r.json() : null).catch(() => null);
  if (saved) {
    $("soft").value = saved.soft; $("reach").value = saved.reach;
    for (const z of zones) {
      for (const [i, v] of saved.paint[z.name] || []) z.paint[i] = v / 100;
    }
  }
  labels();
  compose(0, 0, map.width, map.height);
  findSpots();
  fit();
  status("Bereit.");
}

// Berechnet das Rechteck der Gesamtkarte neu.
function compose(x0, y0, x1, y1) {
  x0 = Math.max(0, Math.floor(x0)); y0 = Math.max(0, Math.floor(y0));
  x1 = Math.min(map.width, Math.ceil(x1)); y1 = Math.min(map.height, Math.ceil(y1));
  const w = x1 - x0, h = y1 - y0;
  if (w <= 0 || h <= 0) return;
  const { soft, reach } = params(), ppu = meta.ppu, n = w * h;
  const best = new Float32Array(n).fill(-1e9);
  const acc = new Float32Array(n * 3), sum = new Float32Array(n);

  // 1. Durchlauf: hoechste Bewertung je Pixel, 2. Durchlauf: weich gewichtet mischen
  for (let pass = 0; pass < 2; pass++) {
    for (const z of zones) {
      const ax = Math.max(x0, Math.ceil(z.x)), bx = Math.min(x1, Math.floor(z.x + z.w));
      const ay = Math.max(y0, Math.ceil(z.y)), by = Math.min(y1, Math.floor(z.y + z.h));
      if (ax >= bx || ay >= by) continue;
      const kx = ZW / z.w, ky = ZH / z.h, yd = z.w / ppu / ZW;
      for (let y = ay; y < by; y++) {
        const v = Math.min(ZH - 1, (y - z.y) * ky), vi = v | 0, vf = v - vi;
        const prow = Math.min(PH - 1, vi / PS | 0) * PW;
        for (let x = ax; x < bx; x++) {
          const u = Math.min(ZW - 1, (x - z.x) * kx), ui = u | 0;
          const p = vi * ZW + ui;
          const score = (z.sd[p] - 128) * yd + z.paint[prow + Math.min(PW - 1, ui / PS | 0)] * PAINT_YD;
          const i = (y - y0) * w + (x - x0);
          if (pass === 0) { if (score > best[i]) best[i] = score; continue; }
          if (score < -reach || score < best[i] - 5 * soft) continue;
          const wt = Math.exp((score - best[i]) / soft);
          const uf = u - ui, r = ui < ZW - 1 ? 4 : 0, d = vi < ZH - 1 ? ZW * 4 : 0, q = p * 4;
          for (let c = 0; c < 3; c++) {
            const top = z.art[q + c] * (1 - uf) + z.art[q + r + c] * uf;
            const bot = z.art[q + d + c] * (1 - uf) + z.art[q + d + r + c] * uf;
            acc[i * 3 + c] += wt * (top * (1 - vf) + bot * vf);
          }
          sum[i] += wt;
        }
      }
    }
  }

  const out = mctx.createImageData(w, h);
  for (let i = 0; i < n; i++) {
    const m = ((y0 + (i / w | 0)) * map.width + x0 + i % w) * 4;
    let a = Math.min(1, Math.max(0, (best[i] + reach) / reach));
    a = a * a * (3 - 2 * a);
    for (let c = 0; c < 3; c++) {
      out.data[i * 4 + c] = sum[i] ? a * acc[i * 3 + c] / sum[i] + (1 - a) * bg[m + c] : bg[m + c];
    }
    out.data[i * 4 + 3] = 255;
  }
  mctx.putImageData(out, x0, y0);
  draw();
}

// Bildwert und Tiefe einer Zone an einem Kartenpunkt
function sample(z, x, y) {
  const u = (x - z.x) * ZW / z.w | 0, v = (y - z.y) * ZH / z.h | 0;
  if (u < 0 || v < 0 || u >= ZW || v >= ZH) return null;
  const p = v * ZW + u;
  const score = (z.sd[p] - 128) * z.w / meta.ppu / ZW
    + z.paint[Math.min(PH - 1, v / PS | 0) * PW + Math.min(PW - 1, u / PS | 0)] * PAINT_YD;
  return { score, p };
}

function findSpots() {
  const CELL = 180, found = [];
  for (let cy = 0; cy < map.height; cy += CELL) {
    for (let cx = 0; cx < map.width; cx += CELL) {
      const pairs = {};
      for (let y = cy; y < cy + CELL; y += 6) {
        for (let x = cx; x < cx + CELL; x += 6) {
          const hit = zones.map(z => ({ z, s: sample(z, x, y) })).filter(e => e.s && e.s.score > -60)
            .sort((a, b) => b.s.score - a.s.score);
          if (hit.length < 2 || hit[0].s.score - hit[1].s.score > 60) continue;
          const [a, b] = hit;
          let diff = 0;
          for (let c = 0; c < 3; c++) diff += Math.abs(a.z.art[a.s.p * 4 + c] - b.z.art[b.s.p * 4 + c]);
          const key = [a.z.name, b.z.name].sort().join(" / ");
          pairs[key] = (pairs[key] || 0) + diff;
        }
      }
      for (const [key, total] of Object.entries(pairs)) found.push({ key, total, x: cx + CELL / 2, y: cy + CELL / 2 });
    }
  }
  found.sort((a, b) => b.total - a.total);
  const picked = [];
  for (const f of found) {
    if (picked.every(p => Math.hypot(p.x - f.x, p.y - f.y) > 320)) picked.push(f);
    if (picked.length === 20) break;
  }
  $("spots").replaceChildren(...picked.map((s, i) => {
    const b = document.createElement("button");
    b.textContent = `${i + 1}. ${s.key}`;
    b.onclick = () => {
      cam.s = 1.2 * devicePixelRatio;
      cam.x = s.x - view.width / cam.s / 2; cam.y = s.y - view.height / cam.s / 2;
      selected = zones.findIndex(z => z.name === s.key.split(" / ")[0]);
      $("zone").value = selected;
      b.classList.add("done");
      draw();
    };
    return b;
  }));
}

function draw() {
  vctx.setTransform(1, 0, 0, 1, 0, 0);
  vctx.clearRect(0, 0, view.width, view.height);
  vctx.setTransform(cam.s, 0, 0, cam.s, -cam.x * cam.s, -cam.y * cam.s);
  vctx.drawImage(map, 0, 0);
  const z = zones[selected];
  if (!z) return;
  if (outline && tool !== "move") {
    vctx.strokeStyle = "#ffffffaa"; vctx.lineWidth = 1.5 / cam.s;
    vctx.strokeRect(z.x, z.y, z.w, z.h);
  }
  if (mouse && tool !== "move") {
    vctx.strokeStyle = "#fff"; vctx.lineWidth = 1.5 / cam.s;
    vctx.beginPath(); vctx.arc(mouse.x, mouse.y, +$("size").value, 0, Math.PI * 2); vctx.stroke();
  }
}

function fit() {
  const r = view.getBoundingClientRect();
  view.width = r.width * devicePixelRatio; view.height = r.height * devicePixelRatio;
  if (!meta) return;
  cam.s = Math.min(view.width / meta.width, view.height / meta.height);
  cam.x = (meta.width - view.width / cam.s) / 2; cam.y = (meta.height - view.height / cam.s) / 2;
  draw();
}

const toMap = e => {
  const r = view.getBoundingClientRect();
  return { x: (e.clientX - r.left) * devicePixelRatio / cam.s + cam.x, y: (e.clientY - r.top) * devicePixelRatio / cam.s + cam.y };
};

function stroke(pt) {
  const z = zones[selected], rad = +$("size").value;
  const kx = z.w / PW, ky = z.h / PH;
  for (let v = 0; v < PH; v++) {
    for (let u = 0; u < PW; u++) {
      const d = Math.hypot(z.x + (u + .5) * kx - pt.x, z.y + (v + .5) * ky - pt.y) / rad;
      if (d >= 1) continue;
      const f = Math.min(1, (1 - d) * 2), i = v * PW + u;
      if (tool === "win") z.paint[i] = Math.max(z.paint[i], f);
      else if (tool === "lose") z.paint[i] = Math.min(z.paint[i], -f);
      else z.paint[i] *= 1 - f;
    }
  }
  compose(pt.x - rad - kx, pt.y - rad - ky, pt.x + rad + kx, pt.y + rad + ky);
}

function undo() {
  const last = undoStack.pop();
  if (!last) return;
  zones[last.zone].paint = last.paint;
  const z = zones[last.zone];
  compose(z.x, z.y, z.x + z.w, z.y + z.h);
}

function pick(pt) {
  let top = -1, score = -Infinity;
  zones.forEach((z, i) => { const s = sample(z, pt.x, pt.y); if (s && s.score > score) { score = s.score; top = i; } });
  if (top >= 0) { selected = top; $("zone").value = top; draw(); }
}

view.addEventListener("pointerdown", e => {
  view.setPointerCapture(e.pointerId);
  const pt = toMap(e);
  if (e.altKey) return pick(pt);
  if (tool === "move" || e.button !== 0) { drag = { pan: true, x: e.clientX, y: e.clientY }; return; }
  undoStack.push({ zone: selected, paint: zones[selected].paint.slice() });
  if (undoStack.length > 30) undoStack.shift();
  drag = { pan: false };
  stroke(pt);
});
view.addEventListener("pointermove", e => {
  mouse = toMap(e);
  if (drag && drag.pan) {
    cam.x -= (e.clientX - drag.x) * devicePixelRatio / cam.s; cam.y -= (e.clientY - drag.y) * devicePixelRatio / cam.s;
    drag.x = e.clientX; drag.y = e.clientY;
  } else if (drag) return stroke(mouse);
  draw();
});
view.addEventListener("pointerup", () => { drag = null; });
view.addEventListener("contextmenu", e => e.preventDefault());
view.addEventListener("wheel", e => {
  e.preventDefault();
  const pt = toMap(e), f = Math.exp(-e.deltaY * 0.0015);
  const s = Math.min(12, Math.max(0.05, cam.s * f));
  cam.x = pt.x - (pt.x - cam.x) * cam.s / s; cam.y = pt.y - (pt.y - cam.y) * cam.s / s;
  cam.s = s;
  draw();
}, { passive: false });

function setTool(t) {
  tool = t;
  document.querySelectorAll("[data-tool]").forEach(b => b.classList.toggle("on", b.dataset.tool === t));
  draw();
}
document.querySelectorAll("[data-tool]").forEach(b => { b.onclick = () => setTool(b.dataset.tool); });
addEventListener("keydown", e => {
  if ((e.metaKey || e.ctrlKey) && e.key === "z") { e.preventDefault(); return undo(); }
  const t = { v: "move", b: "win", e: "lose", r: "reset" }[e.key];
  if (t && !e.metaKey && !e.ctrlKey) setTool(t);
});
$("zone").onchange = e => { selected = +e.target.value; draw(); };
$("undo").onclick = undo;
$("outline").onclick = e => { outline = !outline; e.target.classList.toggle("on", outline); draw(); };

function labels() {
  $("sizeVal").textContent = $("size").value;
  $("softVal").textContent = $("soft").value + " Yard";
  $("reachVal").textContent = $("reach").value + " Yard";
}
$("size").oninput = () => { labels(); draw(); };
for (const id of ["soft", "reach"]) {
  $(id).oninput = labels;
  $(id).onchange = () => compose(0, 0, map.width, map.height);
}

$("save").onclick = async () => {
  const paint = {};
  for (const z of zones) {
    const cells = [];
    z.paint.forEach((v, i) => { if (Math.abs(v) > 0.005) cells.push([i, Math.round(v * 100)]); });
    if (cells.length) paint[z.name] = cells;
  }
  const r = await fetch(`/corrections?k=${K}`, { method: "POST", headers: { "X-Editor": "1" }, body: JSON.stringify({ ...params(), paint }) });
  status(r.ok ? `Gespeichert in build/world/${K}/corrections.json` : "Speichern fehlgeschlagen");
};
$("export").onclick = () => map.toBlob(async blob => {
  const r = await fetch(`/export?k=${K}`, { method: "POST", headers: { "X-Editor": "1" }, body: blob });
  status(r.ok ? `Exportiert nach build/world/${K}/${K}.png` : "Export fehlgeschlagen");
});

addEventListener("resize", fit);
fit();
load().catch(e => status("Fehler: " + e.message));
