@echo off
echo 🚀 Запуск Chatik - Современного чат-приложения
echo.

REM Проверка наличия Perl
perl --version >nul 2>&1
if errorlevel 1 (
    echo ❌ Perl не найден! Установите Perl с https://strawberryperl.com/
    pause
    exit /b 1
)

echo ✅ Perl найден
echo.

REM Проверка зависимостей
echo 📦 Проверка зависимостей...
perl -e "use Mojolicious; use DBD::SQLite; use Crypt::Eksblowfish::Bcrypt; use JSON::Validator; use Mojolicious::Plugin::Database; use Test::More; print 'OK'"
if errorlevel 1 (
    echo ❌ Не все модули установлены!
    echo Устанавливаем зависимости...
    cpanm --installdeps . --quiet
    if errorlevel 1 (
        echo ❌ Ошибка установки зависимостей
        pause
        exit /b 1
    )
)

echo ✅ Зависимости установлены
echo.

REM Запуск приложения
echo 🌐 Запуск приложения...
echo 📱 Откройте браузер: http://localhost:3000
echo 🔐 Логин: admin, Пароль: admin123
echo.
echo Для остановки нажмите Ctrl+C
echo.

perl chatik.pl daemon
