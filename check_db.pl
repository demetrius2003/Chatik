#!/usr/bin/env perl

use strict;
use warnings;
use DBI;

# Подключение к базе данных
my $dbh = DBI->connect("dbi:SQLite:dbname=chatik.db", "", "", {
    RaiseError => 1,
    AutoCommit => 1,
    sqlite_unicode => 1
});

print "=== Проверка структуры базы данных Chatik ===\n\n";

# Проверяем существование таблиц
my @tables = qw(users conversations conversation_participants messages);
foreach my $table (@tables) {
    my $sth = $dbh->prepare("SELECT name FROM sqlite_master WHERE type='table' AND name=?");
    $sth->execute($table);
    if ($sth->fetchrow_array) {
        print "✅ Таблица '$table' существует\n";
        
        # Получаем структуру таблицы
        my $schema = $dbh->selectall_arrayref("PRAGMA table_info($table)");
        print "   Структура:\n";
        foreach my $col (@$schema) {
            print "     - $col->[1] ($col->[2])" . ($col->[3] ? " NOT NULL" : "") . ($col->[5] ? " PRIMARY KEY" : "") . "\n";
        }
        print "\n";
    } else {
        print "❌ Таблица '$table' НЕ существует\n";
    }
}

# Проверяем индексы
print "=== Проверка индексов ===\n";
my $indexes = $dbh->selectall_arrayref("SELECT name FROM sqlite_master WHERE type='index'");
foreach my $idx (@$indexes) {
    print "✅ Индекс: $idx->[0]\n";
}

# Проверяем данные
print "\n=== Проверка данных ===\n";
my $user_count = $dbh->selectrow_array("SELECT COUNT(*) FROM users");
print "Пользователей: $user_count\n";

my $conv_count = $dbh->selectrow_array("SELECT COUNT(*) FROM conversations");
print "Чатов: $conv_count\n";

my $msg_count = $dbh->selectrow_array("SELECT COUNT(*) FROM messages");
print "Сообщений: $msg_count\n";

my $part_count = $dbh->selectrow_array("SELECT COUNT(*) FROM conversation_participants");
print "Участников чатов: $part_count\n";

# Проверяем целостность
print "\n=== Проверка целостности ===\n";
my $integrity = $dbh->selectrow_array("PRAGMA integrity_check");
print "Целостность БД: $integrity\n";

$dbh->disconnect;
print "\n✅ Проверка завершена!\n";
