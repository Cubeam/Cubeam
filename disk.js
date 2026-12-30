// Disk orbitasi uchun uydirma disk. Son va nomlar img/orbit dagi rasmlarniki: rasm oʻzgarsa, bu ham oʻzgaradi. Kublar va boʻsh joy birga oʻrtadagi sonni beradi.
import { size, tr } from './words.js';

/** Ichi ochiladiganining `key` i bor: img/orbit dagi rasmining nomi. */
const item = (name, size, key, children = []) => ({ name, size, key, children }), more = (count, size) => item(tr('Yana %@ ta', count), size);
export const sample = () => item(tr('Disk'), 617.1, 'disk', [
  item('Library', 148, 'library', [item('Xcode', 53.3), item('Docker', 31.4), item('Android', 24.5), item('Google Chrome', 11), item('Telegram', 10.3), item(tr('Mail'), 6), more(3, 11.6)]),
  item('Projects', 84.1), item('Movies', 77.4),
  item(tr('macOS va boşqalar'), 60.7, 'macos', [item('macOS', 31), item(tr('Vaqtinça fayllar'), 12.3), item(tr('iOS simulyatori'), 8.4), item(tr('Himoyalangan qism'), 5), item(tr('Xotiraga siğmagani'), 4)]),
  item('Pictures', 49), item('Applications', 48), item('Downloads', 29), more(5, 42.8), { ...item(tr('Böş joy'), 78), isFree: true },
]);

export const said = n => size(n >= 100 ? Math.round(n) : Math.round(n * 10) / 10);
export const share = (part, whole) => part / whole < 0.01 ? '<1%' : `${Math.round(part / whole * 100)}%`;
export const canOpen = node => node.children.length > 0;
