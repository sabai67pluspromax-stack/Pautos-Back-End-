/// Where the Flask server is. With `adb reverse tcp:5000 tcp:5000` the phone's own
/// "localhost" is forwarded to your PC through the USB cable.
/// Later you can point it at a real server without editing code:
///   flutter run --dart-define=API_BASE=https://your-server.example
const String apiBase =
    String.fromEnvironment('API_BASE', defaultValue: 'http://127.0.0.1:5000');
