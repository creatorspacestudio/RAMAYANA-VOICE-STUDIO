import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:archive/archive.dart';
import 'package:share_plus/share_plus.dart';
import 'package:uuid/uuid.dart';

void main() => runApp(const RamayanaStudio());

const ink = Color(0xFF080B14), panel = Color(0xFF151C2B), gold = Color(0xFFFFC857);
const muted = Color(0xFF9BA8BC), accent = Color(0xFFEF4655);

class RamayanaStudio extends StatelessWidget {
  const RamayanaStudio({super.key});
  @override Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner:false, title:'RAMAYANA VOICE STUDIO',
    theme: ThemeData.dark().copyWith(scaffoldBackgroundColor:ink,
      colorScheme: const ColorScheme.dark(primary:gold,secondary:accent,surface:panel),
      textTheme: ThemeData.dark().textTheme.apply(bodyColor:Colors.white,displayColor:Colors.white),
      appBarTheme: const AppBarTheme(backgroundColor:ink,elevation:0,centerTitle:false)),
    home: const SplashPage());
}

class Dialogue {
  final String id, sceneId, sceneTitle, character, hinglish, english, referenceAudio;
  Dialogue.fromJson(Map<String,dynamic> j): id=j['id']??'', sceneId=j['sceneId']??'',
    sceneTitle=j['sceneTitle']??'', character=j['character']??'',
    hinglish=j['hinglish']??'', english=j['english']??'', referenceAudio=j['referenceAudio']??'';
}
class Scene {
  final String id,title,summary;
  Scene(this.id,this.title,this.summary);
}
class Take {
  final String path; final int number; bool isFinal;
  Take(this.path,this.number,{this.isFinal=false});
  Map<String,dynamic> toJson()=>{'path':path,'number':number,'isFinal':isFinal};
  Take.fromJson(Map<String,dynamic> j):path=j['path'],number=j['number'],isFinal=j['isFinal']??false;
}

class Store {
  static final Store I=Store._(); Store._();
  final record=AudioRecorder(); final player=AudioPlayer(); final uuid=const Uuid();
  late Directory root; String actor=''; String character=''; String language='Hinglish';
  List<Dialogue> dialogues=[]; Map<String,List<Take>> takes={};
  Future<void> init() async {
    final docs=await getApplicationDocumentsDirectory();
    root=Directory('${docs.path}/RamayanaVoiceStudio'); await root.create(recursive:true);
    final prefs=await SharedPreferences.getInstance();
    actor=prefs.getString('actor')??''; character=prefs.getString('character')??'';
    language=prefs.getString('language')??'Hinglish';
    final raw=await rootFile('takes.json');
    if(await raw.exists()){
      final m=jsonDecode(await raw.readAsString()) as Map<String,dynamic>;
      takes=m.map((k,v)=>MapEntry(k,(v as List).map((e)=>Take.fromJson(e)).toList()));
    }
    try {
      final s=await rootBundle.loadString('assets/data/catalogue.json');
      final data=jsonDecode(s);
      dialogues=(data['dialogues'] as List? ?? []).map((e)=>Dialogue.fromJson(e)).toList();
    } catch (_) {}
  }
  Future<File> rootFile(String name) async => File('${root.path}/$name');
  Future<void> save() async {
    final f=await rootFile('takes.json');
    await f.writeAsString(jsonEncode(takes.map((k,v)=>MapEntry(k,v.map((e)=>e.toJson()).toList()))));
    final p=await SharedPreferences.getInstance();
    await p.setString('actor',actor); await p.setString('character',character); await p.setString('language',language);
  }
  List<String> get characters=>dialogues.map((e)=>e.character).where((e)=>e.isNotEmpty).toSet().toList()..sort();
  List<Scene> scenesFor(String c){
    final map=<String,Scene>{};
    for(final d in dialogues.where((e)=>e.character==c)){
      map[d.sceneId]=Scene(d.sceneId,d.sceneTitle,'');
    }
    return map.values.toList();
  }
  List<Dialogue> linesFor(String c,String s)=>dialogues.where((e)=>e.character==c&&e.sceneId==s).toList();
  String key(Dialogue d)=>'${d.character}__${d.sceneId}__${d.id}';
  List<Take> getTakes(Dialogue d)=>takes[key(d)]??[];
  Future<void> addTake(Dialogue d,String path) async {
    final k=key(d); final list=takes.putIfAbsent(k,()=>[]);
    list.add(Take(path,list.length+1)); await save();
  }
  Future<void> removeTake(Dialogue d,Take t) async {
    try{await File(t.path).delete();}catch(_){}
    takes[key(d)]?.remove(t); final l=takes[key(d)]??[];
    for(var i=0;i<l.length;i++){l[i].isFinal=l[i].isFinal&&i<l.length;}
    await save();
  }
  Future<void> setFinal(Dialogue d,Take t) async {
    for(final x in getTakes(d)){x.isFinal=identical(x,t);}
    await save();
  }
}

Future<void> click() async { SystemSound.play(SystemSoundType.click); HapticFeedback.selectionClick(); }
Widget glass({required Widget child, EdgeInsets padding=const EdgeInsets.all(16), double radius=20}) =>
  Container(padding:padding,decoration:BoxDecoration(
    color:panel.withOpacity(.78), borderRadius:BorderRadius.circular(radius),
    border:Border.all(color:Colors.white.withOpacity(.09)),
    boxShadow:[BoxShadow(color:Colors.black.withOpacity(.28),blurRadius:22,offset:const Offset(0,10))]),child:child);
Widget actionButton(String text,VoidCallback onTap,{IconData? icon,bool primary=false})=>ElevatedButton.icon(
  onPressed:() {click();onTap();}, icon:Icon(icon??Icons.arrow_forward_rounded,size:18),
  label:Text(text), style:ElevatedButton.styleFrom(
    backgroundColor:primary?gold:panel,foregroundColor:primary?ink:Colors.white,
    padding:const EdgeInsets.symmetric(horizontal:18,vertical:15),
    shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(14))));

class SplashPage extends StatefulWidget { const SplashPage({super.key}); @override State<SplashPage> createState()=>_SplashPageState(); }
class _SplashPageState extends State<SplashPage> {
 @override void initState(){super.initState(); _go();}
 Future<void> _go() async {await Store.I.init(); await Future.delayed(const Duration(milliseconds:1100)); if(!mounted)return;
 Navigator.pushReplacement(context,MaterialPageRoute(builder:(_)=>Store.I.actor.isEmpty?const ActorPage():Store.I.character.isEmpty?const CharacterPage():const HomePage()));}
 @override Widget build(BuildContext c)=>Scaffold(body:Container(decoration:const BoxDecoration(gradient:LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,colors:[Color(0xFF20283A),ink,Color(0xFF111827)])),child:Center(child:Column(mainAxisSize:MainAxisSize.min,children:[
  Container(width:92,height:92,decoration:BoxDecoration(color:gold.withOpacity(.12),borderRadius:BorderRadius.circular(28),border:Border.all(color:gold.withOpacity(.55))),child:const Icon(Icons.graphic_eq_rounded,color:gold,size:48)),
  const SizedBox(height:24),const Text('RAMAYANA',style:TextStyle(fontSize:28,fontWeight:FontWeight.w800,letterSpacing:5)),
  const Text('VOICE STUDIO',style:TextStyle(color:gold,letterSpacing:4,fontWeight:FontWeight.w600)),
  const SizedBox(height:34),const SizedBox(width:90,child:LinearProgressIndicator(color:gold,backgroundColor:panel))
 ]))));
}

class ActorPage extends StatefulWidget {const ActorPage({super.key}); @override State<ActorPage> createState()=>_ActorPageState();}
class _ActorPageState extends State<ActorPage>{
 final ctrl=TextEditingController(text:Store.I.actor);
 @override Widget build(BuildContext c)=>Scaffold(body:SafeArea(child:Padding(padding:const EdgeInsets.all(24),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
 const Spacer(),const Text('WELCOME, VOICE ARTIST',style:TextStyle(color:gold,letterSpacing:2,fontWeight:FontWeight.bold)),
 const SizedBox(height:12),const Text('Your voice brings the epic to life.',style:TextStyle(fontSize:27,fontWeight:FontWeight.bold)),
 const SizedBox(height:12),const Text('Enter your actor name. Your recordings will be saved locally under this name.',style:TextStyle(color:muted)),
 const SizedBox(height:28),glass(child:TextField(controller:ctrl,decoration:const InputDecoration(border:InputBorder.none,labelText:'Actor name',hintText:'Enter full name'))),
 const Spacer(),SizedBox(width:double.infinity,child:actionButton('CONTINUE',() async {final n=ctrl.text.trim();if(n.isEmpty)return;Store.I.actor=n;await Store.I.save();if(!mounted)return;Navigator.pushReplacement(c,MaterialPageRoute(builder:(_)=>const CharacterPage()));},icon:Icons.arrow_forward,primary:true))
 ]))));
}

class CharacterPage extends StatelessWidget {const CharacterPage({super.key}); @override Widget build(BuildContext c){
 final chars=Store.I.characters;
 return Scaffold(appBar:AppBar(title:const Text('SELECT CHARACTER')),body:Padding(padding:const EdgeInsets.all(20),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
 const Text('Choose your role',style:TextStyle(fontSize:26,fontWeight:FontWeight.bold)),const SizedBox(height:8),
 const Text('Only scenes assigned to this character will appear.',style:TextStyle(color:muted)),const SizedBox(height:22),
 Expanded(child:chars.isEmpty?glass(child:Column(mainAxisSize:MainAxisSize.min,children:[
 const Icon(Icons.menu_book_rounded,color:gold,size:42),const SizedBox(height:12),
 const Text('Script catalogue not installed',style:TextStyle(fontWeight:FontWeight.bold,fontSize:18)),
 const SizedBox(height:8),const Text('The approved Story Bible dialogue catalogue must be added to assets/data/catalogue.json. The app will automatically show its character and scene list.',textAlign:TextAlign.center,style:TextStyle(color:muted)),
 ])):ListView.separated(itemCount:chars.length,separatorBuilder:(_,__)=>const SizedBox(height:10),itemBuilder:(_,i)=>glass(child:ListTile(
 leading:CircleAvatar(backgroundColor:gold.withOpacity(.15),child:const Icon(Icons.person,color:gold)),
 title:Text(chars[i],style:const TextStyle(fontWeight:FontWeight.bold)),subtitle:Text('${Store.I.scenesFor(chars[i]).length} scenes',style:const TextStyle(color:muted)),
 trailing:const Icon(Icons.chevron_right,color:gold),onTap:() async {click();Store.I.character=chars[i];await Store.I.save();if(c.mounted)Navigator.pushReplacement(c,MaterialPageRoute(builder:(_)=>const HomePage()));}
 )))),
 if(chars.isEmpty) Padding(padding:const EdgeInsets.only(top:14),child:actionButton('BACK TO ACTOR',()=>Navigator.pop(c),icon:Icons.arrow_back))
 ])));
}}

class HomePage extends StatelessWidget {const HomePage({super.key}); @override Widget build(BuildContext c){
 final scenes=Store.I.scenesFor(Store.I.character);
 return Scaffold(appBar:AppBar(title:const Text('VOICE STUDIO'),actions:[IconButton(onPressed:()async{click();Store.I.character='';await Store.I.save();if(c.mounted)Navigator.pushReplacement(c,MaterialPageRoute(builder:(_)=>const CharacterPage()));},icon:const Icon(Icons.switch_account))]),
 body:Padding(padding:const EdgeInsets.all(20),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
 glass(child:Row(children:[const CircleAvatar(radius:27,backgroundColor:Color(0x33FFC857),child:Icon(Icons.person,color:gold,size:30)),const SizedBox(width:14),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(Store.I.actor,style:const TextStyle(fontWeight:FontWeight.bold,fontSize:18)),Text('Character • ${Store.I.character}',style:const TextStyle(color:gold))]))])),
 const SizedBox(height:22),const Text('YOUR SCENES',style:TextStyle(color:gold,letterSpacing:2,fontWeight:FontWeight.bold)),const SizedBox(height:8),
 Expanded(child:scenes.isEmpty?Center(child:glass(child:const Text('No scenes are assigned to this character yet. Add the approved dialogue catalogue to load scenes.',textAlign:TextAlign.center,style:TextStyle(color:muted)))):ListView.separated(itemCount:scenes.length,separatorBuilder:(_,__)=>const SizedBox(height:10),itemBuilder:(_,i)=>glass(child:ListTile(
 leading:Container(width:42,height:42,alignment:Alignment.center,decoration:BoxDecoration(color:gold.withOpacity(.12),borderRadius:BorderRadius.circular(12)),child:Text('${i+1}'.padLeft(2,'0'),style:const TextStyle(color:gold,fontWeight:FontWeight.bold))),
 title:Text(scenes[i].title,style:const TextStyle(fontWeight:FontWeight.bold)),subtitle:Text(scenes[i].id,style:const TextStyle(color:muted)),trailing:const Icon(Icons.play_circle_outline,color:gold),
 onTap:(){click();Navigator.push(c,MaterialPageRoute(builder:(_)=>ScenePage(scene:scenes[i])));}
 )))),
 SizedBox(width:double.infinity,child:actionButton('EXPORT MY RECORDINGS',()=>exportAll(c),icon:Icons.archive_outlined))
 ])));
}}

class ScenePage extends StatelessWidget {final Scene scene;const ScenePage({super.key,required this.scene});@override Widget build(BuildContext c){
 final lines=Store.I.linesFor(Store.I.character,scene.id);
 return Scaffold(appBar:AppBar(title:Text(scene.title)),body:Padding(padding:const EdgeInsets.all(20),child:lines.isEmpty?const Center(child:Text('No dialogue entries in this scene.',style:TextStyle(color:muted))):ListView.separated(itemCount:lines.length,separatorBuilder:(_,__)=>const SizedBox(height:10),itemBuilder:(_,i){
 final d=lines[i];final count=Store.I.getTakes(d).length;
 return glass(child:ListTile(title:Text('Dialogue ${d.id}',style:const TextStyle(color:gold,fontWeight:FontWeight.bold)),subtitle:Text('${d.character} • $count / 3 takes',style:const TextStyle(color:muted)),trailing:const Icon(Icons.chevron_right,color:gold),onTap:(){click();Navigator.push(c,MaterialPageRoute(builder:(_)=>StudioPage(dialogue:d)));}));
 })));
}}

class StudioPage extends StatefulWidget {final Dialogue dialogue;const StudioPage({super.key,required this.dialogue});@override State<StudioPage> createState()=>_StudioPageState();}
class _StudioPageState extends State<StudioPage>{
 bool recording=false; String? currentPath; bool busy=false;
 Future<void> reference() async {
  final p=widget.dialogue.referenceAudio;
  if(p.isEmpty){_msg('No approved reference audio is linked to this dialogue.');return;}
  try{await Store.I.player.stop();await Store.I.player.play(DeviceFileSource(p));}catch(_){_msg('Reference audio file is missing.');}
 }
 Future<void> start() async {
  if(Store.I.getTakes(widget.dialogue).length>=3){_msg('Maximum 3 takes reached. Delete a take to record again.');return;}
  if(!await Store.I.record.hasPermission()){_msg('Microphone permission is required.');return;}
  final dir=Directory('${Store.I.root.path}/working');await dir.create(recursive:true);
  currentPath='${dir.path}/${Store.I.uuid.v4()}.m4a';
  await Store.I.record.start(const RecordConfig(encoder:AudioEncoder.aacLc,bitRate:128000,sampleRate:44100),path:currentPath!);
  setState(()=>recording=true);
 }
 Future<void> stop() async {
  final p=await Store.I.record.stop();setState(()=>recording=false);
  if(p!=null){await Store.I.addTake(widget.dialogue,p);setState((){});_msg('Take saved. Listen back and mark your final take.');}
 }
 void _msg(String s)=>ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(s),behavior:SnackBarBehavior.floating));
 Future<void> play(String p) async {try{await Store.I.player.stop();await Store.I.player.play(DeviceFileSource(p));}catch(_){_msg('Could not play this recording.');}}
 @override Widget build(BuildContext c){
 final d=widget.dialogue;final takes=Store.I.getTakes(d);final text=Store.I.language=='English'?d.english:d.hinglish;
 return Scaffold(appBar:AppBar(title:const Text('DIALOGUE STUDIO'),actions:[PopupMenuButton<String>(initialValue:Store.I.language,onSelected:(v)async{Store.I.language=v;await Store.I.save();setState((){});},itemBuilder:(_)=>const [PopupMenuItem(value:'Hinglish',child:Text('Hinglish')),PopupMenuItem(value:'English',child:Text('English'))])]),
 body:ListView(padding:const EdgeInsets.all(20),children:[
 Text('${d.sceneTitle}  •  ${d.id}',style:const TextStyle(color:gold,fontWeight:FontWeight.bold)),const SizedBox(height:12),
 glass(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
 const Text('YOUR LINE',style:TextStyle(color:gold,letterSpacing:2,fontSize:12,fontWeight:FontWeight.bold)),const SizedBox(height:12),
 Text(text.isEmpty?'Dialogue text has not been added to the approved script catalogue.':text,style:const TextStyle(fontSize:21,height:1.5,fontWeight:FontWeight.w500)),
 const SizedBox(height:18),actionButton('PLAY REFERENCE',reference,icon:Icons.volume_up)
 ])),
 const SizedBox(height:18),glass(child:Column(children:[
 Row(children:[const Expanded(child:Text('RECORDING TAKES',style:TextStyle(color:gold,letterSpacing:1,fontWeight:FontWeight.bold))),Text('${takes.length}/3',style:const TextStyle(color:muted))]),
 const SizedBox(height:16),Center(child:Container(width:88,height:88,decoration:BoxDecoration(shape:BoxShape.circle,color:recording?accent.withOpacity(.18):gold.withOpacity(.12),border:Border.all(color:recording?accent:gold,width:2)),child:Icon(recording?Icons.stop_rounded:Icons.mic_rounded,size:40,color:recording?accent:gold))),
 const SizedBox(height:14),Center(child:actionButton(recording?'STOP & SAVE TAKE':'START RECORDING',recording?stop:start,icon:recording?Icons.stop:Icons.mic,primary:true)),
 const SizedBox(height:8),const Text('Up to three takes per dialogue. All takes remain on this device.',style:TextStyle(color:muted,fontSize:12),textAlign:TextAlign.center)
 ])),
 const SizedBox(height:18),const Text('REVIEW & SELECT FINAL',style:TextStyle(color:gold,letterSpacing:1,fontWeight:FontWeight.bold)),const SizedBox(height:10),
 if(takes.isEmpty)glass(child:const Text('Your recorded takes will appear here. Play each take before selecting the final version.',style:TextStyle(color:muted)))
 else ...takes.map((t)=>Padding(padding:const EdgeInsets.only(bottom:9),child:glass(child:Row(children:[
 IconButton(onPressed:()=>play(t.path),icon:const Icon(Icons.play_circle_fill,color:gold,size:30)),
 Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('Take ${t.number}',style:const TextStyle(fontWeight:FontWeight.bold)),Text(t.isFinal?'FINAL TAKE':'Recorded locally',style:const TextStyle(color:muted,fontSize:12))])),
 if(t.isFinal)const Icon(Icons.verified,color:gold) else TextButton(onPressed:()async{await Store.I.setFinal(d,t);setState((){});},child:const Text('SELECT FINAL')),
 IconButton(onPressed:()async{await Store.I.removeTake(d,t);setState((){});},icon:const Icon(Icons.delete_outline,color:accent))
 ])))),
 const SizedBox(height:8),actionButton('EXPORT CHARACTER RECORDINGS',()=>exportAll(c),icon:Icons.archive)
 ]));
 }
}

Future<void> exportAll(BuildContext context) async {
 final s=Store.I;
 if(s.takes.isEmpty){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('No recordings to export yet.')));return;}
 try{
  final archive=Archive();final manifest=<String,dynamic>{'project':'RAMAYANA: THE LEGACY','actor':s.actor,'character':s.character,'exportedAt':DateTime.now().toIso8601String(),'recordings':[]};
  for(final entry in s.takes.entries){
   final parts=entry.key.split('__');final character=parts[0],scene=parts.length>1?parts[1]:'Scene',dialogue=parts.length>2?parts[2]:'Dialogue';
   if(s.character.isNotEmpty && character!=s.character)continue;
   final list=entry.value;
   for(final t in list){
    final file=File(t.path);if(!await file.exists())continue;
    final bytes=await file.readAsBytes();
    final folder='${safe(s.actor)}/${safe(character)}/${safe(scene)}/${safe(dialogue)}/';
    final name='Take_${t.number}${t.isFinal?'_FINAL':''}.m4a';
    archive.addFile(ArchiveFile('$folder$name',bytes.length,bytes));
    (manifest['recordings'] as List).add({'character':character,'scene':scene,'dialogue':dialogue,'take':t.number,'final':t.isFinal,'file':'$folder$name'});
   }
  }
  final m=jsonEncode(manifest);archive.addFile(ArchiveFile('EXPORT_MANIFEST.json',utf8.encode(m).length,utf8.encode(m)));
  final zip=ZipEncoder().encode(archive);if(zip==null)throw Exception('ZIP encoding failed');
  final dir=await getTemporaryDirectory();
  final filename='${safe(s.actor)}_${safe(s.character.isEmpty?'All_Characters':s.character)}_Ramayana_Recordings.zip';
  final out=File('${dir.path}/$filename');await out.writeAsBytes(zip,flush:true);
  await Share.shareXFiles([XFile(out.path,mimeType:'application/zip')],text:'${s.actor} • ${s.character} • Ramayana Voice Recordings');
 }catch(e){ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Export failed: $e')));}
}
String safe(String s)=>s.replaceAll(RegExp(r'[^A-Za-z0-9_-]+'),'_').replaceAll(RegExp('_+'),'_').replaceAll(RegExp(r'^_|_$'),'');
