# 💬 Chatik - Современное чат-приложение

Простое и красивое веб-приложение для общения в реальном времени, построенное на Perl + Mojolicious + SQLite + Bootstrap.

## ✨ Возможности

- 🔐 **Безопасная аутентификация** - простой вход в систему
- 💬 **Личные чаты** - общение один на один
- 👥 **Групповые чаты** - общение с несколькими участниками
- 🔍 **Поиск пользователей** - поиск по логину для добавления в чат
- ⚡ **Поллинг сообщений** - автоматическое обновление новых сообщений каждые 2 секунды
- 📱 **Адаптивный дизайн** - работает на всех устройствах
- 👨‍💼 **Админ-панель** - управление пользователями
- ⚡ **Быстрая работа** - SQLite база данных, не требует настройки

## 🛠 Технологии

- **Backend:** Perl + Mojolicious
- **База данных:** SQLite (встроенная)
- **Frontend:** HTML5 + Bootstrap 5 + JavaScript ES6+
- **API:** REST API с JSON
- **Безопасность:** Простая аутентификация через сессии

## 🚀 Быстрый старт

### 1. Установка зависимостей

#### Windows (Strawberry Perl):
```bash
# Запустите start.bat - он автоматически установит зависимости
start.bat
```

#### Linux/Mac:
```bash
# Установка системных зависимостей
sudo apt-get update
sudo apt-get install -y build-essential libssl-dev zlib1g-dev libsqlite3-dev sqlite3 libyaml-dev libxml2-dev libxslt1-dev libffi-dev libc6-dev libcrypt-dev pkg-config

# Установка Perl модулей
cpanm --installdeps .
```

#### Ручная установка:
```bash
# Установите основные модули Perl
cpanm Mojolicious DBD::SQLite Crypt::Eksblowfish::Bcrypt JSON::Validator Mojolicious::Plugin::Database Test::More
```

### 2. Запуск приложения

#### Windows:
```bash
start.bat
```

#### Linux/Mac:
```bash
chmod +x start.sh
./start.sh
```

#### Ручной запуск:
```bash
perl chatik.pl daemon --listen http://*:3000
```

### 3. Доступ к приложению

Откройте браузер: **http://localhost:3000**

**Логин:** `admin`  
**Пароль:** `admin123`

## 📁 Структура проекта

```
chatik/
├── chatik.pl                    # Основное приложение
├── chatik.db                    # База данных SQLite
├── templates/                   # HTML шаблоны
│   ├── index_simple.html.ep     # Главная страница (чат)
│   ├── login_simple.html.ep     # Страница входа
│   ├── register_simple.html.ep  # Страница регистрации
│   └── admin_simple.html.ep     # Админ-панель
├── start.bat                    # Запуск для Windows
├── start.sh                     # Запуск для Linux/Mac
├── test_chat.pl                 # Тест API чата
├── test_basic.pl                # Базовые тесты
├── check_db.pl                  # Проверка БД
├── cpanfile                     # Зависимости Perl
└── README.md                    # Документация
```

## 🎯 Как использовать

### Регистрация и вход
1. **Регистрация**: Перейдите на `/register`, введите имя пользователя и пароль
2. **Вход**: Используйте `/login` или данные по умолчанию: `admin` / `admin123`

### Работа с чатами
1. **Создание чата**: Нажмите "+" рядом с "Чаты", найдите пользователей, создайте чат
2. **Отправка сообщений**: Выберите чат, введите сообщение, нажмите Enter
3. **Поиск пользователей**: Используйте поле поиска для нахождения пользователей
4. **Групповые чаты**: Создайте чат с несколькими участниками и названием

### Админ-панель (только для admin)
1. Войдите как `admin`
2. В меню пользователя появится ссылка "Админ-панель"
3. Управляйте пользователями: добавляйте, редактируйте, удаляйте
4. Доступ: `/admin`

## 📊 API Endpoints

### Аутентификация
- `GET /api/auth/check` - Проверка аутентификации
- `POST /api/auth/login` - Вход в систему
- `POST /api/auth/logout` - Выход из системы
- `POST /api/auth/register` - Регистрация

### Чаты
- `GET /api/conversations` - Получить все чаты пользователя
- `POST /api/conversations` - Создать чат
- `GET /api/conversations/:id` - Получить информацию о чате
- `GET /api/conversations/:id/messages` - Получить сообщения чата
- `POST /api/conversations/:id/messages` - Отправить сообщение
- `GET /api/conversations/:id/messages/new` - Получить новые сообщения (поллинг)

### Пользователи
- `GET /api/users/search` - Поиск пользователей
- `GET /api/admin/users` - Список всех пользователей (админ)
- `POST /api/admin/users` - Создание пользователя (админ)
- `PUT /api/admin/users/:id` - Редактирование пользователя (админ)
- `DELETE /api/admin/users/:id` - Удаление пользователя (админ)

## 🗄️ Структура базы данных

### Таблица `users`
- `id` - уникальный идентификатор
- `username` - имя пользователя
- `password_hash` - хеш пароля
- `password_salt` - соль для пароля
- `email` - email пользователя
- `created_at` - время создания
- `updated_at` - время обновления

### Таблица `conversations`
- `id` - уникальный идентификатор
- `name` - название чата (для групповых)
- `type` - тип чата (private/group)
- `created_by` - создатель чата
- `created_at` - время создания
- `updated_at` - время обновления

### Таблица `conversation_participants`
- `id` - уникальный идентификатор
- `conversation_id` - ID чата
- `user_id` - ID пользователя
- `joined_at` - время присоединения
- `last_read_at` - время последнего прочтения

### Таблица `messages`
- `id` - уникальный идентификатор
- `conversation_id` - ID чата
- `sender_id` - ID отправителя
- `content` - содержимое сообщения
- `message_type` - тип сообщения (text)
- `created_at` - время создания

## 🧪 Тестирование

```bash
# Тест API чата
perl test_chat.pl

# Базовые тесты
perl test_basic.pl

# Проверка БД
perl check_db.pl
```

## 🔧 Настройка

### Смена пароля по умолчанию

```sql
-- Подключитесь к SQLite
sqlite3 chatik.db

-- Обновите пароль
UPDATE users SET password_hash = 'новый_пароль' WHERE username = 'admin';
```

### Изменение порта

```bash
perl chatik.pl daemon -l http://localhost:8080
```

### Добавление новых пользователей

```sql
-- Подключитесь к SQLite
sqlite3 chatik.db

-- Добавьте нового пользователя
INSERT INTO users (username, password_hash, password_salt, created_at, updated_at) 
VALUES ('новый_пользователь', 'пароль', 'соль', strftime('%s', 'now'), strftime('%s', 'now'));
```

## 🆘 Решение проблем

### Ошибка "Perl не найден"
- **Windows**: Установите Perl с https://strawberryperl.com/
- **Ubuntu/Debian**: `sudo apt-get install perl`
- **CentOS/RHEL**: `sudo yum install perl`

### Ошибка модулей
```bash
# Установите системные зависимости
sudo apt-get install -y build-essential libssl-dev zlib1g-dev libsqlite3-dev sqlite3 libyaml-dev libxml2-dev libxslt1-dev libffi-dev libc6-dev libcrypt-dev pkg-config

# Установите Perl модули
cpanm --installdeps . --force
```

### Ошибка DBD::SQLite
```bash
# Установите системные зависимости SQLite
sudo apt-get install -y libsqlite3-dev sqlite3 libsqlite3-0 libsqlite3-tcl

# Установите DBD::SQLite
cpanm DBD::SQLite
```

### Порт занят
```bash
perl chatik.pl daemon -l http://localhost:8080
```

### Проблемы с базой данных
```bash
# Удалите базу данных и перезапустите
rm chatik.db  # Linux/Mac
del chatik.db  # Windows
perl chatik.pl daemon
```

## 🔒 Безопасность

- Простая аутентификация через сессии
- Валидация входных данных
- Защита от SQL injection через prepared statements
- Проверка принадлежности чатов пользователям

## 🎉 Готово!

Ваше приложение Chatik готово к использованию! Это современное, простое и функциональное решение для общения в реальном времени.

### Особенности:
- **Поллинг**: Приложение проверяет новые сообщения каждые 2 секунды
- **Безопасность**: Простая аутентификация через сессии
- **Адаптивность**: Интерфейс работает на мобильных устройствах
- **Групповые чаты**: Поддержка чатов с несколькими участниками
- **Поиск**: Быстрый поиск пользователей по логину

---
**Сделано с ❤️ на Perl + Mojolicious**
