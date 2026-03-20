import 'package:flutter/material.dart';
import 'dart:math'; // Importamos esto para usar Random

class GameLoadingScreen extends StatelessWidget {
  const GameLoadingScreen({super.key});

  // Lista de frases cortas y motivadoras
  static const List<String> frases = [
    // --- SET 1 (Originales y Lógica) ---
    "CONECTANDO IDEAS...", "TRAZANDO CAMINOS", "FLUYE CON EL COLOR", "PIENSA EN GRANDE",
    "ENCUENTRA EL ORDEN", "PUNTO A PUNTO", "ESTRATEGIA PURA", "SOLO UN TRAZO MÁS",
    "CREANDO ENLACES", "DOMINA EL TABLERO", "ENFOQUE TOTAL", "SINCRONIZANDO...",
    "SUPERA TU LÍMITE", "COLORES EN ARMONÍA", "EL PRÓXIMO PASO", "VISIÓN CLARA",
    "UNIÓN PERFECTA", "EL ARTE DE CONECTAR", "MENTE EN CALMA", "DESAFÍO ACEPTADO",
    "TRAZOS CON PROPÓSITO", "EL CAMINO ES TUYO", "CADA PUNTO CUENTA", "CONEXIÓN VITAL",
    "GEOMETRÍA MENTAL", "PENSAMIENTO LÓGICO", "CALCULANDO RUTA...", "FLUIDEZ Y COLOR",
    "TU MEJOR MARCA", "LOGRA EL ENLACE", "CÓDIGO DE COLORES", "PASIÓN POR EL JUEGO",
    "EL PODER DEL TRAZO", "SUEÑA EN COLORES", "CONECTA TU MUNDO", "NUEVAS POSIBILIDADES",
    "DETERMINACIÓN", "SOLUCIONES CREATIVAS", "PUENTES DE COLOR", "EL JUEGO DE LA MENTE",
    "CONEXIÓN SIN LÍMITES", "SIGUE EL RITMO", "TU TURNO DE BRILLAR", "LÓGICA EN MOVIMIENTO",
    "DIBUJA TU ÉXITO", "MÁS QUE UN JUEGO", "EL DESTINO SE TRAZA", "PUNTOS DE VISTA",
    "SINERGIA TOTAL", "EQUILIBRIO PERFECTO", "TRAZANDO EL FUTURO", "CONECTA Y GANA",
    "INTUICIÓN ACTIVA", "UN PASO A LA VEZ", "TODO ESTÁ UNIDO", "CREA TU CAMINO",
    "LOGRA EL OBJETIVO", "LA LÓGICA MANDA", "PUNTOS DE LUZ", "MÁXIMA CONCENTRACIÓN",
    "DESCUBRE EL PATRÓN", "TRAZO MAESTRO", "EL SIGUIENTE NIVEL", "PIENSA, LUEGO UNE",
    "UNIVERSO CONECTADO", "COLORES QUE HABLAN", "SINCRONÍA DIVINA", "MUNDO DOTCHYS",
    "PASO FIRME", "CONEXIÓN ESTELAR", "REGLAS DEL JUEGO", "FLUIR ES GANAR",
    "ORDEN EN EL CAOS", "NUEVOS HORIZONTES", "EL PODER DE UNIÓN", "CREA EL ENLACE",
    "VISIÓN 360", "TODO TIENE UN SENTIDO", "PUNTOS COMPARTIDOS", "MENTE MAESTRA",
    "ESENCIA DE COLOR", "TRAZOS INVISIBLES", "EL CAMINO MÁS CORTO", "UNIÓN ES FUERZA",
    "TRAZA LA ESTRATEGIA", "PASIÓN POR LOS PUNTOS", "CONEXIÓN PROFUNDA", "EL VIAJE DEL TRAZO",
    "PENSAR PARA CONECTAR", "LA MAGIA DEL COLOR", "DIBUJA TU DESTINO", "TODO FLUYE",
    "SÉ EL MAESTRO", "EL ENLACE PERFECTO", "PUNTOS DE VICTORIA", "TRAZANDO SUEÑOS",
    "SINCRONÍA TOTAL", "TU PROPIO ESTILO", "EL RETO CONTINÚA", "DOTCHYS TE ESPERA",

    // --- SET 2 (Zen, Motivación y Minimalismo) ---
    "RESPIRA Y TRAZA", "MOMENTO DE CALMA", "PUNTOS INFINITOS", "FLUYE CON DOTCHYS",
    "MENTE DE DIAMANTE", "FOCO Y ACCIÓN", "DIBUJA TU PAZ", "EL COLOR MANDA",
    "CONEXIÓN PURA", "SENCILLAMENTE UNE", "EL PRÓXIMO MOVIMIENTO", "EQUILIBRIO MENTAL",
    "SIN MIEDO AL FALLO", "APRENDE Y CONECTA", "EL CAMINO CORRECTO", "ESPÍRITU GAMER",
    "CONEXIÓN DE ALTA", "PUNTO DE PARTIDA", "RELAJA TU MENTE", "GEOMETRÍA SAGRADA",
    "SOLO CONÉCTALO", "VIBRA EN COLOR", "SÉ AGUA, AMIGO", "TRAZO A TRAZO",
    "MÁXIMO DESEMPEÑO", "CÓDIGO DE VICTORIA", "RITMO Y LÓGICA", "MENTE PROGRESIVA",
    "EL ARTE DEL JUEGO", "SÉ EL PUNTO", "TRAZO DE GENIO", "COLOR Y VIDA",
    "SUEÑO DE PUNTOS", "SINFONÍA DE COLOR", "PIENSA RÁPIDO", "MIRA EL TODO",
    "UNIÓN ESTRATÉGICA", "CAMINO DE LUZ", "REINVENTA EL TRAZO", "TU MENTE VUELA",
    "DESTREZA PURA", "PUNTOS CON ALMA", "DIBUJA EL AHORA", "FUERZA Y COLOR",
    "EL ORIGEN DEL TODO", "LÓGICA BRILLANTE", "SÉ DIFERENTE", "UNE TUS IDEAS",
    "PUNTOS DE CALMA", "ESTRATEGIA ZEN", "COLOR EN MOVIMIENTO", "ALCANZA LA META",
    "DOMINA EL CAMPO", "TRAZANDO LA PAZ", "GEOMETRÍA VIVA", "FLUIR SIN PAUSA",
    "PUNTO CRÍTICO", "CONECTA TU SER", "ENERGÍA POSITIVA", "ESTILO ÚNICO",
    "LOGRA LO IMPOSIBLE", "SÉ EL MEJOR", "EL TRAZO FINAL", "CONEXIÓN ESTELAR",
    "MÁS ALLÁ DEL FIN", "PUNTOS DE FUEGO", "COLOR SIN FIN", "TRAZO DE ORO",
    "VISIÓN DE HALCÓN", "LÓGICA IMPLACABLE", "ORDEN Y PROGRESO", "DIBUJA TU MUNDO",
    "MUNDO ENLACE", "PUNTOS DE PODER", "MÁXIMO ALCANCE", "ESTRATEGIA VIVA",
    "TU MEJOR VERSIÓN", "FLUYE SIN LÍMITE", "CAMINO DEL GUERRERO", "COLORES CLAVE",
    "MUNDO DOTCHYS VIVO", "SÉ EL CAMBIO", "TRAZO DE PLATA", "PUNTOS DE ROCA",
    "MENTE DE ACERO", "CONEXIÓN SUPREMA", "VISIÓN DE FUTURO", "CÓDIGO DOTCHYS",
    "TRAZA TU ÉXITO", "COLOR Y ACCIÓN", "PUNTOS EN RITMO", "FLUIDEZ TOTAL",
    "EL PODER DE UNO", "LOGA EL PUENTE", "PUENTE DE LUZ", "REGLA DE TRES",
    "LÓGICA Y PASIÓN", "UNE TUS SUEÑOS", "PUNTO DE GIRO", "FIN DE CARGA",

    // --- SET 3 (Futurismo, Acción y Sabiduría) ---
    "RECARGANDO LÓGICA", "NIVEL DE ENERGÍA", "SISTEMA ACTIVO", "PUNTOS DE DATOS",
    "REVOLUCIÓN COLOR", "TRAZO GALÁCTICO", "PENSAMIENTO VELOZ", "MÁXIMO NIVEL",
    "ESTRATEGIA DELTA", "PUNTO CERO", "ENLACE NEURONAL", "CÓDIGO ABIERTO",
    "FLUJO DE DATOS", "TRAZO CUÁNTICO", "VISIÓN DIGITAL", "COLORES ALPHA",
    "SIGUIENTE ETAPA", "PUNTO DE INFLEXIÓN", "VECTOR DE ÉXITO", "TRAZO DINÁMICO",
    "LÓGICA BINARIA", "PIENSA EN RED", "MUNDO CONECTADO", "CÉLULAS DE COLOR",
    "NÚCLEO ACTIVO", "POTENCIAL TOTAL", "PUNTOS DE IMPACTO", "CAMINO DEL ÉXITO",
    "TRAZO DE DIAMANTE", "GEOMETRÍA REBELDE", "SÉ EL ENLACE", "MÁXIMA VELOCIDAD",
    "LÓGICA DE HIERRO", "PUNTOS DE DESTINO", "COLOR Y FUERZA", "TRAZO LIBRE",
    "SINERGIA PURA", "MUNDO EN ARMONÍA", "PENSAR ES GANAR", "TRAZO ETERNO",
    "COLOR DE VICTORIA", "PUNTO DE EQUILIBRIO", "VISIÓN MAESTRA", "ORDEN MENTAL",
    "SÉ UN DOTCHY", "PUNTOS DE MAGIA", "TRAZO DIVINO", "LÓGICA SUPREMA",
    "COLORES DEL ALMA", "PUENTE MENTAL", "SÉ LA CONEXIÓN", "PENSAMIENTO ZEN",
    "FLUIDEZ Y ORDEN", "TRAZO CON ALMA", "COLOR DE PAZ", "LÓGICA VIVA",
    "PUNTOS DE VIDA", "ESTRATEGIA ALPHA", "VISIÓN 2020", "TRAZO PERFECTO",
    "CAMINO DEL COLOR", "SÉ EL LÍDER", "PUNTO DE LORE", "LÓGICA PURA",
    "COLORES ACTIVOS", "SISTEMA DOTCHYS", "NODO CENTRAL", "TRAZO MAESTRO",
    "CONECTA EL ÉXITO", "PUNTOS DE GLORIA", "SÉ LA ESTRATEGIA", "COLOR Y MENTE",
    "PIENSA Y TRAZA", "LÓGICA DEL JUEGO", "PUNTO DE UNIÓN", "TRAZO LUMINOSO",
    "CAMINO SEGURO", "SÉ EL CAMPEÓN", "PUNTOS DE SUERTE", "TRAZO DE FUEGO",
    "COLOR ETERNO", "VISIÓN TOTAL", "LÓGICA Y PAZ", "PUNTOS DE LUZ",
    "TRAZO DE VIDA", "CAMINO DE ORO", "SÉ LA DIFERENCIA", "PUNTO DE PODER",
    "COLORES DEL ÉXITO", "TRAZO DEL ALMA", "VISIÓN DE GENIO", "LÓGICA ZEN",
    "PUNTOS DE HONOR", "TRAZO SEGURO", "COLOR Y VIDA", "SÉ EL PUNTO",
    "CONEXIÓN MAESTRA", "TRAZANDO EL HOY", "PUNTOS DE AMOR", "DOTCHYS GO!"
  ];

  @override
  Widget build(BuildContext context) {
    bool isDark = Theme.of(context).brightness == Brightness.dark;

    // Seleccionamos una frase aleatoria cada vez que se entra a la pantalla
    final String fraseAleatoria = frases[Random().nextInt(frases.length)];

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF121212) : Colors.white, 
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TweenAnimationBuilder(
              tween: Tween<double>(begin: 0.8, end: 1.0),
              duration: const Duration(milliseconds: 800),
              curve: Curves.easeOutBack,
              builder: (context, double value, child) {
                return Transform.scale(
                  scale: value,
                  child: Opacity(
                    opacity: value.clamp(0.0, 1.0), 
                    child: child,
                  ),
                );
              },
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isDark ? const Color(0xFF1A1A2E) : Colors.white,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.blueAccent.withOpacity(isDark ? 0.3 : 0.1),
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
            
            Text(
              "DOTCHYS",
              style: TextStyle(
                fontFamily: 'Orbitron',
                fontSize: 24,
                fontWeight: FontWeight.w900,
                letterSpacing: 8,
                color: isDark ? Colors.white : const Color(0xFF1A1A2E),
              ),
            ),
            
            const SizedBox(height: 40),
            
            SizedBox(
              width: 180,
              child: Column(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: LinearProgressIndicator(
                      backgroundColor: isDark ? Colors.white10 : const Color(0xFFF0F2F5),
                      color: Colors.blueAccent,
                      minHeight: 4,
                    ),
                  ),
                  const SizedBox(height: 15),
                  // USAMOS LA FRASE ALEATORIA AQUÍ
                  Text(
                    fraseAleatoria,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: isDark ? Colors.white38 : Colors.black26,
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