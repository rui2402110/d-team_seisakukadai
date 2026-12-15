from django.urls import path
from community.views.communityMenuView import communityMenuView
from community.views.communityCreateView import communityCreateView
from community.views.communityDetailView import communityDetailView

from community.views.communityJoinMenuView import communityJoinMenuView
from community.views.communityJoinView import communityJoinView

urlpatterns = [
    path("communitymenu/",communityMenuView, name="communitymenu"),
    path("communitycreate/",communityCreateView,name="communitycreate"),
    path("communitymenujoin/", communityJoinMenuView, name="communitymenujoin"),
    path("communityjoin/<int:communityid>/", communityJoinView, name="communityjoin"),
    path("communitydetail/<int:pk>/", communityDetailView, name="communitydetail"),
]
