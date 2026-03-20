import 'dart:math';
import 'package:flame/game.dart';
import 'package:flame/components.dart';
import 'package:flame/input.dart';
import 'package:flame/events.dart';
import 'package:flame/particles.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'level_manager.dart'; 
import '../services/data_service.dart';
import '../services/audio_service.dart';
import '../services/skin_service.dart';
import '../services/ad_service.dart'; 
import '../main.dart'; 

class DotchysGame extends FlameGame with PanDetector, TapDetector, ChangeNotifier {
  int level;
  int score = 0;
  
  int rows = 6;
  int cols = 6;
  
  List<List<int>> grid = [];

  Set<int> completedPairs = {};
  int? activeColor; 
  List<Vector2> activePath = [];
  Map<int, List<Vector2>> completedPaths = {};
  
  Map<int, List<Vector2>> levelSolutions = {};
  List<Vector2>? activeHintPath;
  int? activeHintColor; 

  Vector2? currentDragPosition;

  int get obstacleID => LevelManager.obstacleID;
  int get emptyID => LevelManager.emptyID;
  
  int? lastR, lastC;

  final void Function()? onLevelWin;
  final void Function()? onLevelLose;
  
  double get fillPercentage => _currentFillValue;
  double _currentFillValue = 0.0;
  bool isLevelFinished = false;

  DotchysGame({
    required this.level, 
    this.onLevelWin, 
    this.onLevelLose, 
  });

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    score = await DataService.getScoreLocal();
    await SkinService.loadCurrentSkinSprites();
    _loadLevel();
  }

  void _loadLevel() {
    isLevelFinished = false;
    
    final manager = LevelManager(level);
    rows = manager.rows;
    cols = manager.cols;
    
    final cellSize = size.x / (cols + 1);
    final offset = _getGridOffset();

    grid = manager.generateGrid(offset, cellSize); 
    levelSolutions = manager.solutions;

    completedPairs.clear();
    completedPaths.clear();
    activeColor = null;
    activePath.clear();
    activeHintPath = null;
    activeHintColor = null;
    currentDragPosition = null;
    lastR = null;
    lastC = null;
    _currentFillValue = 0.0;
    
    _updateFillPercentage();
  }

  // --- SONIDO ---
  void _playGameSound(String type) {
    if (soundsNotifier.value) {
      if (type == 'pop') AudioService.playPop();
      if (type == 'click') AudioService.playClick();
    }
  }

  void _updateFillPercentage() {
    int totalCells = rows * cols;
    int obstacles = 0;
    Set<String> filled = {};

    final cellSize = size.x / (cols + 1);
    final offset = _getGridOffset();

    for (int r = 0; r < rows; r++) {
      for (int c = 0; c < cols; c++) {
        if (grid[r][c] == obstacleID) {
          obstacles++;
        } else if (grid[r][c] != emptyID) {
          filled.add('$r-$c');
        }
      }
    }

    for (var path in completedPaths.values) {
      for (var pos in path) {
        int c = ((pos.x - offset.x) / cellSize).floor();
        int r = ((pos.y - offset.y) / cellSize).floor();
        if (r >= 0 && r < rows && c >= 0 && c < cols) filled.add('$r-$c');
      }
    }

    for (var pos in activePath) {
      int c = ((pos.x - offset.x) / cellSize).floor();
      int r = ((pos.y - offset.y) / cellSize).floor();
      if (r >= 0 && r < rows && c >= 0 && c < cols) filled.add('$r-$c');
    }

    int playableCells = (totalCells - obstacles).clamp(1, totalCells);
    _currentFillValue = (filled.length / playableCells).clamp(0.0, 1.0);
    
    notifyListeners(); 
  }

  Vector2 _getGridOffset() {
    final cellSize = size.x / (cols + 1);
    return Vector2((size.x - cols * cellSize) / 2, (size.y - rows * cellSize) / 2);
  }

  // --- INPUT HANDLING ---
  @override
  void onTapDown(TapDownInfo info) {
    _handleInputStart(info.eventPosition.widget);
  }

  @override
  void onPanStart(DragStartInfo info) {
    _handleInputStart(info.eventPosition.widget);
  }

  void _handleInputStart(Vector2 position) {
    if (isLevelFinished || paused) return;
    
    final cellSize = size.x / (cols + 1);
    final offset = _getGridOffset();
    
    int c = ((position.x - offset.x) / cellSize).floor();
    int r = ((position.y - offset.y) / cellSize).floor();
    
    if (r >= 0 && r < rows && c >= 0 && c < cols) {
      final contentID = grid[r][c];
      
      if (contentID != emptyID && contentID != obstacleID) {
        // --- AJUSTE: BLOQUEO DE LÍNEA HECHA ---
        // Si el color ya está en completedPairs, no permitimos iniciar nuevo drag (Monetización/Dificultad)
        if (completedPairs.contains(contentID)) return;

        _playGameSound('pop');
        activeColor = contentID;
        lastR = r; lastC = c;
        
        final center = Vector2(offset.x + c * cellSize + cellSize / 2, offset.y + r * cellSize + cellSize / 2);
        activePath = [center];
        currentDragPosition = position;
        _updateFillPercentage();
        HapticFeedback.lightImpact();
      }
    }
  }

  @override
  void onPanUpdate(DragUpdateInfo info) {
    if (activeColor == null || isLevelFinished || paused) return;
    currentDragPosition = info.eventPosition.widget;

    final cellSize = size.x / (cols + 1);
    final offset = _getGridOffset();
    
    int targetC = ((info.eventPosition.widget.x - offset.x) / cellSize).floor();
    int targetR = ((info.eventPosition.widget.y - offset.y) / cellSize).floor();
    
    if (targetR >= 0 && targetR < rows && targetC >= 0 && targetC < cols) {
      if (targetR != lastR || targetC != lastC) {
        _processMovementStep(targetR, targetC, offset, cellSize);
      }
    }
  }

  void _processMovementStep(int targetR, int targetC, Vector2 offset, double cellSize) {
    int dr = (targetR - lastR!).sign;
    int dc = (targetC - lastC!).sign;

    int nextR = lastR!;
    int nextC = lastC!;

    if (dr != 0) nextR += dr;
    else if (dc != 0) nextC += dc;

    final center = Vector2(offset.x + nextC * cellSize + cellSize / 2, offset.y + nextR * cellSize + cellSize / 2);
    final contentID = grid[nextR][nextC];

    bool isOccupiedByOther = completedPaths.entries.any((e) => e.key != activeColor && e.value.contains(center));
    bool isOtherDot = (contentID != emptyID && contentID != obstacleID && contentID != activeColor);

    if (contentID == obstacleID || isOccupiedByOther || isOtherDot) return;

    if (!activePath.contains(center)) {
      activePath.add(center);
      lastR = nextR; lastC = nextC;
      HapticFeedback.selectionClick();
      
      if (contentID == activeColor && activePath.length > 1) {
        _finishActivePath();
      }
    } else {
      if (activePath.length > 1 && activePath[activePath.length - 2] == center) {
        activePath.removeLast();
        lastR = nextR; lastC = nextC;
      }
    }
    _updateFillPercentage();
  }

  void _finishActivePath() {
    _playGameSound('click');
    completedPairs.add(activeColor!);
    completedPaths[activeColor!] = List.from(activePath);
    _spawnCompletionParticles(activePath.last, SkinService.getColorForId(activeColor!));
    
    _resetDragState();

    if (_checkWinCondition()) _triggerWin();
  }

  bool _checkWinCondition() {
    int totalDots = grid.expand((x) => x).where((id) => id != emptyID && id != obstacleID).length;
    return completedPairs.length == (totalDots ~/ 2);
  }

  void _triggerWin() {
    if (isLevelFinished) return;
    isLevelFinished = true;

    Future.delayed(const Duration(milliseconds: 500), () {
      AdService.showInterstitialWithCounter(() {
        if (onLevelWin != null) onLevelWin!();
      });
    });
  }

  // --- RENDERIZADO ---
  @override
  void render(Canvas canvas) {
    final isDark = themeNotifier.value == ThemeMode.dark;
    canvas.drawRect(size.toRect(), Paint()..color = isDark ? const Color(0xFF121212) : const Color(0xFFF8F8F8));
    
    final cellSize = size.x / (cols + 1);
    final offset = _getGridOffset();
    
    _drawGridLines(canvas, offset, cellSize, isDark);

    for (var entry in completedPaths.entries) {
      _drawCellBackgrounds(canvas, entry.value, SkinService.getColorForId(entry.key).withOpacity(0.12), cellSize, offset);
    }

    if (activePath.isNotEmpty && activeColor != null) {
      _drawCellBackgrounds(canvas, activePath, SkinService.getColorForId(activeColor!).withOpacity(0.08), cellSize, offset);
    }

    if (activeHintPath != null && activeHintColor != null) {
      _drawHintPath(canvas, activeHintPath!, SkinService.getColorForId(activeHintColor!));
    }

    for (var entry in completedPaths.entries) {
      _drawStyledPath(canvas, entry.value, SkinService.getColorForId(entry.key));
    }
    
    if (activePath.isNotEmpty && activeColor != null) {
      _drawActivePathWithPointer(canvas, SkinService.getColorForId(activeColor!));
    }
    
    for (int r = 0; r < rows; r++) {
      for (int c = 0; c < cols; c++) {
        final id = grid[r][c];
        if (id == emptyID) continue;
        final center = Offset(offset.x + c * cellSize + cellSize / 2, offset.y + r * cellSize + cellSize / 2);
        
        if (id == obstacleID) {
          _drawObstacleBlock(canvas, center, cellSize);
        } else {
          _drawDot(canvas, center, SkinService.getColorForId(id), cellSize, id);
        }
      }
    }
    super.render(canvas); 
  }

  void _drawCellBackgrounds(Canvas canvas, List<Vector2> path, Color color, double cellSize, Vector2 offset) {
    final paint = Paint()..color = color;
    for (var point in path) {
      canvas.drawRect(Rect.fromCenter(center: Offset(point.x, point.y), width: cellSize - 2, height: cellSize - 2), paint);
    }
  }

  void _drawDot(Canvas canvas, Offset center, Color color, double cellSize, int colorId) {
    double radius = (cellSize * 0.38); 
    if (activeColor == colorId) radius *= 1.15; 
    
    final sprite = SkinService.getSpriteForId(colorId);
    if (sprite != null) {
      sprite.render(canvas, position: Vector2(center.dx - radius, center.dy - radius), size: Vector2(radius * 2, radius * 2));
    } else {
      canvas.drawCircle(center, radius, Paint()..color = color);
      canvas.drawCircle(center, radius * 0.3, Paint()..color = Colors.white.withOpacity(0.4));
    }
  }

  void _drawStyledPath(Canvas canvas, List<Vector2> points, Color color) {
    if (points.length < 2) return;
    final path = Path()..moveTo(points.first.x, points.first.y);
    for (var i = 1; i < points.length; i++) path.lineTo(points[i].x, points[i].y);
    
    canvas.drawPath(path, Paint()
      ..color = color.withOpacity(0.3)
      ..strokeWidth = 20
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3));

    canvas.drawPath(path, Paint()
      ..color = color
      ..strokeWidth = 12
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round);
  }

  void _drawActivePathWithPointer(Canvas canvas, Color color) {
    if (activePath.isEmpty) return;
    final paint = Paint()
      ..color = color
      ..strokeWidth = 14
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final path = Path()..moveTo(activePath.first.x, activePath.first.y);
    for (var i = 1; i < activePath.length; i++) path.lineTo(activePath[i].x, activePath[i].y);
    
    if (currentDragPosition != null) {
      path.lineTo(currentDragPosition!.x, currentDragPosition!.y);
    }
    canvas.drawPath(path, paint);
  }

  void _drawGridLines(Canvas canvas, Vector2 offset, double cellSize, bool isDark) {
    // --- AJUSTE: LÍNEAS MÁS VISIBLES Y GRUESAS ---
    final paint = Paint()
      ..color = isDark 
        ? Colors.white.withOpacity(0.15) 
        : Colors.black.withOpacity(0.08)
      ..strokeWidth = 2.0; // Grosor aumentado

    for (int i = 0; i <= rows; i++) canvas.drawLine(Offset(offset.x, offset.y + i * cellSize), Offset(offset.x + cols * cellSize, offset.y + i * cellSize), paint);
    for (int j = 0; j <= cols; j++) canvas.drawLine(Offset(offset.x + j * cellSize, offset.y), Offset(offset.x + j * cellSize, offset.y + rows * cellSize), paint);
  }

  void _drawObstacleBlock(Canvas canvas, Offset center, double cellSize) {
    final rect = Rect.fromCenter(center: center, width: cellSize * 0.75, height: cellSize * 0.75);
    canvas.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(8)), Paint()..color = Colors.grey.withOpacity(0.4));
  }

  void _drawHintPath(Canvas canvas, List<Vector2> points, Color color) {
    final path = Path()..moveTo(points.first.x, points.first.y);
    for (var i = 1; i < points.length; i++) path.lineTo(points[i].x, points[i].y);
    canvas.drawPath(path, Paint()
        ..color = color.withOpacity(0.2)
        ..strokeWidth = 24 
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round);
  }

  void _spawnCompletionParticles(Vector2 position, Color color) {
    add(ParticleSystemComponent(
      particle: Particle.generate(count: 15, lifespan: 0.4, generator: (i) => AcceleratedParticle(
        speed: Vector2((Random().nextDouble() - 0.5) * 200, (Random().nextDouble() - 0.5) * 200),
        acceleration: Vector2(0, 400),
        child: ComputedParticle(renderer: (canvas, p) => canvas.drawCircle(Offset.zero, (1.0 - p.progress) * 4, Paint()..color = color.withOpacity(1.0 - p.progress))),
      )),
      position: position,
    ));
  }

  // --- ACCIONES ---
  void useHint() {
    if (isLevelFinished) return;
    List<int> availableColors = levelSolutions.keys.where((c) => !completedPairs.contains(c)).toList();
    if (availableColors.isEmpty) return;
    int chosenColor = availableColors[Random().nextInt(availableColors.length)];
    _playGameSound('pop');
    activeHintColor = chosenColor; 
    activeHintPath = levelSolutions[chosenColor];
    notifyListeners();
    Future.delayed(const Duration(seconds: 3), () { 
      activeHintPath = null; 
      activeHintColor = null;
      notifyListeners();
    });
  }

  void useUndo() {
    if (completedPaths.isNotEmpty && !isLevelFinished) {
      _playGameSound('click');
      int lastID = completedPaths.keys.last;
      completedPaths.remove(lastID);
      completedPairs.remove(lastID);
      _updateFillPercentage();
    }
  }

  @override void onPanEnd(DragEndInfo info) => _resetDragState();
  @override void onPanCancel() => _resetDragState();

  void _resetDragState() {
    activeColor = null;
    activePath.clear();
    currentDragPosition = null;
    lastR = null; lastC = null;
    _updateFillPercentage();
  }
}