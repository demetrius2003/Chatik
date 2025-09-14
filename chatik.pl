#!/usr/bin/env perl

use Mojolicious::Lite;
use Mojo::Util qw(secure_compare);
use Crypt::Eksblowfish::Bcrypt qw(bcrypt);
use Time::Piece;

# Подключение плагинов
plugin 'Database' => {
    dsn => 'dbi:SQLite:dbname=chatik.db',
    options => { 
        RaiseError => 1, 
        AutoCommit => 1,
        sqlite_unicode => 1
    }
};

# Простая аутентификация через сессии
sub authenticate_user {
    my ($c, $username, $password) = @_;
    my $db = $c->db;
    my $user = $db->selectrow_hashref(
        'SELECT * FROM users WHERE username = ?', 
        undef, $username
    );
    
    if ($user) {
        # Простая проверка пароля для тестирования
        if ($user->{password_hash} eq $password) {
            return $user;
        }
    }
    return undef;
}

sub is_user_authenticated {
    my $c = shift;
    return $c->session('user_id') ? 1 : 0;
}

sub current_user {
    my $c = shift;
    return undef unless is_user_authenticated($c);
    my $db = $c->db;
    return $db->selectrow_hashref(
        'SELECT * FROM users WHERE id = ?', 
        undef, $c->session('user_id')
    );
}

# Настройка безопасности
app->secrets(['chatik_secret_key_change_in_production']);

# Инициализация базы данных
app->hook(before_server_start => sub {
    my $db = app->db;
    
    # Создание таблиц
    $db->do(q{
        CREATE TABLE IF NOT EXISTS users (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            username VARCHAR(50) UNIQUE NOT NULL,
            password_hash VARCHAR(255) NOT NULL,
            password_salt VARCHAR(255) NOT NULL,
            email VARCHAR(100),
            created_at INTEGER NOT NULL,
            updated_at INTEGER NOT NULL
        )
    });
    
    # Таблица для чатов (conversations)
    $db->do(q{
        CREATE TABLE IF NOT EXISTS conversations (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name VARCHAR(255),
            type VARCHAR(20) NOT NULL DEFAULT 'private',
            created_by INTEGER NOT NULL,
            created_at INTEGER NOT NULL,
            updated_at INTEGER NOT NULL,
            FOREIGN KEY (created_by) REFERENCES users (id)
        )
    });
    
    # Таблица участников чатов
    $db->do(q{
        CREATE TABLE IF NOT EXISTS conversation_participants (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            conversation_id INTEGER NOT NULL,
            user_id INTEGER NOT NULL,
            joined_at INTEGER NOT NULL,
            last_read_at INTEGER,
            FOREIGN KEY (conversation_id) REFERENCES conversations (id),
            FOREIGN KEY (user_id) REFERENCES users (id),
            UNIQUE(conversation_id, user_id)
        )
    });
    
    # Таблица сообщений
    $db->do(q{
        CREATE TABLE IF NOT EXISTS messages (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            conversation_id INTEGER NOT NULL,
            sender_id INTEGER NOT NULL,
            content TEXT NOT NULL,
            message_type VARCHAR(20) DEFAULT 'text',
            created_at INTEGER NOT NULL,
            FOREIGN KEY (conversation_id) REFERENCES conversations (id),
            FOREIGN KEY (sender_id) REFERENCES users (id)
        )
    });
    
    # Создание индексов
    $db->do('CREATE INDEX IF NOT EXISTS idx_conversations_created_by ON conversations (created_by)');
    $db->do('CREATE INDEX IF NOT EXISTS idx_conversations_type ON conversations (type)');
    $db->do('CREATE INDEX IF NOT EXISTS idx_conversation_participants_conversation_id ON conversation_participants (conversation_id)');
    $db->do('CREATE INDEX IF NOT EXISTS idx_conversation_participants_user_id ON conversation_participants (user_id)');
    $db->do('CREATE INDEX IF NOT EXISTS idx_messages_conversation_id ON messages (conversation_id)');
    $db->do('CREATE INDEX IF NOT EXISTS idx_messages_sender_id ON messages (sender_id)');
    $db->do('CREATE INDEX IF NOT EXISTS idx_messages_created_at ON messages (created_at)');
    
    # Создание админа по умолчанию
    my $admin_exists = $db->selectrow_array('SELECT COUNT(*) FROM users WHERE username = ?', undef, 'admin');
    unless ($admin_exists) {
        # Простое хеширование для тестирования
        my $salt = 'simple_salt_' . time();
        my $hash = 'admin123';  # Простой пароль для тестирования
        
        $db->do(
            'INSERT INTO users (username, password_hash, password_salt, created_at, updated_at) VALUES (?, ?, ?, ?, ?)',
            undef, 'admin', $hash, $salt, time(), time()
        );
        
        print "Создан пользователь admin с паролем admin123\n";
    }
});

# Middleware для проверки аутентификации
under sub {
    my $c = shift;
    return 1 if $c->req->url->path =~ m{^/(login|register|api/auth)};
    return $c->redirect_to('login') unless is_user_authenticated($c);
    1;
};

# Главная страница
get '/' => sub {
    my $c = shift;
    $c->render(template => 'index_simple');
};

# API маршруты
my $api = app->routes->under('/api');

# Аутентификация API
$api->get('/auth/check' => sub {
    my $c = shift;
    if (is_user_authenticated($c)) {
        my $user = current_user($c);
        $c->render(json => { 
            success => 1, 
            user => { 
                id => $user->{id},
                username => $user->{username}
            }
        });
    } else {
        $c->render(json => { success => 0 }, status => 401);
    }
});

$api->post('/auth/login' => sub {
    my $c = shift;
    my $data = $c->req->json;
    
    # Отладочная информация
    warn "Login attempt: username=$data->{username}, password=$data->{password}";
    
    my $user = authenticate_user($c, $data->{username}, $data->{password});
    if ($user) {
        warn "Login successful for user: $user->{username}";
        $c->session(user_id => $user->{id});
        $c->render(json => { 
            success => 1, 
            user => { 
                id => $user->{id},
                username => $user->{username}
            }
        });
    } else {
        warn "Login failed for user: $data->{username}";
        $c->render(json => { success => 0, error => 'Invalid credentials' }, status => 401);
    }
});

$api->post('/auth/logout' => sub {
    my $c = shift;
    $c->session(expires => 1);
    $c->render(json => { success => 1 });
});

$api->post('/auth/register' => sub {
    my $c = shift;
    my $data = $c->req->json;
    my $db = $c->db;
    
    # Валидация
    unless ($data->{username} && $data->{password}) {
        return $c->render(json => { success => 0, error => 'Username and password are required' }, status => 400);
    }
    
    # Проверка длины
    if (length($data->{username}) < 3 || length($data->{username}) > 50) {
        return $c->render(json => { success => 0, error => 'Username must be 3-50 characters' }, status => 400);
    }
    
    if (length($data->{password}) < 3) {
        return $c->render(json => { success => 0, error => 'Password must be at least 3 characters' }, status => 400);
    }
    
    # Проверка существования пользователя
    my $existing = $db->selectrow_array('SELECT COUNT(*) FROM users WHERE username = ?', undef, $data->{username});
    if ($existing) {
        return $c->render(json => { success => 0, error => 'Username already exists' }, status => 400);
    }
    
    # Создание пользователя
    my $salt = 'simple_salt_' . time() . '_' . rand(1000);
    my $hash = $data->{password};  # Простое хеширование для тестирования
    
    $db->do(
        'INSERT INTO users (username, password_hash, password_salt, email, created_at, updated_at) VALUES (?, ?, ?, ?, ?, ?)',
        undef, $data->{username}, $hash, $salt, $data->{email} || '', time(), time()
    );
    
    my $user_id = $db->last_insert_id('', '', '', '');
    unless ($user_id) {
        my $last_id = $db->selectrow_array('SELECT id FROM users WHERE username = ? ORDER BY id DESC LIMIT 1', undef, $data->{username});
        $user_id = $last_id if $last_id;
    }
    
    warn "User registered: $data->{username} (ID: $user_id)";
    
    # Автоматический вход после регистрации
    $c->session(user_id => $user_id);
    $c->render(json => { 
        success => 1, 
        user => { 
            id => $user_id,
            username => $data->{username}
        }
    });
});

# API для чатов
$api->get('/conversations' => sub {
    my $c = shift;
    my $db = $c->db;
    
    # Проверяем аутентификацию
    my $user = current_user($c);
    unless ($user) {
        return $c->render(json => { success => 0, error => 'Not authenticated' }, status => 401);
    }
    
    my $user_id = $user->{id};
    
    # Получаем чаты пользователя с последними сообщениями
    my $conversations = $db->selectall_arrayref(q{
        SELECT DISTINCT c.id, c.name, c.type, c.created_at, c.updated_at,
               u.username as created_by_username,
               m.content as last_message,
               m.created_at as last_message_time,
               m.sender_id as last_message_sender_id,
               u2.username as last_message_sender_username
        FROM conversations c
        JOIN conversation_participants cp ON c.id = cp.conversation_id
        LEFT JOIN users u ON c.created_by = u.id
        LEFT JOIN messages m ON c.id = m.conversation_id
        LEFT JOIN users u2 ON m.sender_id = u2.id
        WHERE cp.user_id = ?
        AND (m.id IS NULL OR m.id = (
            SELECT MAX(id) FROM messages WHERE conversation_id = c.id
        ))
        ORDER BY COALESCE(m.created_at, c.updated_at) DESC
    }, { Slice => {} }, $user_id);
    
    # Форматирование дат
    $_->{created_at_formatted} = localtime($_->{created_at})->strftime('%d.%m.%Y %H:%M') for @$conversations;
    $_->{updated_at_formatted} = localtime($_->{updated_at})->strftime('%d.%m.%Y %H:%M') for @$conversations;
    $_->{last_message_time_formatted} = localtime($_->{last_message_time})->strftime('%d.%m.%Y %H:%M') if $_->{last_message_time};
    
    $c->render(json => $conversations);
});

$api->post('/conversations' => sub {
    my $c = shift;
    my $data = $c->req->json;
    my $db = $c->db;
    
    # Проверяем аутентификацию
    my $user = current_user($c);
    unless ($user) {
        return $c->render(json => { success => 0, error => 'Not authenticated' }, status => 401);
    }
    
    my $user_id = $user->{id};
    my $now = time();
    
    # Валидация
    unless ($data->{participants} && ref($data->{participants}) eq 'ARRAY' && @{$data->{participants}}) {
        return $c->render(json => { success => 0, error => 'Participants are required' }, status => 400);
    }
    
    # Проверяем, что все участники существуют
    my $participant_ids = $data->{participants};
    my $placeholders = join(',', ('?') x @$participant_ids);
    my $existing_users = $db->selectall_arrayref(
        "SELECT id FROM users WHERE id IN ($placeholders)",
        undef, @$participant_ids
    );
    
    if (@$existing_users != @$participant_ids) {
        return $c->render(json => { success => 0, error => 'Some participants not found' }, status => 400);
    }
    
    # Создаем чат
    my $conversation_type = $data->{type} || (@$participant_ids == 1 ? 'private' : 'group');
    my $conversation_name = $data->{name} || ($conversation_type eq 'private' ? undef : 'Group Chat');
    
    $db->do(
        'INSERT INTO conversations (name, type, created_by, created_at, updated_at) VALUES (?, ?, ?, ?, ?)',
        undef, $conversation_name, $conversation_type, $user_id, $now, $now
    );
    
    my $conversation_id = $db->last_insert_id('', '', '', '');
    unless ($conversation_id) {
        my $last_id = $db->selectrow_array('SELECT id FROM conversations WHERE created_by = ? ORDER BY id DESC LIMIT 1', undef, $user_id);
        $conversation_id = $last_id if $last_id;
    }
    
    # Добавляем участников
    for my $participant_id (@$participant_ids) {
        $db->do(
            'INSERT INTO conversation_participants (conversation_id, user_id, joined_at) VALUES (?, ?, ?)',
            undef, $conversation_id, $participant_id, $now
        );
    }
    
    # Добавляем создателя как участника
    $db->do(
        'INSERT OR IGNORE INTO conversation_participants (conversation_id, user_id, joined_at) VALUES (?, ?, ?)',
        undef, $conversation_id, $user_id, $now
    );
    
    $c->render(json => { success => 1, id => $conversation_id });
});

# API для сообщений
$api->get('/conversations/:id/messages' => sub {
    my $c = shift;
    my $conversation_id = $c->param('id');
    my $db = $c->db;
    
    # Проверяем аутентификацию
    my $user = current_user($c);
    unless ($user) {
        return $c->render(json => { success => 0, error => 'Not authenticated' }, status => 401);
    }
    
    my $user_id = $user->{id};
    
    # Проверяем, что пользователь участвует в чате
    my $is_participant = $db->selectrow_array(
        'SELECT COUNT(*) FROM conversation_participants WHERE conversation_id = ? AND user_id = ?',
        undef, $conversation_id, $user_id
    );
    
    unless ($is_participant) {
        return $c->render(json => { success => 0, error => 'Access denied' }, status => 403);
    }
    
    # Получаем сообщения
    my $messages = $db->selectall_arrayref(q{
        SELECT m.id, m.content, m.message_type, m.created_at, m.sender_id,
               u.username as sender_username
        FROM messages m
        JOIN users u ON m.sender_id = u.id
        WHERE m.conversation_id = ?
        ORDER BY m.created_at ASC
    }, { Slice => {} }, $conversation_id);
    
    # Форматирование дат
    $_->{created_at_formatted} = localtime($_->{created_at})->strftime('%d.%m.%Y %H:%M') for @$messages;
    
    $c->render(json => $messages);
});

$api->post('/conversations/:id/messages' => sub {
    my $c = shift;
    my $conversation_id = $c->param('id');
    my $data = $c->req->json;
    my $db = $c->db;
    
    # Проверяем аутентификацию
    my $user = current_user($c);
    unless ($user) {
        return $c->render(json => { success => 0, error => 'Not authenticated' }, status => 401);
    }
    
    my $user_id = $user->{id};
    
    # Проверяем, что пользователь участвует в чате
    my $is_participant = $db->selectrow_array(
        'SELECT COUNT(*) FROM conversation_participants WHERE conversation_id = ? AND user_id = ?',
        undef, $conversation_id, $user_id
    );
    
    unless ($is_participant) {
        return $c->render(json => { success => 0, error => 'Access denied' }, status => 403);
    }
    
    # Валидация
    unless ($data->{content} && $data->{content} =~ /\S/) {
        return $c->render(json => { success => 0, error => 'Message content is required' }, status => 400);
    }
    
    my $now = time();
    
    # Создаем сообщение
    $db->do(
        'INSERT INTO messages (conversation_id, sender_id, content, message_type, created_at) VALUES (?, ?, ?, ?, ?)',
        undef, $conversation_id, $user_id, $data->{content}, $data->{message_type} || 'text', $now
    );
    
    my $message_id = $db->last_insert_id('', '', '', '');
    unless ($message_id) {
        my $last_id = $db->selectrow_array('SELECT id FROM messages WHERE conversation_id = ? ORDER BY id DESC LIMIT 1', undef, $conversation_id);
        $message_id = $last_id if $last_id;
    }
    
    # Обновляем время последнего обновления чата
    $db->do(
        'UPDATE conversations SET updated_at = ? WHERE id = ?',
        undef, $now, $conversation_id
    );
    
    $c->render(json => { success => 1, id => $message_id });
});

# API для поиска пользователей
$api->get('/users/search' => sub {
    my $c = shift;
    my $db = $c->db;
    my $query = $c->param('q') || '';
    
    # Проверяем аутентификацию
    my $user = current_user($c);
    unless ($user) {
        return $c->render(json => { success => 0, error => 'Not authenticated' }, status => 401);
    }
    
    my $user_id = $user->{id};
    
    # Поиск пользователей по логину
    my $users = $db->selectall_arrayref(q{
        SELECT id, username, email, created_at
        FROM users
        WHERE username LIKE ? AND id != ?
        ORDER BY username
        LIMIT 20
    }, { Slice => {} }, "%$query%", $user_id);
    
    # Форматирование дат
    $_->{created_at_formatted} = localtime($_->{created_at})->strftime('%d.%m.%Y') for @$users;
    
    $c->render(json => $users);
});

# API для поллинга новых сообщений
$api->get('/conversations/:id/messages/new' => sub {
    my $c = shift;
    my $conversation_id = $c->param('id');
    my $last_message_id = $c->param('last_message_id') || 0;
    my $db = $c->db;
    
    # Проверяем аутентификацию
    my $user = current_user($c);
    unless ($user) {
        return $c->render(json => { success => 0, error => 'Not authenticated' }, status => 401);
    }
    
    my $user_id = $user->{id};
    
    # Проверяем, что пользователь участвует в чате
    my $is_participant = $db->selectrow_array(
        'SELECT COUNT(*) FROM conversation_participants WHERE conversation_id = ? AND user_id = ?',
        undef, $conversation_id, $user_id
    );
    
    unless ($is_participant) {
        return $c->render(json => { success => 0, error => 'Access denied' }, status => 403);
    }
    
    # Получаем новые сообщения
    my $messages = $db->selectall_arrayref(q{
        SELECT m.id, m.content, m.message_type, m.created_at, m.sender_id,
               u.username as sender_username
        FROM messages m
        JOIN users u ON m.sender_id = u.id
        WHERE m.conversation_id = ? AND m.id > ?
        ORDER BY m.created_at ASC
    }, { Slice => {} }, $conversation_id, $last_message_id);
    
    # Форматирование дат
    $_->{created_at_formatted} = localtime($_->{created_at})->strftime('%d.%m.%Y %H:%M') for @$messages;
    
    $c->render(json => $messages);
});

# API для получения информации о чате
$api->get('/conversations/:id' => sub {
    my $c = shift;
    my $conversation_id = $c->param('id');
    my $db = $c->db;
    
    # Проверяем аутентификацию
    my $user = current_user($c);
    unless ($user) {
        return $c->render(json => { success => 0, error => 'Not authenticated' }, status => 401);
    }
    
    my $user_id = $user->{id};
    
    # Проверяем, что пользователь участвует в чате
    my $is_participant = $db->selectrow_array(
        'SELECT COUNT(*) FROM conversation_participants WHERE conversation_id = ? AND user_id = ?',
        undef, $conversation_id, $user_id
    );
    
    unless ($is_participant) {
        return $c->render(json => { success => 0, error => 'Access denied' }, status => 403);
    }
    
    # Получаем информацию о чате
    my $conversation = $db->selectrow_hashref(q{
        SELECT c.id, c.name, c.type, c.created_at, c.updated_at,
               u.username as created_by_username
        FROM conversations c
        LEFT JOIN users u ON c.created_by = u.id
        WHERE c.id = ?
    }, undef, $conversation_id);
    
    unless ($conversation) {
        return $c->render(json => { success => 0, error => 'Conversation not found' }, status => 404);
    }
    
    # Получаем участников чата
    my $participants = $db->selectall_arrayref(q{
        SELECT u.id, u.username, u.email, cp.joined_at
        FROM conversation_participants cp
        JOIN users u ON cp.user_id = u.id
        WHERE cp.conversation_id = ?
        ORDER BY cp.joined_at ASC
    }, { Slice => {} }, $conversation_id);
    
    # Форматирование дат
    $conversation->{created_at_formatted} = localtime($conversation->{created_at})->strftime('%d.%m.%Y %H:%M');
    $conversation->{updated_at_formatted} = localtime($conversation->{updated_at})->strftime('%d.%m.%Y %H:%M');
    $_->{joined_at_formatted} = localtime($_->{joined_at})->strftime('%d.%m.%Y %H:%M') for @$participants;
    
    $conversation->{participants} = $participants;
    
    $c->render(json => $conversation);
});

# API для управления пользователями (только для админа)
$api->get('/admin/users' => sub {
    my $c = shift;
    my $db = $c->db;
    
    # Проверяем, что пользователь - админ
    my $user = current_user($c);
    unless ($user && $user->{username} eq 'admin') {
        return $c->render(json => { success => 0, error => 'Access denied' }, status => 403);
    }
    
    my $users = $db->selectall_arrayref(
        'SELECT id, username, email, created_at, updated_at FROM users ORDER BY created_at DESC',
        { Slice => {} }
    );
    
    # Форматирование дат
    $_->{created_at_formatted} = localtime($_->{created_at})->strftime('%d.%m.%Y %H:%M') for @$users;
    $_->{updated_at_formatted} = localtime($_->{updated_at})->strftime('%d.%m.%Y %H:%M') for @$users;
    
    $c->render(json => $users);
});

$api->post('/admin/users' => sub {
    my $c = shift;
    my $data = $c->req->json;
    my $db = $c->db;
    
    # Проверяем, что пользователь - админ
    my $user = current_user($c);
    unless ($user && $user->{username} eq 'admin') {
        return $c->render(json => { success => 0, error => 'Access denied' }, status => 403);
    }
    
    # Валидация
    unless ($data->{username} && $data->{password}) {
        return $c->render(json => { success => 0, error => 'Username and password are required' }, status => 400);
    }
    
    # Проверка существования пользователя
    my $existing = $db->selectrow_array('SELECT COUNT(*) FROM users WHERE username = ?', undef, $data->{username});
    if ($existing) {
        return $c->render(json => { success => 0, error => 'Username already exists' }, status => 400);
    }
    
    # Создание пользователя
    my $salt = 'simple_salt_' . time() . '_' . rand(1000);
    my $hash = $data->{password};
    
    $db->do(
        'INSERT INTO users (username, password_hash, password_salt, email, created_at, updated_at) VALUES (?, ?, ?, ?, ?, ?)',
        undef, $data->{username}, $hash, $salt, $data->{email} || '', time(), time()
    );
    
    my $user_id = $db->last_insert_id('', '', '', '');
    unless ($user_id) {
        my $last_id = $db->selectrow_array('SELECT id FROM users WHERE username = ? ORDER BY id DESC LIMIT 1', undef, $data->{username});
        $user_id = $last_id if $last_id;
    }
    
    $c->render(json => { success => 1, id => $user_id });
});

$api->put('/admin/users/:id' => sub {
    my $c = shift;
    my $id = $c->param('id');
    my $data = $c->req->json;
    my $db = $c->db;
    
    # Проверяем, что пользователь - админ
    my $user = current_user($c);
    unless ($user && $user->{username} eq 'admin') {
        return $c->render(json => { success => 0, error => 'Access denied' }, status => 403);
    }
    
    # Валидация
    unless ($data->{username}) {
        return $c->render(json => { success => 0, error => 'Username is required' }, status => 400);
    }
    
    # Проверка существования пользователя
    my $existing = $db->selectrow_array('SELECT COUNT(*) FROM users WHERE username = ? AND id != ?', undef, $data->{username}, $id);
    if ($existing) {
        return $c->render(json => { success => 0, error => 'Username already exists' }, status => 400);
    }
    
    # Обновление пользователя
    my $update_fields = ['username = ?', 'email = ?'];
    my @values = ($data->{username}, $data->{email} || '');
    
    if ($data->{password}) {
        push @$update_fields, 'password_hash = ?', 'password_salt = ?';
        my $salt = 'simple_salt_' . time() . '_' . rand(1000);
        push @values, $data->{password}, $salt;
    }
    
    push @values, time(), $id;  # updated_at, id
    
    $db->do(
        'UPDATE users SET ' . join(', ', @$update_fields) . ', updated_at = ? WHERE id = ?',
        undef, @values
    );
    
    $c->render(json => { success => 1 });
});

$api->delete('/admin/users/:id' => sub {
    my $c = shift;
    my $id = $c->param('id');
    my $db = $c->db;
    
    # Проверяем, что пользователь - админ
    my $user = current_user($c);
    unless ($user && $user->{username} eq 'admin') {
        return $c->render(json => { success => 0, error => 'Access denied' }, status => 403);
    }
    
    # Нельзя удалить самого себя
    if ($user->{id} == $id) {
        return $c->render(json => { success => 0, error => 'Cannot delete yourself' }, status => 400);
    }
    
    # Удаляем пользователя и связанные данные
    $db->do('DELETE FROM conversation_participants WHERE user_id = ?', undef, $id);
    $db->do('DELETE FROM messages WHERE sender_id = ?', undef, $id);
    $db->do('DELETE FROM conversations WHERE created_by = ?', undef, $id);
    my $affected = $db->do('DELETE FROM users WHERE id = ?', undef, $id);
    
    return $c->render(json => { success => 0, error => 'User not found' }, status => 404) 
        unless $affected;
    
    $c->render(json => { success => 1 });
});

# Страница логина
get '/login' => sub {
    my $c = shift;
    $c->render(template => 'login_simple');
};

# Страница регистрации
get '/register' => sub {
    my $c = shift;
    $c->render(template => 'register_simple');
};

# Админ-панель
get '/admin' => sub {
    my $c = shift;
    my $user = current_user($c);
    unless ($user && $user->{username} eq 'admin') {
        return $c->redirect_to('/');
    }
    $c->render(template => 'admin_simple');
};

# Статические файлы не используются - все встроено в HTML

app->start;
