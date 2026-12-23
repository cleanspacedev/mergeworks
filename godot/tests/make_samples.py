"""Samples of what 1.0 leaves behind, in the shapes its own code and Google's library write them."""
import json, os, plistlib, random
from plistlib import UID
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), "data"); os.makedirs(D, exist_ok=True)
# Google's keychain entry: NSKeyedArchiver output, keys as in FirebaseAuth 12's User.swift and SecureTokenService.swift
cls = lambda n: {"$classname": n, "$classes": [n, "NSObject"]}
objs = ["$null",
  {"userID": UID(2), "anonymous": True, "hasEmailPassword": False, "providerData": UID(3), "email": UID(0), "phoneNumber": UID(0), "emailVerified": False, "photoURL": UID(0), "displayName": UID(0), "metadata": UID(5), "tenantID": UID(0), "APIKey": UID(9), "firebaseAppID": UID(10), "tokenService": UID(11), "multiFactor": UID(16), "$class": UID(18)},
  "OldPlayer1", {"NS.keys": [], "NS.objects": [], "$class": UID(4)}, cls("NSMutableDictionary"), {"creationDate": UID(6), "lastSignInDate": UID(6), "$class": UID(8)}, {"NS.time": 792345678.123, "$class": UID(7)}, cls("NSDate"), cls("FIRUserMetadata"),
  "an-api-key", "1:1019630920962:ios:d2fbdb1d4355014bf28e1b", {"APIKey": UID(9), "refreshToken": UID(12), "accessToken": UID(13), "accessTokenExpirationDate": UID(14), "$class": UID(15)}, "old-refresh-token", "x" * 900, {"NS.time": 792349278.5, "$class": UID(7)}, cls("FIRSecureTokenService"),
  {"enrolledFactors": UID(0), "$class": UID(17)}, cls("FIRMultiFactor"), cls("FIRUser")]
arc = lambda top, o: plistlib.dumps({"$version": 100000, "$archiver": "NSKeyedArchiver", "$top": {top: UID(1)}, "$objects": o}, fmt=plistlib.FMT_BINARY)
open(D + "/keychain_user.bin", "wb").write(arc("__FIRAPP_DEFAULT_firebase_user", objs))
# 1.0's settings file
open(D + "/settings.plist", "wb").write(plistlib.dumps({"flutter.sound_enabled": True, "flutter.music_enabled": False, "flutter.sfx_volume": 0.4, "flutter.last_spin": "2026-12-22T21:14:03.123456", "flutter.settings_level_up_popups_enabled": False, "flutter.a11y_settings": ["reduced_motion", "larger_text"], "AppleLanguages": ["en"], "x": b"\1\2"}, fmt=plistlib.FMT_BINARY))
# her records at Google
random.seed(4); tiers = list(range(1, 24)); docs = {"player_stats/OldPlayer1": {"user_id": "OldPlayer1", "energy": 37, "maxEnergy": 165, "gems": 742, "coins": 5310, "totalMerges": 618, "highestTier": 23, "lastEnergyUpdate": "2026-12-22T20:00:00.5Z", "discoveredItems": ["tier_%d" % t for t in tiers], "loginStreak": 6, "lastLoginDate": "2026-12-22T17:00:00Z", "hasCompletedTutorial": True, "adRemovalPurchased": True,
  "wildcardOrbs": 2, "bombRunes": 1, "tierUpTokens": 0, "autoSelectCount": 4, "seasonXp": 41, "seasonLevel": 14, "masteryXp": 90, "masteryLevel": 9, "townCoinBonusLevel": 3, "townEnergyCapLevel": 1, "lastMicroShuffleAt": None, "createdAt": "2026-02-20T10:00:00Z", "updatedAt": "2026-12-22T20:00:00Z"}}
cells = random.sample(range(36), 30)
for i, c in enumerate(cells): t = random.choice([19, 20, 21, 22, 20, 21]); docs["player_stats/OldPlayer1/grid_items/gi_%d" % i] = {"id": "gi_%d" % i, "name": "Relic %d" % t, "tier": t, "emoji": "*", "description": "", "gridX": c % 6, "gridY": c // 6, "isDiscovered": True, "canBePurchased": False, "purchaseCost": None, "isWildcard": i == 3}
for n, done in (("first_merge", True), ("merge_master", True), ("merge_legend", True), ("tier_5", True), ("daily_2", False)): docs["users/OldPlayer1/achievements/" + n] = {"id": n, "title": n, "targetValue": 1, "currentValue": 1, "isCompleted": done, "rewardGems": 10, "type": "merges"}
json.dump(docs, open(D + "/old_player.json", "w"), indent=1)
