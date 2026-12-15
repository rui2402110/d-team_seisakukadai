import 'package:flutter/material.dart';

import '../../component/navbar.dart';
import '../../core/kakko_theme.dart';
import '../repository/community_repository.dart';
import 'community_detail_page.dart';

/// 未参加のコミュニティを探して参加する画面。
class CommunityJoinPage extends StatefulWidget {
  const CommunityJoinPage({super.key});

  @override
  State<CommunityJoinPage> createState() => _CommunityJoinPageState();
}

class _CommunityJoinPageState extends State<CommunityJoinPage> {
  final _repo = CommunityRepository();
  final _searchController = TextEditingController();
  List<Map<String, dynamic>> _communities = [];
  bool _loading = true;
  bool _oldestFirst = false;
  int? _joiningId;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadCommunities();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadCommunities() async {
    if (!mounted || _joiningId != null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await _repo.getCommunityMenuJoin();
      final communities = (data['community'] as List)
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList();
      if (!mounted) return;
      setState(() => _communities = communities);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'コミュニティの取得に失敗しました。\n$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  int _id(Map<String, dynamic> data) => (data['id'] as num).toInt();

  String _value(Map<String, dynamic> data, String key) =>
      data[key]?.toString() ?? '';

  String _hostName(Map<String, dynamic> data) {
    final host = data['host'];
    return host is Map ? host['name']?.toString() ?? '' : '';
  }

  /// 作品名、コミュニティ名、概要、ホスト名から検索する。
  /// 同日に作成された場合はIDで順番を固定する。
  List<Map<String, dynamic>> get _visibleCommunities {
    final query = _searchController.text.trim().toLowerCase();
    final results = _communities.where((data) {
      final text = [
        _value(data, 'name'),
        _value(data, 'target'),
        _value(data, 'detail'),
        _hostName(data),
      ].join(' ').toLowerCase();
      return text.contains(query);
    }).toList();
    results.sort((a, b) {
      // created_atはDjangoからISO形式（YYYY-MM-DD）で返る。
      var result = _value(a, 'created_at').compareTo(_value(b, 'created_at'));
      if (result == 0) result = _id(a).compareTo(_id(b));
      return _oldestFirst ? result : -result;
    });
    return results;
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: const TextStyle(color: KakkoColors.paperText)),
        backgroundColor: KakkoColors.inkSoft,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _join(Map<String, dynamic> data) async {
    if (_joiningId != null || _loading) return;
    final id = _id(data);
    setState(() => _joiningId = id);
    try {
      await _repo.joinCommunity(id);
      if (!mounted) return;
      setState(() => _communities.removeWhere((item) => _id(item) == id));
      _toast('「${_value(data, 'name')}」に参加しました');
    } catch (e) {
      if (!mounted) return;
      _toast('参加に失敗しました: $e');
    } finally {
      if (mounted) setState(() => _joiningId = null);
    }
  }

  Future<void> _openDetail(Map<String, dynamic> data) async {
    if (_joiningId != null) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CommunityDetailPage(communityId: _id(data)),
      ),
    );
    // 詳細画面から参加した場合も最新の未参加一覧に更新する。
    if (mounted) await _loadCommunities();
  }

  Widget _searchBox() {
    return TextField(
      controller: _searchController,
      onChanged: (_) => setState(() {}),
      style: const TextStyle(color: KakkoColors.paperText, fontSize: 14),
      decoration: InputDecoration(
        hintText: '作品名・コミュニティ名・ユーザー名で検索',
        hintStyle: const TextStyle(color: KakkoColors.muted, fontSize: 14),
        prefixIcon: const Icon(Icons.search, color: KakkoColors.muted, size: 20),
        suffixIcon: _searchController.text.isEmpty
            ? null
            : IconButton(
                tooltip: '検索をクリア',
                icon: const Icon(Icons.close, color: KakkoColors.muted, size: 18),
                onPressed: () {
                  _searchController.clear();
                  setState(() {});
                },
              ),
        filled: true,
        fillColor: KakkoColors.inkSoft,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(30),
          borderSide: const BorderSide(color: KakkoColors.inkLine),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(30),
          borderSide: const BorderSide(color: KakkoColors.inkLine),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(30),
          borderSide: const BorderSide(color: KakkoColors.accent),
        ),
      ),
    );
  }

  Widget _sortTab(String label, bool oldest) {
    final selected = _oldestFirst == oldest;
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        onTap: () => setState(() => _oldestFirst = oldest),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                width: 2,
                color: selected ? KakkoColors.accent : Colors.transparent,
              ),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: selected ? KakkoColors.accent : KakkoColors.muted,
            ),
          ),
        ),
      ),
    );
  }

  Widget _icon(String url) {
    const fallback = Icon(Icons.groups_outlined, color: KakkoColors.paperText, size: 25);
    return Container(
      width: 48,
      height: 48,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(13),
        gradient: const LinearGradient(
          colors: [Color(0xFFE2833C), Color(0xFF7A3A2C)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: url.isEmpty
          ? fallback
          : Image.network(url, fit: BoxFit.cover, errorBuilder: (_, __, ___) => fallback),
    );
  }

  Widget _communityTile(Map<String, dynamic> data) {
    final joining = _joiningId == _id(data);
    final name = _value(data, 'name');
    final target = _value(data, 'target');
    final detail = _value(data, 'detail');
    final createdAt = _value(data, 'created_at').replaceAll('-', '/');
    final host = _hostName(data);
    final meta = [
      if (target.isNotEmpty) '『$target』',
      '${data['member_count'] ?? 0}人が参加',
      if (host.isNotEmpty) 'ホスト $host',
      if (createdAt.isNotEmpty) '$createdAt 作成',
    ].join(' ・ ');
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 20),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: KakkoColors.inkLine)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _icon(_value(data, 'icon_url')),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 5,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(name, style: const TextStyle(
                          color: KakkoColors.paperText,
                          fontWeight: FontWeight.w500,
                          fontSize: 15,
                        )),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0x2EE07B2E),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Text('オープン', style: TextStyle(
                            color: KakkoColors.accent,
                            fontWeight: FontWeight.w700,
                            fontSize: 10.5,
                          )),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(meta, style: const TextStyle(color: KakkoColors.muted, fontSize: 12)),
                  ],
                ),
              ),
            ],
          ),
          if (detail.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(detail, style: const TextStyle(
              color: KakkoColors.muted, fontSize: 13, height: 1.7,
            )),
          ],
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              OutlinedButton(
                onPressed: _joiningId == null ? () => _openDetail(data) : null,
                style: OutlinedButton.styleFrom(
                  foregroundColor: KakkoColors.paperText,
                  side: const BorderSide(color: KakkoColors.inkLine),
                  shape: const StadiumBorder(),
                ),
                child: const Text('コミュニティ詳細'),
              ),
              ElevatedButton(
                onPressed: _joiningId == null ? () => _join(data) : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: KakkoColors.accent,
                  foregroundColor: KakkoColors.ink,
                  shape: const StadiumBorder(),
                  textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                ),
                child: Text(joining ? '参加中…' : '参加する'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _results() {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.all(40),
        child: Center(child: CircularProgressIndicator(color: KakkoColors.accent)),
      );
    }
    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Column(
          children: [
            Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: KakkoColors.errorText)),
            TextButton(onPressed: _loadCommunities, child: const Text('再読み込み')),
          ],
        ),
      );
    }
    final results = _visibleCommunities;
    if (results.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 60),
        child: Center(child: Text(
          _searchController.text.trim().isEmpty
              ? '参加可能なコミュニティがありません。'
              : '条件に合う結果がありません。\n別のキーワードで検索してみましょう',
          textAlign: TextAlign.center,
          style: const TextStyle(color: KakkoColors.muted, fontSize: 13.5, height: 1.7),
        )),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 14),
          child: Text('${results.length}件', style: const TextStyle(
            color: KakkoColors.muted, fontSize: 12, fontWeight: FontWeight.w700,
          )),
        ),
        ...results.map(_communityTile),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Navbar(
      selectedIndex: NavIndex.community,
      child: Theme(
        data: kakkoTheme(),
        child: Scaffold(
          backgroundColor: KakkoColors.ink,
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(22, 6, 22, 60),
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.arrow_back, size: 16, color: KakkoColors.muted),
                        label: const Text('コミュニティ', style: TextStyle(color: KakkoColors.muted)),
                      ),
                    ),
                    const Text('コミュニティ参加', style: TextStyle(
                      color: KakkoColors.paperText, fontSize: 24, fontWeight: FontWeight.w500,
                    )),
                    const SizedBox(height: 4),
                    const Text('気になるコミュニティを見つけて参加しよう',
                      style: TextStyle(color: KakkoColors.muted, fontSize: 13.5),
                    ),
                    const SizedBox(height: 18),
                    _searchBox(),
                    const SizedBox(height: 8),
                    Row(children: [_sortTab('最新', false), _sortTab('古い順', true)]),
                    const Divider(height: 1, color: KakkoColors.inkLine),
                    _results(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
