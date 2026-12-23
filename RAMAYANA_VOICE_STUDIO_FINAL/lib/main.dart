
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

const ink = Color(0xFF090B11);
const panel = Color(0xFF131722);
const panel2 = Color(0xFF1A2130);
const gold = Color(0xFFD7B16D);
const muted = Color(0xFF9AA4B5);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const RamayanaVoiceStudio());
}

class RamayanaVoiceStudio extends StatelessWidget {
  const RamayanaVoiceStudio({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'RAMAYANA Voice Studio',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: ink,
        colorScheme: const ColorScheme.dark(
          primary: gold, secondary: gold, surface: panel,
        ),
        fontFamily: 'Roboto',
        useMaterial3: true,
        appBarTheme: const AppBarTheme(backgroundColor: ink, elevation: 0),
        snackBarTheme: const SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
          backgroundColor: panel2,
        ),
      ),
      home: const StudioHome(),
    );
  }
}

class StudioHome extends StatefulWidget {
  const StudioHome({super.key});
  @override
  State<StudioHome> createState() => _StudioHomeState();
}

class _StudioHomeState extends State<StudioHome> {
  Map<String, dynamic> catalogue = {};
  List<dynamic> characters = [];
  List<dynamic> dialogues = [];
  List<dynamic> scenes = [];
  String actor = '';
  String selectedCharacter = '';
  String query = '';
  bool loading = true;
  bool english = false;
  final actorController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final raw = await rootBundle.loadString('assets/data/catalogue.json');
    catalogue = jsonDecode(raw) as Map<String, dynamic>;
    characters = catalogue['characters'] as List<dynamic>;
    dialogues = catalogue['dialogues'] as List<dynamic>;
    scenes = catalogue['scenes'] as List<dynamic>;
    final prefs = await SharedPreferences.getInstance();
    actor = prefs.getString('actor_name') ?? '';
    selectedCharacter = prefs.getString('selected_character') ?? '';
    actorController.text = actor;
    if (selectedCharacter.isEmpty && characters.isNotEmpty) {
      selectedCharacter = (characters.first as Map)['name'] as String;
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> _saveIdentity() async {
    actor = actorController.text.trim();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('actor_name', actor);
    await prefs.setString('selected_character', selectedCharacter);
  }

  List<dynamic> get visibleDialogues {
    final needle = query.toLowerCase().trim();
    return dialogues.where((d) {
      final m = d as Map<String, dynamic>;
      if ((m['character'] as String).toLowerCase() != selectedCharacter.toLowerCase()) return false;
      if (needle.isEmpty) return true;
      return (m['id'] as String).toLowerCase().contains(needle) ||
          (m['hinglish'] as String).toLowerCase().contains(needle) ||
          (m['english'] as String).toLowerCase().contains(needle);
    }).toList();
  }

  Future<void> _openActorDialog() async {
    actorController.text = actor;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: panel,
        title: const Text('Actor profile'),
        content: TextField(
          controller: actorController,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'Actor name',
            hintText: 'Enter your recording name',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('CANCEL')),
          FilledButton(
            onPressed: () async {
              await _saveIdentity();
              if (ctx.mounted) Navigator.pop(ctx);
              if (mounted) setState(() {});
            },
            child: const Text('SAVE'),
          ),
        ],
      ),
    );
  }

  Future<void> _export() async {
    if (actor.trim().isEmpty) {
      await _openActorDialog();
      if (actor.trim().isEmpty) return;
    }
    final dir = await getApplicationDocumentsDirectory();
    final recordRoot = Directory('${dir.path}/RAMAYANA_VOICE_STUDIO');
    if (!await recordRoot.exists()) {
      _toast('No recordings found yet.');
      return;
    }
    final selectedRoot = Directory('${recordRoot.path}/${_safeName(actor)}/${_safeName(selectedCharacter)}');
    if (!await selectedRoot.exists()) {
      _toast('No recordings found for $selectedCharacter yet.');
      return;
    }
    final archive = Archive();
    final files = selectedRoot.listSync(recursive: true).whereType<File>().toList();
    if (files.isEmpty) {
      _toast('No recordings found for $selectedCharacter yet.');
      return;
    }
    for (final file in files) {
      final relative = file.path.substring(selectedRoot.path.length + 1).replaceAll('\\', '/');
      final bytes = await file.readAsBytes();
      archive.addFile(ArchiveFile('$actor/$selectedCharacter/$relative', bytes.length, bytes));
    }
    final manifest = {
      'project': 'RAMAYANA: THE LEGACY',
      'actor': actor,
      'character': selectedCharacter,
      'exportedAt': DateTime.now().toIso8601String(),
      'dialogueCount': dialogues.length,
      'takePolicy': 'Three take slots per dialogue; missing takes are not fabricated.',
      'source': 'RAMAYANA_THE_LEGACY_MASTER_BIBLE_NEW.pdf',
    };
    final manifestBytes = utf8.encode(const JsonEncoder.withIndent('  ').convert(manifest));
    archive.addFile(ArchiveFile('$actor/recording_manifest.json', manifestBytes.length, manifestBytes));
    final zipped = ZipEncoder().encode(archive);
    if (zipped == null) {
      _toast('ZIP creation failed.');
      return;
    }
    final safeActor = _safeName(actor);
    final safeCharacter = _safeName(selectedCharacter);
    final out = File('${dir.path}/$safeActor.$safeCharacter.zip');
    await out.writeAsBytes(zipped, flush: true);
    await Share.shareXFiles(
      [XFile(out.path)],
      text: 'RAMAYANA: THE LEGACY voice recordings — $actor / $selectedCharacter',
      subject: '$safeActor.$safeCharacter',
    );
  }

  String _safeName(String value) => value.trim().replaceAll(RegExp(r'[^A-Za-z0-9_-]+'), '_');

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  void dispose() {
    actorController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator(color: gold)));
    }
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 20,
        title: Row(children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(9),
            child: Image.asset('assets/branding/ramayana_voice_logo.png', width: 38, height: 38, fit: BoxFit.cover),
          ),
          const SizedBox(width: 10),
          const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('RAMAYANA', style: TextStyle(letterSpacing: 2.5, fontWeight: FontWeight.w800, fontSize: 16)),
            Text('VOICE STUDIO  /  OFFLINE', style: TextStyle(color: muted, fontSize: 9, letterSpacing: 2)),
          ]),
        ]),
        actions: [
          IconButton(tooltip: 'Actor profile', onPressed: _openActorDialog, icon: const Icon(Icons.person_outline)),
          IconButton(tooltip: 'Export recordings', onPressed: _export, icon: const Icon(Icons.archive_outlined)),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 14),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft, end: Alignment.bottomRight,
                  colors: [Color(0xFF202A3B), Color(0xFF111722)],
                ),
                border: Border.all(color: gold.withValues(alpha: .35)),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('RECORDING SESSION', style: TextStyle(color: gold, letterSpacing: 2, fontSize: 10, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Text(actor.isEmpty ? 'Set your actor profile' : actor,
                  style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text('${dialogues.length} dialogue lines  •  ${characters.length} characters  •  ${scenes.length} scenes',
                  style: const TextStyle(color: muted, fontSize: 12)),
                const SizedBox(height: 14),
                Row(children: [
                  Expanded(child: OutlinedButton.icon(
                    onPressed: _openActorDialog,
                    icon: const Icon(Icons.badge_outlined, size: 16),
                    label: Text(actor.isEmpty ? 'SET ACTOR' : 'EDIT ACTOR'),
                  )),
                  const SizedBox(width: 10),
                  Expanded(child: FilledButton.icon(
                    onPressed: _export,
                    icon: const Icon(Icons.ios_share, size: 16),
                    label: const Text('EXPORT ZIP'),
                  )),
                ]),
              ]),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Row(children: [
              const Text('CHARACTER', style: TextStyle(color: muted, fontSize: 10, letterSpacing: 2, fontWeight: FontWeight.w700)),
              const Spacer(),
              Text('${visibleDialogues.length} LINES', style: const TextStyle(color: gold, fontSize: 10, letterSpacing: 1.5)),
            ]),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 54,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              scrollDirection: Axis.horizontal,
              itemCount: characters.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (ctx, i) {
                final name = (characters[i] as Map)['name'] as String;
                final active = name == selectedCharacter;
                return ChoiceChip(
                  label: Text(name.toUpperCase(), style: TextStyle(fontSize: 10, letterSpacing: .7,
                    color: active ? ink : Colors.white70, fontWeight: FontWeight.w700)),
                  selected: active,
                  onSelected: (_) async {
                    setState(() => selectedCharacter = name);
                    await _saveIdentity();
                  },
                  selectedColor: gold,
                  backgroundColor: panel,
                  side: BorderSide(color: active ? gold : Colors.white12),
                  showCheckmark: false,
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
            child: TextField(
              onChanged: (v) => setState(() => query = v),
              decoration: InputDecoration(
                hintText: 'Search dialogue or ID…',
                prefixIcon: const Icon(Icons.search, size: 19),
                filled: true, fillColor: panel,
                contentPadding: EdgeInsets.zero,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide.none),
              ),
            ),
          ),
          Expanded(
            child: visibleDialogues.isEmpty
              ? const Center(child: Text('No dialogue lines found.', style: TextStyle(color: muted)))
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(18, 2, 18, 22),
                  itemCount: visibleDialogues.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 9),
                  itemBuilder: (ctx, i) {
                    final d = visibleDialogues[i] as Map<String, dynamic>;
                    return DialogueCard(
                      dialogue: d,
                      onTap: () => Navigator.push(context, MaterialPageRoute(
                        builder: (_) => RecordingPage(dialogue: d, actor: actor),
                      )),
                    );
                  },
                ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
            decoration: const BoxDecoration(border: Border(top: BorderSide(color: Colors.white10))),
            child: const Row(children: [
              Icon(Icons.offline_bolt_outlined, color: gold, size: 15),
              SizedBox(width: 7),
              Expanded(child: Text('All recording and catalogue data stays on this device.',
                style: TextStyle(color: muted, fontSize: 10))),
              Text('CSS', style: TextStyle(color: gold, fontWeight: FontWeight.w800, letterSpacing: 2)),
            ]),
          ),
        ]),
      ),
    );
  }
}

class DialogueCard extends StatelessWidget {
  final Map<String, dynamic> dialogue;
  final VoidCallback onTap;
  const DialogueCard({super.key, required this.dialogue, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(15),
      child: Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: panel, borderRadius: BorderRadius.circular(15),
          border: Border.all(color: Colors.white.withValues(alpha: .06)),
        ),
        child: Row(children: [
          Container(
            width: 42, height: 42,
            decoration: BoxDecoration(color: gold.withValues(alpha: .12), borderRadius: BorderRadius.circular(12)),
            child: const Icon(Icons.graphic_eq, color: gold, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(dialogue['id'] as String, style: const TextStyle(color: gold, fontSize: 10, letterSpacing: 1.2, fontWeight: FontWeight.w700)),
            const SizedBox(height: 5),
            Text(dialogue['hinglish'] as String, maxLines: 2, overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13, height: 1.35, color: Colors.white)),
          ])),
          const Icon(Icons.chevron_right, color: muted),
        ]),
      ),
    );
  }
}

class RecordingPage extends StatefulWidget {
  final Map<String, dynamic> dialogue;
  final String actor;
  const RecordingPage({super.key, required this.dialogue, required this.actor});
  @override
  State<RecordingPage> createState() => _RecordingPageState();
}

class _RecordingPageState extends State<RecordingPage> {
  final AudioRecorder recorder = AudioRecorder();
  final AudioPlayer player = AudioPlayer();
  bool recording = false;
  bool english = false;
  int seconds = 0;
  Timer? ticker;
  String? referencePath;
  String? activeTake;
  final Map<int, String?> takePaths = {1: null, 2: null, 3: null};

  String get id => widget.dialogue['id'] as String;
  String get character => widget.dialogue['character'] as String;
  String get line => english
      ? widget.dialogue['english'] as String
      : widget.dialogue['hinglish'] as String;

  @override
  void initState() {
    super.initState();
    _loadFiles();
  }

  Future<void> _loadFiles() async {
    final docs = await getApplicationDocumentsDirectory();
    final base = Directory('${docs.path}/RAMAYANA_VOICE_STUDIO/${_safe(widget.actor)}/${_safe(character)}/Character_Dialogue_Bank/$id');
    final refDir = Directory('${docs.path}/RAMAYANA_VOICE_STUDIO/reference_audio');
    for (var n = 1; n <= 3; n++) {
      final f = File('${base.path}/take_0$n.m4a');
      if (await f.exists()) takePaths[n] = f.path;
    }
    for (final ext in ['m4a', 'mp3', 'wav', 'aac']) {
      final f = File('${refDir.path}/$id.$ext');
      if (await f.exists()) { referencePath = f.path; break; }
    }
    if (mounted) setState(() {});
  }

  String _safe(String s) => s.trim().replaceAll(RegExp(r'[^A-Za-z0-9_-]+'), '_');

  Future<void> _importReference() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.audio,
      allowMultiple: false,
      withData: true,
    );
    if (result == null || result.files.isEmpty) return;
    final picked = result.files.single;
    final ext = (picked.extension ?? '').toLowerCase();
    if (!['m4a', 'mp3', 'wav', 'aac'].contains(ext)) {
      _toast('Use an M4A, MP3, WAV or AAC audio file.');
      return;
    }
    final docs = await getApplicationDocumentsDirectory();
    final folder = Directory('${docs.path}/RAMAYANA_VOICE_STUDIO/reference_audio');
    await folder.create(recursive: true);
    final target = File('${folder.path}/$id.$ext');
    if (picked.path != null) {
      await File(picked.path!).copy(target.path);
    } else if (picked.bytes != null) {
      await target.writeAsBytes(picked.bytes!, flush: true);
    } else {
      _toast('Could not read the selected audio file.');
      return;
    }
    setState(() => referencePath = target.path);
    _toast('Reference audio added for $id.');
  }

  Future<void> _playReference() async {
    if (referencePath == null) {
      await _importReference();
      return;
    }
    await player.stop();
    await player.play(DeviceFileSource(referencePath!));
  }

  Future<void> _playTake(int n) async {
    final path = takePaths[n];
    if (path == null) return;
    await player.stop();
    await player.play(DeviceFileSource(path));
  }

  Future<void> _start(int n) async {
    if (widget.actor.trim().isEmpty) {
      _toast('Set the actor name on the home screen first.');
      return;
    }
    final allowed = await recorder.hasPermission();
    if (!allowed) {
      _toast('Microphone permission is required to record.');
      return;
    }
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory('${docs.path}/RAMAYANA_VOICE_STUDIO/${_safe(widget.actor)}/${_safe(character)}/Character_Dialogue_Bank/$id');
    await dir.create(recursive: true);
    final path = '${dir.path}/take_0$n.m4a';
    await player.stop();
    await recorder.start(
      const RecordConfig(
        encoder: AudioEncoder.aacLc,
        bitRate: 128000,
        sampleRate: 44100,
        numChannels: 1,
      ),
      path: path,
    );
    activeTake = path;
    seconds = 0;
    ticker?.cancel();
    ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => seconds++);
    });
    setState(() { recording = true; });
    HapticFeedback.mediumImpact();
  }

  Future<void> _stop() async {
    final path = await recorder.stop();
    ticker?.cancel();
    if (activeTake != null && path != null) {
      final n = int.parse(activeTake!.split('take_0').last.split('.').first);
      takePaths[n] = path;
    }
    setState(() { recording = false; activeTake = null; });
    HapticFeedback.lightImpact();
    _toast('Take saved on this device.');
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  void dispose() {
    ticker?.cancel();
    recorder.dispose();
    player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: const BackButton(),
        title: Text(id, style: const TextStyle(letterSpacing: 1.4, fontSize: 13, fontWeight: FontWeight.w700)),
        actions: const [Padding(padding: EdgeInsets.only(right: 18), child: Center(child: Text('3 TAKES', style: TextStyle(color: gold, fontSize: 10, letterSpacing: 1.5))))],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          children: [
            Text(character.toUpperCase(), style: const TextStyle(color: gold, fontSize: 11, letterSpacing: 2, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            const Text('Dialogue recording', style: TextStyle(fontSize: 27, fontWeight: FontWeight.w700)),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(19),
              decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(18), border: Border.all(color: Colors.white10)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  const Text('SCRIPT', style: TextStyle(color: muted, fontSize: 10, letterSpacing: 2, fontWeight: FontWeight.w700)),
                  const Spacer(),
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: false, label: Text('HINGLISH')),
                      ButtonSegment(value: true, label: Text('ENGLISH')),
                    ],
                    selected: {english},
                    onSelectionChanged: (s) => setState(() => english = s.first),
                    showSelectedIcon: false,
                    style: const ButtonStyle(textStyle: WidgetStatePropertyAll(TextStyle(fontSize: 9))),
                  ),
                ]),
                const SizedBox(height: 18),
                Text(line, style: const TextStyle(fontSize: 19, height: 1.55, fontWeight: FontWeight.w500)),
                if (english) ...[
                  const SizedBox(height: 13),
                  const Text('FIRST-PASS WORKING TRANSLATION · EDITOR REVIEW REQUIRED',
                    style: TextStyle(color: gold, fontSize: 9, letterSpacing: 1.1, height: 1.4)),
                ],
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: _playReference,
                  icon: Icon(referencePath == null ? Icons.add_circle_outline : Icons.play_arrow),
                  label: Text(referencePath == null ? 'ADD REFERENCE AUDIO' : 'PLAY REFERENCE AUDIO'),
                ),
              ]),
            ),
            const SizedBox(height: 22),
            Row(children: [
              const Text('RECORDING TAKES', style: TextStyle(color: muted, fontSize: 10, letterSpacing: 2, fontWeight: FontWeight.w700)),
              const Spacer(),
              if (recording) Text('00:${seconds.toString().padLeft(2, '0')}', style: const TextStyle(color: gold, fontFeatures: [FontFeature.tabularFigures()])),
            ]),
            const SizedBox(height: 10),
            ...[1, 2, 3].map((n) => Container(
              margin: const EdgeInsets.only(bottom: 9),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(14), border: Border.all(color: Colors.white10)),
              child: Row(children: [
                Container(width: 34, height: 34, alignment: Alignment.center,
                  decoration: BoxDecoration(color: gold.withValues(alpha: .12), borderRadius: BorderRadius.circular(10)),
                  child: Text('$n', style: const TextStyle(color: gold, fontWeight: FontWeight.w800))),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('TAKE 0$n', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                  Text(takePaths[n] == null ? 'Not recorded' : 'Saved on device',
                    style: const TextStyle(color: muted, fontSize: 10)),
                ])),
                if (takePaths[n] != null)
                  IconButton(onPressed: () => _playTake(n), icon: const Icon(Icons.play_circle_outline, color: gold)),
                if (recording && activeTake?.endsWith('take_0$n.m4a') == true)
                  IconButton.filled(onPressed: _stop, icon: const Icon(Icons.stop, size: 18))
                else
                  IconButton(
                    tooltip: takePaths[n] == null ? 'Record take' : 'Re-record this take',
                    onPressed: recording ? null : () => _start(n),
                    icon: Icon(takePaths[n] == null ? Icons.mic_none : Icons.refresh, color: gold),
                  ),
              ]),
            )),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: gold.withValues(alpha: .08), borderRadius: BorderRadius.circular(13)),
              child: const Text(
                'Each dialogue has exactly three take slots. Re-recording a slot replaces only that take. Files remain private in app storage until you export a ZIP.',
                style: TextStyle(color: Colors.white70, fontSize: 11, height: 1.5),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
