import 'download_stub.dart'
    if (dart.library.js_interop) 'download_web.dart'
    as impl;

/// Téléchargement d'un fichier généré (export, attestation) depuis le navigateur.
void saveBytes(List<int> bytes, String filename, String mime) =>
    impl.saveBytes(bytes, filename, mime);
