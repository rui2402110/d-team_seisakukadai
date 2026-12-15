from django.db.models import Count
from django.http import JsonResponse
from django.views.decorators.http import require_GET
from community.models import Community
from accounts.models import User
from core.firebase import verify_id_token


@require_GET
def communityJoinMenuView(request):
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

    # 参加済みのコミュニティを除外して参加者数を集計する。
    communities = (
        Community.objects.filter(community_type=1)
        .exclude(members__user=user)
        .select_related("created_user")
        .annotate(member_count=Count("members"))
        .order_by("-created_at", "-pk")
    )

    return JsonResponse({
        "community": [
            {
                "id": c.pk,
                "name": c.name,
                "target": c.target,
                "detail": c.detail,
                "icon_url": c.icon_url,
                "community_type": c.community_type,
                "member_count": c.member_count,
                "created_at": c.created_at.isoformat(),
                "host": {
                    "user_id": c.created_user.user_id,
                    "name": c.created_user.name,
                    "icon_url": c.created_user.icon_url,
                },
            }
            for c in communities
        ]
    })
