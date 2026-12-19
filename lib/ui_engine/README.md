# Dynamic UI Engine

User-controlled layout customization for Nirjas. Layout is data;
functionality is code. A layout config composes registered
components, binds them to data sources and stable action ids, and
can never execute code or hold essential app data.

## P0 (implemented)

- `ui_node.dart` — versioned JSON schema (`UiProfile` → screens →
  `UiNode` tree: id/type/props/style/children/data_binding/
  actions/visible), validation with size/depth limits, duplicate-id
  rejection, migration hook. Parsing never throws.
- `ui_registry.dart` — `ComponentRegistry` (type → builder),
  `ActionRegistry` (stable action id → handler, params merged at
  dispatch), `DataBindingRegistry` (source → resolver). Unknown
  types/actions/sources are recorded and ignored, never fatal.
- `ui_renderer.dart` — recursive renderer. Built-in constrained
  containers: `layout.column/row/stack/grid/list/accordion/tabs`
  plus `ui.text/heading/divider/spacer`. No absolute positioning,
  by design (responsiveness/accessibility). Generic style seam:
  padding/margin/opacity/widthFraction. `renderSlivers` for
  `CustomScrollView` screens, stable keys per node id.
- `ui_profile_controller.dart` — standalone `ChangeNotifier`
  (scoped rebuilds, not AppState). Persistence: JSON file in app
  documents (`ui_profiles/active_profile.json`, atomic write) +
  SharedPreferences pointer (`ui_engine_active_profile`). Invalid
  stored config falls back to default; missing default sections
  merge back on load; reset clears storage.
- `default_profile.dart` — shipped interface as configuration.
  Home sections: masthead, notices, ticker, hero, mission,
  story_list, explore (actual rendered order; the remote
  ui-config `home_sections` list is legacy and untouched).
- `ui_section_editor.dart` — easy editor: drag-reorder,
  hide/restore switches, reset with confirmation. Immediate
  apply + persist. Entry: Profile → Settings → Home layout.
  Masthead is reorderable but not hideable (edition switcher =
  essential navigation).

Home (`screens/home_screen.dart`) registers its section builders,
action handlers (`edition.switcher.open`, `story.open`,
`mission.step.open`, `home.storyList.toggleMore`, `explore.open`)
and data resolvers, then renders through the engine. Default
profile = pre-engine widgets, order and padding.

## Adding a screen or component (extensibility)

1. Define default nodes for the screen in `default_profile.dart`
   (stable ids, data bindings, action bindings).
2. Register builders/handlers/resolvers in the screen.
3. Render with `UiRenderer` (+ `AnimatedBuilder` on the
   controller). No engine changes needed.

## P1 (implemented): style engine

- `ui_style.dart` — typed, validated `StyleSpec` (schema v2;
  v1 documents migrate, invalid style fields drop with
  warnings). Background (palette token or custom hex),
  user-editable gradients (2–4 stops + direction), text/accent/
  chart colours, typography (bundled family, scale multiplier,
  weight, alignment), shape/corner radius, border, shadow,
  padding/margin/spacing, width/size presets, opacity,
  decorative elements, chart properties (ring thickness, bar
  height, track opacity). Every field optional; absent = token
  default, so the default profile renders exactly as shipped.
  Token colour refs (`token:accent`) resolve against the active
  palette via `UiStyleScope`; hex refs are exact custom colours.
- Renderer applies style generically (decoration, typography
  scope, size, opacity); components registered with
  `consumesStyle: true` (Remember tiles) paint their own
  border/shadow/chart colours from `ctx.style` — never doubled.
- Controller: per-node style set/clear, type replacement
  (id/props/style/bindings/actions preserved), undo/redo
  history, staged editing (live preview; Apply commits +
  persists, Cancel restores prior state), reset per component /
  screen / global.
- `ui_style_editor.dart` — property editor (easy presets +
  advanced panel, hex input, gradient editor, presentation
  replacement options, session undo/redo, Apply/Cancel). This
  is the property-editor foundation, not the P3 visual builder;
  future user-created compositions reuse the same StyleSpec +
  registry.
- Remember section: per-visualization-kind style + presentation
  replacement scoped to the profile `remember` screen (never
  leaks into home/other screens), semantics-guarded (growth
  never becomes a share donut). New kinds `progressBar` and
  `editorialQuote` registered as replacement targets.

## Later phases

P2 profiles + import/export, P3 advanced builder (tree editing,
insert/duplicate/compose), P4 screen expansion, P5 navigation
customization + hardening.
