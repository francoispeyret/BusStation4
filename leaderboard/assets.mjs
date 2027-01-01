import {copyFileSync, mkdirSync} from 'node:fs';

// Réutiliser les ressources du dépôt sans les dupliquer dans Git.
const dir = new URL('./public/assets/', import.meta.url);
mkdirSync(dir, {recursive: true});
for (const path of [
  'assets/busstation4-title.png', 'assets/bus-mark.svg',
  'assets/rubik.woff2', 'assets/archivo-black.woff2',
  'credits/Rubik-OFL.txt', 'credits/ArchivoBlack-OFL.txt',
]) {
  copyFileSync(new URL('../' + path, import.meta.url), new URL(path.split('/')[1], dir));
}
