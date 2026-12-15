from unittest.mock import patch

from django.test import TestCase
from django.urls import reverse

from accounts.models import User
from community.models import Community, CommunityMember


class CommunityJoinTests(TestCase):
    def setUp(self):
        self.host = User.objects.create_user(firebase_uid="host", name="ホスト")
        self.user = User.objects.create_user(firebase_uid="member", name="参加者")
        self.community = Community.objects.create(
            name="漫画村",
            target="ワンピース",
            detail="ネタバレ注意",
            created_user=self.host,
            community_type=1,
        )
        CommunityMember.objects.create(
            community=self.community, user=self.host, authority=1, is_favorite=False
        )
        self.auth = {"HTTP_AUTHORIZATION": "Bearer test-token"}

    @patch("community.views._auth.verify_id_token", return_value={"uid": "member"})
    def test_list_join_and_detail(self, verify):
        menu_url = reverse("communitymenujoin")
        join_url = reverse("communityjoin", args=[self.community.pk])
        detail_url = reverse("communitydetail", args=[self.community.pk])

        listing = self.client.get(menu_url, **self.auth)
        self.assertEqual(listing.status_code, 200)
        community = listing.json()["community"][0]
        self.assertEqual(community["member_count"], 1)
        self.assertEqual(community["host"]["name"], "ホスト")
        self.assertEqual(community["created_at"], self.community.created_at.isoformat())
        self.assertFalse(self.client.get(detail_url, **self.auth).json()["is_joined"])

        result = self.client.post(join_url, **self.auth)
        self.assertEqual(result.status_code, 200)
        self.assertTrue(result.json()["is_joined"])
        self.assertEqual(result.json()["member_count"], 2)
        member = CommunityMember.objects.get(community=self.community, user=self.user)
        self.assertEqual(member.authority, 2)
        self.assertFalse(member.is_favorite)

        self.assertEqual(self.client.get(menu_url, **self.auth).json()["community"], [])
        detail = self.client.get(detail_url, **self.auth).json()
        self.assertTrue(detail["is_joined"])
        self.assertEqual(detail["member_count"], 2)

        # 同じリクエストを再送しても参加者数が増えない。
        repeated = self.client.post(join_url, **self.auth)
        self.assertEqual(repeated.status_code, 200)
        self.assertTrue(repeated.json()["already_joined"])
        self.assertEqual(repeated.json()["member_count"], 2)

    @patch("community.views._auth.verify_id_token", return_value={"uid": "host"})
    def test_host_does_not_appear_in_join_list(self, verify):
        result = self.client.get(reverse("communitymenujoin"), **self.auth)
        self.assertEqual(result.status_code, 200)
        self.assertEqual(result.json()["community"], [])

    @patch("community.views._auth.verify_id_token", return_value={"uid": "member"})
    def test_wrong_method_and_missing_community(self, verify):
        self.assertEqual(
            self.client.get(reverse("communityjoin", args=[self.community.pk]), **self.auth).status_code,
            405,
        )
        self.assertEqual(
            self.client.post(reverse("communityjoin", args=[999999]), **self.auth).status_code,
            404,
        )

    def test_missing_token(self):
        self.assertEqual(self.client.get(reverse("communitymenujoin")).status_code, 401)
        self.assertEqual(
            self.client.post(reverse("communityjoin", args=[self.community.pk])).status_code,
            401,
        )

    @patch("community.views._auth.verify_id_token", side_effect=ValueError("invalid"))
    def test_invalid_token(self, verify):
        self.assertEqual(self.client.get(reverse("communitymenujoin"), **self.auth).status_code, 401)

    @patch("community.views._auth.verify_id_token", return_value={"uid": "unknown"})
    def test_unknown_user(self, verify):
        self.assertEqual(self.client.get(reverse("communitymenujoin"), **self.auth).status_code, 404)
