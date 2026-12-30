# 📱 X-Style Sidebar Drawer — Implementation Plan

## Kaisa Dikhega?

> Bilkul X (Twitter) app jaisa:
> - Home screen ke **top-left** mein profile photo (circle avatar)
> - Photo tap karo → **left side se smooth slide-in drawer** aata hai
> - Drawer ke **upar** → Profile photo, naam, handle, role badge
> - Niche → Sare main navigation links
> - Bottom → Settings, Logout

---

## 🗂️ Files Jo Banangi / Badlengi

| File | Action | Reason |
|---|---|---|
| `lib/widgets/app_drawer.dart` | **CREATE NEW** | Drawer ka poora UI yahan hoga |
| `lib/navigation/main_nav.dart` | **EDIT** | `Scaffold.drawer = AppDrawer()` add karenge |
| `lib/screens/home/home_screen.dart` | **EDIT** | Top-left mein profile avatar button add karenge |

---

## 🎨 Drawer Design (Section by Section)

### Section 1 — Profile Header (Top)
```
┌─────────────────────────────┐
│  [Profile Photo — Circle]   │
│  Rahul Sharma               │
│  @rahul_citizen             │
│  🟢 Citizen  / 🔵 Officer   │  ← Role Badge
│  12 Reports · 45 Upvotes   │  ← Quick Stats
└─────────────────────────────┘
```

### Section 2 — Navigation Links
```
🏠  Home
📋  Browse Issues
📢  Report an Issue       ← highlighted (accent color)
👥  Community
🏢  Officer Dashboard     ← ONLY dikhega agar Officer mode ON ho
👤  Profile
📁  Department Directory
```

### Section 3 — Bottom Actions
```
─────────────────────────────
⚙️  Settings
🌙  Dark Mode Toggle
🚪  Logout
```

---

## ⚙️ Technical Implementation Steps

### Step 1 — `AppDrawer` widget banao
- `ValueListenableBuilder<bool>` se `isOfficerMode` listen karo
- Firebase Auth se current user ka naam aur photo lo
- Navigation items `ListView` mein dikhao
- Active tab highlight karo

### Step 2 — `MainNavigation` mein drawer add karo
- `Scaffold.drawer = const AppDrawer()` add karo
- `drawerScrimColor` — baaki screen ko slightly dark karo
- `GlobalKey<ScaffoldState>` se drawer programmatically open/close kar sako

### Step 3 — `HomeScreen` mein Avatar Button
- SliverAppBar ke `leading` mein profile avatar button daalo
- Tap karo → `Scaffold.of(context).openDrawer()` call ho
- X app jaisa animation: avatar ek side se appear ho

### Step 4 — Navigation Logic
- Drawer ke kisi bhi item par tap → drawer band ho, us screen par jaao
- `MainNavigation._currentIndex` update ho
- `Navigator.pop()` se drawer band ho phir index change ho

---

## 🌟 Bonus UX Features
- **Swipe gesture** → Left edge se right swipe karke drawer kholna
- **Scrim tap** → Baaki area tap karke drawer band karna (automatic)
- **Role Badge** → Citizen (green) ya Officer (blue) badge profile ke saath
- **Smooth animation** → 300ms slide with slight backdrop blur

---

## Verification Plan
1. Home screen par profile avatar dikhna chahiye (top-left)
2. Avatar tap karo → drawer left se slide in aaye
3. Drawer mein sari tabs dikhein
4. Officer mode ON → Dashboard item dikhna chahiye
5. Citizen mode → Dashboard item hidden hona chahiye
6. Logout → Login screen par jaana chahiye
