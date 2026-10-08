// Copies the built Admin Web panel into firebase/hosting/admin, which is
// what Firebase Hosting serves. Hosting cannot publish a folder outside
// this one, and the build lives in "Admin App/Web/build/web".
//
// Runs by itself before every hosting deploy (see firebase.json). Build the
// panel first: `flutter build web --release` in "Admin App/Web".

import {cpSync, existsSync, rmSync} from "node:fs";
import {dirname, resolve} from "node:path";
import {fileURLToPath} from "node:url";

const here = dirname(fileURLToPath(import.meta.url));
const build = resolve(here, "../../Admin App/Web/build/web");
const staged = resolve(here, "../hosting/admin");

if (!existsSync(resolve(build, "index.html"))) {
  console.error(
    'No Admin Web build found. Run "flutter build web --release" in ' +
      '"Admin App/Web" first.',
  );
  process.exit(1);
}
rmSync(staged, {recursive: true, force: true});
cpSync(build, staged, {recursive: true});
console.log(`Staged the Admin Web build at ${staged}`);
