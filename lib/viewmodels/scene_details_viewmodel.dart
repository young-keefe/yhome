import 'package:flutter/foundation.dart';

class SceneDetailsViewModel extends ChangeNotifier {
  String _sceneName = 'Dim Living Room';
  String _sceneDescription = 'Dims the living room lights to prepare for a movie.';

  String get sceneName => _sceneName;
  String get sceneDescription => _sceneDescription;

  void setSceneName(String name) {
    _sceneName = name;
    notifyListeners();
  }

  void setSceneDescription(String description) {
    _sceneDescription = description;
    notifyListeners();
  }
}
