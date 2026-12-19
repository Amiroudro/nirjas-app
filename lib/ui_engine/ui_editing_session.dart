/// Editing-session engine (P3 M2): structural operations +
/// transactional builder session on the P2.1 staging stack.
///
/// Two layers:
///  * [UiStructuralOps] — pure, validating operations over a
///    [UiProfile]. Every op checks the spec registry (nesting
///    matrix, singleton, locked, duplicable/hideable, props
///    schema, depth/node caps) *before* producing a new profile,
///    and rejects with a bilingual reason the M3 UI can show as
///    an invalid-destination indicator. The staged tree is
///    therefore always renderable.
///  * [UiEditingSession] — one transactional session over
///    [UiProfileController] staging: begin / stage ops / apply /
///    cancel, session-local undo/redo across structural *and*
///    style edits, change tracking with per-screen dirty marks,
///    screen switching without losing edits, profile switching
///    blocked while open, validation before commit (an invalid
///    tree can never replace the last valid layout), nested
///    sessions isolated by the staging stack, abandoned sessions
///    cancelled on dispose so nothing leaks, and the Android
///    Back contract as reusable logic for the M3 UI.
///
/// No builder screens live here (M3); existing editors keep
/// using the staging stack exactly as before.
library;

import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'ui_component_spec.dart';
import 'ui_node.dart';
import 'ui_profile_controller.dart';
import 'ui_profile_transfer.dart' show canonicalJson;
import 'ui_style.dart';

enum UiEditRejectionCode {
  unknownScreen,
  unknownNode,
  unknownType,
  notImplemented,
  notPlaceable,
  nesting,
  singleton,
  locked,
  notDuplicable,
  notHideable,
  notRemovable,
  rootProtected,
  ownSubtree,
  depthCap,
  nodeCap,
  invalidProps,
  invalidIndex,
  sessionClosed,
  notLoaded,
}

/// Why an operation was refused — shown by M3 indicators.
class UiEditRejection {
  final UiEditRejectionCode code;
  final String messageEn;
  final String messageBn;
  const UiEditRejection(this.code, this.messageEn, this.messageBn);
  @override
  String toString() => '${code.name}: $messageEn';
}

/// Result of one structural/style operation.
class UiEditOutcome {
  final UiProfile? profile;
  final UiEditRejection? rejection;

  /// Id of the affected (or newly created) node.
  final String? nodeId;
  final List<String> warnings;

  const UiEditOutcome.ok(this.profile, {this.nodeId, this.warnings = const []})
      : rejection = null;
  const UiEditOutcome.rejected(this.rejection)
      : profile = null,
        nodeId = null,
        warnings = const [];

  bool get ok => profile != null;
}

UiEditOutcome _reject(UiEditRejectionCode code, String en, String bn) =>
    UiEditOutcome.rejected(UiEditRejection(code, en, bn));

/// Pure structural operations. [clock]/sequence injection makes
/// user-node ids deterministic in tests.
class UiStructuralOps {
  final UiComponentSpecRegistry registry;
  final DateTime Function() _clock;
  int _sequence = 0;

  UiStructuralOps({
    UiComponentSpecRegistry? registry,
    DateTime Function()? clock,
  })  : registry = registry ?? uiSpecRegistry,
        _clock = clock ?? DateTime.now;

  String _nextUserId(String screenId) =>
      newUserNodeId(screenId, _clock(), ++_sequence);

  // --- tree helpers --------------------------------------------

  UiNode? _parentOf(UiNode root, String nodeId) {
    for (final n in root.walk) {
      for (final c in n.children) {
        if (c.id == nodeId) return n;
      }
    }
    return null;
  }

  int _depthOf(UiNode root, String nodeId) {
    int? search(UiNode node, int depth) {
      if (node.id == nodeId) return depth;
      for (final c in node.children) {
        final found = search(c, depth + 1);
        if (found != null) return found;
      }
      return null;
    }

    return search(root, 0) ?? -1;
  }

  int _subtreeDepth(UiNode node) => node.children.isEmpty
      ? 0
      : 1 + node.children.map(_subtreeDepth).reduce((a, b) => a > b ? a : b);

  int _countType(UiNode root, String type) =>
      root.walk.where((n) => n.type == type).length;

  UiProfile _withRoot(UiProfile profile, String screenId, UiNode root) =>
      profile.copyWith(screens: {
        ...profile.screens,
        screenId: UiScreenLayout(screenId, root),
      });

  UiEditOutcome? _screenGuard(UiProfile profile, String screenId) {
    if (profile.screen(screenId) == null) {
      return _reject(
          UiEditRejectionCode.unknownScreen,
          'Screen "$screenId" is not in this profile.',
          'এই স্ক্রিন প্রোফাইলে নেই।');
    }
    return null;
  }

  /// Shared checks for placing [type] under [parent] on a screen.
  UiEditOutcome? _placementGuard(
    String screenId,
    UiNode root,
    UiNode parent,
    UiComponentSpec spec, {
    int addedDepth = 0,
    int addedNodes = 1,
    bool countSingleton = true,
  }) {
    if (!registry.canNest(screenId, parent.type, spec.type)) {
      return _reject(
          UiEditRejectionCode.nesting,
          '"${spec.labelEn}" cannot go inside "${parent.type}".',
          'এই উপাদান ওই জায়গায় বসানো যাবে না।');
    }
    if (countSingleton && spec.singleton && _countType(root, spec.type) >= 1) {
      return _reject(
          UiEditRejectionCode.singleton,
          'Only one "${spec.labelEn}" per screen.',
          'এক স্ক্রিনে একটির বেশি রাখা যাবে না।');
    }
    final parentDepth = _depthOf(root, parent.id);
    if (parentDepth + 1 + addedDepth > kUiBuilderMaxDepth) {
      return _reject(
          UiEditRejectionCode.depthCap,
          'Nested too deeply (max $kUiBuilderMaxDepth).',
          'অতিরিক্ত গভীরে বসানো হয়েছে।');
    }
    if (root.walk.length + addedNodes > kUiBuilderMaxNodesPerScreen) {
      return _reject(UiEditRejectionCode.nodeCap,
          'Too many components on one screen.', 'এক স্ক্রিনে অতিরিক্ত উপাদান।');
    }
    return null;
  }

  UiNode _insertChild(UiNode root, String parentId, UiNode child, int? index) {
    return root.mapNode(parentId, (parent) {
      final children = List<UiNode>.of(parent.children);
      final at = (index ?? children.length).clamp(0, children.length);
      children.insert(at, child);
      return parent.copyWith(children: children);
    });
  }

  // --- operations ----------------------------------------------

  /// Adds a fresh component of [type] under [parentId].
  UiEditOutcome addNode(
    UiProfile profile,
    String screenId, {
    required String parentId,
    required String type,
    int? index,
    Map<String, Object?> props = const {},
  }) {
    final guard = _screenGuard(profile, screenId);
    if (guard != null) return guard;
    final root = profile.screen(screenId)!.root;
    final spec = registry.specFor(type);
    if (spec == null) {
      return _reject(UiEditRejectionCode.unknownType,
          'Unknown component "$type".', 'অজানা উপাদান।');
    }
    if (!spec.implemented) {
      return _reject(UiEditRejectionCode.notImplemented,
          '"${spec.labelEn}" is not available yet.', 'এটি এখনো আসেনি।');
    }
    if (!spec.placeable) {
      return _reject(
          UiEditRejectionCode.notPlaceable,
          '"${spec.labelEn}" cannot be added here.',
          'এটি এখানে যোগ করা যাবে না।');
    }
    final parent = root.findById(parentId);
    if (parent == null) {
      return _reject(UiEditRejectionCode.unknownNode, 'Destination not found.',
          'গন্তব্য পাওয়া যায়নি।');
    }
    final placement = _placementGuard(screenId, root, parent, spec);
    if (placement != null) return placement;
    final warnings = <String>[];
    final cleanProps =
        sanitizeNodeProps(spec, {...spec.defaultProps, ...props}, warnings);
    final node = UiNode(
      id: _nextUserId(screenId),
      type: type,
      props: cleanProps,
      dataBinding: spec.defaultDataSource == null
          ? null
          : UiDataBinding(spec.defaultDataSource!),
      actions: {
        for (final e in spec.defaultActions.entries)
          e.key: UiActionBinding(e.value),
      },
      meta: const {'origin': 'user'},
    );
    return UiEditOutcome.ok(
      _withRoot(profile, screenId, _insertChild(root, parentId, node, index)),
      nodeId: node.id,
      warnings: warnings,
    );
  }

  /// Removes a node. Removing a shipped root child records a
  /// tombstone (`meta.removed_defaults` on the root) so
  /// merge-missing-defaults does not resurrect it on reload;
  /// resetting the screen clears tombstones with the tree.
  UiEditOutcome removeNode(UiProfile profile, String screenId, String nodeId) {
    final guard = _screenGuard(profile, screenId);
    if (guard != null) return guard;
    final root = profile.screen(screenId)!.root;
    if (nodeId == root.id) {
      return _reject(UiEditRejectionCode.rootProtected,
          'The screen itself cannot be removed.', 'স্ক্রিনটি সরানো যাবে না।');
    }
    final node = root.findById(nodeId);
    if (node == null) {
      return _reject(UiEditRejectionCode.unknownNode, 'Component not found.',
          'উপাদান পাওয়া যায়নি।');
    }
    final spec = registry.specFor(node.type);
    if (spec != null && spec.locked) {
      return _reject(UiEditRejectionCode.locked, '"${spec.labelEn}" must stay.',
          'এটি থাকতেই হবে।');
    }
    if (spec != null && !spec.removable) {
      return _reject(UiEditRejectionCode.notRemovable,
          '"${spec.labelEn}" cannot be removed.', 'এটি সরানো যাবে না।');
    }
    final parent = _parentOf(root, nodeId)!;
    var next = root.mapNode(
      parent.id,
      (p) => p.copyWith(children: [
        for (final c in p.children)
          if (c.id != nodeId) c
      ]),
    );
    if (parent.id == root.id && !isUserNodeId(nodeId)) {
      final existing = next.meta['removed_defaults'];
      final tombstones = <String>{
        if (existing is List)
          for (final v in existing)
            if (v is String) v,
        nodeId,
      };
      next = next.copyWith(meta: {
        ...next.meta,
        'removed_defaults': tombstones.toList()..sort(),
      });
    }
    return UiEditOutcome.ok(_withRoot(profile, screenId, next), nodeId: nodeId);
  }

  /// Reorders within one container (ReorderableListView index
  /// semantics, matching the existing controller reorder).
  UiEditOutcome reorderNode(
    UiProfile profile,
    String screenId, {
    required String parentId,
    required int oldIndex,
    required int newIndex,
  }) {
    final guard = _screenGuard(profile, screenId);
    if (guard != null) return guard;
    final root = profile.screen(screenId)!.root;
    final parent = root.findById(parentId);
    if (parent == null) {
      return _reject(UiEditRejectionCode.unknownNode, 'Container not found.',
          'ধারক পাওয়া যায়নি।');
    }
    if (oldIndex < 0 || oldIndex >= parent.children.length) {
      return _reject(UiEditRejectionCode.invalidIndex, 'Nothing to move there.',
          'সেখানে সরানোর কিছু নেই।');
    }
    final next = root.mapNode(parentId, (p) {
      final children = List<UiNode>.of(p.children);
      var target = newIndex;
      if (target > oldIndex) target -= 1;
      target = target.clamp(0, children.length - 1);
      children.insert(target, children.removeAt(oldIndex));
      return p.copyWith(children: children);
    });
    return UiEditOutcome.ok(_withRoot(profile, screenId, next),
        nodeId: parent.children[oldIndex].id);
  }

  /// Moves a node to another container (or position).
  UiEditOutcome moveNode(
    UiProfile profile,
    String screenId, {
    required String nodeId,
    required String newParentId,
    int? index,
  }) {
    final guard = _screenGuard(profile, screenId);
    if (guard != null) return guard;
    final root = profile.screen(screenId)!.root;
    if (nodeId == root.id) {
      return _reject(UiEditRejectionCode.rootProtected,
          'The screen itself cannot be moved.', 'স্ক্রিনটি সরানো যাবে না।');
    }
    final node = root.findById(nodeId);
    final newParent = root.findById(newParentId);
    if (node == null || newParent == null) {
      return _reject(
          UiEditRejectionCode.unknownNode,
          'Component or destination not found.',
          'উপাদান বা গন্তব্য পাওয়া যায়নি।');
    }
    if (node.findById(newParentId) != null) {
      return _reject(
          UiEditRejectionCode.ownSubtree,
          'A component cannot go inside itself.',
          'উপাদান নিজের ভিতরে যাবে না।');
    }
    final spec = registry.specFor(node.type);
    if (spec == null) {
      return _reject(UiEditRejectionCode.unknownType,
          'Unknown component "${node.type}".', 'অজানা উপাদান।');
    }
    // Singleton count excludes the moving node itself.
    final placement = _placementGuard(screenId, root, newParent, spec,
        addedDepth: _subtreeDepth(node), addedNodes: 0, countSingleton: false);
    if (placement != null) return placement;
    final oldParent = _parentOf(root, nodeId)!;
    var next = root.mapNode(
      oldParent.id,
      (p) => p.copyWith(children: [
        for (final c in p.children)
          if (c.id != nodeId) c
      ]),
    );
    next = _insertChild(next, newParentId, node, index);
    return UiEditOutcome.ok(_withRoot(profile, screenId, next), nodeId: nodeId);
  }

  /// Duplicates a node (deep copy, fresh user ids,
  /// `meta.duplicate_of` on every copied node). Singleton or
  /// non-duplicable types — anywhere in the subtree — reject.
  UiEditOutcome duplicateNode(
    UiProfile profile,
    String screenId,
    String nodeId, {
    int? index,
  }) {
    final guard = _screenGuard(profile, screenId);
    if (guard != null) return guard;
    final root = profile.screen(screenId)!.root;
    if (nodeId == root.id) {
      return _reject(
          UiEditRejectionCode.rootProtected,
          'The screen itself cannot be duplicated.',
          'স্ক্রিনটির অনুলিপি হবে না।');
    }
    final node = root.findById(nodeId);
    if (node == null) {
      return _reject(UiEditRejectionCode.unknownNode, 'Component not found.',
          'উপাদান পাওয়া যায়নি।');
    }
    for (final n in node.walk) {
      final s = registry.specFor(n.type);
      if (s == null || !s.implemented) {
        return _reject(UiEditRejectionCode.unknownType,
            'Unknown component "${n.type}".', 'অজানা উপাদান।');
      }
      if (s.locked || !s.duplicable || s.singleton) {
        return _reject(
            UiEditRejectionCode.notDuplicable,
            '"${s.labelEn}" cannot be duplicated.',
            'এটির অনুলিপি করা যাবে না।');
      }
    }
    final parent = _parentOf(root, nodeId)!;
    final spec = registry.specFor(node.type)!;
    final placement = _placementGuard(screenId, root, parent, spec,
        addedDepth: _subtreeDepth(node),
        addedNodes: node.walk.length,
        countSingleton: false);
    if (placement != null) return placement;

    UiNode copy(UiNode n) => UiNode(
          id: _nextUserId(screenId),
          type: n.type,
          props: Map.of(n.props),
          style: Map.of(n.style),
          children: [for (final c in n.children) copy(c)],
          dataBinding: n.dataBinding,
          actions: Map.of(n.actions),
          visible: n.visible,
          meta: {...n.meta, 'origin': 'user', 'duplicate_of': n.id},
        );
    final duplicated = copy(node);
    final at = index ?? parent.children.indexWhere((c) => c.id == nodeId) + 1;
    return UiEditOutcome.ok(
      _withRoot(
          profile, screenId, _insertChild(root, parent.id, duplicated, at)),
      nodeId: duplicated.id,
    );
  }

  /// Hide/restore. Locked or non-hideable types reject hiding.
  UiEditOutcome setNodeVisible(
      UiProfile profile, String screenId, String nodeId, bool visible) {
    final guard = _screenGuard(profile, screenId);
    if (guard != null) return guard;
    final root = profile.screen(screenId)!.root;
    final node = root.findById(nodeId);
    if (node == null) {
      return _reject(UiEditRejectionCode.unknownNode, 'Component not found.',
          'উপাদান পাওয়া যায়নি।');
    }
    final spec = registry.specFor(node.type);
    if (!visible && spec != null && (spec.locked || !spec.hideable)) {
      return _reject(UiEditRejectionCode.notHideable,
          '"${spec.labelEn}" must stay visible.', 'এটি লুকানো যাবে না।');
    }
    final next = root.mapNode(nodeId, (n) => n.copyWith(visible: visible));
    return UiEditOutcome.ok(_withRoot(profile, screenId, next), nodeId: nodeId);
  }

  /// Merges validated props into a node (schema-checked;
  /// unknown keys drop with warnings, values clamp).
  UiEditOutcome setNodeProps(
    UiProfile profile,
    String screenId,
    String nodeId,
    Map<String, Object?> props,
  ) {
    final guard = _screenGuard(profile, screenId);
    if (guard != null) return guard;
    final root = profile.screen(screenId)!.root;
    final node = root.findById(nodeId);
    if (node == null) {
      return _reject(UiEditRejectionCode.unknownNode, 'Component not found.',
          'উপাদান পাওয়া যায়নি।');
    }
    final spec = registry.specFor(node.type);
    if (spec == null) {
      return _reject(UiEditRejectionCode.unknownType,
          'Unknown component "${node.type}".', 'অজানা উপাদান।');
    }
    final warnings = <String>[];
    final clean = sanitizeNodeProps(spec, {...node.props, ...props}, warnings);
    final next = root.mapNode(nodeId, (n) => n.copyWith(props: clean));
    return UiEditOutcome.ok(_withRoot(profile, screenId, next),
        nodeId: nodeId, warnings: warnings);
  }

  /// Sets a node's style map (validated through StyleSpec;
  /// invalid fields drop with warnings).
  UiEditOutcome setNodeStyle(
    UiProfile profile,
    String screenId,
    String nodeId,
    Map<String, Object?> style,
  ) {
    final guard = _screenGuard(profile, screenId);
    if (guard != null) return guard;
    final root = profile.screen(screenId)!.root;
    if (root.findById(nodeId) == null) {
      return _reject(UiEditRejectionCode.unknownNode, 'Component not found.',
          'উপাদান পাওয়া যায়নি।');
    }
    final issues = <UiConfigIssue>[];
    final clean = StyleSpec.parse(style, issues, nodeId: nodeId).toJson();
    final next = root.mapNode(nodeId, (n) => n.copyWith(style: clean));
    return UiEditOutcome.ok(_withRoot(profile, screenId, next),
        nodeId: nodeId, warnings: [for (final i in issues) i.message]);
  }
}

enum UiSessionChangeKind { structural, style, undo, redo }

/// One recorded session edit (change tracking for M3).
class UiSessionChange {
  final UiSessionChangeKind kind;
  final String screenId;
  final String? nodeId;
  final String descriptionEn;
  final String descriptionBn;
  const UiSessionChange({
    required this.kind,
    required this.screenId,
    this.nodeId,
    required this.descriptionEn,
    required this.descriptionBn,
  });
}

/// Android Back contract (M3 renders the dialog):
/// clean session exits; dirty session asks Apply/Discard/Stay.
/// No silent discard anywhere.
enum UiBackDecision { exit, confirmDiscard }

enum UiBackChoice { apply, discard, stay }

enum UiBackOutcome { exited, stayed, applyRejected }

const String kUiBackConfirmEn = 'Apply your changes before leaving?';
const String kUiBackConfirmBn = 'বের হওয়ার আগে পরিবর্তনগুলো প্রয়োগ করবেন?';

class UiSessionApplyResult {
  final bool applied;
  final List<UiTreeIssue> issues;
  const UiSessionApplyResult.ok()
      : applied = true,
        issues = const [];
  const UiSessionApplyResult.rejected(this.issues) : applied = false;
}

/// One transactional builder editing session. See library doc.
///
/// Lifecycle: [begin] (awaits load, pushes staging) → ops stage
/// into the controller (preview reads `controller.profile` /
/// [profile]) → [apply] validates then commits as one undo entry
/// + one serialized persist, or [cancel] restores the exact
/// pre-session profile (deleting any in-session fork). [dispose]
/// without apply cancels — abandoned changes never leak.
class UiEditingSession extends ChangeNotifier {
  final UiProfileController controller;
  final UiStructuralOps ops;
  final UiComponentSpecRegistry registry;

  static const int historyCap = 50;

  bool _open = false;
  String _currentScreen = 'home';
  late UiProfile _startProfile;
  String _startFingerprint = '';
  Map<String, String> _startScreenFingerprints = const {};

  final List<({UiProfile snapshot, UiSessionChange change})> _undoStack = [];
  final List<({UiProfile snapshot, UiSessionChange change})> _redoStack = [];
  final List<UiSessionChange> _changes = [];
  String? _lastCoalesceKey;
  bool Function()? _previousGuard;

  UiEditingSession._(this.controller, this.ops, this.registry);

  /// Begins a session, waiting for profile load first so edits
  /// can never snapshot the default and be overwritten by (or
  /// overwrite) the loaded active profile. Safe to nest: an
  /// inner session stages inside the outer one; inner Cancel
  /// restores only the inner snapshot, outer Cancel still
  /// discards everything including inner-applied edits.
  static Future<UiEditingSession> begin(
    UiProfileController controller, {
    UiStructuralOps? ops,
    UiComponentSpecRegistry? registry,
    String initialScreen = 'home',
  }) async {
    // Nested begin: already inside a session, so the load state
    // is settled — never re-run load over staged edits (a failed
    // load retries on ensureLoaded and would reset the profile).
    if (!controller.isStaging) await controller.ensureLoaded();
    final reg = registry ?? uiSpecRegistry;
    final session = UiEditingSession._(
        controller, ops ?? UiStructuralOps(registry: reg), reg);
    session._currentScreen = initialScreen;
    session._startProfile = controller.profile;
    session._startFingerprint = session._fingerprint(controller.profile);
    session._startScreenFingerprints = {
      for (final e in controller.profile.screens.entries)
        e.key: canonicalJson(e.value.root.toJson()),
    };
    controller.beginStaging();
    session._open = true;
    // Block profile switching while open (chain any outer
    // session's guard so nesting cannot unblock the parent).
    session._previousGuard = controller.profileSwitchGuard;
    controller.profileSwitchGuard = () =>
        !session._open &&
        (session._previousGuard == null || session._previousGuard!());
    return session;
  }

  bool get isOpen => _open;
  UiProfile get profile => controller.profile;

  /// Exact pre-session profile (what Cancel restores).
  UiProfile get startProfile => _startProfile;
  String get currentScreen => _currentScreen;
  List<UiSessionChange> get changes => List.unmodifiable(_changes);
  bool get canUndo => _undoStack.isNotEmpty;
  bool get canRedo => _redoStack.isNotEmpty;

  String _fingerprint(UiProfile p) => canonicalJson({
        'screens': {
          for (final e in p.screens.entries) e.key: e.value.root.toJson(),
        },
        'theme_overrides': p.themeOverrides,
      });

  /// True when staged content differs from session start
  /// (identity/timestamps excluded: forking alone is not dirty).
  bool get isDirty => _open && _fingerprint(profile) != _startFingerprint;

  /// Screens whose staged tree differs from session start —
  /// M3 dirty markers. Screen switching preserves all of them:
  /// the profile, not the screen, is the unit of Apply.
  Set<String> get dirtyScreens {
    if (!_open) return const {};
    final dirty = <String>{};
    for (final e in profile.screens.entries) {
      if (_startScreenFingerprints[e.key] !=
          canonicalJson(e.value.root.toJson())) {
        dirty.add(e.key);
      }
    }
    for (final id in _startScreenFingerprints.keys) {
      if (!profile.screens.containsKey(id)) dirty.add(id);
    }
    return dirty;
  }

  /// Switches the screen being edited. Staged edits on every
  /// screen are preserved; returns the dirty set for markers.
  Set<String> switchScreen(String screenId) {
    _currentScreen = screenId;
    notifyListeners();
    return dirtyScreens;
  }

  UiEditOutcome _stage(
    UiEditOutcome outcome,
    UiSessionChange change, {
    String? coalesceKey,
  }) {
    if (!_open) {
      return _reject(UiEditRejectionCode.sessionClosed,
          'This editing session is closed.', 'এই সম্পাদনা অধিবেশন বন্ধ।');
    }
    if (!outcome.ok) return outcome;
    final coalesce = coalesceKey != null && coalesceKey == _lastCoalesceKey;
    if (!coalesce) {
      _undoStack.add((snapshot: profile, change: change));
      if (_undoStack.length > historyCap) _undoStack.removeAt(0);
    }
    _lastCoalesceKey = coalesceKey;
    _redoStack.clear();
    if (!controller.stageEdit(outcome.profile!)) {
      return _reject(UiEditRejectionCode.sessionClosed,
          'This editing session is closed.', 'এই সম্পাদনা অধিবেশন বন্ধ।');
    }
    _changes.add(change);
    notifyListeners();
    return outcome;
  }

  UiSessionChange _change(UiSessionChangeKind kind, String screenId,
          String? nodeId, String en, String bn) =>
      UiSessionChange(
          kind: kind,
          screenId: screenId,
          nodeId: nodeId,
          descriptionEn: en,
          descriptionBn: bn);

  // --- staged operations (mirror UiStructuralOps) --------------

  UiEditOutcome addNode(String screenId,
      {required String parentId,
      required String type,
      int? index,
      Map<String, Object?> props = const {}}) {
    final outcome = ops.addNode(profile, screenId,
        parentId: parentId, type: type, index: index, props: props);
    return _stage(
        outcome,
        _change(UiSessionChangeKind.structural, screenId, outcome.nodeId,
            'Added $type', 'উপাদান যোগ হয়েছে'));
  }

  UiEditOutcome removeNode(String screenId, String nodeId) {
    final outcome = ops.removeNode(profile, screenId, nodeId);
    return _stage(
        outcome,
        _change(UiSessionChangeKind.structural, screenId, nodeId,
            'Removed component', 'উপাদান সরানো হয়েছে'));
  }

  UiEditOutcome reorderNode(String screenId,
      {required String parentId,
      required int oldIndex,
      required int newIndex}) {
    final outcome = ops.reorderNode(profile, screenId,
        parentId: parentId, oldIndex: oldIndex, newIndex: newIndex);
    return _stage(
        outcome,
        _change(UiSessionChangeKind.structural, screenId, outcome.nodeId,
            'Reordered', 'ক্রম বদলেছে'));
  }

  UiEditOutcome moveNode(String screenId,
      {required String nodeId, required String newParentId, int? index}) {
    final outcome = ops.moveNode(profile, screenId,
        nodeId: nodeId, newParentId: newParentId, index: index);
    return _stage(
        outcome,
        _change(UiSessionChangeKind.structural, screenId, nodeId,
            'Moved component', 'উপাদান সরানো হয়েছে'));
  }

  UiEditOutcome duplicateNode(String screenId, String nodeId, {int? index}) {
    final outcome = ops.duplicateNode(profile, screenId, nodeId, index: index);
    return _stage(
        outcome,
        _change(UiSessionChangeKind.structural, screenId, outcome.nodeId,
            'Duplicated component', 'অনুলিপি তৈরি হয়েছে'));
  }

  UiEditOutcome setNodeVisible(String screenId, String nodeId, bool visible) {
    final outcome = ops.setNodeVisible(profile, screenId, nodeId, visible);
    return _stage(
        outcome,
        _change(
            UiSessionChangeKind.structural,
            screenId,
            nodeId,
            visible ? 'Shown component' : 'Hidden component',
            visible ? 'উপাদান দেখানো হয়েছে' : 'উপাদান লুকানো হয়েছে'));
  }

  UiEditOutcome setNodeProps(
      String screenId, String nodeId, Map<String, Object?> props) {
    final outcome = ops.setNodeProps(profile, screenId, nodeId, props);
    return _stage(
        outcome,
        _change(UiSessionChangeKind.structural, screenId, nodeId,
            'Changed properties', 'বৈশিষ্ট্য বদলেছে'));
  }

  /// Style edit; pass a stable [coalesceKey] during a slider
  /// drag so the whole drag is one undo step.
  UiEditOutcome setNodeStyle(
      String screenId, String nodeId, Map<String, Object?> style,
      {String? coalesceKey}) {
    final outcome = ops.setNodeStyle(profile, screenId, nodeId, style);
    return _stage(
        outcome,
        _change(UiSessionChangeKind.style, screenId, nodeId, 'Changed style',
            'স্টাইল বদলেছে'),
        coalesceKey: coalesceKey);
  }

  /// Stages a whole profile produced elsewhere (e.g. an inner
  /// editor). Still validated at [apply]; invalid content can
  /// be staged for preview but can never commit.
  UiEditOutcome stageProfile(UiProfile next, {String screenId = 'home'}) {
    return _stage(
        UiEditOutcome.ok(next),
        _change(UiSessionChangeKind.structural, screenId, null, 'Edited layout',
            'কাঠামো বদলেছে'));
  }

  // --- undo / redo inside the session --------------------------

  bool undo() {
    if (!_open || _undoStack.isEmpty) return false;
    final entry = _undoStack.removeLast();
    _redoStack.add((snapshot: profile, change: entry.change));
    _lastCoalesceKey = null;
    if (!controller.restoreStaged(entry.snapshot)) return false;
    _changes.add(_change(UiSessionChangeKind.undo, _currentScreen,
        entry.change.nodeId, 'Undo', 'আগের অবস্থায় ফেরা'));
    notifyListeners();
    return true;
  }

  bool redo() {
    if (!_open || _redoStack.isEmpty) return false;
    final entry = _redoStack.removeLast();
    _undoStack.add((snapshot: profile, change: entry.change));
    _lastCoalesceKey = null;
    if (!controller.restoreStaged(entry.snapshot)) return false;
    _changes.add(_change(UiSessionChangeKind.redo, _currentScreen,
        entry.change.nodeId, 'Redo', 'আবার প্রয়োগ'));
    notifyListeners();
    return true;
  }

  // --- commit / rollback ----------------------------------------

  /// Validates the staged profile: spec tree validation for
  /// every screen plus a parse round-trip. Empty = committable.
  List<UiTreeIssue> validateStaged() {
    final issues = <UiTreeIssue>[];
    for (final entry in profile.screens.entries) {
      issues.addAll(
          validateUiTree(entry.key, entry.value.root, registry: registry));
    }
    final roundTrip =
        parseUiProfile(jsonDecode(jsonEncode(profile.toJson())) as Object);
    if (roundTrip.profile == null) {
      issues.addAll([
        for (final i in roundTrip.issues)
          UiTreeIssue('parse', '', i.message, 'কাঠামোটি সঠিক নয়।'),
      ]);
    }
    return issues;
  }

  /// Commits if valid. On invalid staged content: nothing is
  /// persisted, the session stays open, and the last valid
  /// (pre-session) layout remains recoverable via [cancel] —
  /// an invalid configuration never replaces it.
  UiSessionApplyResult apply() {
    if (!_open) return const UiSessionApplyResult.ok();
    final issues = validateStaged();
    if (issues.isNotEmpty) {
      return UiSessionApplyResult.rejected(issues);
    }
    _close();
    controller.applyStaging();
    notifyListeners();
    return const UiSessionApplyResult.ok();
  }

  /// Discards every staged edit, restoring the exact
  /// pre-session profile (including deleting an in-session
  /// fork). No-op once closed.
  void cancel() {
    if (!_open) return;
    _close();
    controller.cancelStaging();
    notifyListeners();
  }

  void _close() {
    _open = false;
    if (controller.profileSwitchGuard != null) {
      controller.profileSwitchGuard = _previousGuard;
    }
    _previousGuard = null;
  }

  // --- Back contract --------------------------------------------

  UiBackDecision backDecision() =>
      isDirty ? UiBackDecision.confirmDiscard : UiBackDecision.exit;

  /// Resolves the confirmation dialog. Clean sessions exit
  /// immediately regardless of [choice].
  UiBackOutcome resolveBack(UiBackChoice choice) {
    if (!isDirty) {
      cancel();
      return UiBackOutcome.exited;
    }
    switch (choice) {
      case UiBackChoice.stay:
        return UiBackOutcome.stayed;
      case UiBackChoice.discard:
        cancel();
        return UiBackOutcome.exited;
      case UiBackChoice.apply:
        final result = apply();
        return result.applied
            ? UiBackOutcome.exited
            : UiBackOutcome.applyRejected;
    }
  }

  /// Abandoned session = cancelled session. Nothing staged can
  /// leak into the active profile or storage.
  @override
  void dispose() {
    if (_open) cancel();
    super.dispose();
  }
}
