import 'package:firebase_auth/firebase_auth.dart';

class AuthService {

  // Create new account using email password method
  Future<String> createAccountWithEmail(String email, String password) async{
    try {
      await FirebaseAuth.instance.createUserWithEmailAndPassword(email: email, password: password);
      return "Account Created";
    } on FirebaseAuthException catch (e) {
      return e.message.toString();
    }
  }

  // Login with email password method
  Future<String> loginWithEmail(String email, String password) async{
    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(email: email, password: password);
      return "Login Successfull";
    } on FirebaseAuthException catch (e) {
      return e.message.toString();
    }
  }

  // Logout the user
  Future logout() async {
    await FirebaseAuth.instance.signOut();
  }


  // Check whether user is sign in or not
  Future<bool> isLoggedIn() async {
    var user = FirebaseAuth.instance.currentUser;
    return user != null;
  }

  // Check Email Verified
  Future<bool> isEmailVerified() async {
    var user = FirebaseAuth.instance.currentUser;
    return user?.emailVerified ?? false;
  }
}