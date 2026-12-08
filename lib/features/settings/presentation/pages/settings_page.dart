import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frecu/core/design/fr_theme.dart';
import 'package:frecu/core/design/icons/fr_icons.dart';
import 'package:frecu/core/design/widgets/fr_icon_button.dart';
import 'package:frecu/core/design/widgets/fr_scaffold.dart';
import 'package:frecu/features/account/presentation/widgets/account_settings_group.dart';
import 'package:frecu/features/pro/presentation/widgets/pro_card.dart';
import 'package:frecu/features/settings/domain/entities/preferences.dart';
import 'package:frecu/features/settings/presentation/providers/preferences_provider.dart';
import 'package:frecu/features/settings/presentation/widgets/edit_name_sheet.dart';
import 'package:frecu/features/settings/presentation/widgets/profile_card.dart';
import 'package:frecu/features/settings/presentation/widgets/settings_footer.dart';
import 'package:frecu/features/settings/presentation/widgets/settings_group.dart';
import 'package:frecu/features/settings/presentation/widgets/settings_groups.dart';
import 'package:frecu/i18n/strings.g.dart';

/// Ajustes: nombre visible con su firma, modo de habla por defecto, idioma y
/// tema.
///
/// Cada cambio se guarda en las preferencias; el idioma y el tema cambian
/// toda la app al instante y, si algo no se pudo guardar, avisa y deja lo
/// guardado.
@RoutePage()
class SettingsPage extends ConsumerWidget {
  /// Constructor constante.
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final preferences =
        ref.watch(preferencesProvider).value ?? const Preferences();
    return FrScaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _SettingsAppBar(),
          // Una sola columna corta: se construye entera, también lo que queda
          // bajo el borde.
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(bottom: 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ProfileCard(
                    name: preferences.displayName,
                    onEdit: () => EditNameSheet.show(
                      context,
                      current: preferences.displayName,
                    ),
                  ),
                  const ProCard(),
                  const AccountSettingsSection(),
                  SettingsSectionLabel(t.settings.voice),
                  SettingsTalkModeGroup(preferences),
                  SettingsSectionLabel(t.settings.general),
                  SettingsGeneralGroup(
                    preferences.localePreference,
                    vibration: preferences.vibration,
                  ),
                  SettingsSectionLabel(t.settings.appearance),
                  SettingsThemeGroup(preferences.themePreference),
                  const SizedBox(height: 24),
                  const SettingsFooter(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Cabecera de 60 px: Atrás, el título centrado y un hueco del ancho del
/// botón para centrarlo.
class _SettingsAppBar extends StatelessWidget {
  const _SettingsAppBar();

  @override
  Widget build(BuildContext context) {
    final fr = context.fr;
    return SizedBox(
      height: 60,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            FrIconButton.drawn(
              icon: FrIcons.back,
              semanticLabel: t.settings.back,
              variant: FrIconButtonVariant.ghost,
              onPressed: () => context.router.maybePop(),
            ),
            Expanded(
              child: Text(
                t.settings.title,
                textAlign: TextAlign.center,
                style: fr.type.title.copyWith(
                  color: fr.colors.tx1,
                  fontSize: 16,
                  height: 1,
                  fontWeight: const FontWeight(640),
                  fontVariations: const [
                    FontVariation.weight(640),
                    FontVariation.width(110),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 48),
          ],
        ),
      ),
    );
  }
}
