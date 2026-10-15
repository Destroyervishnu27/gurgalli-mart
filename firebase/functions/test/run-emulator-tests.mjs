// Starts the Auth, Firestore, Functions, and Storage emulators, runs the
// emulator test suites against them, and shuts them down again.
//
// The "demo-" project id guarantees nothing here can touch a real project.

import {spawnSync} from "node:child_process";

const result = spawnSync(
  'firebase emulators:exec --project demo-gurgalli-mart ' +
    '--only auth,firestore,functions,storage "npm run test:emulator:run"',
  {
    stdio: "inherit",
    shell: true,
    env: {
      ...process.env,
      // Loading the functions can take longer than the 10 s default on a
      // cold start, which makes the Functions emulator give up.
      FUNCTIONS_DISCOVERY_TIMEOUT:
        process.env.FUNCTIONS_DISCOVERY_TIMEOUT ?? "120",
    },
  },
);

process.exit(result.status ?? 1);
