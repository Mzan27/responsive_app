class AppStrings {
  final String lang;
  const AppStrings(this.lang);

  bool get isKm => lang != 'en';

  String t(String km, String en) => isKm ? km : en;
}
