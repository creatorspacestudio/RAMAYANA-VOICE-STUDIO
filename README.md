# RAMAYANA: THE LEGACY — Voice Studio

Offline Flutter Android application for actor dialogue recording.

## Branding\n- Custom gold bow-and-microphone emblem included as the app launcher icon and in-app brand mark.\n- Supporting promotional poster included in assets/branding.\n\n## Included catalogue
- 16 principal character banks
- 320 dialogue records extracted from the supplied Master Game Design, Story, Character & Production Bible
- 72-scene index
- Hinglish source and the supplied English working translation for every extracted dialogue
- Character selection and actor profile are stored locally

## Important source limitation
The Bible explicitly labels the English lines as first-pass working translations requiring editorial review. The app preserves those supplied translations and labels them as drafts; it does not silently treat them as approved recording scripts. The dialogue bank in the source is character-based and does not map every line to an individual scene, so the app does not invent scene assignments.

The PDF contains dialogue text, not reference recordings. To use reference playback, tap **ADD REFERENCE AUDIO** on a dialogue and select an approved audio file. It is copied into the app's private documents directory. You can also place a file named exactly like the dialogue ID (for example `DB-RAMA-001.mp3`) in:
`RAMAYANA_VOICE_STUDIO/reference_audio/`
Supported: `.m4a`, `.mp3`, `.wav`, `.aac`.

## Recording rules
- Three take slots per dialogue: `take_01.m4a`, `take_02.m4a`, `take_03.m4a`.
- Re-recording a slot replaces only that slot.
- Audio stays in app-private storage until the actor exports.
- Recording path:
  `RAMAYANA_VOICE_STUDIO/<Actor>/<Character>/Character_Dialogue_Bank/<DialogueID>/`
- Export creates `<Actor>.<Character>.zip` and shares it through Android's share sheet.
- ZIP includes recordings that exist; it does not create fake/empty takes.

## Build APK with GitHub Actions
1. Create or open repository `creatorspacestudio/RAMAYANA-VOICE-STUDIO`.
2. Extract this ZIP and push its contents to the repository root (the `pubspec.yaml` must be at repository root).
3. GitHub → Actions → `Build RAMAYANA Voice Studio APK` → Run workflow.
4. When the workflow finishes, open its run → Artifacts → download `RAMAYANA-VOICE-STUDIO-APK`.
5. Extract the artifact ZIP to get `app-release.apk`.

The workflow configures Android compileSdk 36 (required by current Android plugins), generates the launcher icon, and runs `flutter analyze` before building. No Firebase, backend, login or internet connection is required by the app.

## Local build
With Flutter installed:
```bash
flutter pub get
flutter create --platforms=android --org com.creatorspacestudio --project-name ramayana_voice_studio .
flutter build apk --release
```

## Termux push
From the extracted project root:
```bash
git init
git add .
git commit -m "Add RAMAYANA Voice Studio offline app"
git branch -M main
git remote add origin https://github.com/creatorspacestudio/RAMAYANA-VOICE-STUDIO.git
git push -u origin main
```
If the repository already has a remote and branch, use `git add .`, `git commit -m "Update offline voice studio"`, then `git push`.


## Build size note
The source ZIP is intentionally small because it contains source code and catalogue text, not a prebuilt APK or copied Android SDK. GitHub Actions compiles the APK and uploads the real installable binary. Do not pad the source archive with dummy data to target a size. The final APK size depends on Flutter, Android ABI and packaged assets.
