import {defineConfig} from "vitest/config";

export default defineConfig({
  test: {
    include: ["test/**/*.test.ts"],
    // The emulator suites share one Firestore, so files run one at a time.
    fileParallelism: false,
    // A trigger's first run after the emulators have sat idle can take
    // most of a minute on a slow machine.
    testTimeout: 120_000,
    hookTimeout: 60_000,
  },
});
