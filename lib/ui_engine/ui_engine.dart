/// Universal Dynamic UI Customization Engine (P0 + P1 style).
///
/// Additive architecture: layout configuration (schema), component
/// / action / data registries, recursive renderer, profile
/// controller with safe persistence, default profile, and the
/// easy section editor. Screens migrate one at a time (home
/// first) by registering builders/handlers/resolvers — the engine
/// itself is screen-agnostic.
library;

export 'default_profile.dart';
export 'ui_component_spec.dart';
export 'ui_editing_session.dart';
export 'ui_node.dart';
export 'ui_profile_controller.dart';
export 'ui_registry.dart';
export 'ui_renderer.dart';
export 'ui_section_editor.dart';
export 'ui_style.dart';
export 'ui_style_editor.dart';
export 'design_profile.dart';
export 'ui_profile_store.dart';
export 'ui_profile_transfer.dart';
