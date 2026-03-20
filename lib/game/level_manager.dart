import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flame/extensions.dart';

class LevelManager {
  final int level;
  late final Random _random;
  
  // Mapa que guarda el ID de la skin y su camino de solución (Vector2 para Flame)
  Map<int, List<Vector2>> solutions = {};

  // IDs Especiales de control interno
  static const int obstacleID = 0;
  static const int emptyID = -1;
  static const int ghostID = -2;
  static const int reservedID = -3;

  LevelManager(this.level) {
    // Usamos el nivel como semilla para que el nivel X siempre sea igual para todos
    _random = Random(level);
  }

  // --- ESCALADO DE GRID DINÁMICO ---
  // Aumenta el tamaño conforme subes de nivel
  int get rows => (5 + (level / 10).floor()).clamp(5, 10);
  int get cols => (5 + (level / 12).floor()).clamp(5, 8);

  // --- DENSIDAD DE PARES ---
  int get targetPairs => (3 + (level / 5).floor()).clamp(3, 10);

  // --- OBSTÁCULOS ---
  int get obstacleCount => (level < 5) ? 0 : (1 + (level / 12).floor()).clamp(1, 5);

  /// Genera la matriz de enteros que representa el nivel.
  List<List<int>> generateGrid(Vector2 offset, double cellSize) {
    List<List<int>> grid;
    int totalAttempts = 0;

    do {
      solutions.clear();
      grid = List.generate(rows, (_) => List<int>.filled(cols, emptyID));
      
      _placeObstacles(grid);

      // Paleta de IDs de skins (asumiendo que tienes 12 esferas/skins disponibles)
      List<int> skinIDs = List.generate(12, (index) => index + 1);
      skinIDs.shuffle(_random);

      _fillGridWithPaths(grid, skinIDs, offset, cellSize);
      totalAttempts++;
      
      // Si fallamos en encontrar suficientes pares, reintentamos hasta 50 veces
    } while (solutions.length < targetPairs && totalAttempts < 50);

    _cleanInternalFlags(grid);
    return grid;
  }

  void _fillGridWithPaths(List<List<int>> grid, List<int> palette, Vector2 offset, double cellSize) {
    int skinIndex = 0;
    
    // Intentamos colocar caminos hasta alcanzar el objetivo
    for (int i = 0; i < 100; i++) { 
      if (solutions.length >= targetPairs) break;

      Point<int>? start = _getSpacedEmptyPoint(grid);
      if (start == null) continue;

      // Longitud mínima del camino para que no sea demasiado fácil
      int minLength = (level < 10) ? 3 : 4;
      List<Point<int>>? path = _findSnakePath(grid, start, minLength);

      if (path != null && path.length >= minLength) {
        int currentSkinID = palette[skinIndex % palette.length];
        
        // Colocamos los puntos inicial y final en el grid
        grid[path.first.x][path.first.y] = currentSkinID;
        grid[path.last.x][path.last.y] = currentSkinID;

        // Marcamos el área alrededor de los puntos para que no queden pegados
        _reserveSpace(grid, path.first);
        _reserveSpace(grid, path.last);

        // Marcamos las celdas del camino como ocupadas (internamente)
        for (int j = 1; j < path.length - 1; j++) {
          grid[path[j].x][path[j].y] = ghostID;
        }

        // Guardamos la solución convertida a coordenadas de pantalla para el Power-up de Pista
        solutions[currentSkinID] = path.map((p) => Vector2(
          offset.x + p.y * cellSize + cellSize / 2,
          offset.y + p.x * cellSize + cellSize / 2
        )).toList();

        skinIndex++;
      }
    }
  }

  void _placeObstacles(List<List<int>> grid) {
    int placed = 0;
    int attempts = 0;
    while (placed < obstacleCount && attempts < 30) {
      int r = _random.nextInt(rows);
      int c = _random.nextInt(cols);
      
      // Evitamos poner obstáculos en los bordes para no bloquear esquinas
      bool isEdge = (r == 0 || r == rows - 1 || c == 0 || c == cols - 1);
      
      if (grid[r][c] == emptyID && !isEdge) {
        grid[r][c] = obstacleID;
        placed++;
      }
      attempts++;
    }
  }

  Point<int>? _getSpacedEmptyPoint(List<List<int>> grid) {
    List<Point<int>> candidates = [];
    for (int r = 0; r < rows; r++) {
      for (int c = 0; c < cols; c++) {
        // Buscamos celdas vacías que no estén reservadas preferiblemente
        if (grid[r][c] == emptyID) {
          candidates.add(Point(r, c));
        }
      }
    }
    if (candidates.isEmpty) return null;
    return candidates[_random.nextInt(candidates.length)];
  }

  void _reserveSpace(List<List<int>> grid, Point<int> p) {
    for (int dr = -1; dr <= 1; dr++) {
      for (int dc = -1; dc <= 1; dc++) {
        int nr = p.x + dr;
        int nc = p.y + dc;
        if (nr >= 0 && nr < rows && nc >= 0 && nc < cols) {
          if (grid[nr][nc] == emptyID) grid[nr][nc] = reservedID;
        }
      }
    }
  }

  List<Point<int>>? _findSnakePath(List<List<int>> grid, Point<int> start, int minLen) {
    List<Point<int>> path = [start];
    Set<Point<int>> visited = {start};
    if (_backtrack(grid, start, path, visited, minLen)) return path;
    return null;
  }

  bool _backtrack(List<List<int>> grid, Point<int> current, List<Point<int>> path, Set<Point<int>> visited, int minLen) {
    // Límite de seguridad para que el camino no use todo el tablero
    if (path.length > (rows * cols) * 0.4) return true;

    List<Point<int>> neighbors = _getValidNeighbors(grid, current);
    neighbors.shuffle(_random);

    for (var next in neighbors) {
      if (!visited.contains(next)) {
        // No permitimos terminar en una zona reservada si el camino es muy corto
        if (grid[next.x][next.y] == reservedID && path.length < minLen - 1) continue;

        visited.add(next);
        path.add(next);
        
        // Marcamos temporalmente para el generador
        int prevValue = grid[next.x][next.y];
        grid[next.x][next.y] = ghostID; 

        // Probabilidad de terminar el camino si ya cumplimos el mínimo
        if (path.length >= minLen && _random.nextDouble() > 0.7) return true;
        // Obligamos a terminar si es muy largo
        if (path.length >= minLen + 4) return true;

        if (_backtrack(grid, next, path, visited, minLen)) return true;

        // Backtrack: Si no funcionó, limpiamos y probamos otro vecino
        grid[next.x][next.y] = prevValue;
        path.removeLast();
        visited.remove(next);
      }
    }
    return false;
  }

  List<Point<int>> _getValidNeighbors(List<List<int>> grid, Point<int> p) {
    List<Point<int>> neighbors = [];
    final directions = [const Point(0, 1), const Point(0, -1), const Point(1, 0), const Point(-1, 0)];
    for (var d in directions) {
      int nr = p.x + d.x;
      int nc = p.y + d.y;
      if (nr >= 0 && nr < rows && nc >= 0 && nc < cols) {
        // Puede moverse a través de celdas vacías o reservadas
        if (grid[nr][nc] == emptyID || grid[nr][nc] == reservedID) {
          neighbors.add(Point(nr, nc));
        }
      }
    }
    return neighbors;
  }

  /// Limpia las banderas internas para que el juego solo vea Empty u Obstacle.
  void _cleanInternalFlags(List<List<int>> grid) {
    for (int r = 0; r < rows; r++) {
      for (int c = 0; c < cols; c++) {
        if (grid[r][c] == ghostID || grid[r][c] == reservedID) {
          grid[r][c] = emptyID;
        }
      }
    }
  }
}