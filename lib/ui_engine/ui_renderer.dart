/// Recursive layout renderer for the Dynamic UI Engine.
///
/// Renders a [UiNode] tree through a [ComponentRegistry]. Built-in
/// container/primitive types (`layout.*`, `ui.*`) are handled here;
/// everything else is delegated to registered builders. Unknown
/// types and invisible nodes render as empty placeholders — a
/// config can never crash rendering (Phase 6).
///
/// Constrained layout only: containers arrange children in flow
/// (column/row/grid/stack/list/accordion/tabs). There is no
/// absolute pixel positioning, by design, so customized layouts
/// stay responsive and accessible (Phase 5).
library;

import 'package:flutter/material.dart';

import 'ui_node.dart';
import 'ui_registry.dart';
import 'ui_style.dart';

/// Built-in type names. Screen components use their own namespaced
/// types (e.g. `home.hero`); future component-library types join
/// these without engine changes.
abstract final class UiTypes {
  static const column = 'layout.column';
  static const row = 'layout.row';
  static const stack = 'layout.stack';
  static const grid = 'layout.grid';
  static const list = 'layout.list';
  static const accordion = 'layout.accordion';
  static const tabs = 'layout.tabs';
  static const text = 'ui.text';
  static const heading = 'ui.heading';
  static const divider = 'ui.divider';
  static const spacer = 'ui.spacer';
}

class UiRenderer {
  final UiEngineRegistries registries;

  /// Non-fatal render problems (unknown types), for reporting.
  final List<String> issues = [];

  UiRenderer(this.registries);

  /// Renders [node] as a regular widget.
  Widget render(BuildContext context, UiNode node) {
    if (!node.visible) return const SizedBox.shrink();
    final widget = _renderVisible(context, node);
    if (registries.components.consumesStyle(node.type)) return widget;
    return _applyStyle(context, node, widget);
  }

  /// Renders a screen root's visible children as slivers, for
  /// screens built on [CustomScrollView] (home today). Each child
  /// keeps a stable key from its node id so reordering moves the
  /// existing element (and its state) instead of rebuilding it.
  List<Widget> renderSlivers(BuildContext context, UiNode root) {
    final children = root.children.isEmpty ? [root] : root.children;
    return [
      for (final child in children)
        if (child.visible)
          SliverToBoxAdapter(
            key: ValueKey('ui-node-${child.id}'),
            child: render(context, child),
          ),
    ];
  }

  Widget _renderVisible(BuildContext context, UiNode node) {
    switch (node.type) {
      case UiTypes.column:
        return Column(
          crossAxisAlignment: _crossAxis(node),
          mainAxisSize: MainAxisSize.min,
          children: _spacedChildren(context, node),
        );
      case UiTypes.row:
        return Row(
          crossAxisAlignment: _crossAxis(node),
          children: [
            for (final c in node.children)
              if (c.visible)
                Flexible(
                  flex: _flexOf(c),
                  child: render(context, c),
                ),
          ],
        );
      case UiTypes.stack:
        return Stack(
          children: [
            for (final c in node.children)
              if (c.visible) render(context, c),
          ],
        );
      case UiTypes.grid:
        final columns = _intProp(node, 'columns', 2);
        return GridView.count(
          crossAxisCount: columns.clamp(1, 6),
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: _spacing(node),
          crossAxisSpacing: _spacing(node),
          children: [
            for (final c in node.children)
              if (c.visible) render(context, c),
          ],
        );
      case UiTypes.list:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: _spacedChildren(context, node),
        );
      case UiTypes.accordion:
        return ExpansionTile(
          title: Text(node.props['title']?.toString() ?? ''),
          children: [
            for (final c in node.children)
              if (c.visible) render(context, c),
          ],
        );
      case UiTypes.tabs:
        final visible = node.children.where((c) => c.visible).toList();
        if (visible.isEmpty) return const SizedBox.shrink();
        return DefaultTabController(
          length: visible.length,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TabBar(
                tabs: [
                  for (final c in visible)
                    Tab(text: c.props['title']?.toString() ?? c.id),
                ],
              ),
              SizedBox(
                height: _doubleProp(node, 'height', 320).clamp(120, 900),
                child: TabBarView(
                  children: [
                    for (final c in visible) render(context, c),
                  ],
                ),
              ),
            ],
          ),
        );
      case UiTypes.text:
        return Text(
          node.props['text']?.toString() ?? '',
          textAlign: node.styleSpec.textAlignValue,
        );
      case UiTypes.heading:
        return Text(
          node.props['text']?.toString() ?? '',
          style: Theme.of(context).textTheme.titleLarge,
          textAlign: node.styleSpec.textAlignValue,
        );
      case UiTypes.divider:
        return const Divider();
      case UiTypes.spacer:
        return SizedBox(
          height: _doubleProp(node, 'height', 16).clamp(0, 240),
          width: node.props['width'] == null
              ? null
              : _doubleProp(node, 'width', 0).clamp(0, 900),
        );
    }

    final builder = registries.components.builderFor(node.type);
    if (builder == null) {
      issues.add('unknown component type: ${node.type} (${node.id})');
      return Semantics(
        label: 'Unavailable section',
        child: SizedBox.shrink(key: ValueKey('ui-unknown-${node.id}')),
      );
    }
    final ctx = UiRenderContext(
      node: node,
      data: registries.data.resolve(context, node.dataBinding),
      style: node.styleSpec,
      colorResolver: UiStyleScope.resolverOf(context),
      dispatch: (event, [runtimeParams = const {}]) {
        final binding = node.actions[event];
        if (binding != null) {
          registries.actions.dispatch(context, binding, runtimeParams);
        }
      },
      dispatchAction: (actionId, [params = const {}]) {
        registries.actions.dispatch(context, UiActionBinding(actionId), params);
      },
      renderChild: (child) => render(context, child),
    );
    return builder(context, ctx);
  }

  List<Widget> _spacedChildren(BuildContext context, UiNode node) {
    final spacing = _spacing(node);
    final visible = node.children.where((c) => c.visible).toList();
    return [
      for (var i = 0; i < visible.length; i++) ...[
        if (i > 0 && spacing > 0) SizedBox(height: spacing),
        render(context, visible[i]),
      ],
    ];
  }

  double _spacing(UiNode node) =>
      (node.styleSpec.spacing ?? _doubleProp(node, 'spacing', 0)).clamp(0, 96);

  int _flexOf(UiNode node) => _intProp(node, 'flex', 1).clamp(1, 12);

  /// Imported props are untrusted data: a wrong-typed or
  /// non-finite number must fall back, never throw a cast error
  /// during rendering.
  double _doubleProp(UiNode node, String key, double fallback) {
    final value = node.props[key];
    return value is num && value.isFinite ? value.toDouble() : fallback;
  }

  int _intProp(UiNode node, String key, int fallback) {
    final value = node.props[key];
    return value is num && value.isFinite ? value.toInt() : fallback;
  }

  CrossAxisAlignment _crossAxis(UiNode node) =>
      switch (node.props['crossAxisAlignment']) {
        'start' => CrossAxisAlignment.start,
        'end' => CrossAxisAlignment.end,
        'center' => CrossAxisAlignment.center,
        _ => CrossAxisAlignment.stretch,
      };

  /// Style wrapper (P1 style engine): resolves the node's
  /// [StyleSpec] over token defaults — background/gradient,
  /// border, radius/shape, shadow, typography scope, spacing,
  /// size, opacity. Each property is independent; unset
  /// properties add no wrapping at all. Default-profile nodes
  /// carry no style, so this is a no-op for the shipped
  /// interface — zero regression by construction.
  Widget _applyStyle(BuildContext context, UiNode node, Widget child) {
    if (node.style.isEmpty) return child;
    final style = node.styleSpec;
    if (style.isEmpty) return child;
    final brightness = Theme.of(context).brightness;
    final resolver = UiStyleScope.resolverOf(context);
    var result = child;

    // Typography scope: colour/family/weight/scale/alignment
    // inherit into descendant Text that does not set them
    // explicitly. fontScale multiplies via TextScaler so system
    // scaling and line heights are preserved (Bengali rule).
    final textColor = style.text(brightness, resolver);
    if (textColor != null ||
        style.fontFamily != null ||
        style.fontWeight != null ||
        style.textAlign != null) {
      result = DefaultTextStyle.merge(
        style: TextStyle(
          color: textColor,
          fontFamily: style.fontFamily,
          fontFamilyFallback:
              style.fontFamily == null ? null : const ['NotoSansBengali'],
          fontWeight: style.fontWeightValue,
        ),
        textAlign: style.textAlignValue,
        child: result,
      );
    }
    if (style.fontScale != null && style.fontScale != 1) {
      final parent = MediaQuery.textScalerOf(context);
      result = MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: UiScaledTextScaler(parent, style.fontScale!),
        ),
        child: result,
      );
    }

    // Surface decoration: fill/gradient, border, radius, shadow
    // — each independently optional.
    final bg = style.background(brightness, resolver);
    final gradient = style.linearGradient(brightness, resolver);
    final border = style.border;
    final borderColor = style.resolveColor(border?.color, brightness, resolver);
    final shadow = style.shadow;
    final shadowColor = style.resolveColor(shadow?.color, brightness, resolver);
    final radius = style.borderRadius;
    final hasDecoration = bg != null ||
        gradient != null ||
        border != null ||
        shadow != null ||
        radius != null;
    if (hasDecoration) {
      result = Container(
        decoration: BoxDecoration(
          color: gradient == null ? bg : null,
          gradient: gradient,
          borderRadius: radius,
          border: border == null || border.style == 'none'
              ? null
              : Border.all(
                  color: borderColor ?? Theme.of(context).colorScheme.outline,
                  width: border.width ?? 1,
                ),
          boxShadow: shadow == null || shadow.enabled == false
              ? null
              : [
                  BoxShadow(
                    color: shadowColor ?? Colors.black.withValues(alpha: 0.25),
                    offset: Offset(shadow.offsetX ?? 0, shadow.offsetY ?? 2),
                    blurRadius: shadow.blur ?? 4,
                  ),
                ],
        ),
        child: radius == null
            ? result
            : ClipRRect(borderRadius: radius, child: result),
      );
    }

    if (style.opacity != null) {
      result = Opacity(opacity: style.opacity!.clamp(0, 1), child: result);
    }
    final widthFraction = style.effectiveWidthFraction;
    if (widthFraction != null && widthFraction < 1) {
      result = FractionallySizedBox(
        widthFactor: widthFraction.clamp(0.1, 1),
        alignment: Alignment.centerLeft,
        child: result,
      );
    }
    final padding = style.paddingInsets;
    if (padding != null) result = Padding(padding: padding, child: result);
    final margin = style.marginInsets;
    if (margin != null) result = Padding(padding: margin, child: result);
    return result;
  }
}
