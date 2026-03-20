class LevelStatus {
  final int levelNumber;
  final bool isUnlocked;
  final int stars; // 0 a 3

  LevelStatus({
    required this.levelNumber, 
    this.isUnlocked = false, 
    this.stars = 0
  });
}