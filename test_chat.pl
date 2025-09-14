#!/usr/bin/env perl

use strict;
use warnings;
use LWP::UserAgent;
use JSON;
use Data::Dumper;

# Тестирование API чата Chatik
my $base_url = 'http://localhost:3000';
my $ua = LWP::UserAgent->new;

print "=== Тестирование Chatik API ===\n\n";

# 1. Регистрация тестового пользователя
print "1. Регистрация пользователя 'testuser'...\n";
my $register_response = $ua->post("$base_url/api/auth/register", 
    Content => JSON::encode_json({
        username => 'testuser',
        password => 'testpass123',
        email => 'test@example.com'
    }),
    Content_Type => 'application/json'
);

if ($register_response->is_success) {
    my $register_data = JSON::decode_json($register_response->content);
    print "   ✓ Пользователь зарегистрирован: ID $register_data->{user}->{id}\n";
} else {
    print "   ✗ Ошибка регистрации: " . $register_response->status_line . "\n";
}

# 2. Вход в систему
print "\n2. Вход в систему...\n";
my $login_response = $ua->post("$base_url/api/auth/login",
    Content => JSON::encode_json({
        username => 'admin',
        password => 'admin123'
    }),
    Content_Type => 'application/json'
);

if ($login_response->is_success) {
    my $login_data = JSON::decode_json($login_response->content);
    print "   ✓ Вход выполнен успешно\n";
    
    # Сохраняем куки для дальнейших запросов
    $ua->cookie_jar({});
    $ua->cookie_jar->extract_cookies($login_response);
} else {
    print "   ✗ Ошибка входа: " . $login_response->status_line . "\n";
    exit 1;
}

# 3. Поиск пользователей
print "\n3. Поиск пользователей...\n";
my $search_response = $ua->get("$base_url/api/users/search?q=test");
if ($search_response->is_success) {
    my $users = JSON::decode_json($search_response->content);
    print "   ✓ Найдено пользователей: " . scalar(@$users) . "\n";
    foreach my $user (@$users) {
        print "     - $user->{username} (ID: $user->{id})\n";
    }
} else {
    print "   ✗ Ошибка поиска: " . $search_response->status_line . "\n";
}

# 4. Создание чата
print "\n4. Создание чата...\n";
my $create_chat_response = $ua->post("$base_url/api/conversations",
    Content => JSON::encode_json({
        participants => [2], # ID тестового пользователя
        type => 'private'
    }),
    Content_Type => 'application/json'
);

if ($create_chat_response->is_success) {
    my $chat_data = JSON::decode_json($create_chat_response->content);
    my $chat_id = $chat_data->{id};
    print "   ✓ Чат создан: ID $chat_id\n";
    
    # 5. Отправка сообщения
    print "\n5. Отправка сообщения...\n";
    my $message_response = $ua->post("$base_url/api/conversations/$chat_id/messages",
        Content => JSON::encode_json({
            content => 'Привет! Это тестовое сообщение.'
        }),
        Content_Type => 'application/json'
    );
    
    if ($message_response->is_success) {
        my $msg_data = JSON::decode_json($message_response->content);
        print "   ✓ Сообщение отправлено: ID $msg_data->{id}\n";
    } else {
        print "   ✗ Ошибка отправки сообщения: " . $message_response->status_line . "\n";
    }
    
    # 6. Получение сообщений
    print "\n6. Получение сообщений...\n";
    my $messages_response = $ua->get("$base_url/api/conversations/$chat_id/messages");
    if ($messages_response->is_success) {
        my $messages = JSON::decode_json($messages_response->content);
        print "   ✓ Получено сообщений: " . scalar(@$messages) . "\n";
        foreach my $msg (@$messages) {
            print "     - $msg->{sender_username}: $msg->{content}\n";
        }
    } else {
        print "   ✗ Ошибка получения сообщений: " . $messages_response->status_line . "\n";
    }
    
    # 7. Получение списка чатов
    print "\n7. Получение списка чатов...\n";
    my $conversations_response = $ua->get("$base_url/api/conversations");
    if ($conversations_response->is_success) {
        my $conversations = JSON::decode_json($conversations_response->content);
        print "   ✓ Получено чатов: " . scalar(@$conversations) . "\n";
        foreach my $conv (@$conversations) {
            print "     - $conv->{name} (ID: $conv->{id}, тип: $conv->{type})\n";
        }
    } else {
        print "   ✗ Ошибка получения чатов: " . $conversations_response->status_line . "\n";
    }
    
} else {
    print "   ✗ Ошибка создания чата: " . $create_chat_response->status_line . "\n";
}

print "\n=== Тестирование завершено ===\n";
