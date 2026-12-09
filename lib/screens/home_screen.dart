import 'package:flutter/material.dart';

import '../engine/script_engine.dart';
import '../models/frame.dart';
import '../models/project.dart';
import '../samples.dart';
import '../ui/kit.dart';
import '../widgets/canvas_view.dart';
import 'create_project_sheet.dart';
import 'editor_screen.dart';

/// The start screen: your projects in a grid, with one big button to make a
/// new animation.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;
  bool _search = false;
  final TextEditingController _query = TextEditingController();

  @override
  void initState() {
    super.initState();
    final ProjectStore store = ProjectStore.instance;
    if (store.projects.isEmpty) {
      store.add(
        Project(
          name: 'Stickman walk',
          frames: ScriptEngine.run(stickmanWalk),
          fps: 12,
        ),
      );
      store.add(Project(name: 'Blank doodle', frames: <Frame>[Frame()]));
    }
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final Project? project = await showModalBottomSheet<Project>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF0C1428),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => const CreateProjectSheet(),
    );
    if (project == null || !mounted) return;
    ProjectStore.instance.add(project);
    setState(() {});
    _open(project);
  }

  Future<void> _open(Project project) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => EditorScreen(project: project)),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: PageBackground(
        child: SafeArea(
          child: Column(
            children: <Widget>[
              _header(),
              _tabs(),
              Expanded(child: _grid()),
              _bottomBar(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 6),
      child: Row(
        children: <Widget>[
          NeoIconButton(
            icon: Icons.menu,
            size: 42,
            onPressed: _menu,
            tooltip: 'Menu',
          ),
          const Spacer(),
          _badge(),
          const Spacer(),
          NeoIconButton(
            icon: _search ? Icons.close : Icons.search,
            size: 42,
            onPressed: () => setState(() {
              _search = !_search;
              if (!_search) _query.clear();
            }),
          ),
        ],
      ),
    );
  }

  Widget _badge() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      decoration: BoxDecoration(
        gradient: Palette.accent,
        borderRadius: const BorderRadius.only(
          bottomLeft: Radius.circular(14),
          bottomRight: Radius.circular(14),
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(color: Palette.electric.withValues(alpha: 0.5), blurRadius: 22, offset: const Offset(0, 6)),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const Text(
            'FrameCode',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: Colors.white),
          ),
          const SizedBox(height: 2),
          Icon(Icons.auto_awesome, size: 20, color: Colors.white.withValues(alpha: 0.95)),
        ],
      ),
    );
  }

  Widget _tabs() {
    const List<String> labels = <String>['Projects', 'Movies'];
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 6, 18, 0),
      child: Row(
        children: <Widget>[
          for (int i = 0; i < labels.length; i++)
            Padding(
              padding: const EdgeInsets.only(right: 22),
              child: GestureDetector(
                onTap: () => setState(() => _tab = i),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      labels[i],
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: _tab == i ? Colors.white : Colors.white.withValues(alpha: 0.38),
                      ),
                    ),
                    const SizedBox(height: 6),
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      height: 4,
                      width: _tab == i ? 46 : 0,
                      decoration: BoxDecoration(
                        gradient: Palette.hot,
                        borderRadius: BorderRadius.circular(4),
                        boxShadow: <BoxShadow>[
                          BoxShadow(color: Palette.pink.withValues(alpha: 0.6), blurRadius: 10),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          const Spacer(),
          IconButton(
            onPressed: _sortMenu,
            icon: const Icon(Icons.more_horiz, color: Colors.white54),
          ),
        ],
      ),
    );
  }

  Widget _grid() {
    final List<Project> all = ProjectStore.instance.projects;
    final String q = _query.text.trim().toLowerCase();
    final List<Project> shown = q.isEmpty
        ? all
        : all.where((Project p) => p.name.toLowerCase().contains(q)).toList();

    return CustomScrollView(
      slivers: <Widget>[
        if (_search)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 4),
              child: GlassPanel(
                radius: 16,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: TextField(
                  controller: _query,
                  autofocus: true,
                  onChanged: (_) => setState(() {}),
                  style: const TextStyle(fontSize: 15),
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    hintText: 'Find a project',
                    hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.4)),
                  ),
                ),
              ),
            ),
          ),
        if (shown.isEmpty)
          const SliverFillRemaining(
            hasScrollBody: false,
            child: Center(
              child: Padding(
                padding: EdgeInsets.all(30),
                child: Text(
                  'No projects yet.\nTap the + button to start one.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 15, color: Colors.white54, height: 1.5),
                ),
              ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
            sliver: SliverGrid(
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 260,
                mainAxisSpacing: 22,
                crossAxisSpacing: 16,
                childAspectRatio: 0.82,
              ),
              delegate: SliverChildBuilderDelegate(
                (BuildContext context, int i) => _card(shown[i]),
                childCount: shown.length,
              ),
            ),
          ),
      ],
    );
  }

  Widget _card(Project project) {
    return GestureDetector(
      onTap: () => _open(project),
      onLongPress: () => _projectMenu(project),
      child: Column(
        children: <Widget>[
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: <Color>[
                    Colors.white.withValues(alpha: 0.22),
                    Colors.white.withValues(alpha: 0.04),
                  ],
                ),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.55),
                    blurRadius: 20,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Stack(
                children: <Widget>[
                  Positioned.fill(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(17),
                      child: CustomPaint(
                        painter: FramePainter(
                          frame: project.cover,
                          showOnion: false,
                          background: project.background,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 8,
                    right: 8,
                    bottom: 8,
                    child: Row(
                      children: <Widget>[
                        _chip(project.duration, dark: false),
                        const SizedBox(width: 6),
                        _chip('${project.fps} fps', dark: true),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            project.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: Colors.white),
          ),
          Text(
            '${project.frameCount} frames',
            style: TextStyle(fontSize: 11, color: Colors.white.withValues(alpha: 0.45)),
          ),
        ],
      ),
    );
  }

  Widget _chip(String text, {required bool dark}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF1B2745) : Colors.white,
        borderRadius: BorderRadius.circular(10),
        boxShadow: <BoxShadow>[
          BoxShadow(color: Colors.black.withValues(alpha: 0.35), blurRadius: 6, offset: const Offset(0, 2)),
        ],
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          color: dark ? Colors.white : const Color(0xFF12224A),
        ),
      ),
    );
  }

  Widget _bottomBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            const Color(0xFF071026).withValues(alpha: 0.0),
            const Color(0xFF050B18).withValues(alpha: 0.9),
          ],
        ),
      ),
      child: Row(
        children: <Widget>[
          const Expanded(
            child: ActionTile(icon: Icons.widgets_outlined, label: 'HOME', active: true),
          ),
          NeoButton(
            onPressed: _create,
            width: 128,
            height: 54,
            radius: 28,
            gradient: Palette.hot,
            child: const Icon(Icons.add, color: Colors.white, size: 30),
          ),
          Expanded(
            child: ActionTile(
              icon: Icons.explore_outlined,
              label: 'DISCOVER',
              onTap: _discover,
            ),
          ),
        ],
      ),
    );
  }

  void _menu() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF0C1428),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (BuildContext context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const SizedBox(height: 12),
              const SheetTitle('FrameCode'),
              const SizedBox(height: 4),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 24),
                child: Text(
                  'Draw animations by hand, or write short code that draws every frame.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: Colors.white60, height: 1.4),
                ),
              ),
              const SizedBox(height: 16),
              _sheetRow(Icons.brush, 'Start a new project', _create),
              _sheetRow(Icons.movie_creation_outlined, 'How to save a GIF', () {
                Navigator.of(context).pop();
                _info(
                  'Save a GIF',
                  'Open a project, tap the share button at the top, and pick "Make movie". '
                  'The app builds a GIF and opens the share sheet.',
                );
              }),
              _sheetRow(Icons.help_outline, 'How the code works', () {
                Navigator.of(context).pop();
                _info(
                  'Code that draws',
                  'Tap the three dots in the editor, then "Write code". Each "frame" line ends '
                  'one frame, so a loop can build the whole animation.',
                );
              }),
              const SizedBox(height: 12),
            ],
          ),
        );
      },
    );
  }

  Widget _sheetRow(IconData icon, String label, VoidCallback onTap) {
    return ListTile(
      leading: Icon(icon, color: Palette.cyan),
      title: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
      trailing: const Icon(Icons.chevron_right, color: Colors.white38),
      onTap: onTap,
    );
  }

  void _sortMenu() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF0C1428),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (BuildContext context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const SizedBox(height: 14),
            ListTile(
              leading: const Icon(Icons.sort, color: Palette.cyan),
              title: const Text('Newest first'),
              onTap: () => Navigator.of(context).pop(),
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline, color: Colors.white70),
              title: const Text('Delete a project'),
              subtitle: const Text('Long press a card to delete it.'),
              onTap: () => Navigator.of(context).pop(),
            ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }

  Future<void> _projectMenu(Project project) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF0C1428),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (BuildContext context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const SizedBox(height: 14),
            ListTile(
              leading: const Icon(Icons.play_arrow, color: Palette.cyan),
              title: const Text('Open'),
              onTap: () {
                Navigator.of(context).pop();
                _open(project);
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline, color: Palette.pink),
              title: Text('Delete "${project.name}"'),
              onTap: () {
                ProjectStore.instance.remove(project);
                Navigator.of(context).pop();
                setState(() {});
              },
            ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }

  void _discover() {
    _info(
      'Discover',
      'Tools inside a project: brush, pencil, crayon, marker, pen, airbrush, eraser, '
      'lasso, paint bucket, text, smudge, blur and a ruler. Pinch with two fingers to '
      'zoom the canvas for fine detail.',
    );
  }

  void _info(String title, String body) {
    showDialog<void>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        backgroundColor: const Color(0xFF0E1730),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
        content: Text(body, style: const TextStyle(height: 1.5, fontSize: 14)),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Got it'),
          ),
        ],
      ),
    );
  }
}
