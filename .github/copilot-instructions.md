You are helping me extend a Flutter app called RoutePath (package: route_path), a public-transport app for Dhaka, Bangladesh.

STACK: Flutter, go_router, flutter_map + latlong2, geolocator, Firebase Auth, Cloud Firestore, Firebase Realtime Database (RTDB). Services are plain classes created once in lib/main.dart and passed to screens through constructors. Keep that pattern; do not add Provider or Riverpod. Reuse AppColors, AppSpacing and AppRadius from lib/theme/app_theme.dart.

TWO USER TYPES (users/{uid}.role): 'passenger' = rider, 'transport' = transporter (bus driver or helper).

FEATURE (I will request it one file at a time, so only change the file I name):
A. Transporter. On first login he must pick his transport company, see a confirmation AlertDialog, then go to the map home page. Every route of that company is always drawn on his map. His own position is a bus marker when he is within 50 m of one of the company's routes, otherwise a driver marker. The selected company's logo is always visible (map badge and top bar). When he taps Share (after location permission and a confirmation dialog) he becomes visible to: (1) every logged-in bus of the same company, wherever it is, even off route, so each driver knows who is ahead of and behind him; (2) riders within 300 m, but only while he is on a route.
B. Rider. On login he sees the map home page and is asked for location permission, same as the transporter. A rider's location is NOT public. Tapping Share asks for permission, then a confirm dialog, then a dialog asking for another rider's account email with a "save this account" option. The email must belong to a user whose role is 'passenger'. Only that rider can see him. Riders see buses within 300 m of themselves. If the rider has chosen a destination, only buses of companies/routes that serve that destination are shown (example: Kuril Chourasta to Uttara Rajuk shows Akash, Victor Classic, Rida, Turag; to Diabari only Rida).
C. Messaging. Riders only, never transporters. If rider A and rider B have both shared with each other and can see each other, tapping the other's marker opens a bottom sheet with a Message button that opens a chat. Rider markers show the profile photo.

DATA MODEL (contract between all files):
Firestore:
- companies/{companyId}: name, logoUrl
- routes/{routeId}: companyId, name, stopCoordinates [{name, latitude, longitude}]  (existing field), stops [names]
- buses/{busId}: existing, with companyId, companyName, routeId
- users/{uid} (also mirrored to passenger_users|transport_users and riders|transporters, as today): uid, email (lowercase), role, displayName, photoUrl, and for transporters companyId, companyName, companyLogoUrl
- users/{uid}/savedContacts/{contactUid}: email, name, photoUrl
- chats/{threadId}: participantIds [uid, uid], participantProfiles {uid: {name, photoUrl}}, title, lastMessage, updatedAt; subcollection messages
Realtime Database:
- liveLocations/{driverUid}: latitude, longitude, companyId, companyName, routeId (null if off route), onRoute (bool), progress (metres along the route polyline), driverUid, driverName, photoUrl, nextStopName, stopsRemaining, updatedAt
- riderLocations/{riderUid}: latitude, longitude, name, photoUrl, updatedAt
- locationShares/{ownerUid}/{viewerUid} = true   (owner shares with viewer)
- sharedWithMe/{viewerUid}/{ownerUid} = true      (reverse index of the line above)

RULES FOR EVERY REQUEST:
1. Change only the file(s) I name. If you need a new method in another file, tell me its exact signature instead of editing that file.
2. Keep existing public method names working unless I say to rename them.
3. No placeholder TODOs for logic I asked for. Null-safe, compiles, passes flutter analyze.
4. After the edit, list the public classes and methods you added or changed.