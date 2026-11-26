
create schema if not exists app;
create schema if not exists ref;
create schema if not exists audit;
create schema if not exists stg;

revoke all on schema public from public;
revoke all on schema app from public;
revoke all on schema ref from public;
revoke all on schema audit from public;
revoke all on schema stg from public;

grant usage on schema public to public;

do $$
begin

    if not exists (select 1 from pg_roles where rolname = 'app_reader') then
        create role app_reader nologin;
    end if;
    if not exists (select 1 from pg_roles where rolname = 'app_writer') then
        create role app_writer nologin;
    end if;
    if not exists (select 1 from pg_roles where rolname = 'app_owner') then
        create role app_owner nologin;
    end if;
    if not exists (select 1 from pg_roles where rolname = 'auditor') then
        create role auditor nologin;
    end if;
    if not exists (select 1 from pg_roles where rolname = 'ddl_admin') then
        create role ddl_admin nologin;
    end if;
    if not exists (select 1 from pg_roles where rolname = 'dml_admin') then
        create role dml_admin nologin;
    end if;
    if not exists (select 1 from pg_roles where rolname = 'security_admin') then
        create role security_admin nologin;
    end if;
    if not exists (select 1 from pg_roles where rolname = 'login_reader') then
        create role login_reader login password 'reader' noinherit;
    end if;
    if not exists (select 1 from pg_roles where rolname = 'login_writer') then
        create role login_writer login password 'writer' noinherit;
    end if;
    if not exists (select 1 from pg_roles where rolname = 'login_owner') then
        create role login_owner login password 'owner' noinherit;
    end if;
    if not exists (select 1 from pg_roles where rolname = 'login_auditor') then
        create role login_auditor login password 'auditor' noinherit;
    end if;
    if not exists (select 1 from pg_roles where rolname = 'login_ddl') then
        create role login_ddl login password 'ddl' noinherit;
    end if;
    if not exists (select 1 from pg_roles where rolname = 'login_dml') then
        create role login_dml login password 'dml' noinherit;
    end if;
    if not exists (select 1 from pg_roles where rolname = 'login_sec') then
        create role login_sec login password 'sec' noinherit;
    end if;
end
$$;

grant app_reader to login_reader;
grant app_writer to login_writer;
grant app_owner to login_owner;
grant auditor to login_auditor;
grant ddl_admin to login_ddl;
grant dml_admin to login_dml;
grant security_admin to login_sec;

grant app_reader to app_writer;
grant app_writer to app_owner;

create table ref.acc_statuses (
    status_id serial primary key,
    status_name varchar(50) not null unique
);

create table ref.pay_types (
    pay_type_id serial primary key,
    type_name varchar(50) not null unique
);

create table ref.ranks (
    rank_id serial primary key,
    rank_name varchar(50) not null unique,
    min_rating integer not null check (min_rating >= 0)
);

create table ref.rarities (
    rarity_id serial primary key,
    rarity_name varchar(50) not null unique,
    color_rarity varchar(20) not null check (color_rarity ~* '^#[0-9a-f]{6}$')
);

create table ref.segments (
    segment_id serial primary key,
    segment_code varchar(30) not null unique,
    segment_name varchar(100) not null,
    is_active boolean not null default true
);

create table ref.role_segments (
    role_name varchar(50) not null,
    segment_id integer not null references ref.segments(segment_id) on delete cascade,
    primary key (role_name, segment_id)
);

create table app.accounts (
    account_id serial primary key,
    email varchar(100) not null unique check (email ~* '^[^@]+@[^@]+\.[^@]+$'),
    password_hash varchar(255) not null,
    phone varchar(20) unique,
    balance decimal(12, 2) not null default 0.00 check (balance >= 0.00),
    status_id integer not null references ref.acc_statuses(status_id),
    segment_id integer not null default 1 references ref.segments(segment_id),
    created_at timestamptz not null default now()
);

create table app.profiles (
    profile_id serial primary key,
    account_id integer not null unique references app.accounts(account_id) on delete cascade,
    nickname varchar(50) not null unique,
    level integer not null default 1 check (level >= 1),
    experience_points integer not null default 0 check (experience_points >= 0),
    region varchar(30) not null,
    is_private boolean not null default false,
    reputation_score integer not null default 0
);

create table app.items (
    item_id serial primary key,
    rarity_id integer not null references ref.rarities(rarity_id),
    name varchar(100) not null,
    item_sku varchar(50) not null unique,
    price decimal(10, 2) not null check (price >= 0.00),
    description text
);

create table app.inventory (
    inventory_id serial primary key,
    account_id integer not null references app.accounts(account_id) on delete cascade,
    item_id integer not null references app.items(item_id),
    segment_id integer not null default 1 references ref.segments(segment_id),
    is_equipped boolean not null default false,
    acquired_at timestamptz not null default now()
);

create table app.purchases (
    purchase_id serial primary key,
    account_id integer not null references app.accounts(account_id),
    pay_type_id integer not null references ref.pay_types(pay_type_id),
    segment_id integer not null default 1 references ref.segments(segment_id),
    total_amount decimal(12, 2) not null check (total_amount > 0.00),
    payment_tx varchar(100) unique,
    status varchar(30) not null check (status in ('в обработке', 'завершен', 'отменен', 'возврат')),
    purchased_at timestamptz not null default now()
);

create table app.purchase_items (
    purchase_id integer not null references app.purchases(purchase_id) on delete cascade,
    item_id integer not null references app.items(item_id),
    quantity integer not null check (quantity > 0),
    unit_price decimal(10, 2) not null check (unit_price >= 0.00),
    line_total decimal(12, 2) not null check (line_total >= 0.00),
    primary key (purchase_id, item_id)
);

create table app.ratings (
    rating_id serial primary key,
    account_id integer not null unique references app.accounts(account_id) on delete cascade,
    rank_id integer not null references ref.ranks(rank_id),
    segment_id integer not null default 1 references ref.segments(segment_id),
    current_rating integer not null default 0 check (current_rating >= 0),
    wins integer not null default 0 check (wins >= 0),
    losses integer not null default 0 check (losses >= 0),
    updated_at timestamptz not null default now()
);

create table app.matches (
    match_id serial primary key,
    account_id integer not null references app.accounts(account_id) on delete cascade,
    segment_id integer not null default 1 references ref.segments(segment_id),
    game_mode varchar(50) not null,
    rating_delta integer not null,
    match_result varchar(20) not null check (match_result in ('победа', 'поражение', 'ничья')),
    played_at timestamptz not null default now()
);

create table stg.pay_webhooks (
    webhook_id serial primary key,
    provider_name varchar(50) not null,
    payload text not null,
    signature varchar(255) not null,
    received_at timestamptz not null default now(),
    is_verified boolean not null default false
);

create table stg.conn_events (
    event_id serial primary key,
    actor varchar(100) not null,
    client_version varchar(30) not null,
    connected_at timestamptz not null default now(),
    is_processed boolean not null default false
);

create table audit.login_log (
    log_id serial primary key,
    login_time timestamptz not null default now(),
    username varchar(100) not null,
    client_ip inet,
    session_role varchar(50) not null,
    application varchar(100)
);

create table audit.function_calls (
    call_id serial primary key,
    call_time timestamptz not null default now(),
    function_name text not null,
    caller_role text not null,
    input_params jsonb,
    success boolean not null
);

create table audit.row_change_log (
    change_id serial primary key,
    changed_at timestamptz not null default now(),
    table_schema varchar(50) not null,
    table_name varchar(50) not null,
    operation varchar(10) not null check (operation in ('UPDATE', 'DELETE')),
    record_pk text not null,
    changed_by text not null,
    old_data jsonb,
    new_data jsonb
);

create table audit.row_change_log_archive (
    change_id integer primary key,
    changed_at timestamptz not null,
    table_schema varchar(50) not null,
    table_name varchar(50) not null,
    operation varchar(10) not null,
    record_pk text not null,
    changed_by text not null,
    old_data jsonb,
    new_data jsonb,
    archived_at timestamptz not null default now()
);

create table audit.temp_access_log (
    access_id serial primary key,
    request_time timestamptz not null default now(),
    caller_role text not null,
    operation text not null,
    expires_at timestamptz not null
);

create index idx_accounts_status on app.accounts (status_id);
create index idx_profiles_account on app.profiles (account_id);
create index idx_items_rarity on app.items (rarity_id);
create index idx_inventory_account on app.inventory (account_id);
create index idx_inventory_item on app.inventory (item_id);
create index idx_purchases_account on app.purchases (account_id);
create index idx_purchases_pay_type on app.purchases (pay_type_id);
create index idx_purchases_status on app.purchases (status);
create index idx_purchase_items_item on app.purchase_items (item_id);
create index idx_ratings_account on app.ratings (account_id);
create index idx_ratings_rank on app.ratings (rank_id);
create index idx_matches_account on app.matches (account_id);
create index idx_matches_played_at on app.matches (played_at);
create index idx_login_log_time on audit.login_log (login_time);
create index idx_login_log_user on audit.login_log (username);
create index idx_row_change_log_changed_at on audit.row_change_log (changed_at);
create index idx_row_change_log_archive_changed_at on audit.row_change_log_archive (changed_at);

create index idx_accounts_seg_id on app.accounts (segment_id, account_id);
create index idx_purchases_seg_id on app.purchases (segment_id, purchase_id);
create index idx_inventory_seg_id on app.inventory (segment_id, inventory_id);
create index idx_ratings_seg_id on app.ratings (segment_id, rating_id);
create index idx_matches_seg_id on app.matches (segment_id, match_id);

create index idx_purchases_segment_status on app.purchases (segment_id, status) include (purchase_id, total_amount);
create index idx_matches_segment_result_played on app.matches (segment_id, match_result, played_at);

insert into ref.acc_statuses (status_id, status_name) values
    (1, 'активен'),
    (2, 'приостановлен'),
    (3, 'заблокирован'),
    (4, 'на проверке');

insert into ref.pay_types (pay_type_id, type_name) values
    (1, 'банковская карта'),
    (2, 'сбп'),
    (3, 'кошелек платформы'),
    (4, 'криптовалюта');

insert into ref.ranks (rank_id, rank_name, min_rating) values
    (1, 'бронза', 0),
    (2, 'серебро', 1000),
    (3, 'золото', 1500),
    (4, 'платина', 2000),
    (5, 'алмаз', 2500),
    (6, 'мастер', 3000);

insert into ref.rarities (rarity_id, rarity_name, color_rarity) values
    (1, 'обычный', '#808080'),
    (2, 'необычный', '#1eff00'),
    (3, 'редкий', '#0070dd'),
    (4, 'эпический', '#a335ee'),
    (5, 'легендарный', '#ff8000');

insert into ref.segments (segment_id, segment_code, segment_name, is_active) values
    (1, 'RU_CENTRAL', 'Игровой филиал: Россия-Центр', true),
    (2, 'RU_SIBERIA', 'Игровой филиал: Россия-Сибирь', true),
    (3, 'EU_NORTH', 'Игровой филиал: Европа-Север', true),
    (4, 'RU_URAL', 'Игровой филиал: Россия-Урал', true),
    (5, 'ASIA_EAST', 'Игровой филиал: Азия-Восток', true);

insert into ref.role_segments (role_name, segment_id) values
    ('app_reader', 1),
    ('app_writer', 2),
    ('app_owner', 1), ('app_owner', 2), ('app_owner', 3), ('app_owner', 4), ('app_owner', 5),
    ('dml_admin', 1), ('dml_admin', 2), ('dml_admin', 3), ('dml_admin', 4), ('dml_admin', 5);

insert into app.accounts (account_id, email, password_hash, phone, balance, status_id, segment_id) values
    (1, 'alex_pro@gamer.net', '$2a$06$yiVqqHlVmX3Yu0EghZCSDuvU9PaZOetygpFmiRgCMoVQEWhcB11', '+79991112233', 1450.00, 1, 1),
    (2, 'cyber_kate@mail.ru', '$2a$06$V5sv5oLYu/j60yuHUH9VuOXJlN2VDT0BCtUKawRw1BEJdy85Wk22', '+79992223344', 320.50, 1, 1),
    (3, 'ivan_sniper@yandex.ru', '$2a$06$p/MVTJrWj.SUozQuWPyHdu7Yy5GHR9XBdSKXRmConBLD.T3N33', '+79993334455', 0.00, 1, 2),
    (4, 'elena_m@gmail.com', '$2a$06$bH50plkfZXe1xnCUyNTG9.jwM9bQB.mmCxnTkr1Frl4TcYS4fPCL44', '+79994445566', 5800.00, 1, 2),
    (5, 'shadow_step@inbox.ru', '$2a$06$KKdDn/jhMdWc4H5ApZFAfelmlqXbPu44AZ/5v2IS9sQt9p6tS4G55', '+79995556677', 12.00, 2, 3),
    (6, 'dmitry_tank@bk.ru', '$2a$06$TP8Yk5L5thaj.h5oyPks5.nCYx1LUJRhQzSRlJLKYEWEM25oPjk866', '+79996667788', 750.00, 1, 3),
    (7, 'valkyrie_play@list.ru', '$2a$06$xJVUsP0rOT8DAAq2CLzYX.bQs0GKA34Nxjd9GWThZHVSETan77', '+79997778899', 2100.00, 1, 4),
    (8, 'cheater_ghost@drop.com', '$2a$06$nLGrHGLFR48kRIOrpd4neOFN6UQhtOppXWnx8F2jNJEvkrh1eA88', null, 0.00, 3, 4),
    (9, 'sergey_top@rambler.ru', '$2a$06$nG0RpmbAmbZY.N1tSXne7eG23bSG196V4Cm6fKj2DNcLgjdFB99', '+79998889900', 430.00, 1, 5),
    (10, 'anna_support@outlook.com', '$2a$06$kmQ4i3zX3maM3xYgYlz07e0XM/cKZzMzEVDrwsRey9uRg/1900', '+79999990011', 1890.00, 1, 5);

insert into app.profiles (profile_id, account_id, nickname, level, experience_points, region, is_private, reputation_score) values
    (1, 1, 'alex_striker', 34, 45200, 'россия_центр', false, 120),
    (2, 2, 'kate_owl', 19, 18900, 'россия_сибирь', false, 95),
    (3, 3, 'sniper_vanya', 42, 68000, 'россия_урал', false, 150),
    (4, 4, 'lena_emp', 50, 112000, 'европа_север', true, 210),
    (5, 5, 'shadow_hunter', 12, 10400, 'россия_центр', true, -15),
    (6, 6, 'dima_shield', 27, 31000, 'россия_поволжье', false, 80),
    (7, 7, 'valk_air', 39, 56400, 'россия_юг', false, 175),
    (8, 8, 'aimbot_user', 5, 2300, 'европа_запад', true, -80),
    (9, 9, 'serg_blade', 23, 24500, 'россия_сибирь', false, 110),
    (10, 10, 'anna_heal', 31, 41200, 'россия_восток', false, 190);

insert into app.items (item_id, rarity_id, name, item_sku, price, description) values
    (1, 1, 'базовый армейский нож', 'wpn_knife_std', 50.00, 'простое холодное оружие ближнего боя'),
    (2, 2, 'пистолет с глушителем', 'wpn_pst_sil', 150.00, 'тактическое бесшумное оружие'),
    (3, 3, 'тактический шлем кевларовый', 'arm_hlm_kev', 400.00, 'защитный шлем 3 класса прочности'),
    (4, 4, 'штурмовая винтовка тигр', 'wpn_rif_tgr', 1200.00, 'редкая модификация с гравировкой'),
    (5, 5, 'золотой клинок пламени', 'wpn_kbl_fire', 4500.00, 'легендарный огненный клинок'),
    (6, 2, 'перчатки наемника', 'arm_glv_merc', 180.00, 'увеличивают скорость перезарядки'),
    (7, 3, 'снайперский прицел х8', 'att_scp_8x', 350.00, 'оптика повышенной кратности'),
    (8, 4, 'бронежилет штурмовика', 'arm_vst_hvy', 1100.00, 'тяжелый комплект индивидуальной защиты'),
    (9, 1, 'камуфляжная кепка', 'csm_cap_camo', 75.00, 'стандартный головной убор'),
    (10, 5, 'кибернетические крылья', 'csm_bck_wing', 6000.00, 'анимированный аксессуар со спецэффектами');

insert into app.inventory (inventory_id, account_id, item_id, segment_id, is_equipped) values
    (1, 1, 4, 1, true),
    (2, 1, 3, 1, true),
    (3, 2, 2, 1, true),
    (4, 3, 1, 2, false),
    (5, 3, 7, 2, true),
    (6, 4, 5, 2, true),
    (7, 4, 10, 2, true),
    (8, 6, 8, 3, true),
    (9, 7, 4, 4, true),
    (10, 9, 6, 5, false);

insert into app.purchases (purchase_id, account_id, pay_type_id, segment_id, total_amount, payment_tx, status) values
    (1, 1, 1, 1, 1600.00, 'tx_card_1001', 'завершен'),
    (2, 2, 2, 1, 150.00, 'tx_sbp_1002', 'завершен'),
    (3, 3, 3, 2, 350.00, 'tx_plt_1003', 'завершен'),
    (4, 4, 1, 2, 10500.00, 'tx_card_1004', 'завершен'),
    (5, 5, 2, 3, 50.00, 'tx_sbp_1005', 'отменен'),
    (6, 6, 1, 3, 1100.00, 'tx_card_1006', 'завершен'),
    (7, 7, 2, 4, 1200.00, 'tx_sbp_1007', 'завершен'),
    (8, 8, 4, 4, 300.00, 'tx_crp_1008', 'возврат'),
    (9, 9, 1, 5, 180.00, 'tx_card_1009', 'завершен'),
    (10, 10, 2, 5, 400.00, 'tx_sbp_1010', 'в обработке');

insert into app.purchase_items (purchase_id, item_id, quantity, unit_price, line_total) values
    (1, 4, 1, 1200.00, 1200.00),
    (1, 3, 1, 400.00, 400.00),
    (2, 2, 1, 150.00, 150.00),
    (3, 7, 1, 350.00, 350.00),
    (4, 5, 1, 4500.00, 4500.00),
    (4, 10, 1, 6000.00, 6000.00),
    (5, 1, 1, 50.00, 50.00),
    (6, 8, 1, 1100.00, 1100.00),
    (7, 4, 1, 1200.00, 1200.00),
    (9, 6, 1, 180.00, 180.00);

insert into app.ratings (rating_id, account_id, rank_id, segment_id, current_rating, wins, losses) values
    (1, 1, 3, 1, 1780, 45, 22),
    (2, 2, 2, 1, 1150, 28, 30),
    (3, 3, 4, 2, 2140, 72, 35),
    (4, 4, 5, 2, 2690, 110, 40),
    (5, 5, 1, 3, 420, 8, 19),
    (6, 6, 2, 3, 1380, 34, 31),
    (7, 7, 4, 4, 2050, 64, 29),
    (8, 8, 1, 4, 150, 2, 15),
    (9, 9, 3, 5, 1610, 41, 38),
    (10, 10, 3, 5, 1820, 53, 27);

insert into app.matches (match_id, account_id, segment_id, game_mode, rating_delta, match_result) values
    (1, 1, 1, 'соревновательный 5х5', 25, 'победа'),
    (2, 2, 1, 'соревновательный 5х5', -18, 'поражение'),
    (3, 3, 2, 'соревновательный 5х5', 22, 'победа'),
    (4, 4, 2, 'соревновательный 5х5', 19, 'победа'),
    (5, 5, 3, 'бой насмерть', 0, 'ничья'),
    (6, 6, 3, 'соревновательный 5х5', -20, 'поражение'),
    (7, 7, 4, 'соревновательный 5х5', 24, 'победа'),
    (8, 8, 4, 'бой насмерть', -30, 'поражение'),
    (9, 9, 5, 'соревновательный 5х5', 21, 'победа'),
    (10, 10, 5, 'соревновательный 5х5', 26, 'победа');

insert into stg.pay_webhooks (webhook_id, provider_name, payload, signature, is_verified) values
    (1, 'банк_эквайринг', '{"номер": "tx_card_1001", "сумма": 1600.00, "статус": "успешно"}', 'подпись_шлюза_101', true),
    (2, 'сервис_сбп', '{"номер": "tx_sbp_1002", "сумма": 150.00, "статус": "успешно"}', 'подпись_шлюза_102', true),
    (3, 'кошелек_гейт', '{"номер": "tx_plt_1003", "сумма": 350.00, "статус": "успешно"}', 'подпись_шлюза_103', true),
    (4, 'банк_эквайринг', '{"номер": "tx_card_1004", "сумма": 10500.00, "статус": "успешно"}', 'подпись_шлюза_104', true),
    (5, 'сервис_сбп', '{"номер": "tx_sbp_1005", "сумма": 50.00, "статус": "ошибка"}', 'подпись_шлюза_105', false),
    (6, 'банк_эквайринг', '{"номер": "tx_card_1006", "сумма": 1100.00, "статус": "успешно"}', 'подпись_шлюза_106', true),
    (7, 'сервис_сбп', '{"номер": "tx_sbp_1007", "сумма": 1200.00, "статус": "успешно"}', 'подпись_шлюза_107', true),
    (8, 'крипто_узел', '{"номер": "tx_crp_1008", "сумма": 300.00, "статус": "возврат"}', 'подпись_шлюза_108', false),
    (9, 'банк_эквайринг', '{"номер": "tx_card_1009", "сумма": 180.00, "статус": "успешно"}', 'подпись_шлюза_109', true),
    (10, 'сервис_сбп', '{"номер": "tx_sbp_1010", "сумма": 400.00, "статус": "успешно"}', 'подпись_шлюза_110', true);

insert into stg.conn_events (event_id, actor, client_version, is_processed) values
    (1, 'alex_pro@gamer.net', 'клиент_v2.4.1', true),
    (2, 'cyber_kate@mail.ru', 'клиент_v2.4.1', true),
    (3, 'ivan_sniper@yandex.ru', 'клиент_v2.4.1', true),
    (4, 'elena_m@gmail.com', 'клиент_v2.4.2', true),
    (5, 'shadow_step@inbox.ru', 'клиент_v2.3.9', true),
    (6, 'dmitry_tank@bk.ru', 'клиент_v2.4.1', true),
    (7, 'valkyrie_play@list.ru', 'клиент_v2.4.2', true),
    (8, 'cheater_ghost@drop.com', 'клиент_v2.2.0', false),
    (9, 'sergey_top@rambler.ru', 'клиент_v2.4.1', true),
    (10, 'anna_support@outlook.com', 'клиент_v2.4.2', true);

insert into audit.login_log (log_id, username, client_ip, session_role, application) values
    (1, 'app_reader', '192.168.1.10', 'app_reader', 'консоль psql'),
    (2, 'app_writer', '192.168.1.11', 'app_writer', 'бэкенд шлюз'),
    (3, 'auditor', '192.168.1.12', 'auditor', 'клиент dbeaver'),
    (4, 'ddl_admin', '192.168.1.13', 'ddl_admin', 'раннер миграций'),
    (5, 'dml_admin', '192.168.1.14', 'dml_admin', 'воркер обработки'),
    (6, 'security_admin', '192.168.1.15', 'security_admin', 'консоль psql'),
    (7, 'app_writer', '192.168.1.11', 'app_writer', 'бэкенд шлюз'),
    (8, 'app_reader', '192.168.1.16', 'app_reader', 'сервис аналитики'),
    (9, 'auditor', '192.168.1.17', 'auditor', 'агент безопасности'),
    (10, 'app_owner', '192.168.1.18', 'app_owner', 'клиент pgadmin');

select setval('ref.acc_statuses_status_id_seq', (select max(status_id) from ref.acc_statuses));
select setval('ref.pay_types_pay_type_id_seq', (select max(pay_type_id) from ref.pay_types));
select setval('ref.ranks_rank_id_seq', (select max(rank_id) from ref.ranks));
select setval('ref.rarities_rarity_id_seq', (select max(rarity_id) from ref.rarities));
select setval('ref.segments_segment_id_seq', (select max(segment_id) from ref.segments));
select setval('app.accounts_account_id_seq', (select max(account_id) from app.accounts));
select setval('app.profiles_profile_id_seq', (select max(profile_id) from app.profiles));
select setval('app.items_item_id_seq', (select max(item_id) from app.items));
select setval('app.inventory_inventory_id_seq', (select max(inventory_id) from app.inventory));
select setval('app.purchases_purchase_id_seq', (select max(purchase_id) from app.purchases));
select setval('app.ratings_rating_id_seq', (select max(rating_id) from app.ratings));
select setval('app.matches_match_id_seq', (select max(match_id) from app.matches));
select setval('stg.pay_webhooks_webhook_id_seq', (select max(webhook_id) from stg.pay_webhooks));
select setval('stg.conn_events_event_id_seq', (select max(event_id) from stg.conn_events));
select setval('audit.login_log_log_id_seq', (select max(log_id) from audit.login_log));

create view app.v_active_accounts as
select account_id, email, phone, status_id, segment_id
from app.accounts
where status_id = 1
with cascaded check option;

create view app.v_purchases_summary with (security_barrier = true) as
select
    p.segment_id,
    s.segment_name,
    p.status,
    count(p.purchase_id) as total_orders,
    sum(p.total_amount) as total_revenue,
    round(avg(p.total_amount), 2) as avg_order_amount,
    min(p.total_amount) as min_order_amount,
    max(p.total_amount) as max_order_amount
from app.purchases p
join ref.segments s on p.segment_id = s.segment_id
where p.status in ('завершен', 'в обработке')
group by p.segment_id, s.segment_name, p.status;

create function stg.trg_log_user_login()
returns trigger
language plpgsql
security definer
set search_path = audit, pg_temp
as $$
begin
    insert into audit.login_log (login_time, username, client_ip, session_role, application)
    values (
        now(),
        session_user,
        inet_client_addr(),
        current_user,
        current_setting('application_name', true)
    );
    return new;
end;
$$;

alter function stg.trg_log_user_login() owner to postgres;

create trigger trg_after_conn_event
after insert on stg.conn_events
for each row
execute function stg.trg_log_user_login();

create function app.record_match(
    p_account_id integer,
    p_game_mode text,
    p_match_result text,
    p_rating_delta integer
)
returns integer
language plpgsql
security definer
set search_path = app, ref, audit, pg_temp
as $$
declare
    v_caller text;
    v_params jsonb;
    v_match_id integer;
    v_cur_rating integer;
    v_new_rating integer;
    v_new_rank_id integer;
    v_status_id integer;
begin
    v_caller := nullif(current_setting('role', true), 'none');
    if v_caller is null then
        v_caller := session_user;
    end if;

    v_params := jsonb_build_object(
        'account_id', p_account_id,
        'game_mode', p_game_mode,
        'match_result', p_match_result,
        'rating_delta', p_rating_delta
    );

    begin
        if p_account_id is null then
            raise exception 'Идентификатор аккаунта обязателен';
        end if;
        if nullif(btrim(p_game_mode), '') is null then
            raise exception 'Игровой режим не может быть пустым';
        end if;
        if p_match_result not in ('победа', 'поражение', 'ничья') then
            raise exception 'Недопустимый результат матча: "%". Разрешено: победа, поражение, ничья', p_match_result;
        end if;
        if p_match_result = 'победа' and p_rating_delta <= 0 then
            raise exception 'При победе изменение рейтинга должно быть больше 0';
        end if;
        if p_match_result = 'поражение' and p_rating_delta >= 0 then
            raise exception 'При поражении изменение рейтинга должно быть меньше 0';
        end if;

        select status_id into v_status_id
        from app.accounts
        where account_id = p_account_id;

        if not found then
            raise exception 'Игрок с ID % не найден', p_account_id;
        end if;
        if v_status_id != 1 then
            raise exception 'Операция отклонена: аккаунт игрока не активен';
        end if;

        insert into app.matches (account_id, game_mode, rating_delta, match_result, played_at)
        values (p_account_id, btrim(p_game_mode), p_rating_delta, p_match_result, now())
        returning match_id into v_match_id;

        select current_rating into v_cur_rating
        from app.ratings
        where account_id = p_account_id
        for update;

        v_new_rating := greatest(0, v_cur_rating + p_rating_delta);

        select rank_id into v_new_rank_id
        from ref.ranks
        where min_rating <= v_new_rating
        order by min_rating desc
        limit 1;

        update app.ratings
        set current_rating = v_new_rating,
            rank_id = coalesce(v_new_rank_id, rank_id),
            wins = wins + case when p_match_result = 'победа' then 1 else 0 end,
            losses = losses + case when p_match_result = 'поражение' then 1 else 0 end,
            updated_at = now()
        where account_id = p_account_id;

        insert into audit.function_calls (function_name, caller_role, input_params, success)
        values ('app.record_match', v_caller, v_params, true);

        return v_match_id;
    exception
        when others then
            insert into audit.function_calls (function_name, caller_role, input_params, success)
            values ('app.record_match', v_caller, v_params, false);
            raise;
    end;
end;
$$;

create function app.process_purchase(
    p_account_id integer,
    p_item_id integer,
    p_pay_type_id integer default 3
)
returns integer
language plpgsql
security definer
set search_path = app, ref, audit, pg_temp
as $$
declare
    v_caller text;
    v_params jsonb;
    v_balance decimal(12, 2);
    v_status_id integer;
    v_price decimal(10, 2);
    v_purchase_id integer;
    v_tx text;
begin
    v_caller := nullif(current_setting('role', true), 'none');
    if v_caller is null then
        v_caller := session_user;
    end if;

    v_params := jsonb_build_object(
        'account_id', p_account_id,
        'item_id', p_item_id,
        'pay_type_id', p_pay_type_id
    );

    begin
        if p_account_id is null or p_item_id is null then
            raise exception 'Укажите ID аккаунта и ID предмета';
        end if;

        select balance, status_id into v_balance, v_status_id
        from app.accounts
        where account_id = p_account_id
        for update;

        if not found then
            raise exception 'Аккаунт % не найден', p_account_id;
        end if;
        if v_status_id != 1 then
            raise exception 'Операция запрещена: аккаунт заблокирован или не активен';
        end if;

        select price into v_price
        from app.items
        where item_id = p_item_id;

        if not found then
            raise exception 'Предмет % не найден в каталоге', p_item_id;
        end if;

        if p_pay_type_id = 3 and v_balance < v_price then
            raise exception 'Недостаточно средств на балансе. Цена: %, баланс: %', v_price, v_balance;
        end if;

        if p_pay_type_id = 3 then
            update app.accounts
            set balance = balance - v_price
            where account_id = p_account_id;
        end if;

        v_tx := 'tx_store_' || p_account_id::text || '_' || extract(epoch from now())::bigint;

        insert into app.purchases (account_id, pay_type_id, total_amount, payment_tx, status, purchased_at)
        values (p_account_id, p_pay_type_id, v_price, v_tx, 'завершен', now())
        returning purchase_id into v_purchase_id;

        insert into app.purchase_items (purchase_id, item_id, quantity, unit_price, line_total)
        values (v_purchase_id, p_item_id, 1, v_price, v_price);

        insert into app.inventory (account_id, item_id, is_equipped, acquired_at)
        values (p_account_id, p_item_id, false, now());

        insert into audit.function_calls (function_name, caller_role, input_params, success)
        values ('app.process_purchase', v_caller, v_params, true);

        return v_purchase_id;
    exception
        when others then
            insert into audit.function_calls (function_name, caller_role, input_params, success)
            values ('app.process_purchase', v_caller, v_params, false);
            raise;
    end;
end;
$$;

create function app.set_purchase_status(
    p_purchase_id integer,
    p_new_status text
)
returns integer
language plpgsql
security definer
set search_path = app, ref, audit, pg_temp
as $$
declare
    v_caller text;
    v_params jsonb;
    v_cur_status varchar(30);
    v_acc_id integer;
    v_pay_type integer;
    v_amount decimal(12, 2);
begin
    v_caller := nullif(current_setting('role', true), 'none');
    if v_caller is null then
        v_caller := session_user;
    end if;

    v_params := jsonb_build_object(
        'purchase_id', p_purchase_id,
        'new_status', p_new_status
    );

    begin
        if p_purchase_id is null or nullif(btrim(p_new_status), '') is null then
            raise exception 'Укажите ID покупки и новый статус';
        end if;

        select status, account_id, pay_type_id, total_amount
        into v_cur_status, v_acc_id, v_pay_type, v_amount
        from app.purchases
        where purchase_id = p_purchase_id
        for update;

        if not found then
            raise exception 'Покупка % не найдена', p_purchase_id;
        end if;

        if not (
            (v_cur_status = 'в обработке' and p_new_status in ('завершен', 'отменен'))
            or (v_cur_status = 'завершен' and p_new_status = 'возврат')
        ) then
            raise exception 'Нельзя перевести заказ из статуса "%" в "%"', v_cur_status, p_new_status;
        end if;

        if p_new_status = 'возврат' and v_pay_type = 3 then
            update app.accounts
            set balance = balance + v_amount
            where account_id = v_acc_id;
        end if;

        update app.purchases
        set status = p_new_status
        where purchase_id = p_purchase_id;

        insert into audit.function_calls (function_name, caller_role, input_params, success)
        values ('app.set_purchase_status', v_caller, v_params, true);

        return p_purchase_id;
    exception
        when others then
            insert into audit.function_calls (function_name, caller_role, input_params, success)
            values ('app.set_purchase_status', v_caller, v_params, false);
            raise;
    end;
end;
$$;

create function app.set_session_ctx(
    p_segment_id integer,
    p_actor_id text
)
returns void
language plpgsql
security definer
set search_path = app, ref, pg_temp
as $$
declare
    v_caller text;
    v_allowed boolean;
begin
    if p_segment_id is null then
        raise exception 'Не указан идентификатор сегмента';
    end if;
    if not exists (select 1 from ref.segments where segment_id = p_segment_id and is_active = true) then
        raise exception 'Сегмент % не существует или неактивен', p_segment_id;
    end if;

    v_caller := nullif(current_setting('role', true), 'none');
    if v_caller is null then
        v_caller := session_user;
    end if;

    select exists (
        select 1 from ref.role_segments
        where role_name = v_caller and segment_id = p_segment_id
    ) into v_allowed;

    if not v_allowed then
        raise exception 'Роли % запрещен доступ к сегменту %', v_caller, p_segment_id;
    end if;

    perform set_config('app.segment_id', p_segment_id::text, true);
    perform set_config('app.actor_id', coalesce(nullif(btrim(p_actor_id), ''), v_caller), true);
end;
$$;

alter table app.accounts enable row level security;
alter table app.accounts force row level security;
alter table app.purchases enable row level security;
alter table app.purchases force row level security;
alter table app.inventory enable row level security;
alter table app.inventory force row level security;
alter table app.ratings enable row level security;
alter table app.ratings force row level security;
alter table app.matches enable row level security;
alter table app.matches force row level security;

create policy accounts_select_policy on app.accounts for select
to app_reader, app_writer, app_owner, dml_admin, auditor using (
    current_user = 'auditor'
    or (
        case
            when nullif(current_setting('app.segment_id', true), '') is not null
            then segment_id = nullif(current_setting('app.segment_id', true), '')::integer
            else segment_id in (select rs.segment_id from ref.role_segments rs where rs.role_name = current_user)
        end
    )
);

create policy accounts_insert_policy on app.accounts for insert
to app_writer, app_owner, dml_admin with check (
    (nullif(current_setting('app.segment_id', true), '') is not null and segment_id = nullif(current_setting('app.segment_id', true), '')::integer)
    or (nullif(current_setting('app.segment_id', true), '') is null and segment_id in (select rs.segment_id from ref.role_segments rs where rs.role_name = current_user))
);

create policy accounts_update_policy on app.accounts for update
to app_writer, app_owner, dml_admin
using (
    (nullif(current_setting('app.segment_id', true), '') is not null and segment_id = nullif(current_setting('app.segment_id', true), '')::integer)
    or (nullif(current_setting('app.segment_id', true), '') is null and segment_id in (select rs.segment_id from ref.role_segments rs where rs.role_name = current_user))
)
with check (
    (nullif(current_setting('app.segment_id', true), '') is not null and segment_id = nullif(current_setting('app.segment_id', true), '')::integer)
    or (nullif(current_setting('app.segment_id', true), '') is null and segment_id in (select rs.segment_id from ref.role_segments rs where rs.role_name = current_user))
);

create policy accounts_delete_policy on app.accounts for delete
to app_writer, app_owner, dml_admin using (
    (nullif(current_setting('app.segment_id', true), '') is not null and segment_id = nullif(current_setting('app.segment_id', true), '')::integer)
    or (nullif(current_setting('app.segment_id', true), '') is null and segment_id in (select rs.segment_id from ref.role_segments rs where rs.role_name = current_user))
);

create policy purchases_select_policy on app.purchases for select
to app_reader, app_writer, app_owner, dml_admin, auditor using (
    current_user = 'auditor'
    or (
        case
            when nullif(current_setting('app.segment_id', true), '') is not null
            then segment_id = nullif(current_setting('app.segment_id', true), '')::integer
            else segment_id in (select rs.segment_id from ref.role_segments rs where rs.role_name = current_user)
        end
    )
);

create policy purchases_insert_policy on app.purchases for insert
to app_writer, app_owner, dml_admin with check (
    (nullif(current_setting('app.segment_id', true), '') is not null and segment_id = nullif(current_setting('app.segment_id', true), '')::integer)
    or (nullif(current_setting('app.segment_id', true), '') is null and segment_id in (select rs.segment_id from ref.role_segments rs where rs.role_name = current_user))
);

create policy purchases_update_policy on app.purchases for update
to app_writer, app_owner, dml_admin
using (
    (nullif(current_setting('app.segment_id', true), '') is not null and segment_id = nullif(current_setting('app.segment_id', true), '')::integer)
    or (nullif(current_setting('app.segment_id', true), '') is null and segment_id in (select rs.segment_id from ref.role_segments rs where rs.role_name = current_user))
)
with check (
    (nullif(current_setting('app.segment_id', true), '') is not null and segment_id = nullif(current_setting('app.segment_id', true), '')::integer)
    or (nullif(current_setting('app.segment_id', true), '') is null and segment_id in (select rs.segment_id from ref.role_segments rs where rs.role_name = current_user))
);

create policy purchases_delete_policy on app.purchases for delete
to app_writer, app_owner, dml_admin using (
    (nullif(current_setting('app.segment_id', true), '') is not null and segment_id = nullif(current_setting('app.segment_id', true), '')::integer)
    or (nullif(current_setting('app.segment_id', true), '') is null and segment_id in (select rs.segment_id from ref.role_segments rs where rs.role_name = current_user))
);

create policy inventory_select_policy on app.inventory for select
to app_reader, app_writer, app_owner, dml_admin, auditor using (
    current_user = 'auditor'
    or (
        case
            when nullif(current_setting('app.segment_id', true), '') is not null
            then segment_id = nullif(current_setting('app.segment_id', true), '')::integer
            else segment_id in (select rs.segment_id from ref.role_segments rs where rs.role_name = current_user)
        end
    )
);

create policy inventory_insert_policy on app.inventory for insert
to app_writer, app_owner, dml_admin with check (
    (nullif(current_setting('app.segment_id', true), '') is not null and segment_id = nullif(current_setting('app.segment_id', true), '')::integer)
    or (nullif(current_setting('app.segment_id', true), '') is null and segment_id in (select rs.segment_id from ref.role_segments rs where rs.role_name = current_user))
);

create policy inventory_update_policy on app.inventory for update
to app_writer, app_owner, dml_admin
using (
    (nullif(current_setting('app.segment_id', true), '') is not null and segment_id = nullif(current_setting('app.segment_id', true), '')::integer)
    or (nullif(current_setting('app.segment_id', true), '') is null and segment_id in (select rs.segment_id from ref.role_segments rs where rs.role_name = current_user))
)
with check (
    (nullif(current_setting('app.segment_id', true), '') is not null and segment_id = nullif(current_setting('app.segment_id', true), '')::integer)
    or (nullif(current_setting('app.segment_id', true), '') is null and segment_id in (select rs.segment_id from ref.role_segments rs where rs.role_name = current_user))
);

create policy inventory_delete_policy on app.inventory for delete
to app_writer, app_owner, dml_admin using (
    (nullif(current_setting('app.segment_id', true), '') is not null and segment_id = nullif(current_setting('app.segment_id', true), '')::integer)
    or (nullif(current_setting('app.segment_id', true), '') is null and segment_id in (select rs.segment_id from ref.role_segments rs where rs.role_name = current_user))
);

create policy ratings_select_policy on app.ratings for select
to app_reader, app_writer, app_owner, dml_admin, auditor using (
    current_user = 'auditor'
    or (
        case
            when nullif(current_setting('app.segment_id', true), '') is not null
            then segment_id = nullif(current_setting('app.segment_id', true), '')::integer
            else segment_id in (select rs.segment_id from ref.role_segments rs where rs.role_name = current_user)
        end
    )
);

create policy ratings_insert_policy on app.ratings for insert
to app_writer, app_owner, dml_admin with check (
    (nullif(current_setting('app.segment_id', true), '') is not null and segment_id = nullif(current_setting('app.segment_id', true), '')::integer)
    or (nullif(current_setting('app.segment_id', true), '') is null and segment_id in (select rs.segment_id from ref.role_segments rs where rs.role_name = current_user))
);

create policy ratings_update_policy on app.ratings for update
to app_writer, app_owner, dml_admin
using (
    (nullif(current_setting('app.segment_id', true), '') is not null and segment_id = nullif(current_setting('app.segment_id', true), '')::integer)
    or (nullif(current_setting('app.segment_id', true), '') is null and segment_id in (select rs.segment_id from ref.role_segments rs where rs.role_name = current_user))
)
with check (
    (nullif(current_setting('app.segment_id', true), '') is not null and segment_id = nullif(current_setting('app.segment_id', true), '')::integer)
    or (nullif(current_setting('app.segment_id', true), '') is null and segment_id in (select rs.segment_id from ref.role_segments rs where rs.role_name = current_user))
);

create policy ratings_delete_policy on app.ratings for delete
to app_writer, app_owner, dml_admin using (
    (nullif(current_setting('app.segment_id', true), '') is not null and segment_id = nullif(current_setting('app.segment_id', true), '')::integer)
    or (nullif(current_setting('app.segment_id', true), '') is null and segment_id in (select rs.segment_id from ref.role_segments rs where rs.role_name = current_user))
);

create policy matches_select_policy on app.matches for select
to app_reader, app_writer, app_owner, dml_admin, auditor using (
    current_user = 'auditor'
    or (
        case
            when nullif(current_setting('app.segment_id', true), '') is not null
            then segment_id = nullif(current_setting('app.segment_id', true), '')::integer
            else segment_id in (select rs.segment_id from ref.role_segments rs where rs.role_name = current_user)
        end
    )
);

create policy matches_insert_policy on app.matches for insert
to app_writer, app_owner, dml_admin with check (
    (nullif(current_setting('app.segment_id', true), '') is not null and segment_id = nullif(current_setting('app.segment_id', true), '')::integer)
    or (nullif(current_setting('app.segment_id', true), '') is null and segment_id in (select rs.segment_id from ref.role_segments rs where rs.role_name = current_user))
);

create policy matches_update_policy on app.matches for update
to app_writer, app_owner, dml_admin
using (
    (nullif(current_setting('app.segment_id', true), '') is not null and segment_id = nullif(current_setting('app.segment_id', true), '')::integer)
    or (nullif(current_setting('app.segment_id', true), '') is null and segment_id in (select rs.segment_id from ref.role_segments rs where rs.role_name = current_user))
)
with check (
    (nullif(current_setting('app.segment_id', true), '') is not null and segment_id = nullif(current_setting('app.segment_id', true), '')::integer)
    or (nullif(current_setting('app.segment_id', true), '') is null and segment_id in (select rs.segment_id from ref.role_segments rs where rs.role_name = current_user))
);

create policy matches_delete_policy on app.matches for delete
to app_writer, app_owner, dml_admin using (
    (nullif(current_setting('app.segment_id', true), '') is not null and segment_id = nullif(current_setting('app.segment_id', true), '')::integer)
    or (nullif(current_setting('app.segment_id', true), '') is null and segment_id in (select rs.segment_id from ref.role_segments rs where rs.role_name = current_user))
);

create function audit.trg_audit_accounts()
returns trigger
language plpgsql
security definer
set search_path = audit, app, pg_temp
as $$
declare
    v_old jsonb;
    v_new jsonb;
begin
    v_old := to_jsonb(OLD);
    v_old := jsonb_set(v_old, '{password_hash}', to_jsonb('***sha256:' || left(encode(sha256((v_old->>'password_hash')::bytea), 'hex'), 12) || '***'));
    v_old := jsonb_set(v_old, '{email}', to_jsonb(left(split_part(v_old->>'email', '@', 1), 2) || '***@' || split_part(v_old->>'email', '@', 2)));
    if v_old->>'phone' is not null then
        v_old := jsonb_set(v_old, '{phone}', to_jsonb(left(v_old->>'phone', 5) || '****' || right(v_old->>'phone', 2)));
    end if;

    if TG_OP = 'UPDATE' then
        v_new := to_jsonb(NEW);
        v_new := jsonb_set(v_new, '{password_hash}', to_jsonb('***sha256:' || left(encode(sha256((v_new->>'password_hash')::bytea), 'hex'), 12) || '***'));
        v_new := jsonb_set(v_new, '{email}', to_jsonb(left(split_part(v_new->>'email', '@', 1), 2) || '***@' || split_part(v_new->>'email', '@', 2)));
        if v_new->>'phone' is not null then
            v_new := jsonb_set(v_new, '{phone}', to_jsonb(left(v_new->>'phone', 5) || '****' || right(v_new->>'phone', 2)));
        end if;
    end if;

    insert into audit.row_change_log (table_schema, table_name, operation, record_pk, changed_by, old_data, new_data)
    values (
        TG_TABLE_SCHEMA,
        TG_TABLE_NAME,
        TG_OP,
        case when TG_OP = 'DELETE' then OLD.account_id::text else NEW.account_id::text end,
        coalesce(nullif(current_setting('role', true), 'none'), session_user),
        v_old,
        v_new
    );
    return null;
end;
$$;

alter function audit.trg_audit_accounts() owner to postgres;

create trigger trg_audit_accounts_changes
after update or delete on app.accounts
for each row
execute function audit.trg_audit_accounts();

create function audit.trg_audit_purchases()
returns trigger
language plpgsql
security definer
set search_path = audit, app, pg_temp
as $$
declare
    v_old jsonb;
    v_new jsonb;
begin
    v_old := to_jsonb(OLD);
    if v_old->>'payment_tx' is not null then
        v_old := jsonb_set(v_old, '{payment_tx}', to_jsonb(left(v_old->>'payment_tx', 4) || '***' || right(v_old->>'payment_tx', 3)));
    end if;

    if TG_OP = 'UPDATE' then
        v_new := to_jsonb(NEW);
        if v_new->>'payment_tx' is not null then
            v_new := jsonb_set(v_new, '{payment_tx}', to_jsonb(left(v_new->>'payment_tx', 4) || '***' || right(v_new->>'payment_tx', 3)));
        end if;
    end if;

    insert into audit.row_change_log (table_schema, table_name, operation, record_pk, changed_by, old_data, new_data)
    values (
        TG_TABLE_SCHEMA,
        TG_TABLE_NAME,
        TG_OP,
        case when TG_OP = 'DELETE' then OLD.purchase_id::text else NEW.purchase_id::text end,
        coalesce(nullif(current_setting('role', true), 'none'), session_user),
        v_old,
        v_new
    );
    return null;
end;
$$;

alter function audit.trg_audit_purchases() owner to postgres;

create trigger trg_audit_purchases_changes
after update or delete on app.purchases
for each row
execute function audit.trg_audit_purchases();

create function audit.trg_audit_ratings()
returns trigger
language plpgsql
security definer
set search_path = audit, app, pg_temp
as $$
begin
    insert into audit.row_change_log (table_schema, table_name, operation, record_pk, changed_by, old_data, new_data)
    values (
        TG_TABLE_SCHEMA,
        TG_TABLE_NAME,
        TG_OP,
        case when TG_OP = 'DELETE' then OLD.rating_id::text else NEW.rating_id::text end,
        coalesce(nullif(current_setting('role', true), 'none'), session_user),
        to_jsonb(OLD),
        case when TG_OP = 'UPDATE' then to_jsonb(NEW) end
    );
    return null;
end;
$$;

alter function audit.trg_audit_ratings() owner to postgres;

create trigger trg_audit_ratings_changes
after update or delete on app.ratings
for each row
execute function audit.trg_audit_ratings();

create function audit.backup_audit_logs(days_interval integer)
returns integer
language plpgsql
security definer
set search_path = audit, pg_temp
as $$
declare
    v_moved_count integer;
begin
    if days_interval is null or days_interval < 0 then
        raise exception 'Интервал хранения должен быть неотрицательным целым числом';
    end if;

    with moved_rows as (
        delete from audit.row_change_log
        where changed_at < now() - make_interval(days => days_interval)
        returning change_id, changed_at, table_schema, table_name, operation, record_pk, changed_by, old_data, new_data
    )
    insert into audit.row_change_log_archive (change_id, changed_at, table_schema, table_name, operation, record_pk, changed_by, old_data, new_data)
    select change_id, changed_at, table_schema, table_name, operation, record_pk, changed_by, old_data, new_data
    from moved_rows;

    get diagnostics v_moved_count = row_count;
    return v_moved_count;
end;
$$;

create function app.request_temp_privilege(
    operation_name text,
    duration_min integer
)
returns timestamptz
language plpgsql
security definer
set search_path = app, audit, pg_temp
as $$
declare
    v_caller text;
    v_op text;
    v_now timestamptz;
    v_expires_at timestamptz;
begin
    v_caller := coalesce(nullif(current_setting('role', true), 'none'), session_user);

    if v_caller <> 'app_writer' then
        raise exception 'Роли % не разрешён запрос временных привилегий', v_caller;
    end if;

    v_op := upper(nullif(btrim(operation_name), ''));
    if v_op is null or v_op not in ('DELETE_PURCHASE') then
        raise exception 'Операция "%" не поддерживается или запрещена для роли %', operation_name, v_caller;
    end if;

    if duration_min is null or duration_min <= 0 or duration_min > 60 then
        raise exception 'Длительность привилегии должна составлять от 1 до 60 минут';
    end if;

    v_now := clock_timestamp();
    v_expires_at := v_now + make_interval(mins => duration_min);

    insert into audit.temp_access_log (request_time, caller_role, operation, expires_at)
    values (v_now, v_caller, v_op, v_expires_at);

    perform set_config('app.temp_privilege_op', v_op, false);
    perform set_config('app.temp_privilege_until', v_expires_at::text, false);

    return v_expires_at;
end;
$$;

create function app.trg_check_temp_delete_privilege()
returns trigger
language plpgsql
security definer
set search_path = app, audit, pg_temp
as $$
declare
    v_caller text;
    v_op text;
    v_until_str text;
    v_until timestamptz;
begin
    v_caller := coalesce(nullif(current_setting('role', true), 'none'), session_user);

    if v_caller = 'app_writer' then
        v_op := nullif(current_setting('app.temp_privilege_op', true), '');
        v_until_str := nullif(current_setting('app.temp_privilege_until', true), '');

        if v_op is distinct from 'DELETE_PURCHASE' or v_until_str is null then
            raise exception 'Операция удаления запрещена: для роли % не активирована временная привилегия DELETE_PURCHASE', v_caller;
        end if;

        v_until := v_until_str::timestamptz;

        if clock_timestamp() > v_until then
            raise exception 'Операция удаления запрещена: срок действия временной привилегии истёк (%)', v_until;
        end if;

        if not exists (
            select 1
            from audit.temp_access_log
            where caller_role = v_caller
              and operation = 'DELETE_PURCHASE'
              and expires_at = v_until
              and expires_at >= clock_timestamp()
        ) then
            raise exception 'Операция удаления запрещена: не найдена активная запись в audit.temp_access_log';
        end if;
    end if;

    return old;
end;
$$;

alter function app.trg_check_temp_delete_privilege() owner to postgres;

create trigger trg_enforce_temp_delete_purchases
before delete on app.purchases
for each row
execute function app.trg_check_temp_delete_privilege();

revoke all on all tables in schema app, ref, audit, stg from public;
revoke all on all sequences in schema app, ref, audit, stg from public;
revoke all on all functions in schema app, ref, audit, stg from public;

grant usage on schema ref to app_reader, app_writer, app_owner, dml_admin, ddl_admin, auditor;
grant usage on schema app to app_reader, app_writer, app_owner, dml_admin, ddl_admin, auditor;
grant usage on schema stg to app_reader, app_writer, app_owner, auditor, ddl_admin, dml_admin, security_admin;
grant usage on schema audit to auditor;
grant create on schema app, ref, audit, stg to ddl_admin;

grant select on all tables in schema ref to app_reader, app_writer, app_owner, dml_admin, auditor;
grant insert, update, delete on all tables in schema ref to dml_admin, app_owner;
grant usage, select on all sequences in schema ref to dml_admin, app_owner;

grant select on all tables in schema app to app_reader, app_writer, app_owner, dml_admin;
grant select on table app.accounts, app.purchases, app.inventory, app.ratings, app.matches to auditor;
grant insert, update, delete on all tables in schema app to app_writer, app_owner, dml_admin;
grant usage, select on all sequences in schema app to app_writer, app_owner, dml_admin;

grant select, insert, update, delete on all tables in schema stg to app_writer, app_owner, dml_admin;
grant usage, select on all sequences in schema stg to app_writer, app_owner, dml_admin;
grant insert on table stg.conn_events to app_reader, app_writer, app_owner, auditor, ddl_admin, dml_admin, security_admin;
grant usage, select on sequence stg.conn_events_event_id_seq to app_reader, app_writer, app_owner, auditor, ddl_admin, dml_admin, security_admin;

grant select on all tables in schema audit to auditor;
grant select on all sequences in schema audit to auditor;

revoke all on app.v_active_accounts, app.v_purchases_summary from public;
alter view app.v_active_accounts owner to app_owner;
alter view app.v_purchases_summary owner to app_owner;
grant select on app.v_active_accounts to app_reader;
grant select, insert, update on app.v_active_accounts to app_writer, app_owner, dml_admin;
grant select on app.v_purchases_summary to app_reader, app_writer, app_owner, auditor;

alter function app.record_match(integer, text, text, integer) owner to postgres;
alter function app.process_purchase(integer, integer, integer) owner to postgres;
alter function app.set_purchase_status(integer, text) owner to postgres;
alter function app.set_session_ctx(integer, text) owner to postgres;
alter function app.request_temp_privilege(text, integer) owner to postgres;
alter function audit.backup_audit_logs(integer) owner to postgres;

grant execute on function app.record_match(integer, text, text, integer) to app_reader, app_writer, app_owner;
grant execute on function app.process_purchase(integer, integer, integer) to app_reader, app_writer, app_owner;
grant execute on function app.set_purchase_status(integer, text) to app_reader, app_writer, app_owner;
grant execute on function app.set_session_ctx(integer, text) to app_reader, app_writer, app_owner, dml_admin;
grant execute on function app.request_temp_privilege(text, integer) to app_writer;
grant execute on function audit.backup_audit_logs(integer) to auditor;

alter default privileges revoke all on tables from public;
alter default privileges revoke all on sequences from public;
alter default privileges revoke all on functions from public;

alter default privileges in schema app grant select on tables to app_reader, app_writer, app_owner, dml_admin;
alter default privileges in schema app grant insert, update, delete on tables to app_writer, app_owner, dml_admin;
alter default privileges in schema app grant usage, select on sequences to app_writer, app_owner, dml_admin;
alter default privileges in schema ref grant select on tables to app_reader, app_writer, app_owner, dml_admin;
alter default privileges in schema ref grant insert, update, delete on tables to dml_admin, app_owner;
alter default privileges in schema audit grant select on tables to auditor;
alter default privileges in schema stg grant select, insert, update, delete on tables to app_writer, app_owner, dml_admin;

do $$
declare
    r record;
begin
    for r in select tablename from pg_tables where schemaname = 'app'
    loop
        execute format('alter table app.%I owner to app_owner', r.tablename);
    end loop;

    for r in select sequence_name from information_schema.sequences where sequence_schema = 'app'
    loop
        execute format('alter sequence app.%I owner to app_owner', r.sequence_name);
    end loop;
end
$$;