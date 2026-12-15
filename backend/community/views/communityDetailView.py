from django.http import JsonResponse
from django.db.models import Count
from community.models import Community, CommunityMember
from django.views.decorators.http import require_GET
from accounts.models import User
from core.firebase import verify_id_token


@require_GET
def communityDetailView(request, pk):
    # ---------- ユーザーの取得 ----------
    # AuthorizationヘッダーからFirebase IDトークンを取得する
    header = request.headers.get("Authorization", "")

    if not header.startswith("Bearer ") or not header[7:].strip():
        return JsonResponse({"error": "認証トークンがありません"}, status=401)

    try:
        uid = verify_id_token(header[7:])["uid"]

    except Exception:
        return JsonResponse({"error": "トークンが無効です"}, status=401)

    # Firebaseのuidから、DBのユーザーを取得する
    user = User.objects.filter(firebase_uid=uid).first()

    if user is None:
        return JsonResponse({"error": "ユーザーが見つかりません"}, status=404)

    # コミュニティ詳細を1件返す（存在しなければ404）
    c = (
        Community.objects.filter(pk=pk)
        .select_related("created_user")
        .annotate(member_count=Count("members"))
        .first()
    )
    if c is None:
        return JsonResponse({"error": "community_not_found"}, status=404)

    membership = CommunityMember.objects.filter(community=c, user=user).first()

    return JsonResponse({
        "id": c.pk,
        "is_joined": membership is not None,
        "is_favorite": membership.is_favorite if membership else False,
        "name": c.name,
        "target": c.target,
        "detail": c.detail,
        "icon_url": c.icon_url,
        "created_at": c.created_at.strftime("%Y/%m/%d"),
        "community_type": c.community_type,
        "member_count": c.member_count,
        "host": {
            "user_id": c.created_user.user_id,
            "name": c.created_user.name,
            "icon_url": c.created_user.icon_url,
        },
    })
