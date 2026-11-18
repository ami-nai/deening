# Session 2 — Learning Riverpod through your own code

Notes from the interactive session. Read alongside the code files it references.

---

## The big idea

Riverpod is two things in one:

1. **Dependency injection (DI)** — instead of hand-wiring `new AuthRepository(...)`
   everywhere, you describe *how to build* each object in a `Provider`, and any
   widget can ask for it.
2. **State management** — providers are reactive. When the thing they depend on
   changes, everything watching them rebuilds automatically.

Both appear in your codebase. Let's see each.

---

## Part 1: The DI chain in `auth_provider.dart`

```dart
final secureStorageProvider = Provider<SecureStorage>((ref) => SecureStorage());
final apiClientProvider     = Provider<ApiClient>((ref) => ApiClient());

final authRemoteDataSourceProvider = Provider<AuthRemoteDataSource>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return AuthRemoteDataSourceImpl(dio: apiClient.dio);
});

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  final remoteDataSource = ref.watch(authRemoteDataSourceProvider);
  return AuthRepositoryImpl(remoteDataSource: remoteDataSource);
});

final loginUseCaseProvider = Provider<LoginUseCase>((ref) {
  final repository = ref.watch(authRepositoryProvider);
  return LoginUseCase(repository: repository);
});
```

`Provider<T>` is the most basic provider: it lazily builds a `T` **once**, caches
it, and gives it to anyone who asks. The `ref` parameter lets a provider depend
on other providers via `ref.watch(...)`.

The chain is just:
```
secureStorage ──┐
                ├─> ApiClient ──> AuthRemoteDataSource ──> AuthRepository ──> LoginUseCase
                └────────────────┘
```

This is a **dependency graph**, not a list of constructor calls. You never write
`LoginUseCase(AuthRepositoryImpl(...))` by hand — each provider builds the one
thing it knows about and watches the thing it needs.

> **Why it matters:** if you later swap `AuthRemoteDataSourceImpl` for a mock or
> a different implementation, you change *one line* (the datasource provider),
> and everything above it automatically uses the new one.

The prayer/stats features in `prayer_provider.dart` / `stats_provider.dart`
repeat this exact pattern (minus the storage/API-client providers, which I moved
to `core/api/providers.dart` since they're app-wide singletons).

---

## Part 2: `@riverpod` + code generation (the notifier)

The auth screen state is declared with `@riverpod`:

```dart
@riverpod
class AuthNotifier extends _$AuthNotifier {
  @override
  FutureOr<AuthEntity?> build() { ... }
}
```

The annotation + `build_runner` generates a provider (`authNotifierProvider`)
for you. This is **codegen Riverpod**. The alternative is hand-writing the whole
provider; codegen just writes the boring boilerplate for you.

Key facts about a notifier:

- The provider is an **`AsyncNotifierProvider`** because `build()` returns a
  `FutureOr`. The state is always an `AsyncValue<T>`.
- **`build()` is the source of truth.** When it runs, the provider is
  `AsyncLoading`. When it returns, `AsyncData`. When it throws, `AsyncError`.
- Because `build()` is a method, it can **watch other providers**. If any watched
  provider changes, `build()` re-runs automatically. This is the reactive part.
- It's an **autoDispose** provider by default (generated code shows
  `AutoDisposeAsyncNotifierProvider`) — state is thrown away when nobody watches
  it, and rebuilt when needed again.

### The new `PrayerNotifier` — read this one first

```dart
final selectedMonthProvider = StateProvider<String>((ref) => _currentMonth());

@riverpod
class PrayerNotifier extends _$PrayerNotifier {
  @override
  FutureOr<List<DailyCountEntity>> build() {
    final month = ref.watch(selectedMonthProvider);   // ← reactive
    final usecase = ref.watch(getMonthUseCaseProvider);
    return _fetch(usecase, month);
  }
  ...
}
```

The interesting part: `build()` **watches** `selectedMonthProvider`. The grid
screen does:

```dart
ref.read(selectedMonthProvider.notifier).state = _shiftMonth(month, -1);
```

Changing that one value makes Riverpod re-run `build()`, which re-fetches the
month. **The screen never manually calls "refetch"** — it just changes data, and
the UI follows. That's the whole mental model of Riverpod.

### Handling errors the clean way

In `build()` (and the `_fetch` helper), a failing usecase result is *thrown*:

```dart
return result.fold(
  (failure) => throw failure,   // Riverpod turns this into AsyncValue.error
  (data) => data,
);
```

Compare with the hand-written `AuthNotifier` in `auth_provider.dart`, which does
it manually:

```dart
result.fold(
  (failure) => state = AsyncValue.error(failure.message, StackTrace.current),
  (auth) { _saveAuth(auth); state = AsyncValue.data(auth); },
);
```

Both work. Throwing in `build()` is less code and impossible to get wrong.

### Mutations that don't refetch

Actions (`logPrayer` / `unlogPrayer`) are regular methods on the notifier. They
do **not** re-run `build()` (only watched-provider changes do). Instead they
update `state` in place:

```dart
void _updateDay(String date, int delta) {
  final current = state.value;
  if (current == null) return;
  // build a NEW list with that day's count bumped
  state = AsyncValue.data(updated);
}
```

Notice `AsyncValue.data(updated)` — you **replace** state with a new immutable
value. You never mutate the old list in place. That's what makes Riverpod able to
detect changes.

---

## Part 3: Using providers in widgets

### `ref.watch` — rebuild when it changes

```dart
class LoginScreen extends ConsumerStatefulWidget { ... }

// inside build():
final authState = ref.watch(authNotifierProvider);
```

- `ConsumerWidget` / `ConsumerStatefulWidget` give you a `ref`.
- `ref.watch(x)` subscribes: when `x` changes, the widget rebuilds.
- In `LoginScreen` you see the classic `AsyncValue.when`:

```dart
final isLoading = authState is AsyncLoading;
authState.when(
  data: (auth) { ... },
  error: (error, stackTrace) { ... },
  loading: () {},
);
```

`AsyncValue` always has exactly one of three states, and `.when` forces you to
handle all three — you can't forget an error case.

### `ref.read` — grab a value once, no subscription

```dart
ref.read(authNotifierProvider.notifier).login(...);   // one-off action
ref.read(selectedMonthProvider.notifier).state = month; // one-off write
```

### `ref.listen` — react without rebuilding

```dart
ref.listen(authNotifierProvider, (previous, next) {
  next.when(
    data: (auth) { if (auth != null) context.go('/home'); },  // navigation
    error: (error, _) { showSnackBar(...); },
    loading: () {},
  );
});
```

Use `listen` for side effects (navigation, snackbars). Use `watch` for building
UI. Use `read` for one-off actions.

---

## Part 4: The provider types in your app, summarized

| Provider | What it's for | Your example |
|---|---|---|
| `Provider<T>` | A cached value / service (DI) | `apiClientProvider`, `prayerRepositoryProvider` |
| `StateProvider<T>` | Simple mutable value | `selectedMonthProvider` |
| `AsyncNotifierProvider` (via `@riverpod`) | Async state + actions | `AuthNotifier`, `PrayerNotifier`, `StatsNotifier` |

All of these are autoDispose by default with codegen (`@riverpod`).

---

## Part 5: Testing with overrides (dependency injection payoff)

`test/prayer_provider_test.dart` shows the DI payoff:

```dart
final repo = FakePrayerRepository([...]);

ProviderScope(
  overrides: [
    prayerRepositoryProvider.overrideWithValue(repo),  // swap the real one
  ],
  child: const MaterialApp(home: PrayerGridScreen()),
);
```

The whole graph (`prayerRepositoryProvider` → usecase providers →
`PrayerNotifier`) automatically uses the fake. No backend, no mocking library.
The test then verifies:
- loading spinner first, then the counts (the `AsyncValue` lifecycle),
- tapping "Log Fazr today" calls the fake repo and bumps 0 → 1 in the grid.

---

## Things to watch out for (from your code)

1. **Don't read the router from a provider.** Your `app.dart` router guard reads
   `SecureStorage` directly instead of going through a provider. That means the
   router and the app's auth state are two separate sources of truth. A cleaner
   design watches `authNotifierProvider` in the redirect. Not urgent, but
   remember: the whole point is *one* source of truth.
2. **Never mutate `state` in place.** Always `state = AsyncValue.data(newValue)`.
3. **`ref.read` inside `build()` is a smell.** If a value should trigger a
   refetch, it belongs in a `ref.watch`.
4. Codegen regenerates files — run `dart run build_runner build` after editing a
   `@riverpod` file. (In this repo, run it **without** `--delete-conflicting-outputs`
   unless you know the stale files, or from a clean tree.)

---

## Quiz

1. Why does changing `selectedMonthProvider` cause the grid to refetch without
   any manual "refresh" call?
2. `ref.watch` vs `ref.read` vs `ref.listen` — when would you use each?
3. What's the difference between the `AsyncNotifierProvider` state and a plain
   `Provider`?
4. In the widget test, what makes `ProviderScope(overrides: [...])` swap out the
   real repository for the fake one, all the way up the chain?
5. Why must the notifier assign `state = AsyncValue.data(updated)` instead of
   mutating the list it already holds?