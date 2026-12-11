import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:file_picker/file_picker.dart';

Future<void> main() async {
 WidgetsFlutterBinding.ensureInitialized();
 await JustAudioBackground.init(androidNotificationChannelId:'com.free01.music.audio',androidNotificationChannelName:'Reproducción musical',androidNotificationOngoing:true);
 runApp(const ProviderScope(child: MusicApp()));
}
class Track {
 final String id,title,artist,url;
 final bool local;
 const Track(this.id,this.title,this.artist,this.url,{this.local=false});
}
class Audius {
 static Future<List<Track>> search(String query) async {
 final discovery=await http.get(Uri.https('api.audius.co','/')).timeout(const Duration(seconds:15));
 if(discovery.statusCode!=200) throw Exception('Audius no disponible');
 final hosts=(jsonDecode(discovery.body)['data'] as List).cast<String>();
 if(hosts.isEmpty) throw Exception('Sin servidores disponibles');
 final host=hosts.first;
 final uri=Uri.parse('$host/v1/tracks/search').replace(queryParameters:{'query':query,'app_name':'Free01Music'});
 final response=await http.get(uri).timeout(const Duration(seconds:20));
 if(response.statusCode!=200) throw Exception('Error de búsqueda');
 return (jsonDecode(response.body)['data'] as List).where((t)=>t['is_streamable']!=false).map((t)=>Track(t['id'].toString(),t['title'].toString(),(t['user']?['name']??'Artista').toString(),'$host/v1/tracks/${t['id']}/stream?app_name=Free01Music')).toList();
 }
}
class MusicApp extends StatelessWidget {
 const MusicApp({super.key});
 @override Widget build(BuildContext context)=>MaterialApp(debugShowCheckedModeBanner:false,title:'Free01 Music',theme:ThemeData(useMaterial3:true,colorScheme:ColorScheme.fromSeed(seedColor:Colors.teal,brightness:Brightness.dark),scaffoldBackgroundColor:Colors.black),home:const Home());
}
class Home extends StatefulWidget {
 const Home({super.key});
 @override State<Home> createState()=>_HomeState();
}
class _HomeState extends State<Home> {
 final player=AudioPlayer();
 final query=TextEditingController();
 List<Track> results=[],library=[];
 Track? current;
 bool loading=false;
 int tab=0;
 String? error;
 Future<void> search() async {
 if(query.text.trim().isEmpty)return;
 setState((){loading=true;error=null;});
 try {final items=await Audius.search(query.text.trim());if(mounted)setState(()=>results=items);}
 catch(e){if(mounted)setState(()=>error='No se pudo buscar: $e');}
 finally{if(mounted)setState(()=>loading=false);}
 }
 Future<void> play(Track t) async {
 try {
 final source=AudioSource.uri(t.local?Uri.file(t.url):Uri.parse(t.url),tag:MediaItem(id:t.id,title:t.title,artist:t.artist));
 await player.setAudioSource(source);
 if(mounted)setState(()=>current=t);
 await player.play();
 }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Error de audio: $e')));}
 }
 Future<void> import() async {
 final picked=await FilePicker.platform.pickFiles(type:FileType.audio,allowMultiple:true);
 if(picked==null||!mounted)return;
 setState(()=>library.addAll(picked.files.where((f)=>f.path!=null).map((f)=>Track(f.path!,f.name,'Archivo local',f.path!,local:true))));
 }
 @override void dispose(){player.dispose();query.dispose();super.dispose();}
 @override Widget build(BuildContext context){
 final items=tab==1?results:tab==2?library:<Track>[];
 return Scaffold(appBar:AppBar(title:const Text('Free01 Music',style:TextStyle(fontWeight:FontWeight.bold)),actions:[IconButton(onPressed:import,icon:const Icon(Icons.library_music))]),body:Column(children:[
 if(tab==0) Padding(padding:const EdgeInsets.all(24),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('Tu música, a tu manera',style:Theme.of(context).textTheme.headlineMedium),const SizedBox(height:16),FilledButton.icon(onPressed:()=>setState(()=>tab=1),icon:const Icon(Icons.search),label:const Text('Explorar Audius')),TextButton(onPressed:import,child:const Text('Importar música local'))])),
 if(tab==1) Padding(padding:const EdgeInsets.all(16),child:TextField(controller:query,onSubmitted:(_)=>search(),decoration:InputDecoration(hintText:'Buscar canciones',suffixIcon:IconButton(onPressed:search,icon:const Icon(Icons.search)),border:const OutlineInputBorder()))),
 if(loading&&tab==1)const LinearProgressIndicator(),
 if(error!=null&&tab==1)Text(error!),
 if(tab==3)const Padding(padding:EdgeInsets.all(24),child:Text('Las descargas de streaming aún no están habilitadas.')),
 Expanded(child:ListView.builder(itemCount:items.length,itemBuilder:(context,i){final t=items[i];return ListTile(leading:const Icon(Icons.music_note),title:Text(t.title),subtitle:Text(t.artist),onTap:()=>play(t));})),
 if(current!=null) Material(color:Colors.teal.shade900,child:Column(children:[StreamBuilder<Duration>(stream:player.positionStream,builder:(context,s){final max=player.duration?.inMilliseconds.toDouble()??0;return Slider(value:(s.data?.inMilliseconds.toDouble()??0).clamp(0.0,max).toDouble(),max:max>0?max:1,onChanged:(v)=>player.seek(Duration(milliseconds:v.toInt())));}),ListTile(title:Text(current!.title),subtitle:Text(current!.artist),trailing:StreamBuilder<bool>(stream:player.playingStream,builder:(context,s)=>IconButton(icon:Icon(s.data==true?Icons.pause:Icons.play_arrow),onPressed:()=>s.data==true?player.pause():player.play()))) ]))
 ]),bottomNavigationBar:NavigationBar(selectedIndex:tab,onDestinationSelected:(i)=>setState(()=>tab=i),destinations:const [NavigationDestination(icon:Icon(Icons.home),label:'Inicio'),NavigationDestination(icon:Icon(Icons.search),label:'Buscar'),NavigationDestination(icon:Icon(Icons.library_music),label:'Biblioteca'),NavigationDestination(icon:Icon(Icons.download),label:'Descargas')]));
 }
}
