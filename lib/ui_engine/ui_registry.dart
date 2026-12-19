/// Registries for the Dynamic UI Engine: components, actions and
/// data-binding resolvers.
///
/// Everything a layout config can reference must be registered in
/// code. A config can only *compose* registered types, actions and
/// data sources — it can never introduce new behaviour or execute
/// code (Phase 6). Adding a component type or a screen later means
/// registering builders/handlers/resolvers; the engine itself does
/// not change (extensibility non-negotiable).
library;

import 'package:flutter/widgets.dart';

import 'ui_node.dart';
import 'ui_style.dart';

/// What a component builder receives: its node, the resolved data
/// for its binding, and the means to dispatch its bound actions and
/// render its children. Builders never reach into layout config or
/// persistence directly.
class UiRenderContext {
  final UiNode node;

  /// Data resolved from [UiNode.dataBinding], or null.
  final Object? data;

  /// This node's validated style overrides (P1). Empty when the
  /// user has not styled the component — builders then use their
  /// token defaults exactly as before.
  final StyleSpec style;

  /// Palette token resolver from [UiStyleScope], for resolving
  /// `token:` colour refs in [style]. Null when no scope wraps
  /// the subtree (hex refs still resolve).
  final UiColorTokenResolver? colorResolver;

  final void Function(String event, [Map<String, Object?> runtimeParams])
      _dispatch;

  /// Dispatches an action id directly (P3 M4): for components
  /// whose destination is a validated prop (ui.action_row's
  /// `action`), where the binding alone cannot express the
  /// choice. Hosts register only allowlisted ids; unknown ids
  /// are recorded and ignored by [ActionRegistry].
  final void Function(String actionId, [Map<String, Object?> params])
      _dispatchAction;

  /// Renders a child node through the same registry/renderer.
  final Widget Function(UiNode child) renderChild;

  UiRenderContext({
    required this.node,
    required this.data,
    this.style = StyleSpec.empty,
    this.colorResolver,
    required void Function(String, [Map<String, Object?>]) dispatch,
    void Function(String, [Map<String, Object?>])? dispatchAction,
    required this.renderChild,
  })  : _dispatch = dispatch,
        _dispatchAction = dispatchAction ?? ((_, [__ = const {}]) {});

  /// Fires the action bound to [event] on this node, merging
  /// [runtimeParams] (e.g. which story was tapped) over the
  /// binding's static params. No-op if the event is unbound.
  void dispatch(String event,
          [Map<String, Object?> runtimeParams = const {}]) =>
      _dispatch(event, runtimeParams);

  void dispatchAction(String actionId,
          [Map<String, Object?> params = const {}]) =>
      _dispatchAction(actionId, params);

  T? prop<T>(String key) {
    final v = node.props[key];
    return v is T ? v : null;
  }
}

typedef UiComponentBuilder = Widget Function(
    BuildContext context, UiRenderContext ctx);

/// type → builder. Screen code registers its section/component
/// builders; the renderer looks types up here. Unknown types are
/// rendered as a safe placeholder by the renderer, never a crash.
class ComponentRegistry {
  final Map<String, UiComponentBuilder> _builders = {};

  /// Types whose builder consumes [UiRenderContext.style]
  /// itself (e.g. mosaic tiles paint their own border/shadow/
  /// chart colours). The renderer skips its generic style
  /// wrapper for these so decoration is never applied twice.
  final Set<String> _consumesStyle = {};

  void register(String type, UiComponentBuilder builder,
      {bool consumesStyle = false}) {
    _builders[type] = builder;
    if (consumesStyle) {
      _consumesStyle.add(type);
    } else {
      _consumesStyle.remove(type);
    }
  }

  void registerAll(Map<String, UiComponentBuilder> builders,
      {bool consumesStyle = false}) {
    builders.forEach((type, builder) =>
        register(type, builder, consumesStyle: consumesStyle));
  }

  UiComponentBuilder? builderFor(String type) => _builders[type];
  bool has(String type) => _builders.containsKey(type);
  bool consumesStyle(String type) => _consumesStyle.contains(type);
  Set<String> get types => _builders.keys.toSet();
}

/// Handler for a stable action id. Receives merged params (static
/// binding params + runtime params). Handlers live with the screen
/// that owns the functionality; the visual component only names
/// the action.
typedef UiActionHandler = void Function(
    BuildContext context, Map<String, Object?> params);

class ActionRegistry {
  final Map<String, UiActionHandler> _handlers = {};

  /// Unknown action ids dispatched at runtime (for reporting).
  final List<String> unknownDispatches = [];

  void register(String id, UiActionHandler handler) {
    _handlers[id] = handler;
  }

  void registerAll(Map<String, UiActionHandler> handlers) {
    _handlers.addAll(handlers);
  }

  bool has(String id) => _handlers.containsKey(id);
  Set<String> get ids => _handlers.keys.toSet();

  /// Runs the handler for [binding], merging [runtimeParams] over
  /// the binding's static params. Unknown ids are recorded and
  /// ignored — a stale config must never crash the app.
  void dispatch(
    BuildContext context,
    UiActionBinding binding, [
    Map<String, Object?> runtimeParams = const {},
  ]) {
    final handler = _handlers[binding.id];
    if (handler == null) {
      unknownDispatches.add(binding.id);
      return;
    }
    handler(context, {...binding.params, ...runtimeParams});
  }
}

/// Resolves a data-binding source (e.g. `edition.today.stories`)
/// against live app state at render time.
typedef UiDataResolver = Object? Function(
    BuildContext context, UiDataBinding binding);

class DataBindingRegistry {
  final Map<String, UiDataResolver> _resolvers = {};
  final List<String> unknownSources = [];

  void register(String source, UiDataResolver resolver) {
    _resolvers[source] = resolver;
  }

  void registerAll(Map<String, UiDataResolver> resolvers) {
    _resolvers.addAll(resolvers);
  }

  bool has(String source) => _resolvers.containsKey(source);

  Object? resolve(BuildContext context, UiDataBinding? binding) {
    if (binding == null) return null;
    final resolver = _resolvers[binding.source];
    if (resolver == null) {
      unknownSources.add(binding.source);
      return null;
    }
    return resolver(context, binding);
  }
}

/// The three registries a screen hands to the renderer.
class UiEngineRegistries {
  final ComponentRegistry components;
  final ActionRegistry actions;
  final DataBindingRegistry data;

  UiEngineRegistries({
    ComponentRegistry? components,
    ActionRegistry? actions,
    DataBindingRegistry? data,
  })  : components = components ?? ComponentRegistry(),
        actions = actions ?? ActionRegistry(),
        data = data ?? DataBindingRegistry();
}
