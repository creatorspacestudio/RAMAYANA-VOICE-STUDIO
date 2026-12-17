RAMAYANA VOICE STUDIO — OFFLINE SOURCE

FEATURES
- Splash screen and actor name saved locally
- Character selection generated from the approved dialogue catalogue
- Character-only scene list and dialogue studio
- Hinglish / English dialogue switch
- Reference audio playback when a referenceAudio file path is supplied
- Record up to 3 takes per dialogue
- Listen back, delete takes, select final take
- Button click + haptic feedback
- ZIP export and Android share sheet
- ZIP hierarchy: Actor/Character/Scene/Dialogue/Take_1.m4a
- EXPORT_MANIFEST.json inside ZIP

IMPORTANT SCRIPT CONTENT
The previous Story Bible PDF was not accessible in the current Library or current chat attachments during this build.
To avoid fabricating the 16-character cast, 72 scenes, dialogue lines, or reference performances, catalogue.json is intentionally empty.
Populate assets/data/catalogue.json with this format:

{
  "project": "RAMAYANA: THE LEGACY",
  "languages": ["Hinglish", "English"],
  "characters": ["Character Name"],
  "dialogues": [
    {
      "id": "D001",
      "sceneId": "SC001",
      "sceneTitle": "Approved scene title",
      "character": "Character Name",
      "hinglish": "Approved Hinglish dialogue",
      "english": "Approved English dialogue",
      "referenceAudio": "/absolute/local/path/to/reference.m4a"
    }
  ]
}

For production, copy approved reference audio files into app storage and update the app's catalogue loader to resolve packaged asset paths (or store copied file paths). Do not use fictional dialogue as final script.

BUILD
1. Extract ZIP.
2. Install Flutter stable.
3. Run: flutter pub get
4. Run: flutter create --platforms=android --org com.creatorspacestudio .
5. Ensure AndroidManifest.xml retains RECORD_AUDIO permission.
6. Run: flutter build apk --release

This is a Flutter source project ZIP, not a prebuilt APK. Build and device testing are still required.
