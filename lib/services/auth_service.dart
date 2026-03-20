import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

class AuthService {
  static final FirebaseAuth _auth = FirebaseAuth.instance;
  static final GoogleSignIn _googleSignIn = GoogleSignIn();

  static Future<void> linkWithGoogle() async {
    try {
      // 1. Iniciar sesión con Google
      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
      if (googleUser == null) return;

      final GoogleSignInAuthentication googleAuth = await googleUser.authentication;

      // 2. Crear la credencial
      final AuthCredential credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      // 3. VINCULAR con el usuario actual (el que tiene las monedas)
      final userCredential = await _auth.currentUser?.linkWithCredential(credential);
      
      print("¡Cuenta vinculada con éxito!: ${userCredential?.user?.email}");
    } on FirebaseAuthException catch (e) {
      if (e.code == 'credential-already-in-use') {
        print("Este correo ya está vinculado a otra cuenta.");
        // Aquí podrías preguntar: "¿Quieres cambiar a esa cuenta?"
      }
    } catch (e) {
      print("Error vinculando: $e");
    }
  }
}