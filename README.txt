CSE 489 Lab Exam - Smart Geo-Tagged Landmarks
==============================================

1. PROJECT OVERVIEW
-------------------
An Android app (Flutter) that works with the faculty REST API to show, visit,
add, delete and restore geo-tagged landmarks. It has 4 bottom-navigation tabs:
Map, Landmarks, Activity, Add/View. It keeps working offline.

2. FEATURES IMPLEMENTED
-----------------------
- Landmarks list with image, title, score (data from get_landmarks).
- Map (OpenStreetMap via flutter_map) centred on Bangladesh. One marker per
  landmark; tap = details sheet. Marker colour shows the score rank
  (red = low ... green = high) with a legend.
- Visit: gets the current GPS position, sends visit_landmark, receives a
  job_id, then WorkManager polls get_job_status until done/failed. The
  distance is shown when the job finishes, with a success/failure message.
- Landmarks list: sort by score (high->low, low->high) and filter by minimum
  score.
- Activity screen: recent visits with landmark name, visit time, distance
  (or Queued / Processing / Failed status).
- Add landmark: title, latitude/longitude (auto-filled from GPS), optional
  image (gallery or camera, max 2 MB), sent as multipart/form-data.
- Soft delete and restore: deleted landmarks disappear from the list; they can
  be restored from Add/View > View / Manage (or with UNDO).
- Offline support: cached landmarks + cached images, queued visits, automatic
  sync when the internet returns.
- Error handling: SnackBars for success, dialogs for errors, offline banner,
  safe JSON parsing (missing/odd fields never crash the app).

3. API USAGE
------------
Base: https://labs.anontech.info/cse489/exm3/api.php  (key sent on every call)
- GET  get_landmarks                   -> list (cached in SQLite)
- POST visit_landmark (JSON)           -> {job_id, status:pending}
- GET  get_job_status&job_id=...       -> pending | done(distance) | failed
- POST create_landmark (multipart)     -> {id}
- POST delete_landmark (form-urlencoded id)
- POST restore_landmark (form-urlencoded id)
HTTP 403 (invalid key) / 400 / 404 / 5xx and network errors are turned into
readable messages by ApiClient (lib/data/api_client.dart).

4. OFFLINE STRATEGY
-------------------
- Local SQLite database (sqflite) is the single source of truth:
  tables landmarks, trash (soft-deleted), visits.
- On every successful fetch the landmark cache is replaced; if the fetch
  fails the old cache is shown and an "Offline" banner appears.
- Images are cached on disk (cached_network_image).
- A visit is ALWAYS saved locally first with status "queued". If the internet
  works it is sent immediately and becomes "pending" (has a job_id). If not,
  it stays "queued".
- WorkManager (network-connected constraint, exponential backoff) runs one
  worker that (1) sends all queued visits and (2) polls pending jobs until
  they are done/failed, then writes the result into the database. The UI only
  reads the database. A 15-minute periodic task is a safety net; the app also
  triggers the worker when connectivity returns.
- Visit results survive app restarts because they are stored in SQLite.

5. ARCHITECTURE USED
--------------------
Repository pattern with a single source of truth:
  UI (screens/widgets) -> LandmarkStore (ChangeNotifier) -> Repository
  Repository -> ApiClient (HTTP) and AppDatabase (SQLite)
  WorkManager worker -> SyncService -> Repository
Folders: lib/models, lib/data, lib/screens, lib/widgets, lib/utils.

6. CHALLENGES FACED
-------------------
- Scores from the server can be very large negative numbers, so marker colour
  uses the rank of the score instead of a fixed range.
- The visit result is asynchronous, so the app stores the job id and lets
  WorkManager poll, instead of waiting on the UI.
- create_landmark must be multipart/form-data (raw JSON gives an empty
  $_FILES on the server).
- Making offline queue + job polling share one reliable WorkManager worker.

SETUP NOTE
----------
Put your own API key in lib/config.dart (AppConfig.apiKey).
