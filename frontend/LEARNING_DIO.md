# Session 1 — Learning Dio through your own code

Notes from the interactive session. Read top to bottom.

---

## Big picture: how the pieces connect

```
LoginScreen
   │  calls
   ▼
AuthRepository (domain)
   │  delegates to
   ▼
AuthRemoteDataSourceImpl  ←── uses Dio ←── ApiClient (singleton)
   │  each call goes through Dio's interceptor pipeline:
   ▼
[AuthInterceptor.onRequest]  →  adds "Authorization: Bearer <token>"
   ▼
[Dio sends HTTP request to backend]
   ▼
[AuthInterceptor.onError]  ←  if 401, refresh token + retry
[ErrorInterceptor.onError]  →  maps DioException → AppException
```

Dio is just the HTTP client. Interceptors are hooks that run around every request.

---

## File 1: `core/api/api_client.dart`

```dart
class ApiClient {
  static final ApiClient _instance = ApiClient._internal();   // (1)
  late final Dio _dio;
  late final SecureStorage _secureStorage;

  factory ApiClient({SecureStorage? secureStorage}) {          // (2)
    if (secureStorage != null) {
      _instance._secureStorage = secureStorage;
    }
    return _instance;
  }

  ApiClient._internal();                                       // (3)

  Future<void> init({SecureStorage? secureStorage}) async {    // (4)
    _secureStorage = secureStorage ?? SecureStorage();
    _dio = Dio(
      BaseOptions(                                             // (5)
        baseUrl: ApiConstants.baseUrl,
        connectTimeout: ...,
        receiveTimeout: ...,
        sendTimeout: ...,
        contentType: 'application/json',
        headers: {
          'Accept': 'application/json',
          'Content-Type': 'application/json',
        },
      ),
    );
    _dio.interceptors.add(ErrorInterceptor());                 // (6)
    _dio.interceptors.add(AuthInterceptor(...));
  }

  Dio get dio => _dio;
}
```

Key points:

1. **`_instance = ApiClient._internal()`** — a **singleton**. The private
   constructor can only be called from inside the class, and it's called exactly
   once, eagerly, creating the single instance stored in `_instance`.

2. **`factory` constructor** — normally `ApiClient()` builds a *new* object each
   time. A factory constructor instead can *return* something — here it always
   returns the same `_instance`. Everyone who asks for `ApiClient` gets the same
   one. The `secureStorage` param lets callers inject storage on first use.

3. **`ApiClient._internal();`** — the private constructor body. Private
   (`_internal`), so nobody outside the file can call it directly; they must go
   through the factory.

4. **`init()`** — `_dio` is `late final`, so it must be set before anything reads
   it. `main.dart` calls `await apiClient.init(secureStorage: ...)` at startup.

5. **`BaseOptions`** — the **defaults for every request**:
   - `baseUrl` — relative paths like `/auth/login` get prefixed with this
     (`http://localhost:8000` from `.env`)
   - timeouts — connect / send / receive
   - `contentType` / `headers` — sent on every request automatically

6. **Interceptors** — two registered. Order matters. See File 2.

---

## File 2: `core/api/interceptors/auth_interceptor.dart`

Two jobs: attach the token, and handle 401s.

### `onRequest` — attach the token

```dart
Future<void> onRequest(RequestOptions options, RequestInterceptorHandler handler) async {
  final token = await _secureStorage.getAccessToken();
  if (token != null && token.isNotEmpty) {
    options.headers['Authorization'] = 'Bearer $token';
  }
  return handler.next(options);
}
```

- `RequestOptions` is the request **before** it's sent. You can mutate it — here
  it adds the `Authorization` header.
- **THE key concept** — every interceptor method ends in exactly one of:
  - `handler.next(...)` — continue the pipeline (success path)
  - `handler.resolve(...)` — stop, succeed right now, don't hit the network
  - `handler.reject(...)` — stop, fail right now

  `next` vs `resolve` vs `reject` = continue / succeed-early / fail-early.

### `onError` — the 401 refresh dance

```dart
if (err.response?.statusCode == 401 && !_isRefreshing) {
  _isRefreshing = true;
  try {
    final refreshToken = await _secureStorage.getRefreshToken();
    if (refreshToken == null || refreshToken.isEmpty) {
      await _secureStorage.clearAll();
      return handler.reject(err);            // give up
    }
    final response = await _dio.post(ApiConstants.authRefresh,
        data: {'refresh_token': refreshToken});
    if (response.statusCode == 200) {
      // save new tokens to secure storage
      final retryResponse = await _retry(err.requestOptions);
      return handler.resolve(retryResponse);  // "pretend it succeeded"
    }
  } catch (e) {
    await _secureStorage.clearAll();
    return handler.reject(err);               // refresh itself failed
  } finally {
    _isRefreshing = false;
  }
}
return handler.next(err);                     // not a 401 → pass it on
```

What each piece means:

- **`_isRefreshing` flag** — if two requests 401 at the same time, only the first
  one refreshes. The second sees the flag, skips the block, and just
  `next(err)`s (fails normally).
- **`_retry(...)`** — re-sends the original request (method, headers, data, query
  params). The old `Authorization` header is still in `requestOptions.headers`,
  but the retry runs through `onRequest` **again**, so it gets the *new* token.
  That's the trick.
- **`handler.resolve(retryResponse)`** — the caller (`dio.post(...)` in your
  datasource) receives a normal successful response. It never knows the request
  failed once.

### The ordering teaching point

Dio runs interceptor `onError` handlers in **reverse** registration order.
Registration is:

```dart
_dio.interceptors.add(ErrorInterceptor());    // index 0
_dio.interceptors.add(AuthInterceptor(...));  // index 1
```

So on error the chain is **Auth first, Error last**:

```
raw 401 → AuthInterceptor.onError  (refreshes; if refresh fails → reject)
              ↓
          ErrorInterceptor.onError  (maps final error → UnauthorizedException)
```

That's the **correct design**: AuthInterceptor handles the *raw* error (it needs
`err.response?.statusCode == 401`), and ErrorInterceptor maps whatever error is
left into your `AppException` types. If registered the other way around,
ErrorInterceptor would swallow the 401 into a `DioException` before
AuthInterceptor could inspect the status code.

---

## File 3: `core/api/interceptors/error_interceptor.dart`

```dart
void onError(DioException err, ErrorInterceptorHandler handler) {
  final exception = _mapException(err);
  handler.reject(DioException(
    requestOptions: err.requestOptions,
    error: exception,        // ← replaces err.error with your AppException
    type: err.type,
    response: err.response,
  ));
}
```

Key concept: **Dio only ever throws `DioException`.** To give the app friendly,
typed errors, this interceptor *replaces* the `error` field with one of your
`AppException` subclasses, then re-rejects.

`_mapException` switches on `err.type`:
- `connectionTimeout` / `sendTimeout` / `receiveTimeout` → `NetworkException`
  (never reached the server)
- `connectionError` → `NetworkException` (no internet)
- `badResponse` → map by `statusCode` (400/401/403/404/5xx)
- `cancel` → generic `AppException`

`badResponse` means "server *did* respond with a non-2xx."

---

## File 4: `features/auth/data/datasources/auth_remote_datasource.dart`

```dart
class AuthRemoteDataSourceImpl implements AuthRemoteDataSource {
  final Dio dio;

  Future<AuthResponseModel> login({required String username, required String password}) async {
    try {
      final response = await dio.post(
        ApiConstants.authLogin,               // '/api/v1/auth/login'
        data: {'username': username, 'password': password},   // JSON body
      );
      if (response.statusCode == 200) {
        return AuthResponseModel.fromJson(response.data);     // Map<String,dynamic>
      } else {
        throw ServerException(...);
      }
    } on DioException catch (e) {
      throw _handleDioException(e);           // unwrap e.error if it's AppException
    } catch (e) {
      throw AppException(message: e.toString());
    }
  }
}
```

Patterns used in every method:
1. `dio.post(path, data: {...})` — `data` is serialized to JSON because
   `contentType: application/json` is set in `BaseOptions`.
2. Check `statusCode`, then read `response.data` — for JSON responses Dio gives
   you a `Map<String, dynamic>` (or `List` for arrays).
3. `response.data` → `.fromJson` into your model.
4. **`on DioException` → `_handleDioException(e)`**: ErrorInterceptor stuffed an
   `AppException` into `e.error`, so this unwraps it:

```dart
AppException _handleDioException(DioException e) {
  if (e.error is AppException) return e.error as AppException;
  return AppException(message: e.message ?? 'Unknown error');
}
```

The datasource returns the **data model** (`AuthResponseModel`). Conversion to
the domain **entity** (`AuthEntity`) happens one layer up, in the repository. The
datasource's only job: **HTTP in → typed model out**.

---

## Core concepts cheat sheet

- **`BaseOptions`** — defaults applied to every request (baseUrl, timeouts,
  headers, contentType). **`Options`** — per-request overrides (method, headers).
- **`Response<T>`** — `statusCode`, `data`, `headers`, `requestOptions`.
- **`DioException`** — the only thing Dio throws. `err.type` tells you *why*
  (timeout / connectionError / badResponse / cancel...). `err.response` is
  non-null when the server actually answered.
- **Interceptor handler**: `next` = continue, `resolve` = succeed early,
  `reject` = fail early.
- **`onError` runs in reverse registration order**; `onRequest` runs in
  registration order.

---

## Practice

### Practice 1 (do it yourself): `getMe()` from memory

Rewrite `getMe()` in the auth datasource from scratch (no peeking), using:
- `dio.get(ApiConstants.authMe)`
- expect 200 → `UserResponseModel.fromJson(response.data)`
- else throw `ServerException`
- catch `DioException` → `_handleDioException`

Compare against the existing implementation in
`auth_remote_datasource.dart:145`.

### Practice 2: build the prayer Dio layer (fills real stubs)

- `features/prayers/data/models/prayer_log_model.dart` — model + `fromJson`
  (mirror `AuthResponseModel` style, `@JsonSerializable`).
- `features/prayers/data/datasources/prayer_remote_datasource.dart` — abstract +
  impl with:
  - `logPrayer(...)` → POST `ApiConstants.prayerLog` (`/api/v1/prayers/log`)
  - `unlogPrayer(...)` → POST `ApiConstants.prayerUnlog`
  - `getMonth(...)` → GET `ApiConstants.prayerMonth` with query params, parse a
    list from `response.data`.

Follow the auth pattern exactly: status-code checks, `_handleDioException`.

### Verify offline with `http_mock_adapter`

Add `http_mock_adapter` as a dev dependency, then write a `flutter_test` that
stubs the three prayer endpoints + `/auth/me` and asserts the parsed models.

---

## Quiz (check your understanding)

1. What is the difference between `handler.next`, `handler.resolve`, and
   `handler.reject`?
2. Why does `_retry()` work even though it re-sends the old `Authorization`
   header?
3. What does `err.type == DioExceptionType.badResponse` tell you that
   `connectionError` doesn't?
4. Why is ErrorInterceptor registered *before* AuthInterceptor?
5. Where does `response.data` come from, and what type is it for a JSON object?