// Where his changes and notes are kept: the page's own database (one document each, so that they are there on every device),
// and a copy in this browser in case it cannot be reached. A change is saved a moment after he makes it.
const KEY = "movement-editor-items";

export class Store {
  constructor(changed) {
    this.items = new Map(); this.changed = changed; this.db = null; this.late = new Map(); this.busy = new Set(); this.waiting = new Set(); this.gone = new Set();
    try { for (const it of JSON.parse(localStorage.getItem(KEY) || "[]")) { this.items.set(it.id, it); this.waiting.add(it.id); } } catch { /* no copy here */ }
    this.open();
  }

  async open() {
    const db = await globalThis.claude?.use?.("db").catch(() => null);
    if (!db) return this.changed("alone");
    this.db = db; let first = true;
    db.collection("items").onSnapshot((snap) => {
      if (first && snap.metadata?.fromCache) return;
      const there = new Set();
      for (const d of snap.docs) {
        there.add(d.id);
        // What he is changing now is newer than what comes back.
        if (this.late.has(d.id) || this.busy.has(d.id) || this.gone.has(d.id) || (!first && this.waiting.has(d.id))) continue;
        const mine = this.items.get(d.id), saved = structuredClone(d.data());
        if (first && mine && this.waiting.has(d.id) && (mine.edited || 0) > (saved.edited || 0)) continue;
        this.items.set(d.id, saved); this.waiting.delete(d.id);
      }
      for (const id of [...this.items.keys()]) if (!there.has(id) && !this.waiting.has(id) && !this.late.has(id) && !this.busy.has(id)) this.items.delete(id);
      first = false; this.copy(); for (const id of this.waiting) this.save(id); this.changed("saved");
    }, () => this.changed("alone"));
  }

  copy() { try { localStorage.setItem(KEY, JSON.stringify([...this.items.values()])); } catch { /* full or closed */ } }

  put(item) { item.edited = Date.now(); this.items.set(item.id, item); this.gone.delete(item.id); this.waiting.add(item.id); this.copy(); this.soon(item.id); }
  remove(id) { this.items.delete(id); this.gone.add(id); this.waiting.add(id); this.copy(); this.soon(id); }
  soon(id) { clearTimeout(this.late.get(id)); this.late.set(id, setTimeout(() => { this.late.delete(id); this.save(id); }, 500)); }

  async save(id) {
    if (!this.db || this.busy.has(id)) return;
    this.busy.add(id); this.waiting.delete(id); const item = this.items.get(id), at = item?.edited;
    try {
      if (item) await this.db.doc("items/" + id).set(structuredClone(item)); else await this.db.doc("items/" + id).delete();
      if (!this.waiting.size) this.changed("saved");
    } catch { this.waiting.add(id); this.changed("alone"); } finally { this.busy.delete(id); }
    if (this.items.get(id)?.edited !== at) this.save(id);
  }
}
