import 'dart:ui';

import 'frame.dart';

/// One animation the user made. Projects live in memory for this session.
class Project {
  Project({
    required this.name,
    required List<Frame> frames,
    this.fps = 12,
    this.background = const Color(0xFFFFFFFF),
    this.pixels = 720,
  }) : frames = frames.isEmpty ? <Frame>[Frame()] : frames;

  String name;
  final List<Frame> frames;
  int fps;
  Color background;
  int pixels;

  int get frameCount => frames.length;

  String get duration {
    final int total = (frames.length / fps * 1000).round();
    final int minutes = total ~/ 60000;
    final int seconds = (total % 60000) ~/ 1000;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  Frame get cover => frames.first;
}

/// Keeps every project for the running app.
class ProjectStore {
  ProjectStore._();

  static final ProjectStore instance = ProjectStore._();

  final List<Project> projects = <Project>[];

  void add(Project project) => projects.insert(0, project);

  void remove(Project project) => projects.remove(project);
}
