#!/bin/bash

echo "🚀 Запуск Chatik - Современного чат-приложения"
echo

# Проверка наличия Perl
if ! command -v perl &> /dev/null; then
    echo "❌ Perl не найден! Установите Perl"
    exit 1
fi

echo "✅ Perl найден"
echo

# Установка системных зависимостей для Ubuntu/Debian
echo "🔧 Проверка системных зависимостей..."
if command -v apt-get &> /dev/null; then
    echo "📦 Установка системных пакетов для Ubuntu/Debian..."
    sudo apt-get update -qq
    
    # Установка основных пакетов
    sudo apt-get install -y -qq \
        build-essential \
        libssl-dev \
        zlib1g-dev \
        libyaml-dev \
        libxml2-dev \
        libxslt1-dev \
        libffi-dev \
        libc6-dev \
        libcrypt-dev \
        pkg-config
    
    # Установка SQLite пакетов отдельно с проверкой
    echo "📦 Установка SQLite пакетов..."
    sudo apt-get install -y -qq sqlite3 libsqlite3-0 libsqlite3-tcl
    sudo apt-get install -y -qq libsqlite3-dev
    
    # Проверка установки libsqlite3-dev
    if ! dpkg -l | grep -q "^ii  libsqlite3-dev "; then
        echo "❌ libsqlite3-dev не установлен, пробуем альтернативный способ..."
        sudo apt-get install -y -qq libsqlite3-dev || {
            echo "❌ Не удалось установить libsqlite3-dev"
            echo "Попробуйте вручную: sudo apt-get install libsqlite3-dev"
            exit 1
        }
    fi
    
    echo "✅ Системные зависимости установлены"
elif command -v yum &> /dev/null; then
    echo "📦 Установка системных пакетов для CentOS/RHEL..."
    sudo yum install -y -q \
        gcc \
        gcc-c++ \
        make \
        openssl-devel \
        zlib-devel \
        sqlite-devel \
        libyaml-devel \
        libxml2-devel \
        libxslt-devel \
        libffi-devel \
        glibc-devel \
        pkgconfig
    echo "✅ Системные зависимости установлены"
elif command -v dnf &> /dev/null; then
    echo "📦 Установка системных пакетов для Fedora..."
    sudo dnf install -y -q \
        gcc \
        gcc-c++ \
        make \
        openssl-devel \
        zlib-devel \
        sqlite-devel \
        libyaml-devel \
        libxml2-devel \
        libxslt-devel \
        libffi-devel \
        glibc-devel \
        pkgconfig
    echo "✅ Системные зависимости установлены"
else
    echo "⚠️  Неизвестный дистрибутив Linux. Убедитесь, что установлены:"
    echo "   - build-essential (gcc, make)"
    echo "   - libssl-dev"
    echo "   - libsqlite3-dev"
    echo "   - libyaml-dev"
    echo "   - zlib1g-dev"
fi
echo

# Проверка наличия cpanm
if ! command -v cpanm &> /dev/null; then
    echo "📦 Установка cpanm..."
    curl -L https://cpanmin.us | perl - App::cpanminus
    if [ $? -ne 0 ]; then
        echo "❌ Ошибка установки cpanm"
        exit 1
    fi
    echo "✅ cpanm установлен"
fi

# Проверка зависимостей
echo "📦 Проверка зависимостей..."
perl -e "use Mojolicious; use DBD::SQLite; use Crypt::Eksblowfish::Bcrypt; use JSON::Validator; use Mojolicious::Plugin::Database; use Test::More; print 'OK'"
if [ $? -ne 0 ]; then
    echo "❌ Не все модули установлены!"
    echo "Рекомендуется использовать: ./install_apt_only.sh"
    echo "Или устанавливаем зависимости через cpanm..."
    
    # Специальная установка DBD::SQLite
    if ! perl -e "use DBD::SQLite; print 'OK'" 2>/dev/null; then
        echo "📦 Установка DBD::SQLite..."
        echo "Попробуйте установить через apt:"
        echo "  sudo apt-get install libdbd-sqlite3-perl"
        echo "Или используйте: ./install_apt_only.sh"
        exit 1
    fi
    
    # Установка остальных модулей
    cpanm --installdeps . --quiet
    if [ $? -ne 0 ]; then
        echo "❌ Ошибка установки зависимостей"
        echo "Попробуйте установить зависимости вручную:"
        echo "  cpanm --installdeps . --force"
        exit 1
    fi
fi

echo "✅ Зависимости установлены"
echo

# Запуск приложения
echo "🌐 Запуск приложения..."
echo "📱 Откройте браузер: http://localhost:3000"
echo "🔐 Логин: admin, Пароль: admin123"
echo
echo "Для остановки нажмите Ctrl+C"
echo

perl chatik.pl daemon
