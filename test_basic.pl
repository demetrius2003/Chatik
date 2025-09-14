#!/usr/bin/env perl

use strict;
use warnings;
use Test::More;
use DBI;

# Тест основных функций приложения
plan tests => 10;

print "=== Базовое тестирование Chatik ===\n\n";

# Тест 1: Проверка синтаксиса основного файла
print "1. Проверка синтаксиса chatik.pl...\n";
my $syntax_check = `perl -c chatik.pl 2>&1`;
if ($syntax_check =~ /syntax OK/) {
    print "   ✅ Синтаксис корректен\n";
    ok(1, "Синтаксис chatik.pl");
} else {
    print "   ❌ Ошибка синтаксиса: $syntax_check\n";
    ok(0, "Синтаксис chatik.pl");
}

# Тест 2: Проверка существования файлов
print "\n2. Проверка существования файлов...\n";
my @required_files = qw(chatik.pl chatik.db templates/index_simple.html.ep templates/login_simple.html.ep templates/admin_simple.html.ep);
my $files_ok = 1;
foreach my $file (@required_files) {
    if (-f $file) {
        print "   ✅ $file\n";
    } else {
        print "   ❌ $file - НЕ НАЙДЕН\n";
        $files_ok = 0;
    }
}
ok($files_ok, "Все необходимые файлы существуют");

# Тест 3: Проверка подключения к базе данных
print "\n3. Проверка подключения к базе данных...\n";
my $dbh;
eval {
    $dbh = DBI->connect("dbi:SQLite:dbname=chatik.db", "", "", {
        RaiseError => 1,
        AutoCommit => 1,
        sqlite_unicode => 1
    });
};
if ($@) {
    print "   ❌ Ошибка подключения к БД: $@\n";
    ok(0, "Подключение к базе данных");
} else {
    print "   ✅ Подключение к БД успешно\n";
    ok(1, "Подключение к базе данных");
}

# Тест 4: Проверка структуры таблиц
if ($dbh) {
    print "\n4. Проверка структуры таблиц...\n";
    my @required_tables = qw(users conversations conversation_participants messages);
    my $tables_ok = 1;
    foreach my $table (@required_tables) {
        my $sth = $dbh->prepare("SELECT name FROM sqlite_master WHERE type='table' AND name=?");
        $sth->execute($table);
        if ($sth->fetchrow_array) {
            print "   ✅ Таблица $table\n";
        } else {
            print "   ❌ Таблица $table - НЕ НАЙДЕНА\n";
            $tables_ok = 0;
        }
    }
    ok($tables_ok, "Все необходимые таблицы существуют");
}

# Тест 5: Проверка наличия пользователя admin
if ($dbh) {
    print "\n5. Проверка пользователя admin...\n";
    my $admin_exists = $dbh->selectrow_array("SELECT COUNT(*) FROM users WHERE username = 'admin'");
    if ($admin_exists) {
        print "   ✅ Пользователь admin существует\n";
        ok(1, "Пользователь admin существует");
    } else {
        print "   ❌ Пользователь admin НЕ НАЙДЕН\n";
        ok(0, "Пользователь admin существует");
    }
}

# Тест 6: Проверка HTML шаблонов на валидность
print "\n6. Проверка HTML шаблонов...\n";
my @templates = qw(templates/index_simple.html.ep templates/login_simple.html.ep templates/admin_simple.html.ep);
my $templates_ok = 1;
foreach my $template (@templates) {
    if (open my $fh, '<', $template) {
        my $content = do { local $/; <$fh> };
        close $fh;
        
        # Проверяем наличие основных HTML тегов
        if ($content =~ /<html/ && $content =~ /<head/ && $content =~ /<body/ && $content =~ /<\/html>/) {
            print "   ✅ $template - валидный HTML\n";
        } else {
            print "   ❌ $template - невалидный HTML\n";
            $templates_ok = 0;
        }
    } else {
        print "   ❌ $template - не удалось открыть\n";
        $templates_ok = 0;
    }
}
ok($templates_ok, "HTML шаблоны валидны");

# Тест 7: Проверка JavaScript кода
print "\n7. Проверка JavaScript кода...\n";
if (open my $fh, '<', 'templates/index_simple.html.ep') {
    my $content = do { local $/; <$fh> };
    close $fh;
    
    # Проверяем наличие основных функций
    my @js_functions = qw(loadConversations sendMessage searchUsers createChat);
    my $js_ok = 1;
    foreach my $func (@js_functions) {
        if ($content =~ /function $func/) {
            print "   ✅ Функция $func найдена\n";
        } else {
            print "   ❌ Функция $func НЕ НАЙДЕНА\n";
            $js_ok = 0;
        }
    }
    ok($js_ok, "Основные JavaScript функции присутствуют");
} else {
    ok(0, "Не удалось проверить JavaScript");
}

# Тест 8: Проверка API endpoints в коде
print "\n8. Проверка API endpoints...\n";
if (open my $fh, '<', 'chatik.pl') {
    my $content = do { local $/; <$fh> };
    close $fh;
    
    my @api_endpoints = qw(/api/conversations /api/messages /api/users/search /api/auth/login);
    my $api_ok = 1;
    foreach my $endpoint (@api_endpoints) {
        if ($content =~ /$endpoint/) {
            print "   ✅ $endpoint\n";
        } else {
            print "   ❌ $endpoint - НЕ НАЙДЕН\n";
            $api_ok = 0;
        }
    }
    ok($api_ok, "API endpoints присутствуют");
} else {
    ok(0, "Не удалось проверить API endpoints");
}

# Тест 9: Проверка зависимостей
print "\n9. Проверка зависимостей...\n";
my @modules = qw(Mojolicious DBD::SQLite Crypt::Eksblowfish::Bcrypt JSON::Validator);
my $modules_ok = 1;
foreach my $module (@modules) {
    eval "use $module;";
    if ($@) {
        print "   ❌ $module - НЕ УСТАНОВЛЕН\n";
        $modules_ok = 0;
    } else {
        print "   ✅ $module\n";
    }
}
ok($modules_ok, "Все необходимые модули установлены");

# Тест 10: Проверка конфигурации
print "\n10. Проверка конфигурации...\n";
if (open my $fh, '<', 'chatik.pl') {
    my $content = do { local $/; <$fh> };
    close $fh;
    
    my $config_ok = 1;
    
    # Проверяем настройки базы данных
    if ($content =~ /dbi:SQLite:dbname=chatik\.db/) {
        print "   ✅ Настройка БД корректна\n";
    } else {
        print "   ❌ Настройка БД некорректна\n";
        $config_ok = 0;
    }
    
    # Проверяем секретный ключ
    if ($content =~ /chatik_secret_key/) {
        print "   ✅ Секретный ключ настроен\n";
    } else {
        print "   ❌ Секретный ключ не настроен\n";
        $config_ok = 0;
    }
    
    ok($config_ok, "Конфигурация корректна");
} else {
    ok(0, "Не удалось проверить конфигурацию");
}

# Закрываем соединение с БД
$dbh->disconnect if $dbh;

print "\n=== Тестирование завершено ===\n";
print "Проверьте результаты выше для выявления проблем.\n";
