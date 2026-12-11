import 'package:material_ui/material_ui.dart';

/// Paleta de Tailwind que usa la web (slate + indigo y acentos).
abstract final class C {
  static const slate50 = Color(0xFFF8FAFC);
  static const slate100 = Color(0xFFF1F5F9);
  static const slate200 = Color(0xFFE2E8F0);
  static const slate400 = Color(0xFF94A3B8);
  static const slate500 = Color(0xFF64748B);
  static const slate600 = Color(0xFF475569);
  static const slate700 = Color(0xFF334155);
  static const slate800 = Color(0xFF1E293B);
  static const slate900 = Color(0xFF0F172A);

  static const indigo50 = Color(0xFFEEF2FF);
  static const indigo100 = Color(0xFFE0E7FF);
  static const indigo200 = Color(0xFFC7D2FE);
  static const indigo500 = Color(0xFF6366F1);
  static const indigo600 = Color(0xFF4F46E5);
  static const indigo700 = Color(0xFF4338CA);

  static const amber50 = Color(0xFFFFFBEB);
  static const amber100 = Color(0xFFFEF3C7);
  static const amber600 = Color(0xFFD97706);
  static const amber800 = Color(0xFF92400E);

  static const emerald50 = Color(0xFFECFDF5);
  static const emerald100 = Color(0xFFD1FAE5);
  static const emerald400 = Color(0xFF34D399);
  static const emerald800 = Color(0xFF065F46);

  static const red50 = Color(0xFFFEF2F2);
  static const red600 = Color(0xFFDC2626);
  static const red700 = Color(0xFFB91C1C);

  static const orange100 = Color(0xFFFFEDD5);
  static const orange800 = Color(0xFF9A3412);
  static const sky100 = Color(0xFFE0F2FE);
  static const sky800 = Color(0xFF075985);
}

/// `tabular-nums` de Tailwind: los montos no "bailan" al cambiar.
const tabular = [FontFeature.tabularFigures()];

/// `bg-gradient-to-b from-indigo-50 to-slate-50`
const brandGradient = BoxDecoration(
  gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [C.indigo50, C.slate50]),
);

/// Título de sección: `text-sm font-semibold tracking-wide text-slate-500 uppercase`.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          text.toUpperCase(),
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, letterSpacing: 0.6, color: C.slate500),
        ),
      );
}

ThemeData buildTheme() {
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(seedColor: C.indigo600, primary: C.indigo600, surface: C.slate50),
    scaffoldBackgroundColor: C.slate50,
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(bodyColor: C.slate900, displayColor: C.slate900),
    textSelectionTheme: const TextSelectionThemeData(cursorColor: C.indigo600),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      hintStyle: const TextStyle(color: C.slate400),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: C.slate200)),
      enabledBorder:
          OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: C.slate200)),
      focusedBorder:
          OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: C.indigo500)),
    ),
  );
}
