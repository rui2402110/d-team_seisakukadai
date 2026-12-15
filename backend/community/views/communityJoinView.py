from django.http import JsonResponse
from django.views.decorators.csrf import csrf_exempt
from django.views.decorators.http import require_POST
from community.models import Community, CommunityMember
from accounts.models import User
from core.firebase import verify_id_token


@csrf_exempt
@require_POST
def communityJoinView(request, communityid):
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

    community = Community.objects.filter(pk=communityid).first()
    if community is None:
        return JsonResponse({"error": "コミュニティが見つかりません"}, status=404)
    if community.community_type != 1:
        return JsonResponse({"error": "このコミュニティには参加できません"}, status=403)

    # 一意制約とget_or_createにより連打・再送でも参加者を重複登録しない。
    membership, created = CommunityMember.objects.get_or_create(
        community=community,
        user=user,
        defaults={"authority": 2, "is_favorite": False},
    )

    return JsonResponse({
        "pk": community.pk,
        "community": {
            "name": community.name,
            "icon_url": community.icon_url,
        },
        "user": {
            "user_id": user.user_id,
            "name": user.name,
        },
        "is_joined": True,
        "is_favorite": membership.is_favorite,
        "already_joined": not created,
        "member_count": community.members.count(),
    })
