// Rainer Cruz - matricula 2025-0061
// Modulo VII: noticias, videos y foro.
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';
import '../api.dart';
import '../fields.dart';
import '../util.dart';
import '../widgets.dart';

class CommunityPage extends StatelessWidget {
  const CommunityPage({super.key});
  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Comunidad'),
          bottom: const TabBar(
              tabs: [Tab(text: 'Noticias'), Tab(text: 'Videos'), Tab(text: 'Foro')]),
        ),
        body: const TabBarView(children: [NewsTab(), VideosTab(), ForumTab()]),
      ),
    );
  }
}

/// Carga una lista una vez y la muestra con estados de carga/error.
class _ListLoader extends StatefulWidget {
  final String path;
  final Widget Function(BuildContext, List<Map<String, dynamic>>, Future<void> Function()) builder;
  const _ListLoader({super.key, required this.path, required this.builder});
  @override
  State<_ListLoader> createState() => _ListLoaderState();
}

class _ListLoaderState extends State<_ListLoader> with AutomaticKeepAliveClientMixin {
  List<Map<String, dynamic>> items = [];
  bool loading = true;
  String? error;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      items = await Api.i.list(widget.path);
    } catch (e) {
      error = e.toString();
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (loading) return const Loading();
    if (error != null) return ErrorView(error!, _load);
    return widget.builder(context, items, _load);
  }
}

Widget _thumb(String? url, {double h = 150}) {
  final u = absUrl(url);
  if (u.isEmpty) {
    return Container(height: h, color: Colors.black12, child: const Icon(Icons.image, size: 40));
  }
  return Image.network(u,
      height: h,
      width: double.infinity,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => Container(
          height: h, color: Colors.black12, child: const Icon(Icons.broken_image)));
}

class NewsTab extends StatelessWidget {
  const NewsTab({super.key});
  @override
  Widget build(BuildContext context) {
    return _ListLoader(
      path: '/noticias',
      builder: (c, items, reload) => items.isEmpty
          ? const Empty('No hay noticias.')
          : RefreshIndicator(
              onRefresh: reload,
              child: ListView.builder(
                padding: const EdgeInsets.all(12),
                itemCount: items.length,
                itemBuilder: (_, i) {
                  final n = items[i];
                  return Card(
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => Navigator.push(
                          c,
                          MaterialPageRoute(
                              builder: (_) => NewsDetailScreen(id: '${n['id']}', preview: n))),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        _thumb(pick(n, ['imagen', 'imagen_url', 'foto'])?.toString()),
                        Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(title(n), style: Theme.of(c).textTheme.titleMedium),
                            const SizedBox(height: 4),
                            Text((pick(n, ['resumen', 'extracto', 'descripcion']) ?? '').toString(),
                                maxLines: 3, overflow: TextOverflow.ellipsis),
                          ]),
                        ),
                      ]),
                    ),
                  );
                },
              ),
            ),
    );
  }
}

class NewsDetailScreen extends StatefulWidget {
  final String id;
  final Map<String, dynamic> preview;
  const NewsDetailScreen({super.key, required this.id, required this.preview});
  @override
  State<NewsDetailScreen> createState() => _NewsDetailScreenState();
}

class _NewsDetailScreenState extends State<NewsDetailScreen> {
  late Map<String, dynamic> n = widget.preview;
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await Api.i.get('/noticias/${widget.id}');
      n = r['noticia'] is Map ? Map<String, dynamic>.from(r['noticia']) : {...n, ...r};
    } catch (e) {
      showError(e);
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Noticia')),
      body: ListView(children: [
        _thumb(pick(n, ['imagen', 'imagen_url', 'foto'])?.toString(), h: 220),
        if (loading) const LinearProgressIndicator(),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title(n), style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 4),
            Text((pick(n, ['fecha', 'publicado']) ?? '').toString(),
                style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 12),
            Text((pick(n, ['contenido', 'cuerpo', 'texto', 'resumen']) ?? '').toString()),
          ]),
        ),
      ]),
    );
  }
}

String? _youtubeId(String url) {
  final m = RegExp(r'(?:v=|youtu\.be/|embed/|shorts/)([A-Za-z0-9_-]{11})').firstMatch(url);
  return m?.group(1);
}

class VideosTab extends StatelessWidget {
  const VideosTab({super.key});
  @override
  Widget build(BuildContext context) {
    return _ListLoader(
      path: '/videos',
      builder: (c, items, reload) => items.isEmpty
          ? const Empty('No hay videos.')
          : RefreshIndicator(
              onRefresh: reload,
              child: ListView.builder(
                padding: const EdgeInsets.all(12),
                itemCount: items.length,
                itemBuilder: (_, i) {
                  final v = items[i];
                  final url = (pick(v, ['url', 'enlace', 'link', 'video_url']) ?? '').toString();
                  final yt = _youtubeId(url);
                  final thumb = pick(v, ['miniatura', 'thumbnail', 'imagen'])?.toString() ??
                      (yt != null ? 'https://img.youtube.com/vi/$yt/hqdefault.jpg' : null);
                  return Card(
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => Navigator.push(c,
                          MaterialPageRoute(builder: (_) => VideoScreen(title: title(v), url: url))),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Stack(alignment: Alignment.center, children: [
                          _thumb(thumb, h: 180),
                          const Icon(Icons.play_circle_fill, size: 56, color: Colors.white70),
                        ]),
                        Padding(
                            padding: const EdgeInsets.all(12),
                            child: Text(title(v), style: Theme.of(c).textTheme.titleMedium)),
                      ]),
                    ),
                  );
                },
              ),
            ),
    );
  }
}

class VideoScreen extends StatefulWidget {
  final String title;
  final String url;
  const VideoScreen({super.key, required this.title, required this.url});
  @override
  State<VideoScreen> createState() => _VideoScreenState();
}

class _VideoScreenState extends State<VideoScreen> {
  VideoPlayerController? _c;
  String? error;

  bool get _direct => RegExp(r'\.(mp4|webm|m3u8|mov)(\?|$)', caseSensitive: false).hasMatch(widget.url);

  @override
  void initState() {
    super.initState();
    if (_direct) {
      _c = VideoPlayerController.networkUrl(Uri.parse(widget.url))
        ..initialize().then((_) {
          if (mounted) setState(() {});
          _c!.play();
        }).catchError((_) {
          if (mounted) setState(() => error = 'No se pudo reproducir el video.');
        });
    }
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: Center(
        child: _direct
            ? (error != null
                ? Text(error!)
                : (_c != null && _c!.value.isInitialized)
                    ? Column(mainAxisSize: MainAxisSize.min, children: [
                        AspectRatio(aspectRatio: _c!.value.aspectRatio, child: VideoPlayer(_c!)),
                        VideoProgressIndicator(_c!, allowScrubbing: true),
                        IconButton(
                            iconSize: 40,
                            icon: Icon(_c!.value.isPlaying ? Icons.pause : Icons.play_arrow),
                            onPressed: () => setState(() =>
                                _c!.value.isPlaying ? _c!.pause() : _c!.play())),
                      ])
                    : const CircularProgressIndicator())
            : FilledButton.icon(
                onPressed: () async {
                  final ok = await launchUrl(Uri.parse(widget.url),
                      mode: LaunchMode.externalApplication);
                  if (!ok) toast('No se pudo abrir el video.');
                },
                icon: const Icon(Icons.play_arrow),
                label: const Text('Reproducir')),
      ),
    );
  }
}

class ForumTab extends StatefulWidget {
  const ForumTab({super.key});
  @override
  State<ForumTab> createState() => _ForumTabState();
}

class _ForumTabState extends State<ForumTab> {
  Key _k = UniqueKey();

  Future<void> _ask() async {
    final t = TextEditingController();
    final c = TextEditingController();
    final key = GlobalKey<FormState>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nueva pregunta'),
        content: Form(
          key: key,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextFormField(
                controller: t,
                decoration: const InputDecoration(labelText: 'Titulo'),
                validator: notEmpty),
            const SizedBox(height: 8),
            TextFormField(
                controller: c,
                maxLines: 4,
                decoration: const InputDecoration(labelText: 'Detalle'),
                validator: notEmpty),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
              onPressed: () {
                if (key.currentState!.validate()) Navigator.pop(ctx, true);
              },
              child: const Text('Publicar')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await Api.i.post('/foro/preguntas', {'titulo': t.text.trim(), 'contenido': c.text.trim()});
      toast('Pregunta publicada');
      setState(() => _k = UniqueKey());
    } catch (e) {
      showError(e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton(
          heroTag: 'foro', onPressed: _ask, child: const Icon(Icons.add_comment)),
      body: _ListLoader(
        key: _k,
        path: '/foro/preguntas',
        builder: (c, items, reload) => items.isEmpty
            ? const Empty('Nadie ha preguntado todavia.')
            : RefreshIndicator(
                onRefresh: reload,
                child: ListView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 80),
                  itemCount: items.length,
                  itemBuilder: (_, i) {
                    final q = items[i];
                    return Card(
                      child: ListTile(
                        title: Text(title(q)),
                        subtitle: Text(
                            (pick(q, ['contenido', 'detalle', 'texto']) ?? '').toString(),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.push(c,
                            MaterialPageRoute(builder: (_) => ThreadScreen(preview: q))),
                      ),
                    );
                  },
                ),
              ),
      ),
    );
  }
}

class ThreadScreen extends StatefulWidget {
  final Map<String, dynamic> preview;
  const ThreadScreen({super.key, required this.preview});
  @override
  State<ThreadScreen> createState() => _ThreadScreenState();
}

class _ThreadScreenState extends State<ThreadScreen> {
  late Map<String, dynamic> q = widget.preview;
  List<Map<String, dynamic>> replies = [];
  bool loading = true;
  final _reply = TextEditingController();

  String get _id => '${q['id']}';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await Api.i.get(F.pathPregunta.replaceFirst('{id}', _id));
      final p = r['pregunta'] is Map ? Map<String, dynamic>.from(r['pregunta']) : r;
      q = {...q, ...p};
      final rs = p['respuestas'] ?? r['respuestas'];
      replies = rs is List
          ? rs.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
          : [];
    } catch (e) {
      showError(e);
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> _send() async {
    final t = _reply.text.trim();
    if (t.isEmpty) return;
    try {
      await Api.i.post(F.pathRespuestas.replaceFirst('{id}', _id), {'contenido': t});
      _reply.clear();
      FocusManager.instance.primaryFocus?.unfocus();
      await _load();
    } catch (e) {
      showError(e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pregunta')),
      body: Column(children: [
        Expanded(
          child: ListView(padding: const EdgeInsets.all(16), children: [
            Text(title(q), style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text((pick(q, ['contenido', 'detalle', 'texto']) ?? '').toString()),
            const Divider(height: 32),
            if (loading) const LinearProgressIndicator(),
            if (!loading && replies.isEmpty) const Empty('Sin respuestas todavia.'),
            for (final r in replies)
              Card(
                child: ListTile(
                  title: Text((pick(r, ['contenido', 'texto', 'respuesta']) ?? '').toString()),
                  subtitle: Text((pick(r, ['autor', 'usuario', 'nombre']) is Map
                          ? title(pick(r, ['autor', 'usuario']) as Map)
                          : pick(r, ['autor', 'usuario_nombre', 'nombre']) ?? '')
                      .toString()),
                ),
              ),
          ]),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Row(children: [
              Expanded(
                  child: TextField(
                      controller: _reply,
                      decoration: const InputDecoration(hintText: 'Escribe una respuesta'))),
              IconButton(onPressed: _send, icon: const Icon(Icons.send)),
            ]),
          ),
        ),
      ]),
    );
  }
}
