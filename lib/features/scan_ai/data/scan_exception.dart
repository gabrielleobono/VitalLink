/// Erreurs affichables par l'utilisateur lors d'un scan d'ordonnance.
class ScanException implements Exception {
  final String message;

  const ScanException(this.message);

  @override
  String toString() => message;
}
