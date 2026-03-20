import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../main.dart'; 
import '../services/data_service.dart';

class LeaderboardScreen extends StatefulWidget {
  const LeaderboardScreen({super.key});

  @override
  State<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends State<LeaderboardScreen> {
  String? _myCountryCode;
  String? _myUid;
  bool _showOnlyMyCountry = false;
  bool _isLoadingInfo = true; 

  // ID de Temporada dinámico (Sincronizado con la lógica de DataService)
  String get _currentSeasonId {
    final now = DateTime.now();
    final year = now.year.toString();
    final month = now.month.toString().padLeft(2, '0');
    final fortnight = now.day <= 15 ? "A" : "B";
    return "${year}_${month}_$fortnight";
  }

  @override
  void initState() {
    super.initState();
    _loadPlayerInfo();
  }

  Future<void> _loadPlayerInfo() async {
    String? uid = FirebaseAuth.instance.currentUser?.uid;
    String? country = await DataService.getCountryCode();
    
    // Si el país es desconocido, intentamos recuperarlo de Firestore
    if (uid != null && (country == "UN" || country == null || country.isEmpty)) {
      try {
        final userDoc = await FirebaseFirestore.instance.collection('users').doc(uid).get();
        if (userDoc.exists) {
          country = userDoc.data()?['countryCode'];
          if (country != null) await DataService.saveCountryCode(country);
        }
      } catch (e) {
        debugPrint("Error recuperando info de país: $e");
      }
    }

    if (mounted) {
      setState(() {
        _myUid = uid;
        _myCountryCode = (country == null || country.isEmpty) ? "MX" : country;
        _isLoadingInfo = false; 
      });
    }
  }

  String _getFlag(String? countryCode) {
    if (countryCode == null || countryCode.isEmpty || countryCode == "UN") return '🌐';
    return countryCode.toUpperCase().replaceAllMapped(
      RegExp(r'[A-Z]'),
      (match) => String.fromCharCode(match.group(0)!.codeUnitAt(0) + 127397),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeNotifier,
      builder: (context, currentMode, child) {
        final isDark = currentMode == ThemeMode.dark;
        
        return DefaultTabController(
          length: 3, 
          child: Scaffold(
            backgroundColor: isDark ? const Color(0xFF1A1A2E) : const Color(0xFFF8F9FA),
            appBar: AppBar(
              title: const Text("RANKING", 
                style: TextStyle(fontFamily: 'Orbitron', fontWeight: FontWeight.bold, fontSize: 18)),
              centerTitle: true,
              backgroundColor: Colors.transparent,
              elevation: 0,
              foregroundColor: isDark ? Colors.white : Colors.black87,
              bottom: TabBar(
                indicatorColor: Colors.blueAccent,
                labelColor: Colors.blueAccent,
                unselectedLabelColor: isDark ? Colors.white54 : Colors.black54,
                labelStyle: const TextStyle(fontFamily: 'Orbitron', fontWeight: FontWeight.bold, fontSize: 10),
                tabs: const [
                  Tab(text: "GLOBAL", icon: Icon(Icons.emoji_events_rounded, size: 18)),
                  Tab(text: "NIVEL", icon: Icon(Icons.trending_up_rounded, size: 18)),
                  Tab(text: "TEMPORADA", icon: Icon(Icons.stars_rounded, size: 18)),
                ],
              ),
            ),
            body: Column(
              children: [
                _buildFilterBar(isDark),
                Expanded(
                  child: _isLoadingInfo 
                    ? const Center(child: CircularProgressIndicator()) 
                    : TabBarView(
                        physics: const BouncingScrollPhysics(), 
                        children: [
                          // GLOBAL: Puntos absolutos históricos
                          _buildRankingTab(isDark, 'score', collection: 'rankings/global/scores'), 
                          // NIVEL: Máximo nivel alcanzado
                          _buildRankingTab(isDark, 'level', collection: 'rankings/global/scores'), 
                          // TEMPORADA: Puntos absolutos de la quincena actual
                          _buildRankingTab(isDark, 'score', collection: 'seasons/$_currentSeasonId/scores', isSeason: true),
                        ],
                      ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildFilterBar(bool isDark) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: isDark ? Colors.white10 : Colors.black12,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Row(
        children: [
          _filterButton("TOP 100", !_showOnlyMyCountry, isDark, false),
          _filterButton("MI PAÍS ${_getFlag(_myCountryCode)}", _showOnlyMyCountry, isDark, true),
        ],
      ),
    );
  }

  Widget _filterButton(String text, bool isSelected, bool isDark, bool isCountryTrigger) {
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _showOnlyMyCountry = isCountryTrigger),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: isSelected ? Colors.blueAccent : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(text, textAlign: TextAlign.center,
            style: TextStyle(fontSize: 10, fontFamily: 'Orbitron', fontWeight: FontWeight.bold,
              color: isSelected ? Colors.white : (isDark ? Colors.white54 : Colors.black54))),
        ),
      ),
    );
  }

  Widget _buildRankingTab(bool isDark, String field, {required String collection, bool isSeason = false}) {
    Query query = FirebaseFirestore.instance.collection(collection);

    if (_showOnlyMyCountry && _myCountryCode != null) {
      query = query.where('countryCode', isEqualTo: _myCountryCode);
    }
    
    query = query.orderBy(field, descending: true).limit(100);

    return Stack(
      children: [
        StreamBuilder<QuerySnapshot>(
          key: ValueKey('list_${_showOnlyMyCountry}_$collection\_$field'),
          stream: query.snapshots(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
            if (snapshot.hasError) return _buildErrorState(isDark, snapshot.error.toString());
            
            final docs = snapshot.data?.docs ?? [];
            if (docs.isEmpty) {
              return Center(
                child: Text(isSeason ? "¡ESTRENA LA TEMPORADA!" : "¡SÉ EL PRIMERO!", 
                  style: const TextStyle(color: Colors.grey, fontFamily: 'Orbitron', fontSize: 12))
              );
            }

            return ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 110),
              itemCount: docs.length,
              itemBuilder: (context, index) {
                final data = docs[index].data() as Map<String, dynamic>;
                // Comprobamos si soy yo por ID de documento o campo uid
                bool isMe = docs[index].id == _myUid || data['uid'] == _myUid;
                
                int displayValue = (data[field] ?? 0).toInt();

                return _buildLeaderboardItem(
                  index + 1, 
                  data['name'] ?? 'Jugador', 
                  displayValue, 
                  (data['level'] ?? 1).toInt(),
                  data['countryCode'] ?? 'UN',
                  isDark,
                  field,
                  isMe: isMe,
                  isSeason: isSeason,
                );
              },
            );
          },
        ),
        _buildMyStickyRank(isDark, field, collection),
      ],
    );
  }

  Widget _buildLeaderboardItem(int rank, String name, int val, int level, String country, bool isDark, String mainField, {bool isMe = false, bool isSeason = false}) {
    int reward = 0;
    // Solo mostramos premios en la pestaña de temporada
    if (isSeason) {
      if (rank == 1) reward = 2000;
      else if (rank == 2) reward = 1250;
      else if (rank == 3) reward = 750;
      else if (rank <= 10) reward = 300;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isMe ? Colors.blueAccent.withOpacity(0.15) : (isDark ? const Color(0xFF2C2C2C) : Colors.white),
        borderRadius: BorderRadius.circular(15),
        border: isMe ? Border.all(color: Colors.blueAccent, width: 1.5) : null,
      ),
      child: Row(
        children: [
          SizedBox(
            width: 35, 
            child: rank <= 3 
              ? Icon(
                  Icons.emoji_events_rounded, 
                  size: 24, 
                  color: rank == 1 ? Colors.amber : (rank == 2 ? const Color(0xFFC0C0C0) : const Color(0xFFCD7F32))
                )
              : Text("#$rank", style: TextStyle(fontFamily: 'Orbitron', fontSize: 12, fontWeight: FontWeight.bold, color: isDark ? Colors.white54 : Colors.black54)),
          ),
          Text(_getFlag(country), style: const TextStyle(fontSize: 18)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, 
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: isDark ? Colors.white : Colors.black87, fontWeight: isMe ? FontWeight.bold : FontWeight.normal)),
                if (reward > 0)
                  Row(
                    children: [
                      const Icon(Icons.monetization_on, color: Colors.amber, size: 12),
                      const SizedBox(width: 4),
                      Text("PREMIO: +$reward", style: const TextStyle(color: Colors.amber, fontSize: 9, fontWeight: FontWeight.bold, fontFamily: 'Orbitron')),
                    ],
                  ),
              ],
            )
          ),
          Text(mainField == 'level' ? "LVL $level" : "$val PTS", 
            style: const TextStyle(fontFamily: 'Orbitron', fontWeight: FontWeight.bold, color: Colors.blueAccent, fontSize: 11)),
        ],
      ),
    );
  }

  Widget _buildMyStickyRank(bool isDark, String field, String collection) {
    Query stickyQuery = FirebaseFirestore.instance.collection(collection);
    if (_showOnlyMyCountry && _myCountryCode != null) {
      stickyQuery = stickyQuery.where('countryCode', isEqualTo: _myCountryCode);
    }

    return Positioned(
      bottom: 0, left: 0, right: 0,
      child: StreamBuilder<QuerySnapshot>(
        key: ValueKey('sticky_${_showOnlyMyCountry}_$collection\_$field'),
        stream: stickyQuery.orderBy(field, descending: true).snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) return const SizedBox();

          final allDocs = snapshot.data!.docs;
          int myRankIndex = allDocs.indexWhere((doc) {
              final d = doc.data() as Map<String, dynamic>;
              return doc.id == _myUid || d['uid'] == _myUid;
          });

          if (myRankIndex == -1) return const SizedBox();
          final myData = allDocs[myRankIndex].data() as Map<String, dynamic>;

          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
            decoration: BoxDecoration(
              color: Colors.blueAccent.withOpacity(0.95),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(25)),
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.3), blurRadius: 10, offset: const Offset(0, -2))],
            ),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  Text("#${myRankIndex + 1}", style: const TextStyle(fontFamily: 'Orbitron', color: Colors.white, fontWeight: FontWeight.bold)),
                  const SizedBox(width: 12),
                  Text(_getFlag(myData['countryCode']), style: const TextStyle(fontSize: 18)),
                  const SizedBox(width: 12),
                  Expanded(child: Text("${myData['name']} (TÚ)", overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold))),
                  Text(field == 'level' ? "LVL ${myData['level']}" : "${myData[field] ?? 0} PTS",
                    style: const TextStyle(fontFamily: 'Orbitron', color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildErrorState(bool isDark, String error) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.sync_problem, color: Colors.orangeAccent, size: 40),
            const SizedBox(height: 10),
            Text(
              "Sincronizando ranking...\nEspera un momento.",
              textAlign: TextAlign.center,
              style: TextStyle(color: isDark ? Colors.white54 : Colors.black54, fontFamily: 'Orbitron', fontSize: 10),
            ),
          ],
        ),
      ),
    );
  }
}