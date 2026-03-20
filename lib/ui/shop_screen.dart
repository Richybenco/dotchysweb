import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:confetti/confetti.dart';

import '../services/skin_service.dart';
import '../services/audio_service.dart';
import '../services/store_service.dart';
import '../services/coin_packet_service.dart';
import '../main.dart'; // Para acceder a themeNotifier si es necesario

class ShopScreen extends StatefulWidget {
  const ShopScreen({super.key});

  @override
  State<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends State<ShopScreen> {
  final int powerUpPrice = StoreService.pricePowerUp;
  RewardedAd? _rewardedAd;
  bool _isAdLoading = false;
  late ConfettiController _confettiController;

  @override
  void initState() {
    super.initState();
    _loadRewardedAd();
    _confettiController = ConfettiController(duration: const Duration(seconds: 3));

    // Escuchador de compras para feedback visual inmediato
    CoinPacketService.initPurchaseListener(() {
      _celebrate();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("¡TRANSACCIÓN COMPLETADA! 🚀", style: TextStyle(fontFamily: 'Orbitron')),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
          )
        );
      }
    });
  }

  @override
  void dispose() {
    _rewardedAd?.dispose();
    _confettiController.dispose();
    super.dispose();
  }

  // --- LÓGICA DE ANUNCIOS ---
  void _loadRewardedAd() {
    if (_isAdLoading || _rewardedAd != null) return;
    setState(() => _isAdLoading = true);

    RewardedAd.load(
      adUnitId: 'ca-app-pub-3940256099942544/5224354917', // Test ID
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) => setState(() { _rewardedAd = ad; _isAdLoading = false; }),
        onAdFailedToLoad: (error) => setState(() => _isAdLoading = false),
      ),
    );
  }

  void _showAdAndReward(SkinProduct skin, int currentAds) {
    if (_rewardedAd == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("PREPARANDO VIDEO...")));
      _loadRewardedAd();
      return;
    }

    _rewardedAd!.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _rewardedAd = null;
        _loadRewardedAd(); 
      },
    );

    _rewardedAd!.show(onUserEarnedReward: (ad, reward) async {
      bool isUnlocked = await StoreService.watchAdForSkin(skin, currentAds);
      if (mounted) {
        if (isUnlocked) _celebrate();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(isUnlocked ? "¡SKIN DESBLOQUEADA! 🎉" : "¡PROGRESO GUARDADO! 📺"),
            backgroundColor: Colors.blueAccent,
          )
        );
      }
    });
  }

  void _celebrate() {
    _confettiController.play();
    if (soundsNotifier.value) AudioService.playPop(); 
  }

  // --- UI PRINCIPAL ---
  @override
  Widget build(BuildContext context) {
    bool isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF121212) : const Color(0xFFF8F9FA);
    final textColor = isDark ? Colors.white : Colors.black87;

    return Stack(
      alignment: Alignment.topCenter,
      children: [
        StreamBuilder<DocumentSnapshot?>(
          stream: StoreService.getUserDataStream(),
          builder: (context, userSnapshot) {
            final userData = userSnapshot.hasData && userSnapshot.data!.exists 
                ? userSnapshot.data!.data() as Map<String, dynamic> : {};
            
            final String playerName = (userData['name'] ?? 'PILOTO').toString().toUpperCase();
            final int userCoins = (userData['coins'] ?? 0).toInt();
            final Map inventory = userData['inventory'] ?? {};
            final List ownedSkins = inventory['skins'] ?? ['common'];
            final Map adsProgress = userData['ads_watched_for_skin'] ?? {};

            return DefaultTabController(
              length: 3,
              child: Scaffold(
                backgroundColor: bgColor,
                body: NestedScrollView(
                  headerSliverBuilder: (context, innerBoxIsScrolled) => [
                    SliverAppBar(
                      pinned: true,
                      expandedHeight: 240.0,
                      backgroundColor: bgColor,
                      elevation: 0,
                      flexibleSpace: FlexibleSpaceBar(
                        background: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const SizedBox(height: 40),
                            const Text("SUMINISTROS", style: TextStyle(color: Colors.blueAccent, fontSize: 10, letterSpacing: 4, fontWeight: FontWeight.bold, fontFamily: 'Orbitron')),
                            const SizedBox(height: 5),
                            Text(playerName, style: TextStyle(color: textColor, fontSize: 24, fontWeight: FontWeight.w900, fontFamily: 'Orbitron')),
                            const SizedBox(height: 20),
                            _buildCoinCounter(userCoins, isDark),
                          ],
                        ),
                      ),
                      bottom: PreferredSize(
                        preferredSize: const Size.fromHeight(50),
                        child: TabBar(
                          indicatorColor: Colors.blueAccent,
                          labelColor: Colors.blueAccent,
                          unselectedLabelColor: isDark ? Colors.white38 : Colors.black38,
                          labelStyle: const TextStyle(fontFamily: 'Orbitron', fontSize: 10, fontWeight: FontWeight.bold),
                          tabs: const [
                            Tab(text: "SKINS", icon: Icon(Icons.palette_outlined, size: 18)),
                            Tab(text: "ITEMS", icon: Icon(Icons.bolt_rounded, size: 18)),
                            Tab(text: "PACKS", icon: Icon(Icons.shopping_bag_outlined, size: 18)),
                          ],
                        ),
                      ),
                    ),
                  ],
                  body: TabBarView(
                    children: [
                      _buildSkinsTab(isDark, userCoins, ownedSkins, adsProgress),
                      _buildItemsTab(isDark, userCoins, inventory),
                      _buildPacksTab(isDark), 
                    ],
                  ),
                ),
              ),
            );
          },
        ),
        ConfettiWidget(
          confettiController: _confettiController,
          blastDirectionality: BlastDirectionality.explosive,
          numberOfParticles: 20,
          colors: const [Colors.blue, Colors.orange, Colors.white],
        ),
      ],
    );
  }

  // --- COMPONENTES DE TABS ---

  Widget _buildSkinsTab(bool isDark, int coins, List owned, Map adsProgress) {
    return StreamBuilder<List<SkinProduct>>(
      stream: StoreService.getAvailableSkinsStream(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        final skins = snapshot.data!;
        return GridView.builder(
          padding: const EdgeInsets.all(15),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2, childAspectRatio: 0.7, crossAxisSpacing: 12, mainAxisSpacing: 12
          ),
          itemCount: skins.length,
          itemBuilder: (context, index) {
            final skin = skins[index];
            bool isOwned = owned.contains(skin.id);
            bool isEquipped = SkinService.currentSkin == skin.id;
            int adsDone = (adsProgress[skin.id] ?? 0).toInt();

            return _buildShopCard(
              title: skin.name.toUpperCase(),
              imagePath: skin.id == 'common' ? 'assets/images/skins/common/1.png' : "${skin.urlPrefix}1.png",
              isFromNetwork: skin.id != 'common',
              isDark: isDark,
              isOwned: isOwned,
              isEquipped: isEquipped,
              price: skin.price,
              onTap: () {
                if (soundsNotifier.value) AudioService.playClick();
                if (isOwned) {
                  SkinService.setSkin(skin.id);
                  setState(() {}); 
                } else {
                  _showPurchaseDialog(skin, coins, adsDone);
                }
              },
              statusWidget: _buildSkinStatus(isOwned, isEquipped, adsDone, skin),
            );
          },
        );
      }
    );
  }

  Widget _buildItemsTab(bool isDark, int coins, Map inventory) {
    return GridView(
      padding: const EdgeInsets.all(15),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2, childAspectRatio: 0.8, crossAxisSpacing: 12, mainAxisSpacing: 12
      ),
      children: [
        _buildItemCard("hint", "PISTA", Icons.lightbulb_outline_rounded, isDark, coins, inventory),
        _buildItemCard("undo", "DESHACER", Icons.history_rounded, isDark, coins, inventory),
      ],
    );
  }

  Widget _buildPacksTab(bool isDark) {
    return StreamBuilder<List<CoinPacket>>(
      stream: CoinPacketService.getCoinPacksStream(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        return ListView.builder(
          padding: const EdgeInsets.all(15),
          itemCount: snapshot.data!.length,
          itemBuilder: (context, index) {
            final pack = snapshot.data![index];
            return Card(
              color: isDark ? Colors.white.withOpacity(0.05) : Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              margin: const EdgeInsets.only(bottom: 12),
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                leading: const Icon(Icons.stars_rounded, color: Colors.amber, size: 40),
                title: Text(pack.name, style: const TextStyle(fontWeight: FontWeight.bold, fontFamily: 'Orbitron', fontSize: 12)),
                subtitle: Text("${pack.coins} MONEDAS", style: const TextStyle(color: Colors.blueAccent, fontWeight: FontWeight.bold)),
                trailing: ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.green, shape: const StadiumBorder()),
                  onPressed: () => CoinPacketService.buyPack(pack.id),
                  child: Text(pack.price, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                ),
              ),
            );
          },
        );
      }
    );
  }

  // --- WIDGETS REUTILIZABLES ---

  Widget _buildCoinCounter(int coins, bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      decoration: BoxDecoration(
        color: isDark ? Colors.blueAccent.withOpacity(0.1) : Colors.white,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: Colors.blueAccent.withOpacity(0.3), width: 2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.toll_rounded, color: Colors.orangeAccent, size: 24),
          const SizedBox(width: 10),
          Text("$coins", style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 22, fontFamily: 'Orbitron')),
        ],
      ),
    );
  }

  Widget _buildShopCard({
    required String title, required String imagePath, bool isFromNetwork = false,
    required bool isDark, bool isOwned = false, bool isEquipped = false,
    int? count, required int price, required VoidCallback onTap, Widget? statusWidget,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        decoration: BoxDecoration(
          color: isDark ? Colors.white.withOpacity(0.05) : Colors.white,
          borderRadius: BorderRadius.circular(25),
          border: Border.all(color: isEquipped ? Colors.blueAccent : Colors.transparent, width: 3),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10)],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (count != null) Text("STOCK: $count", style: const TextStyle(color: Colors.blueAccent, fontSize: 9, fontWeight: FontWeight.bold, fontFamily: 'Orbitron')),
            const SizedBox(height: 8),
            isFromNetwork 
              ? Image.network(imagePath, height: 60, errorBuilder: (_,__,___) => const Icon(Icons.broken_image))
              : Image.asset(imagePath, height: 60),
            const SizedBox(height: 10),
            Text(title, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, fontFamily: 'Orbitron')),
            const SizedBox(height: 8),
            statusWidget ?? const SizedBox(),
          ],
        ),
      ),
    );
  }

  Widget _buildItemCard(String id, String title, IconData icon, bool isDark, int coins, Map inventory) {
    int count = (inventory[id] ?? 0).toInt();
    return _buildShopCard(
      title: title, 
      imagePath: id == 'hint' ? 'assets/images/ui/hint_icon.png' : 'assets/images/ui/undo_icon.png', // Ajustar rutas
      isDark: isDark, 
      price: powerUpPrice, 
      count: count,
      onTap: () async {
        if (soundsNotifier.value) AudioService.playClick();
        if (coins >= powerUpPrice) {
          await StoreService.buyPowerUp(id, coins);
        } else {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("MONEDAS INSUFICIENTES")));
        }
      },
      statusWidget: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.toll_rounded, color: Colors.orangeAccent, size: 14),
          Text(" $powerUpPrice", style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, fontFamily: 'Orbitron')),
        ],
      )
    );
  }

  Widget _buildSkinStatus(bool isOwned, bool isEquipped, int adsDone, SkinProduct skin) {
    if (isEquipped) return const Text("EQUIPADO", style: TextStyle(color: Colors.blueAccent, fontSize: 10, fontWeight: FontWeight.w900, fontFamily: 'Orbitron'));
    if (isOwned) return const Text("OBTENIDO", style: TextStyle(color: Colors.green, fontSize: 10, fontWeight: FontWeight.bold, fontFamily: 'Orbitron'));
    
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (skin.price > 0) ...[
          const Icon(Icons.toll_rounded, color: Colors.orangeAccent, size: 12),
          Text(" ${skin.price}", style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, fontFamily: 'Orbitron')),
        ],
        if (skin.requiredAds > 0) ...[
          if (skin.price > 0) const Text(" | ", style: TextStyle(color: Colors.grey)),
          const Icon(Icons.play_circle_outline, color: Colors.blueAccent, size: 12),
          Text(" $adsDone/${skin.requiredAds}", style: const TextStyle(fontSize: 10, color: Colors.grey)),
        ],
      ],
    );
  }

  void _showPurchaseDialog(SkinProduct skin, int userCoins, int adsDone) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
        title: Text("DESBLOQUEAR", textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'Orbitron', fontSize: 14)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(skin.name.toUpperCase(), style: const TextStyle(fontWeight: FontWeight.w900, color: Colors.blueAccent)),
            const SizedBox(height: 20),
            if (skin.price > 0) _buildDialogBtn("USAR MONEDAS (${skin.price})", Colors.orangeAccent, Icons.toll, 
                userCoins >= skin.price ? () { Navigator.pop(context); StoreService.buySkin(skin, userCoins); _celebrate(); } : null),
            const SizedBox(height: 10),
            if (skin.requiredAds > 0) _buildDialogBtn("VER VIDEO ($adsDone/${skin.requiredAds})", Colors.blueAccent, Icons.play_arrow, 
                () { Navigator.pop(context); _showAdAndReward(skin, adsDone); }),
          ],
        ),
      ),
    );
  }

  Widget _buildDialogBtn(String label, Color color, IconData icon, VoidCallback? onTap) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        style: ElevatedButton.styleFrom(backgroundColor: color, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15))),
        onPressed: onTap,
        icon: Icon(icon, color: Colors.white),
        label: Text(label, style: const TextStyle(color: Colors.white, fontFamily: 'Orbitron', fontSize: 10)),
      ),
    );
  }
}