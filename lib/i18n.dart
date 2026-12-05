/// Current UI language: 'my' or 'en'.
String appLang = 'my';

String tr(String my, String en) => appLang == 'en' ? en : my;
