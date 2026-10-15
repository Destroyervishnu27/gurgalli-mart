# Gurgalli Mart

Quick-commerce grocery delivery platform — Flutter + Firebase monorepo.

## Start here

1. Read `docs/Gurgalli_Mart_Project_Document.docx` — full product & technical spec
   (features, data model, screen wireframes, flow diagrams).
2. Read `docs/Gurgalli_Mart_Development_Plan.docx` — the phased build plan for
   working through this repo in VS Code with Claude Code.
3. Read `CLAUDE.md` — this is loaded automatically by Claude Code every
   session; it has the project rules and current phase checklist.
4. Open this folder in VS Code and start with **Phase 0** in the Development
   Plan.

## Structure

```
gurgalli-mart/
├── docs/              Requirements doc + Development Plan
├── firebase/          Firestore/Storage security rules + Cloud Functions
├── shared/
│   └── gurgalli_shared/    Shared Dart package: models, Firebase services, theme
├── Admin App/
│   ├── Mobile app/    Flutter app — Android + iOS (Admin)
│   └── Web/           Flutter web build of the Admin panel
├── Delivery Boy App/  Flutter app — Android + iOS
├── Customer App/      Flutter app — Android + iOS (retail customers only)
└── Wholesaler App/    Flutter app — Android + iOS (wholesale/bulk buyers only)
```

Each app folder is currently an empty placeholder (just a `.gitkeep`) —
Phase 0 of the Development Plan has you run `flutter create` inside each one.

## Stack

- **Apps**: Flutter 3.x (Dart), Android + iOS
- **Backend**: Firebase (Authentication, Firestore, Cloud Functions, Storage,
  Cloud Messaging, Hosting)
- **Source control**: GitHub, Conventional Commits,
  `feature/* → develop → release/* → main`
- **Editor**: VS Code + Claude Code
