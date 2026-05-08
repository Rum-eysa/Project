# projem

Solo gelistirici monorepo — FastAPI + PostgreSQL + Flutter/GetX

## Mimari

\\\
projem/
├── backend/
│   ├── app/
│   │   ├── core/         Config, Database, Exceptions
│   │   ├── api/          Router, Middleware, Depends
│   │   ├── schemas/      Pydantic v2 — Flutter model mirror
│   │   └── services/     Business logic, Auth, Articles, Tags
│   ├── scripts/          Gelistirici kısayolları
│   ├── Dockerfile
│   ├── docker-compose.yml        (gelistirme)
│   ├── docker-compose.prod.yml   (production override)
│   └── main.py
└── frontend/
    └── lib/
        ├── core/          ApiClient, Envelope, Constants
        └── features/auth/ UserModel, AuthController, LoginView
\\\

## Hizli Baslangic

### 1. .env dosyasını düzenle
\\\
backend/.env içindeki veritabanı ve Google istemci ayarlarını güncelleyin.
\\\

### 2. Docker ile başlat (onerilir)
\\\powershell
cd backend
.\scripts\docker-dev.ps1
\\\ 

### 4. API dokumantasyonu
http://localhost:8000/docs

### 5. Flutter baslat
\\\powershell
cd frontend
flutter pub get && flutter run
\\\

## Docker Komutlari

| Komut | Aciklama |
|-------|---------|
| \.\scripts\docker-dev.ps1\ | Gelistirme ortami (hot-reload yok, kod mount edilir) |
| \.\scripts\docker-prod.ps1\ | Production build (4 worker, arka planda) |
| \.\scripts\docker-stop.ps1\ | Container'i durdur |
| \.\scripts\docker-logs.ps1\ | Canli log takibi |

## Ortam Degiskenleri (backend/.env)

| Degisken | Aciklama |
|---------|---------|
| \DEBUG\ | True = Swagger UI aktif |
| \API_V1_STR\ | API sürüm yolu |
| \ALLOWED_ORIGINS\ | CORS izin verilen adresler |
| \ACCESS_TOKEN_EXPIRE_MINUTES\ | JWT erişim süresi |
| \GOOGLE_CLIENT_ID\ | Google OAuth istemci kimliği |
| \DATABASE_URL\ | PostgreSQL bağlantı dizesi |
| \JWT_SECRET_KEY\ | JWT gizli anahtarı |
| \JWT_ALGORITHM\ | JWT algoritması |
| \REFRESH_TOKEN_EXPIRE_DAYS\ | Yenileme token süresi |