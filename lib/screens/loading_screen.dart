import 'package:flutter/material.dart';

class GameLoadingScreen extends StatelessWidget {
  const GameLoadingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Usamos el mismo blanco que el inicio de tu degradado en MainMenu
      backgroundColor: Colors.white, 
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Animación de escala para el logo (igual que el menú)
            TweenAnimationBuilder(
              tween: Tween<double>(begin: 0.8, end: 1.0),
              duration: const Duration(milliseconds: 800),
              curve: Curves.easeOutBack,
              builder: (context, double value, child) {
                return Transform.scale(
                  scale: value,
                  child: Opacity(opacity: value, child: child),
                );
              },
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.blueAccent.withOpacity(0.1),
                      blurRadius: 20,
                      spreadRadius: 2,
                    )
                  ],
                ),
                child: ClipOval(
                  child: Image.asset(
                    'assets/icons/icon2.png',
                    width: 100,
                    height: 100,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
            ),
            
            const SizedBox(height: 30),
            
            const Text(
              "DOTCHYS",
              style: TextStyle(
                fontFamily: 'Orbitron', // Importante para mantener la identidad
                fontSize: 24,
                fontWeight: FontWeight.w900,
                letterSpacing: 8,
                color: Color(0xFF1A1A2E), // Tu azul oscuro característico
              ),
            ),
            
            const SizedBox(height: 40),
            
            // Barra de progreso estilizada
            SizedBox(
              width: 180,
              child: Column(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: const LinearProgressIndicator(
                      backgroundColor: Color(0xFFF0F2F5),
                      color: Colors.blueAccent,
                      minHeight: 4,
                    ),
                  ),
                  const SizedBox(height: 15),
                  Text(
                    "CONECTANDO IDEAS...",
                    style: TextStyle(
                      color: Colors.black26,
                      fontSize: 10,
                      letterSpacing: 2,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}