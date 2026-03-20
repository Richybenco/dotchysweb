import 'package:flutter/material.dart';
import 'package:country_picker/country_picker.dart';
import '../services/data_service.dart';
import '../services/store_service.dart'; 
import '../services/audio_service.dart';
import 'game_screen.dart';

class RegistrationDialog extends StatefulWidget {
  const RegistrationDialog({super.key});

  @override
  State<RegistrationDialog> createState() => _RegistrationDialogState();
}

class _RegistrationDialogState extends State<RegistrationDialog> {
  final TextEditingController _nameController = TextEditingController();
  String _selectedCountryCode = "MX"; 
  String _selectedFlag = "🇲🇽";
  bool _isLoading = false;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _handleRegistration() async {
    String typedName = _nameController.text.trim();
    String cleanCountryCode = _selectedCountryCode.trim().toUpperCase();

    if (typedName.length >= 3) {
      setState(() => _isLoading = true);
      AudioService.playClick();

      try {
        // 1. Guardar nombre y país LOCALMENTE
        await DataService.savePlayerName(typedName);
        await DataService.saveCountryCode(cleanCountryCode);

        // 2. Inicializar Usuario en Firebase (Nube)
        // Nota: Asegúrate de que StoreService.checkAndInitUser() esté implementado
        await StoreService.checkAndInitUser();

        // 3. Obtener datos actuales (Ahora los métodos existen en DataService)
        int score = await DataService.getTotalScore();
        int level = await DataService.getUnlockedLevel();
        int coins = await DataService.getCoinsLocal(); 

        // 4. Sincronizar Ranking
        await StoreService.updateGlobalAndSeasonRanking(
          name: typedName,
          totalScore: score,
          maxLevel: level,
          countryCode: cleanCountryCode, 
          coins: coins,
          pointsEarned: 0, 
          levelsGained: 0,
        );

        if (mounted) {
          debugPrint("REGISTRO EXITOSO: $typedName - $cleanCountryCode");
          
          Navigator.pop(context); 
          
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (_) => GameScreen(initialLevel: level)),
          );
        }
      } catch (e) {
        debugPrint("Error en registro: $e");
        if (mounted) {
          setState(() => _isLoading = false);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("Error de conexión: Verifica tu internet"), behavior: SnackBarBehavior.floating),
          );
        }
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("El nombre debe tener al menos 3 caracteres"), behavior: SnackBarBehavior.floating),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    bool isDark = Theme.of(context).brightness == Brightness.dark;

    return AlertDialog(
      backgroundColor: isDark ? const Color(0xFF1A1A2E) : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: isDark ? Colors.blueAccent : Colors.blue, width: 2),
      ),
      title: const Text(
        "REGISTRO DE PILOTO",
        textAlign: TextAlign.center,
        style: TextStyle(
          fontFamily: 'Orbitron',
          fontWeight: FontWeight.bold,
          fontSize: 18,
          color: Colors.blueAccent,
        ),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            "Tu progreso se sincronizará con la nube automáticamente.",
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: Colors.grey),
          ),
          const SizedBox(height: 20),
          
          TextField(
            controller: _nameController,
            maxLength: 12,
            enabled: !_isLoading,
            style: const TextStyle(fontFamily: 'Orbitron', fontSize: 14),
            decoration: InputDecoration(
              hintText: "CODENAME",
              prefixIcon: const Icon(Icons.person, color: Colors.blueAccent),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)),
              counterStyle: const TextStyle(fontSize: 10),
            ),
          ),
          
          const SizedBox(height: 10),

          ListTile(
            onTap: _isLoading ? null : () {
              showCountryPicker(
                context: context,
                showPhoneCode: false,
                countryListTheme: CountryListThemeData(
                  backgroundColor: isDark ? const Color(0xFF1A1A2E) : Colors.white,
                  textStyle: TextStyle(color: isDark ? Colors.white : Colors.black),
                ),
                onSelect: (Country country) {
                  setState(() {
                    _selectedCountryCode = country.countryCode;
                    _selectedFlag = country.flagEmoji;
                  });
                },
              );
            },
            leading: Text(_selectedFlag, style: const TextStyle(fontSize: 24)),
            title: const Text("Región / País", style: TextStyle(fontSize: 14)),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            tileColor: isDark ? Colors.white.withOpacity(0.05) : Colors.black.withOpacity(0.05),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
          ),
        ],
      ),
      actionsAlignment: MainAxisAlignment.center,
      actions: [
        if (!_isLoading)
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("CANCELAR", style: TextStyle(color: Colors.grey)),
          ),
        
        SizedBox(
          width: _isLoading ? 50 : 140,
          child: _isLoading
              ? const Center(child: CircularProgressIndicator(strokeWidth: 3))
              : ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blueAccent,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: _handleRegistration,
                  child: const Text(
                    "REGISTRAR",
                    style: TextStyle(color: Colors.white, fontFamily: 'Orbitron', fontSize: 12),
                  ),
                ),
        ),
      ],
    );
  }
}