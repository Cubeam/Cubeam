// Disk xaritasi uchun uydirma disk.
import { size, tr } from './words.js';

let ids = 0;
const file = (name, size) => ({ id: ++ids, name, size, children: [] });
const dir = (name, children) => ({ id: ++ids, name, children: children.sort((a, b) => b.size - a.size), size: children.reduce((n, c) => n + c.size, 0) });
/** Koʻp papkada boʻlganidek, borgan sari maydalashadigan fayllar. */
const many = (name, size, count) => {
  const parts = Array.from({ length: count }, (_, i) => 0.72 ** i), sum = parts.reduce((a, b) => a + b);
  return dir(name, parts.map((p, i) => file(`${name.toLowerCase().replaceAll(' ', '-')}-${i + 1}`, p / sum * size)));
};
export const sample = () => {
  const top = [
    dir('Movies', [many(tr('Sayohat 2025'), 41, 8), many(tr('Töy'), 27, 5), many(tr('Darslar'), 22, 9)]),
    dir('Projects', [dir(tr('dokon'), [many('worktrees', 24, 10), many('media', 3.4, 7), many('node_modules', 2.1, 16)]), many(tr('taqvim'), 18, 9), many(tr('oyin'), 11, 8), many(tr('sayt'), 6, 9)]),
    dir('Library', [many('Application Support', 22, 14), many('Caches', 15, 12), many('Developer', 13, 7), many('Mail', 5, 5)]),
    dir('Pictures', [many(tr('Oila'), 26, 9), many(tr('Skanerlar'), 9, 7), many(tr('Ekran rasmlari'), 5, 10)]),
    many('Downloads', 33, 16), many('Documents', 13, 13), many('Music', 6, 8), many('Applications', 38, 20),
    { id: ++ids, name: tr('macOS va boşqalar'), size: 62, children: [] },
  ].sort((a, b) => b.size - a.size), free = 92;
  return { id: 0, name: tr('Disk'), free, children: top, size: free + top.reduce((n, c) => n + c.size, 0) };
};

export const gigabytes = n => n >= 1 ? [n >= 100 ? Math.round(n) : (Math.round(n * 10) / 10), 'GB'] : [Math.max(1, Math.round(n * 1000)), 'MB'];
export const said = n => size(...gigabytes(n));
export const share = (part, whole) => part / whole < 0.01 ? '<1%' : `${Math.round(part / whole * 100)}%`;
export const canOpen = node => node.children.length > 0;
