import 'package:flutter/material.dart';
import '../services/data_service.dart';
import '../services/audio_service.dart';
import '../main.dart'; 
import 'game_screen.dart';

class LevelSelectorScreen extends StatefulWidget {
  const LevelSelectorScreen({super.key});

  @override
  State<LevelSelectorScreen> createState() => _LevelSelectorScreenState();
}

class _LevelSelectorScreenState extends State<LevelSelectorScreen> {
  final int levelBuffer = 12; 

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final isDark = themeNotifier.value == ThemeMode.dark;
    
    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF121212) : Colors.white,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          _buildSliverAppBar(isDark),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(25, 20, 25, 40),
            sliver: FutureBuilder<int>(
              future: DataService.getUnlockedLevel(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
                  return const SliverFillRemaining(
                    child: Center(child: CircularProgressIndicator(color: Colors.blueAccent)),
                  );
                }

                final unlockedUntil = snapshot.data ?? 1;
                int displayCount = ((unlockedUntil + levelBuffer) / 4).ceil() * 4;

                return SliverGrid(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 4,
                    mainAxisSpacing: 20,
                    crossAxisSpacing: 20,
                    childAspectRatio: 1,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final levelNum = index + 1;
                      final isLocked = levelNum > unlockedUntil;

                      return FutureBuilder<int>(
                        future: DataService.getStars(levelNum),
                        builder: (context, starSnapshot) {
                          final stars = starSnapshot.data ?? 0;
                          
                          return TweenAnimationBuilder<double>(
                            tween: Tween(begin: 0.0, end: 1.0),
                            duration: Duration(milliseconds: 300 + ((index % 20) * 30)),
                            curve: Curves.easeOutBack,
                            builder: (context, value, child) {
                              return Transform.scale(
                                scale: value,
                                child: Opacity(
                                  opacity: value,
                                  child: _buildLevelButton(context, levelNum, isLocked, stars, isDark),
                                ),
                              );
                            },
                          );
                        },
                      );
                    },
                    childCount: displayCount,
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSliverAppBar(bool isDark) {
    final titleColor = isDark ? Colors.white : const Color(0xFF1A1A2E);
    final bgColor = isDark ? const Color(0xFF1A1A1A) : const Color(0xFFF8F9FA);

    return SliverAppBar(
      expandedHeight: 160.0,
      pinned: true,
      backgroundColor: isDark ? const Color(0xFF121212) : Colors.white,
      elevation: 0,
      leading: IconButton(
        icon: Icon(Icons.arrow_back_ios_new_rounded, color: titleColor),
        onPressed: () {
          AudioService.playClick();
          Navigator.pop(context);
        },
      ),
      flexibleSpace: FlexibleSpaceBar(
        centerTitle: true,
        title: Text(
          "NIVELES",
          style: TextStyle(
            color: titleColor, 
            fontWeight: FontWeight.w900, 
            letterSpacing: 4, 
            fontSize: 22
          ),
        ),
        background: Container(
          color: bgColor,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned(
                right: -20, top: -20,
                child: Icon(Icons.blur_on_rounded, size: 150, color: Colors.blueAccent.withOpacity(isDark ? 0.1 : 0.05)),
              ),
              Icon(Icons.grid_view_rounded, size: 80, color: Colors.blueAccent.withOpacity(isDark ? 0.1 : 0.05)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLevelButton(BuildContext context, int level, bool isLocked, int stars, bool isDark) {
    final lockedBg = isDark ? Colors.white.withOpacity(0.05) : const Color(0xFFF5F5F7);
    final unlockedBg = isDark ? const Color(0xFF2C2C2C) : Colors.white;
    final levelTextColor = isDark ? Colors.white : const Color(0xFF1A1A2E);
    final borderColor = isLocked 
        ? Colors.transparent 
        : Colors.blueAccent.withOpacity(isDark ? 0.5 : 0.3);

    return GestureDetector(
      onTap: isLocked
          ? () {
              AudioService.playLocked(); 
              // CORRECCIÓN v1.4: Limpiar SnackBars previos para que no se acumulen
              ScaffoldMessenger.of(context).clearSnackBars();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text("¡Llega al nivel $level para desbloquear!", textAlign: TextAlign.center),
                  duration: const Duration(seconds: 1), // Tiempo corto y preciso
                  behavior: SnackBarBehavior.floating,
                  margin: const EdgeInsets.symmetric(horizontal: 50, vertical: 20),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                ),
              );
            }
          : () async {
              AudioService.playPop();
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => GameScreen(initialLevel: level)),
              );
              _refresh();
            },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        decoration: BoxDecoration(
          color: isLocked ? lockedBg : unlockedBg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: borderColor, width: 2),
          boxShadow: isLocked ? [] : [
            BoxShadow(
              color: Colors.blueAccent.withOpacity(isDark ? 0.2 : 0.1), 
              blurRadius: 10, 
              offset: const Offset(0, 4)
            )
          ],
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (isLocked)
              Icon(
                Icons.lock_outline_rounded, 
                color: isDark ? Colors.white24 : Colors.black.withOpacity(0.15), 
                size: 26
              )
            else
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    "$level",
                    style: TextStyle(color: levelTextColor, fontSize: 20, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(3, (i) {
                      return Icon(
                        Icons.star_rounded,
                        size: 10,
                        color: i < stars ? Colors.amber : (isDark ? Colors.white10 : Colors.black.withOpacity(0.05)),
                      );
                    }),
                  )
                ],
              ),
          ],
        ),
      ),
    );
  }
}