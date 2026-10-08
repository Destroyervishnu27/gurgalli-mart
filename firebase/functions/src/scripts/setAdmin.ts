// Grants or removes the `admin` custom claim that the security rules and the
// admin-only functions check.
//
//   npm run set-admin -- <project-id> <uid-phone-or-email> [--remove]
//
// Against a real project this needs credentials: run
// `gcloud auth application-default login` first, or set
// GOOGLE_APPLICATION_CREDENTIALS to a service-account key (never commit it).

import {initializeApp} from "firebase-admin/app";
import {getAuth} from "firebase-admin/auth";

async function main(): Promise<void> {
  const args = process.argv.slice(2);
  const remove = args.includes("--remove");
  const [projectId, target] = args.filter((arg) => arg !== "--remove");
  if (!projectId || !target) {
    throw new Error(
      "Usage: npm run set-admin -- <project-id> <uid-phone-or-email> [--remove]",
    );
  }

  initializeApp({projectId});
  const auth = getAuth();
  const user = target.startsWith("+")
    ? await auth.getUserByPhoneNumber(target)
    : target.includes("@")
      ? await auth.getUserByEmail(target)
      : await auth.getUser(target);

  const claims = {...(user.customClaims ?? {})};
  if (remove) {
    delete claims.admin;
  } else {
    claims.admin = true;
  }
  await auth.setCustomUserClaims(user.uid, claims);

  console.log(
    `${remove ? "Removed admin from" : "Granted admin to"} ${user.uid} ` +
      `(${user.phoneNumber ?? user.email ?? "no phone"}) on ${projectId}. ` +
      "They must sign out and back in for it to take effect.",
  );
}

main().catch((error) => {
  console.error(error instanceof Error ? error.message : error);
  process.exit(1);
});
