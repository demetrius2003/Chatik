#!/bin/bash

echo "🚀 Установка Chatik через apt (без компиляции)"
echo

# Установка системных зависимостей
echo "📦 Установка системных зависимостей..."
sudo apt-get update -qq
sudo apt-get install -y -qq \
    build-essential \
    libssl-dev \
    zlib1g-dev \
    libsqlite3-dev \
    sqlite3 \
    libyaml-dev \
    libxml2-dev \
    libxslt1-dev \
    libffi-dev \
    libc6-dev \
    libcrypt-dev \
    pkg-config \
    libsqlite3-0 \
    libsqlite3-tcl

echo "✅ Системные зависимости установлены"

# Установка Perl модулей через apt
echo "📦 Установка Perl модулей через apt..."

# Основные модули
sudo apt-get install -y -qq \
    libmojolicious-perl \
    libdbd-sqlite3-perl \
    libcrypt-eksblowfish-bcrypt-perl \
    libjson-validator-perl \
    libtest-more-perl

# Дополнительные модули, которые могут понадобиться
sudo apt-get install -y -qq \
    libdbi-perl \
    libyaml-libyaml-perl \
    libjson-perl

echo "✅ Perl модули установлены"

# Проверка установки
echo "🔍 Проверка установки модулей..."

modules=(
    "Mojolicious"
    "DBD::SQLite"
    "Crypt::Eksblowfish::Bcrypt"
    "JSON::Validator"
    "Mojolicious::Plugin::Database"
    "Test::More"
)

all_ok=true

for module in "${modules[@]}"; do
    if perl -e "use $module; print 'OK'" 2>/dev/null; then
        echo "✅ $module установлен"
    else
        echo "❌ $module не установлен"
        all_ok=false
    fi
done

if [ "$all_ok" = true ]; then
    echo
    echo "🎉 Все модули установлены через apt!"
    echo "Запускаем приложение..."
    echo
    perl chatik.pl daemon
else
    echo
    echo "⚠️  Не все модули установлены через apt"
    echo "Попробуем установить недостающие через cpanm..."
    
    # Установка cpanm если не установлен
    if ! command -v cpanm &> /dev/null; then
        echo "📦 Установка cpanm..."
        curl -L https://cpanmin.us | perl - App::cpanminus
    fi
    
    # Установка недостающих модулей
    cpanm --installdeps . --quiet
    if [ $? -eq 0 ]; then
        echo "✅ Недостающие модули установлены через cpanm"
        echo "Запускаем приложение..."
        echo
        perl chatik.pl daemon
    else
        echo "❌ Не удалось установить все модули"
        echo "Попробуйте установить вручную:"
        echo "  sudo apt-get install libmojolicious-perl libdbd-sqlite3-perl libcrypt-eksblowfish-bcrypt-perl libjson-validator-perl libtest-more-perl"
        echo "  cpanm --installdeps . --force"
        exit 1
    fi
fi
